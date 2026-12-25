// P&O Clinical Studio — OPTIONAL Self-Hosted AI Gateway (Supabase Edge Function, Deno)
// NOTE: Default AI mode in P&O Clinical Studio is Bring Your Own ChatGPT via
// Sign in with ChatGPT (SIWC) OAuth 2.0 + PKCE (`chatgpt.tokens.use.direct`) calling
// OpenAI's Responses API (`/v1/responses`) directly with the clinician's own token.
// This optional Edge Function is retained solely for clinics that choose to self-host
// a centralized OpenAI API key proxy instead of SIWC token sharing.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1';

const CLINICAL_SAFETY_SYSTEM_PROMPT = `
You are a structured clinical history-taking assistant for a Prosthetics and Orthotics (P&O) workstation.
STRICT CLINICAL SAFETY RULES:
1. NEVER invent symptoms, dates, medical histories, diagnoses, medications, or measurements.
2. NEVER prescribe a device independently.
3. Explicitly list unanswered questions in "unanswered_questions".
4. Explicitly flag any conflicting statements in "contradictions".
5. Distinguish patient-reported statements from clinician observations.
6. Leave missing fields explicitly empty ("").
7. Output JSON only matching the requested schema. Every output is labelled "ai_generated" and requires clinician approval before saving to the clinical record.
`.trim();

const EXTRACTION_KEYS = [
  'chief_complaint',
  'history_of_present_illness',
  'past_medical_history',
  'surgical_history',
  'medication_history',
  'po_history',
  'functional_history',
  'relevant_examination_history',
  'patient_goals',
  'additional_clinician_notes',
];

