import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../shared/themes/app_colors.dart';
import '../domain/auth_models.dart';
import 'auth_providers.dart';
import 'google_oauth_flow.dart';

/// Account, role permissions, and Supabase cloud authentication screen (Phase 8).
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _isBusy = false;
  bool _isGoogleBusy = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _signInWithGoogle() async {
    if (_isBusy || _isGoogleBusy) return;
    setState(() {
      _isGoogleBusy = true;
      _error = null;
    });
    try {
      final result = await runGoogleOAuthFlow(context: context, ref: ref);
      if (!mounted) return;
      if (result.error != null) {
        setState(() => _error = result.error);
      } else if (result.session != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Signed in as ${result.session!.fullName}.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGoogleBusy = false);
    }
  }

  Future<void> _submit() async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      if (_isSignUp) {
        await ref
            .read(authSessionProvider.notifier)
            .signUp(
              email: _emailCtrl.text,
              password: _passwordCtrl.text,
              fullName: _nameCtrl.text,
            );
      } else {
        await ref
            .read(authSessionProvider.notifier)
            .signIn(email: _emailCtrl.text, password: _passwordCtrl.text);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isSignUp ? 'Account created & signed in.' : 'Signed in.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final env = ref.watch(environmentConfigProvider);
    final AsyncValue<AuthSession?> sessionAsync = ref.watch(
      authSessionProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account & Cloud Access'),
        leading: IconButton(
          tooltip: 'Back to settings',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/settings'),
        ),
      ),
      body: SafeArea(
        top: false,
        child: sessionAsync.when(
          loading:
              () => const ClinicalLoadingState(label: 'Restoring session...'),
          error: (Object e, _) => Center(child: Text('Session error: $e')),
          data: (AuthSession? session) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (!env.hasCloudBackend)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.statusInfo.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.statusInfo.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Icon(
                                Icons.cloud_off_rounded,
                                color: AppColors.statusInfo,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Offline local-only mode. Rebuild with '
                                  '--dart-define=SUPABASE_URL=... and '
                                  'SUPABASE_ANON_KEY=... to enable cloud sign-in, '
                                  'RLS multi-device sync, and AI gateway.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.statusInfo,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (session != null) ...<Widget>[
                        ClinicalCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  CircleAvatar(
                                    backgroundColor:
                                        theme.colorScheme.primaryContainer,
                                    foregroundColor: theme.colorScheme.primary,
                                    child: const Icon(
                                      Icons.verified_user_outlined,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          session.fullName,
                                          style: theme.textTheme.titleMedium,
                                        ),
                                        Text(
                                          '${session.email} • ${session.clinicName}',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Chip(label: Text(session.role.label)),
                                ],
                              ),
                              const Divider(height: 24),
                              Text(
                                'Effective permissions (enforced server-side via RLS)',
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 8),
                              _PermRow(
                                'Write clinical records',
                                session.canWriteClinicalRecords,
                              ),
                              _PermRow(
                                'Edit fabrication workflow',
                                session.canEditFabrication,
                              ),
                              _PermRow(
                                'Approve histories / prescriptions / fittings',
                                session.canApproveClinicalRecords,
                              ),
                              _PermRow(
                                'Clinic administration & audit logs',
                                session.isAdmin,
                              ),
                              if (session.isOfflineLocalMode) ...<Widget>[
                                const Divider(height: 24),
                                DropdownButtonFormField<UserRole>(
                                  isExpanded: true,
                                  initialValue: session.role,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Preview local role permissions (offline mode)',
                                  ),
                                  items:
                                      UserRole.values
                                          .map(
                                            (UserRole r) =>
                                                DropdownMenuItem<UserRole>(
                                                  value: r,
                                                  child: Text(r.label),
                                                ),
                                          )
                                          .toList(),
                                  onChanged: (UserRole? r) {
                                    if (r != null) {
                                      unawaited(
                                        ref
                                            .read(authSessionProvider.notifier)
                                            .switchLocalRole(r),
                                      );
                                    }
                                  },
                                ),
                              ],
                              const SizedBox(height: 16),
                              Align(
                                alignment: Alignment.centerRight,
                                child: OutlinedButton.icon(
                                  onPressed:
                                      () => unawaited(
                                        ref
                                            .read(authSessionProvider.notifier)
                                            .signOut(),
                                      ),
                                  icon: const Icon(
                                    Icons.logout_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    session.isOfflineLocalMode
                                        ? 'Reset local session'
                                        : 'Sign out & revoke tokens',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (env.hasCloudBackend && session == null) ...<Widget>[
                        ClinicalCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(
                                _isSignUp ? 'Create cloud account' : 'Sign in',
                                style: theme.textTheme.titleLarge,
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                height: 48,
                                child: FilledButton(
                                  onPressed:
                                      (_isBusy || _isGoogleBusy)
                                          ? null
                                          : () =>
                                              unawaited(_signInWithGoogle()),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      if (_isGoogleBusy)
                                        const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: Colors.white,
                                          ),
                                        )
                                      else
                                        Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const GoogleBadgeIcon(
                                            size: 16,
                                          ),
                                        ),
                                      const SizedBox(width: 10),
                                      Flexible(
                                        child: Text(
                                          _isGoogleBusy
                                              ? 'Opening Google...'
                                              : 'Continue with Google',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: <Widget>[
                                  const Expanded(child: Divider()),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: Text(
                                      'or continue with email',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ),
                                  const Expanded(child: Divider()),
                                ],
                              ),
                              const SizedBox(height: 14),
                              if (_isSignUp) ...<Widget>[
                                TextField(
                                  controller: _nameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Full name',
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              TextField(
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _passwordCtrl,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: 'Password',
                                ),
                              ),
                              if (_error != null) ...<Widget>[
                                const SizedBox(height: 10),
                                Builder(
                                  builder: (BuildContext ctx) {
                                    final bool isDark =
                                        theme.brightness == Brightness.dark;
                                    final Color bg =
                                        isDark
                                            ? const Color(0xFF3B1A1D)
                                            : const Color(0xFFFEF2F2);
                                    final Color border =
                                        isDark
                                            ? const Color(0xFF7F3439)
                                            : const Color(0xFFFECACA);
                                    final Color fg =
                                        isDark
                                            ? const Color(0xFFFFA8A8)
                                            : const Color(0xFFB91C1C);
                                    return Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: bg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: border),
                                      ),
                                      child: Text(
                                        _error!,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: fg,
                                              fontWeight: FontWeight.w500,
                                            ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed: _isBusy ? null : _submit,
                                child: Text(
                                  _isBusy
                                      ? 'Please wait...'
                                      : _isSignUp
                                      ? 'Create account'
                                      : 'Sign in',
                                ),
                              ),
                              TextButton(
                                onPressed:
                                    () =>
                                        setState(() => _isSignUp = !_isSignUp),
                                child: Text(
                                  _isSignUp
                                      ? 'Already have an account? Sign in'
                                      : 'Need an account? Sign up',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PermRow extends StatelessWidget {
  const _PermRow(this.label, this.allowed);

  final String label;
  final bool allowed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Icon(
            allowed ? Icons.check_circle_outline : Icons.block_rounded,
            size: 18,
            color: allowed ? AppColors.statusSuccess : AppColors.statusDanger,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
        ],
      ),
    );
  }
}
