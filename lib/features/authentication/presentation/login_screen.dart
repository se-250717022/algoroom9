import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../data/firebase_auth_repository.dart';
import 'phone_verification_form.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _run(
    Future<void> Function() action,
    String failure,
    AppLocalizations strings,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = authFailureMessage(strings, error, fallback: failure),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final backend = ref.watch(authRepositoryProvider);
    final repository = backend.value;
    final canSignIn = repository != null && !_busy;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(strings.brand)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.all(24),
              shrinkWrap: true,
              children: [
                Text(strings.signIn, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 12),
                Text(strings.signInIntro),
                const SizedBox(height: 24),
                if (backend.isLoading || _busy) const LinearProgressIndicator(),
                if (repository == null && !backend.isLoading) ...[
                  Text(
                    backend.hasError
                        ? strings.authSetupError
                        : strings.authNotConfigured,
                  ),
                  if (backend.hasError)
                    TextButton(
                      onPressed: () {
                        ref.invalidate(authRepositoryProvider);
                        ref.invalidate(signedInProvider);
                      },
                      child: Text(strings.retry),
                    ),
                  const SizedBox(height: 16),
                ],
                PhoneVerificationForm(
                  repository: repository,
                  enabled: !_busy,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: !canSignIn
                      ? null
                      : () => _run(
                          repository.signInWithGoogle,
                          strings.googleFailed,
                          strings,
                        ),
                  icon: const Icon(Icons.account_circle_outlined),
                  label: Text(strings.continueGoogle),
                ),
                if (_error case final error? when error.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _busy ? null : () => context.go('/demo'),
                  child: Text(strings.openDemo),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