const MODEL_PRICING_USD_PER_1M: Record<string, { in: number; out: number }> = {
  'gpt-4o-mini': { in: 0.15, out: 0.6 },
  'gpt-4o': { in: 2.5, out: 10.0 },
};

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS_HEADERS });
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405);

  const authHeader = req.headers.get('Authorization') ?? '';
  if (!authHeader.startsWith('Bearer ')) {
    return json({ error: 'Missing Authorization bearer token' }, 401);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const adminClient = createClient(supabaseUrl, serviceRoleKey);

  const { data: userData, error: userErr } = await userClient.auth.getUser();
  if (userErr || !userData.user) {
    return json({ error: 'Invalid or expired JWT session' }, 401);
  }

  let body: Record<string, unknown>;
  try {
    body = (await req.json()) as Record<string, unknown>;
  } catch {
    return json({ error: 'Invalid JSON request body' }, 400);
  }

  const action = String(body.action ?? '');
  const clinicId = String(body.clinic_id ?? '');
  const sessionId = body.ai_session_id ? String(body.ai_session_id) : null;
  const requestedModel = String(body.model ?? 'gpt-4o-mini');
  const model = MODEL_PRICING_USD_PER_1M[requestedModel] ? requestedModel : 'gpt-4o-mini';

  if (!clinicId) return json({ error: 'clinic_id is required' }, 400);

  // Verify active clinic membership (never trust client-supplied clinic_id alone).
  const { data: member } = await adminClient
    .from('clinic_members')
    .select('role, is_active')
    .eq('clinic_id', clinicId)
    .eq('profile_id', userData.user.id)
    .eq('is_active', true)
    .maybeSingle();

  if (!member) {
    return json({ error: 'Unauthorized for requested clinic' }, 403);
  }

  // Resolve provider key: Clinic BYOK (server-only table) or platform Shared Pool.
  let openAiKey = '';
  let providerMode: 'byok' | 'shared_pool' = 'shared_pool';
  const { data: byok } = await adminClient
    .from('clinic_ai_credentials')
    .select('encrypted_api_key, is_active')
    .eq('clinic_id', clinicId)
    .eq('is_active', true)
    .maybeSingle();

  if (byok?.encrypted_api_key) {
    openAiKey = String(byok.encrypted_api_key);
    providerMode = 'byok';
  } else {
    openAiKey = Deno.env.get('OPENAI_API_KEY') ?? '';
  }

  if (action === 'wallet_status') {
    const { data: wallet } = await adminClient
      .from('ai_wallets')
      .select('id, plan_tier, balance_credits, monthly_quota')
      .eq('clinic_id', clinicId)
      .maybeSingle();
    return json({ provider_mode: providerMode, wallet: wallet ?? null });
  }

  // Enforce credit balance for Shared Pool mode.
  let walletId: string | null = null;
  let balanceCredits = 0;
  if (providerMode === 'shared_pool') {
    const { data: wallet } = await adminClient
      .from('ai_wallets')
      .select('id, balance_credits')
      .eq('clinic_id', clinicId)
      .maybeSingle();
    walletId = wallet?.id ?? null;
    balanceCredits = Number(wallet?.balance_credits ?? 0);
    if (balanceCredits <= 0) {
      return json(
        {
          error: 'Insufficient AI credits in clinic wallet. Add credits or configure clinic BYOK.',
          code: 'INSUFFICIENT_CREDITS',
        },
        402,
      );
    }
  }

  if (!openAiKey) {
    return json({ error: 'AI provider key is not configured on the server.' }, 503);
  }

  async function recordUsage(params: {
    inputTokens: number;
    outputTokens: number;
    transcriptionSeconds?: number;
    audioSeconds?: number;
    realtimeSeconds?: number;
  }) {
    const pricing = MODEL_PRICING_USD_PER_1M[model];
    const tokenUsd =
      (params.inputTokens / 1_000_000) * pricing.in +
      (params.outputTokens / 1_000_000) * pricing.out;
    const whisperUsd = ((params.transcriptionSeconds ?? 0) / 60) * 0.006;
    const totalUsd = Number((tokenUsd + whisperUsd).toFixed(6));
    const creditsCharged =
      providerMode === 'byok' ? 0 : Math.max(0.25, Number((totalUsd * 100).toFixed(2)));

    await adminClient.from('ai_usage').insert({
      clinic_id: clinicId,
      ai_session_id: sessionId,
      model_name: model,
      input_tokens: params.inputTokens,
      output_tokens: params.outputTokens,
      audio_seconds: params.audioSeconds ?? 0,
      realtime_seconds: params.realtimeSeconds ?? 0,
      transcription_seconds: params.transcriptionSeconds ?? 0,
      estimated_cost_usd: totalUsd,
      credits_charged: creditsCharged,
    });

    if (providerMode === 'shared_pool' && walletId && creditsCharged > 0) {
      await adminClient.from('ai_transactions').insert({
        wallet_id: walletId,
        ai_session_id: sessionId,
        amount_credits: -creditsCharged,
        transaction_type: 'deduction',
        description: `AI gateway action=${action} model=${model}`,
      });
      await adminClient
        .from('ai_wallets')
        .update({ balance_credits: Math.max(0, balanceCredits - creditsCharged) })
        .eq('id', walletId);
    }

    return { estimated_cost_usd: totalUsd, credits_charged: creditsCharged };
  }

  if (action === 'extract_history') {
    const transcript = String(body.transcript ?? '');
    const language = String(body.language ?? 'en');
    const protocol = String(body.protocol ?? '');

    const oaiRes = await fetch('https://api.openai.com/v1/chat/completions', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${openAiKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        model,
        response_format: { type: 'json_object' },
        temperature: 0.1,
        messages: [
          { role: 'system', content: CLINICAL_SAFETY_SYSTEM_PROMPT },
          {
            role: 'user',
            content: JSON.stringify({
              task: 'Extract structured P&O clinical history strictly from the transcript.',
              language,
              protocol_context: protocol,
              required_keys: EXTRACTION_KEYS,
              also_include: ['unanswered_questions', 'contradictions'],
              transcript,
            }),
          },
        ],
      }),
    });

    const payload = await oaiRes.json();
    if (!oaiRes.ok) {
      return json({ error: payload?.error?.message ?? 'OpenAI request failed' }, 502);
    }

    const content = payload?.choices?.[0]?.message?.content ?? '{}';
    const usage = payload?.usage ?? {};
    const accounting = await recordUsage({
      inputTokens: Number(usage.prompt_tokens ?? 0),
      outputTokens: Number(usage.completion_tokens ?? 0),
    });

    return json({
      label: 'ai_generated',
      review_status: 'pending_review',
      provider_mode: providerMode,
      extraction_raw: content,
      usage: accounting,
    });
  }

  if (action === 'next_turn') {
    const transcript = String(body.transcript ?? '');
    const language = String(body.language ?? 'en');
    const protocol = String(body.protocol ?? '');

    const oaiRes = await fetch('https://api.openai.com/v1/chat/completions', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${openAiKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        model,
        response_format: { type: 'json_object' },
        temperature: 0.2,
        messages: [
          { role: 'system', content: CLINICAL_SAFETY_SYSTEM_PROMPT },
          {
            role: 'user',
            content: JSON.stringify({
              task: 'Ask ONE concise follow-up question in the requested language without repeating answered topics.',
              language,
              protocol_context: protocol,
              transcript,
              output_schema: {
                question: 'string',
                missing_topics: ['string'],
                contradictions: ['string'],
              },
            }),
          },
        ],
      }),
    });

    const payload = await oaiRes.json();
    if (!oaiRes.ok) {
      return json({ error: payload?.error?.message ?? 'OpenAI request failed' }, 502);
    }

    const usage = payload?.usage ?? {};
    const accounting = await recordUsage({
      inputTokens: Number(usage.prompt_tokens ?? 0),
      outputTokens: Number(usage.completion_tokens ?? 0),
    });

    return json({
      label: 'ai_generated',
      provider_mode: providerMode,
      turn_raw: payload?.choices?.[0]?.message?.content ?? '{}',
      usage: accounting,
    });
  }

  if (action === 'start_session') {
    return json({
      status: 'ready',
      provider_mode: providerMode,
      model,
      balance_credits: providerMode === 'byok' ? null : balanceCredits,
    });
  }

  return json({ error: `Unsupported action: ${action}` }, 400);
});
