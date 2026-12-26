import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/clinical_card.dart';
import 'auth_providers.dart';
import 'google_oauth_flow.dart';

/// First-open authentication & onboarding screen shown before entering the
/// clinical workspace when a cloud backend is configured and no session or
/// offline-guest preference is stored yet.
class WelcomeAuthScreen extends ConsumerStatefulWidget {
  const WelcomeAuthScreen({super.key});

  @override
  ConsumerState<WelcomeAuthScreen> createState() => _WelcomeAuthScreenState();
}

class _WelcomeAuthScreenState extends ConsumerState<WelcomeAuthScreen> {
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

  Future<void> _submitEmail() async {
    if (_isBusy || _isGoogleBusy) return;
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
    final bool isLoadingAuth =
        ref.watch(authSessionProvider).isLoading ||
        ref.watch(offlineGuestModeProvider).isLoading;

    if (isLoadingAuth) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    Icons.accessibility_new_rounded,
                    size: 34,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  AppConstants.appName,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        Icons.accessibility_new_rounded,
                        size: 32,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppConstants.appName,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Offline-first Prosthetics & Orthotics workstation with encrypted cloud sync',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed:
                          (_isBusy || _isGoogleBusy)
                              ? null
                              : () => unawaited(_signInWithGoogle()),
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
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const GoogleBadgeIcon(size: 18),
                            ),
                          const SizedBox(width: 12),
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
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'or continue with email',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ClinicalCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          _isSignUp ? 'Create clinic account' : 'Sign in',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_isSignUp) ...<Widget>[
                          TextField(
                            controller: _nameCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Full name',
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Email'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _passwordCtrl,
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => unawaited(_submitEmail()),
                          decoration: const InputDecoration(
                            labelText: 'Password',
                          ),
                        ),
                        if (_error != null) ...<Widget>[
                          const SizedBox(height: 12),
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
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: fg,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton.tonal(
                          onPressed:
                              (_isBusy || _isGoogleBusy)
                                  ? null
                                  : () => unawaited(_submitEmail()),
                          child: Text(
                            _isBusy
                                ? 'Please wait...'
                                : _isSignUp
                                ? 'Create account'
                                : 'Sign in with email',
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed:
                              (_isBusy || _isGoogleBusy)
                                  ? null
                                  : () =>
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
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed:
                        (_isBusy || _isGoogleBusy)
                            ? null
                            : () => unawaited(
                              ref
                                  .read(offlineGuestModeProvider.notifier)
                                  .enableOfflineGuest(),
                            ),
                    icon: const Icon(Icons.cloud_off_outlined, size: 18),
                    label: const Text('Continue offline without account'),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'All records work 100% offline in local SQLite. You can sign in with Google anytime from Settings to enable cloud sync.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
