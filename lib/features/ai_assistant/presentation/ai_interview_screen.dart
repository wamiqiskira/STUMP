import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/app_foreground_waiter.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../database/daos/cases_dao.dart';
import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../../../shared/themes/app_colors.dart';
import '../../authentication/domain/auth_models.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../cases/presentation/case_providers.dart';
import '../data/ai_gateway_service.dart';
import '../data/ai_interview_protocols.dart';
import '../data/siwc_auth_service.dart';
import '../data/siwc_loopback_server.dart';
import '../domain/ai_models.dart';
import 'ai_providers.dart';

/// AI Voice Clinical Interview Assistant with mandatory clinician approval gate (Parts 12–13).
class AiInterviewScreen extends ConsumerStatefulWidget {
  const AiInterviewScreen({super.key, required this.caseId});

  final String caseId;

  @override
  ConsumerState<AiInterviewScreen> createState() => _AiInterviewScreenState();
}

class _AiInterviewScreenState extends ConsumerState<AiInterviewScreen>
    with SingleTickerProviderStateMixin {
  AiInterviewMode _mode = AiInterviewMode.patient;
  AiLanguage _language = AiLanguage.en;
  bool _isRecording = false;
  bool _isPaused = false;
  bool _isBusy = false;
  bool _isConnectingChatGpt = false;
  String? _activeSessionId;
  AiExtraction? _latestExtraction;
  String? _statusMessage;

  final TextEditingController _inputCtrl = TextEditingController();
  late final AnimationController _waveCtrl;

  // Editable clinician review controllers (10 text sections)
  final Map<String, TextEditingController> _reviewCtrls =
      <String, TextEditingController>{
        'chief_complaint': TextEditingController(),
        'history_of_present_illness': TextEditingController(),
        'past_medical_history': TextEditingController(),
        'surgical_history': TextEditingController(),
        'medication_history': TextEditingController(),
        'po_history': TextEditingController(),
        'functional_history': TextEditingController(),
        'relevant_examination_history': TextEditingController(),
        'patient_goals': TextEditingController(),
        'additional_clinician_notes': TextEditingController(),
      };

  static const List<(String, String)> _sectionLabels = <(String, String)>[
    ('chief_complaint', 'Chief complaint'),
    ('history_of_present_illness', 'History of present illness'),
    ('past_medical_history', 'Past medical history'),
    ('surgical_history', 'Surgical history'),
    ('medication_history', 'Medication history'),
    ('po_history', 'Prosthetic / orthotic history'),
    ('functional_history', 'Functional history'),
    ('relevant_examination_history', 'Relevant examination history'),
    ('patient_goals', 'Patient goals'),
    ('additional_clinician_notes', 'Additional clinician notes'),
  ];

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _waveCtrl.dispose();
    for (final TextEditingController c in _reviewCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _startSession(CaseListItem caseItem) async {
    setState(() {
      _isBusy = true;
      _statusMessage = null;
    });
    try {
      final db = ref.read(appDatabaseProvider);
      final SiwcSession? siwc = ref.read(siwcSessionProvider).valueOrNull;
      final String providerMode =
          (siwc != null && siwc.hasTokenSharingScope)
              ? 'chatgpt_siwc'
              : 'offline_pending';
      final AiSession session = await db.aiDao.startSessionAtomic(
        caseId: caseItem.clinicalCase.id,
        patientId: caseItem.patient.id,
        mode: _mode,
        language: _language,
        providerMode: providerMode,
      );
      if (mounted) {
        setState(() {
          _activeSessionId = session.id;
          _isRecording = true;
          _isPaused = false;
          _latestExtraction = null;
        });
        unawaited(_waveCtrl.repeat());
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _addTranscriptEntry(String speaker) async {
    final String text = _inputCtrl.text.trim();
    if (text.isEmpty || _activeSessionId == null) return;
    final bool offline =
        (ref.read(connectivityStatusProvider).valueOrNull ??
            ConnectivityStatus.offline) ==
        ConnectivityStatus.offline;
    await ref
        .read(appDatabaseProvider)
        .aiDao
        .appendTranscriptAtomic(
          sessionId: _activeSessionId!,
          speaker: speaker,
          textContent: text,
          isPendingUpload: offline,
        );
    _inputCtrl.clear();
  }

  Future<void> _connectChatGpt() async {
    if (_isConnectingChatGpt) return;
    setState(() {
      _isConnectingChatGpt = true;
      _statusMessage = null;
    });

    final env = ref.read(environmentConfigProvider);
    final SiwcAuthService siwcService = ref.read(siwcAuthServiceProvider);

    SiwcLoopbackServer? loopbackServer;
    String redirectUri = env.siwcRedirectUri.trim();
    try {
      if (redirectUri.isEmpty) {
        loopbackServer = await SiwcLoopbackServer.start();
        redirectUri = loopbackServer.redirectUri;
      }

      final SiwcPendingAuth pending = await siwcService.prepareAuthorization(
        redirectUri: redirectUri,
        explicitClientId: env.hasSiwcClient ? env.siwcClientId : null,
      );
      loopbackServer?.setExpectedState(pending.state);

      bool launched = false;
      try {
        launched = await launchUrl(
          pending.authorizationUri,
          mode: LaunchMode.inAppBrowserView,
        );
      } catch (_) {
        launched = false;
      }
      if (!launched) {
        launched = await launchUrl(
          pending.authorizationUri,
          mode: LaunchMode.externalApplication,
        );
      }
      if (!launched && mounted) {
        setState(
          () =>
              _statusMessage =
                  'Could not open browser automatically. Please try again.',
        );
      }
      if (!mounted) return;

      SiwcCallbackResult? callbackResult;
      bool useManualPaste = loopbackServer == null;

      if (loopbackServer != null) {
        final SiwcLoopbackServer server = loopbackServer;
        BuildContext? dialogContext;
        bool dialogOpen = true;
        bool settledByServer = false;

        final Future<SiwcCallbackResult> serverFuture = server
            .waitForCallback()
            .then((SiwcCallbackResult res) {
              settledByServer = true;
              callbackResult = res;
              final BuildContext? dCtx = dialogContext;
              if (dialogOpen && dCtx != null && dCtx.mounted) {
                Navigator.of(dCtx).pop('callback');
              }
              return res;
            })
            .catchError((Object err) {
              settledByServer = true;
              callbackResult = SiwcCallbackResult(
                error: 'timeout',
                errorDescription: 'Sign-in timed out ($err). Please try again.',
              );
              final BuildContext? dCtx = dialogContext;
              if (dialogOpen && dCtx != null && dCtx.mounted) {
                Navigator.of(dCtx).pop('callback');
              }
              return callbackResult!;
            });

        final String? action = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext ctx) {
            dialogContext = ctx;
            return _SiwcWaitingDialog(
              redirectUri: redirectUri,
              isDynamicRegistration: pending.isDynamicRegistration,
            );
          },
        );
        dialogOpen = false;

        if (action == 'manual') {
          useManualPaste = true;
          await server.close();
        } else if (action == 'cancel' || action == null) {
          await server.close();
          return;
        } else if (settledByServer) {
          await serverFuture;
        }
      }

      if (useManualPaste) {
        if (!mounted) return;
        final String? manualInput = await showDialog<String>(
          context: context,
          builder:
              (BuildContext ctx) => _SiwcCallbackDialog(
                redirectUriHint: '$redirectUri?code=...&client_id=...',
              ),
        );
        if (manualInput == null || manualInput.trim().isEmpty || !mounted) {
          return;
        }
        final parsed = SiwcAuthService.parseCallbackInput(manualInput);
        callbackResult = SiwcCallbackResult(
          code: parsed.code,
          state: parsed.state ?? pending.state,
          clientId: parsed.clientId,
          error: parsed.error,
          errorDescription: parsed.errorDescription,
        );
      }

      final SiwcCallbackResult? result = callbackResult;
      if (result == null) return;
      if (result.error == 'cancelled') return;
      if (result.hasError) {
        if (mounted) {
          setState(
            () =>
                _statusMessage =
                    'ChatGPT sign-in error: ${result.errorDescription ?? result.error}',
          );
        }
        return;
      }
      if (!result.hasCode) {
        if (mounted) {
          setState(
            () =>
                _statusMessage =
                    'ChatGPT sign-in returned without an authorization code.',
          );
        }
        return;
      }

      // Exchange the single-use code immediately (0ms delay). Fall back to
      // waiting for foreground ONLY if a pre-connect socket/DNS error occurs.
      await ref
          .read(siwcSessionProvider.notifier)
          .completeAuthorization(
            pending: pending,
            code: result.code!,
            returnedState: result.state ?? '',
            returnedClientId: result.clientId,
            waitForForegroundOnPreConnectError: ensureAppForegroundForOAuth,
            callbackReceivedAt: result.receivedAt,
            callbackQueryKeys: result.queryKeys,
            callbackScope: result.scope,
          );
      unawaited(closeInAppWebView().catchError((Object _) {}));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Connected Sign in with ChatGPT (BYO token sharing active).',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _statusMessage = e.toString());
    } finally {
      if (loopbackServer != null) {
        await loopbackServer.close();
      }
      if (mounted) {
        setState(() => _isConnectingChatGpt = false);
      }
    }
  }

  Future<void> _requestExtraction(CaseListItem caseItem) async {
    if (_activeSessionId == null || _isBusy) return;
    setState(() {
      _isBusy = true;
      _statusMessage = null;
    });
    try {
      final db = ref.read(appDatabaseProvider);
      final List<AiTranscript> lines = await db.aiDao.getTranscripts(
        _activeSessionId!,
      );
      final String combined = lines
          .map((l) => '${l.speaker.toUpperCase()}: ${l.textContent}')
          .join('\n');
      final protocol = AiInterviewProtocols.forCase(
        domain: caseItem.clinicalCase.domain,
        deviceSnapshot: caseItem.displayDevice,
      );
      final AuthSession? session = ref.read(authSessionProvider).valueOrNull;
      final AiExtractionResult result = await ref
          .read(aiGatewayServiceProvider)
          .extractHistory(
            clinicId: caseItem.clinicalCase.clinicId,
            accessToken: session?.accessToken ?? '',
            sessionId: _activeSessionId!,
            language: _language,
            protocolTitle: protocol.title,
            transcript: combined,
          );

      final AiExtraction saved = await db.aiDao.saveDraftExtractionAtomic(
        sessionId: _activeSessionId!,
        draft: result.draft,
      );

      final map = result.draft.toStructuredHistoryMap();
      for (final MapEntry<String, TextEditingController> e
          in _reviewCtrls.entries) {
        e.value.text = map[e.key] ?? '';
      }

      if (mounted) {
        setState(() {
          _latestExtraction = saved;
          _isRecording = false;
          _isPaused = false;
          _statusMessage =
              result.isPendingCloudProcessing
                  ? 'Saved locally as pending cloud AI extraction (no data fabricated).'
                  : 'AI draft generated — clinician review required before approval.';
        });
        _waveCtrl.stop();
      }
    } catch (e) {
      if (mounted) setState(() => _statusMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  AiExtractionDraft _collectReviewedDraft() {
    return AiExtractionDraft(
      chiefComplaint: _reviewCtrls['chief_complaint']!.text,
      historyOfPresentIllness: _reviewCtrls['history_of_present_illness']!.text,
      pastMedicalHistory: _reviewCtrls['past_medical_history']!.text,
      surgicalHistory: _reviewCtrls['surgical_history']!.text,
      medicationHistory: _reviewCtrls['medication_history']!.text,
      poHistory: _reviewCtrls['po_history']!.text,
      functionalHistory: _reviewCtrls['functional_history']!.text,
      relevantExaminationHistory:
          _reviewCtrls['relevant_examination_history']!.text,
      patientGoals: _reviewCtrls['patient_goals']!.text,
      additionalClinicianNotes:
          _reviewCtrls['additional_clinician_notes']!.text,
    );
  }

  Future<void> _approveDraft() async {
    if (_latestExtraction == null) return;
    final db = ref.read(appDatabaseProvider);
    await db.aiDao.approveExtractionToHistoryAtomic(
      extractionId: _latestExtraction!.id,
      reviewedDraft: _collectReviewedDraft(),
    );
    if (_activeSessionId != null) {
      await db.aiDao.updateSessionStatus(
        sessionId: _activeSessionId!,
        status: 'completed',
      );
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Approved & saved to Clinical History (measurements untouched).',
          ),
        ),
      );
      setState(() => _latestExtraction = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<CaseListItem?> caseAsync = ref.watch(
      caseByIdProvider(widget.caseId),
    );
    final AuthSession? session = ref.watch(authSessionProvider).valueOrNull;

    return caseAsync.when(
      loading:
          () => Scaffold(
            appBar: AppBar(title: const Text('AI Interview Assistant')),
            body: const ClinicalLoadingState(label: 'Loading case...'),
          ),
      error:
          (Object e, _) => Scaffold(
            appBar: AppBar(title: const Text('AI Interview Assistant')),
            body: Center(child: Text('Error: $e')),
          ),
      data: (CaseListItem? caseItem) {
        if (caseItem == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('AI Interview Assistant')),
            body: Center(
              child: ClinicalEmptyState(
                icon: Icons.mic_off_outlined,
                title: 'Case not found',
                message: 'Return to cases to start an AI clinical interview.',
                actionLabel: 'Back to cases',
                onAction: () => context.go('/cases'),
              ),
            ),
          );
        }

        final protocol = AiInterviewProtocols.forCase(
          domain: caseItem.clinicalCase.domain,
          deviceSnapshot: caseItem.displayDevice,
        );
        final SiwcSession? siwcSession =
            ref.watch(siwcSessionProvider).valueOrNull;
        final bool isSiwcReady =
            siwcSession != null && siwcSession.hasTokenSharingScope;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('AI Clinical Interview'),
                Text(
                  '${caseItem.patient.fullName} • ${caseItem.clinicalCase.jobNumber}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            leading: IconButton(
              tooltip: 'Back to case',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => context.go('/cases/${widget.caseId}'),
            ),
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 880),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // Bring Your Own ChatGPT (SIWC) Token Sharing card
                      ClinicalCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Icon(
                                  isSiwcReady
                                      ? Icons.verified_user_outlined
                                      : Icons.account_circle_outlined,
                                  color:
                                      isSiwcReady
                                          ? AppColors.statusSuccess
                                          : theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Bring Your Own ChatGPT (SIWC)',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ),
                                if (isSiwcReady)
                                  const Chip(
                                    label: Text('chatgpt.tokens.use.direct'),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isSiwcReady
                                  ? 'Connected as ${siwcSession.email ?? siwcSession.displayName ?? 'ChatGPT user'}. '
                                      'AI history extraction uses your own ChatGPT plan allowance via OAuth PKCE.'
                                  : 'Open-source Sign in with ChatGPT uses automatic dynamic registration over '
                                      'local loopback (127.0.0.1) — no OpenAI form submission or API key required. '
                                      'P&O Clinical Studio never accesses your personal ChatGPT chat history.',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                if (!isSiwcReady) ...<Widget>[
                                  FilledButton.tonalIcon(
                                    onPressed:
                                        _isConnectingChatGpt
                                            ? null
                                            : () =>
                                                unawaited(_connectChatGpt()),
                                    icon: const Icon(
                                      Icons.login_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Continue with ChatGPT'),
                                  ),
                                  TextButton.icon(
                                    onPressed:
                                        _isConnectingChatGpt
                                            ? null
                                            : () async {
                                              await ref
                                                  .read(
                                                    siwcSessionProvider
                                                        .notifier,
                                                  )
                                                  .resetDynamicRegistration();
                                              if (!context.mounted) return;
                                              setState(
                                                () => _statusMessage = null,
                                              );
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Cleared saved ChatGPT registration',
                                                  ),
                                                ),
                                              );
                                            },
                                    icon: const Icon(
                                      Icons.restart_alt_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Reset registration'),
                                  ),
                                ] else ...<Widget>[
                                  OutlinedButton.icon(
                                    onPressed:
                                        () => unawaited(
                                          ref
                                              .read(
                                                siwcSessionProvider.notifier,
                                              )
                                              .disconnect(),
                                        ),
                                    icon: const Icon(
                                      Icons.link_off_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Disconnect ChatGPT'),
                                  ),
                                  TextButton.icon(
                                    onPressed:
                                        () => unawaited(
                                          ref
                                              .read(
                                                siwcSessionProvider.notifier,
                                              )
                                              .resetDynamicRegistration(),
                                        ),
                                    icon: const Icon(
                                      Icons.switch_account_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Switch account / reset'),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Separate AI consent warning
                      FutureBuilder<PatientConsent?>(
                        future: ref
                            .read(appDatabaseProvider)
                            .aiDao
                            .getActiveAiConsent(caseItem.patient.id),
                        builder: (
                          BuildContext ctx,
                          AsyncSnapshot<PatientConsent?> snap,
                        ) {
                          if (snap.connectionState == ConnectionState.waiting ||
                              snap.data != null) {
                            return const SizedBox.shrink();
                          }
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.statusDanger.withValues(
                                alpha: 0.08,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.statusDanger.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                            ),
                            child: Text(
                              'AI processing consent is NOT recorded for this patient. '
                              'Obtain explicit AI consent in the patient profile before '
                              'transmitting any audio or text to the cloud AI gateway.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.statusDanger,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        },
                      ),
                      ClinicalCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              protocol.title,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: <Widget>[
                                SizedBox(
                                  width: 220,
                                  child:
                                      DropdownButtonFormField<AiInterviewMode>(
                                        isExpanded: true,
                                        initialValue: _mode,
                                        decoration: const InputDecoration(
                                          labelText: 'Interview mode',
                                        ),
                                        items:
                                            AiInterviewMode.values
                                                .map(
                                                  (m) => DropdownMenuItem(
                                                    value: m,
                                                    child: Text(m.label),
                                                  ),
                                                )
                                                .toList(),
                                        onChanged: (AiInterviewMode? v) {
                                          if (v != null) {
                                            setState(() => _mode = v);
                                          }
                                        },
                                      ),
                                ),
                                SizedBox(
                                  width: 200,
                                  child: DropdownButtonFormField<AiLanguage>(
                                    isExpanded: true,
                                    initialValue: _language,
                                    decoration: const InputDecoration(
                                      labelText: 'Language',
                                    ),
                                    items:
                                        AiLanguage.values
                                            .map(
                                              (l) => DropdownMenuItem(
                                                value: l,
                                                child: Text(l.label),
                                              ),
                                            )
                                            .toList(),
                                    onChanged: (AiLanguage? v) {
                                      if (v != null) {
                                        setState(() => _language = v);
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            // Animated waveform & status indicator
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    _isRecording && !_isPaused
                                        ? Icons.graphic_eq_rounded
                                        : Icons.mic_none_rounded,
                                    color:
                                        _isRecording && !_isPaused
                                            ? AppColors.statusDanger
                                            : theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _activeSessionId == null
                                          ? 'Ready — zero secrets stored in APK'
                                          : _isPaused
                                          ? 'Paused — transcript preserved locally'
                                          : _isRecording
                                          ? 'Listening / active session'
                                          : 'Session stopped — review below',
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                  ),
                                  AnimatedBuilder(
                                    animation: _waveCtrl,
                                    builder: (BuildContext _, Widget? _) {
                                      return Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: List<Widget>.generate(5, (i) {
                                          final double amp =
                                              (_isRecording && !_isPaused)
                                                  ? (6 +
                                                      14 *
                                                          (0.5 +
                                                              0.5 *
                                                                  math.sin(
                                                                    (_waveCtrl.value *
                                                                            math.pi *
                                                                            2) +
                                                                        i,
                                                                  )))
                                                  : 4.0;
                                          return Container(
                                            margin: const EdgeInsets.symmetric(
                                              horizontal: 2,
                                            ),
                                            width: 4,
                                            height: amp,
                                            decoration: BoxDecoration(
                                              color: theme.colorScheme.primary,
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                            ),
                                          );
                                        }),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                if (_activeSessionId == null)
                                  FilledButton.icon(
                                    onPressed:
                                        _isBusy
                                            ? null
                                            : () => unawaited(
                                              _startSession(caseItem),
                                            ),
                                    icon: const Icon(Icons.mic_rounded),
                                    label: const Text('Start AI Interview'),
                                  )
                                else ...<Widget>[
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      setState(() => _isPaused = !_isPaused);
                                      if (_isPaused) {
                                        _waveCtrl.stop();
                                      } else {
                                        unawaited(_waveCtrl.repeat());
                                      }
                                    },
                                    icon: Icon(
                                      _isPaused
                                          ? Icons.play_arrow_rounded
                                          : Icons.pause_rounded,
                                    ),
                                    label: Text(_isPaused ? 'Resume' : 'Pause'),
                                  ),
                                  FilledButton.icon(
                                    onPressed:
                                        _isBusy
                                            ? null
                                            : () => unawaited(
                                              _requestExtraction(caseItem),
                                            ),
                                    icon: const Icon(
                                      Icons.auto_awesome_outlined,
                                    ),
                                    label: const Text('Stop & extract draft'),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      await ref
                                          .read(appDatabaseProvider)
                                          .aiDao
                                          .updateSessionStatus(
                                            sessionId: _activeSessionId!,
                                            status: 'cancelled',
                                          );
                                      if (mounted) {
                                        _waveCtrl.stop();
                                        setState(() {
                                          _activeSessionId = null;
                                          _isRecording = false;
                                          _isPaused = false;
                                        });
                                      }
                                    },
                                    child: const Text('Cancel'),
                                  ),
                                ],
                              ],
                            ),
                            if (_statusMessage != null) ...<Widget>[
                              const SizedBox(height: 12),
                              Builder(
                                builder: (BuildContext context) {
                                  final bool isDark =
                                      theme.brightness == Brightness.dark;
                                  final bool isError =
                                      _statusMessage!.toLowerCase().contains(
                                        'error',
                                      ) ||
                                      _statusMessage!.toLowerCase().contains(
                                        'failed',
                                      ) ||
                                      _statusMessage!.toLowerCase().contains(
                                        'exception',
                                      ) ||
                                      _statusMessage!.toLowerCase().contains(
                                        'invalid_grant',
                                      );
                                  final Color fg =
                                      isError
                                          ? (isDark
                                              ? const Color(0xFFFFB4AB)
                                              : const Color(0xFF8C1D18))
                                          : (isDark
                                              ? const Color(0xFFFFD68A)
                                              : const Color(0xFF7A4B00));
                                  final Color bg =
                                      isError
                                          ? (isDark
                                              ? const Color(0xFF3A1D1B)
                                              : const Color(0xFFFDECEC))
                                          : (isDark
                                              ? const Color(0xFF332914)
                                              : const Color(0xFFFFF4DC));
                                  final Color border = fg.withValues(
                                    alpha: isDark ? 0.35 : 0.28,
                                  );
                                  return Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: bg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: border),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Icon(
                                          isError
                                              ? Icons.error_outline_rounded
                                              : Icons.info_outline_rounded,
                                          size: 18,
                                          color: fg,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: SelectableText(
                                            _statusMessage!,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color: fg,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (_activeSessionId != null) ...<Widget>[
                        const SizedBox(height: 14),
                        ClinicalCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Live transcript (editable text entry / correction)',
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 8),
                              ref
                                  .watch(
                                    aiTranscriptsProvider(_activeSessionId!),
                                  )
                                  .when(
                                    loading: () => const Text('Loading...'),
                                    error: (e, _) => Text('Error: $e'),
                                    data: (List<AiTranscript> lines) {
                                      if (lines.isEmpty) {
                                        return Text(
                                          'Add spoken/dictated entries below. Entries saved offline remain marked pending upload.',
                                          style: theme.textTheme.bodySmall,
                                        );
                                      }
                                      return Column(
                                        children:
                                            lines
                                                .map(
                                                  (l) => ListTile(
                                                    dense: true,
                                                    contentPadding:
                                                        EdgeInsets.zero,
                                                    leading: Chip(
                                                      label: Text(l.speaker),
                                                    ),
                                                    title: Text(l.textContent),
                                                    subtitle:
                                                        l.isPendingUpload
                                                            ? const Text(
                                                              'Pending cloud upload',
                                                            )
                                                            : null,
                                                  ),
                                                )
                                                .toList(),
                                      );
                                    },
                                  ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _inputCtrl,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText:
                                      'Enter transcript segment / clinician dictation',
                                  hintText:
                                      'e.g. Residual limb pain for 2 weeks on lateral side',
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: <Widget>[
                                  OutlinedButton(
                                    onPressed:
                                        () => unawaited(
                                          _addTranscriptEntry('patient'),
                                        ),
                                    child: const Text('Add as patient'),
                                  ),
                                  OutlinedButton(
                                    onPressed:
                                        () => unawaited(
                                          _addTranscriptEntry('clinician'),
                                        ),
                                    child: const Text('Add as clinician'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_latestExtraction != null) ...<Widget>[
                        const SizedBox(height: 14),
                        ClinicalCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.statusWarning.withValues(
                                    alpha: 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'AI-GENERATED — PENDING CLINICIAN REVIEW',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppColors.statusWarning,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              ..._sectionLabels.map(
                                ((String, String) pair) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: TextFormField(
                                    controller: _reviewCtrls[pair.$1],
                                    maxLines: 2,
                                    decoration: InputDecoration(
                                      labelText: pair.$2,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: <Widget>[
                                  TextButton(
                                    onPressed: () async {
                                      await ref
                                          .read(appDatabaseProvider)
                                          .aiDao
                                          .discardExtractionAtomic(
                                            extractionId: _latestExtraction!.id,
                                          );
                                      if (mounted) {
                                        setState(
                                          () => _latestExtraction = null,
                                        );
                                      }
                                    },
                                    child: const Text('Discard draft'),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton.icon(
                                    onPressed:
                                        (session?.canApproveClinicalRecords ??
                                                true)
                                            ? () => unawaited(_approveDraft())
                                            : null,
                                    icon: const Icon(
                                      Icons.verified_outlined,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Approve & save to Clinical History',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SiwcWaitingDialog extends StatelessWidget {
  const _SiwcWaitingDialog({
    required this.redirectUri,
    required this.isDynamicRegistration,
  });

  final String redirectUri;
  final bool isDynamicRegistration;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Waiting for ChatGPT sign-in'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isDynamicRegistration
                        ? 'Registering this device dynamically with OpenAI...'
                        : 'Completing sign-in in your browser...',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'After approving token sharing (chatgpt.tokens.use.direct), '
              'OpenAI will redirect automatically to the local loopback listener:\n'
              '$redirectUri',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop('manual'),
          child: const Text('Paste callback URL instead'),
        ),
        FilledButton.tonal(
          onPressed: () => Navigator.of(context).pop('cancel'),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _SiwcCallbackDialog extends StatefulWidget {
  const _SiwcCallbackDialog({required this.redirectUriHint});

  final String redirectUriHint;

  @override
  State<_SiwcCallbackDialog> createState() => _SiwcCallbackDialogState();
}

class _SiwcCallbackDialogState extends State<_SiwcCallbackDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Complete ChatGPT sign-in'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'After approving token sharing (chatgpt.tokens.use.direct) in the browser, '
              'paste the redirected callback URL below.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Callback URL',
                hintText: widget.redirectUriHint,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_ctrl.text.trim().isEmpty) return;
            Navigator.of(context).pop(_ctrl.text.trim());
          },
          child: const Text('Verify & connect'),
        ),
      ],
    );
  }
}
