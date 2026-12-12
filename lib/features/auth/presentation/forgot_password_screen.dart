import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/failures.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/inputs/sc_text_field.dart';
import '../../../services/auth/auth_providers.dart';
import '../domain/auth_validators.dart';
import 'widgets/auth_widgets.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _emailError;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final emailError = validateResetEmail(_emailController.text);
    setState(() {
      _emailError = emailError;
      _errorMessage = null;
    });
    if (emailError != null) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(authServiceProvider)
          .sendPasswordReset(_emailController.text);
      if (mounted) setState(() => _sent = true);
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'We could not send the reset email. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;

    return AuthScaffold(
      title: 'Reset your password',
      subtitle: _sent
          ? 'Check your inbox.'
          : 'We will email you a secure reset link.',
      showBack: true,
      content: _sent
          ? [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surfaceLow,
                  borderRadius: AppRadii.allMd,
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.mark_email_read_outlined,
                      size: 20,
                      color: colors.onSurface,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'If an account exists for ${_emailController.text.trim()}, '
                        'a password reset link is on its way. Follow the link, then '
                        'return here and sign in with your new password.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              ScPrimaryButton(
                label: 'Back to login',
                onPressed: () => context.go('/login'),
              ),
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: AuthTextLink(
                  label: 'Use a different email',
                  onTap: () => setState(() => _sent = false),
                ),
              ),
            ]
          : [
              if (_errorMessage != null) ...[
                AuthErrorBanner(message: _errorMessage!),
                const SizedBox(height: AppSpacing.md),
              ],
              AuthField(
                label: 'Email address',
                field: ScTextField(
                  controller: _emailController,
                  hintText: 'creator@stillcraft.studio',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  enabled: !_busy,
                  errorText: _emailError,
                  onSubmitted: (_) => _submit(),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              ScPrimaryButton(
                label: 'Send reset link',
                loading: _busy,
                onPressed: _submit,
              ),
              const SizedBox(height: 10),
              const AuthInlineMessage(
                message: 'For security, we never confirm whether an email is registered.',
              ),
            ],
    );
  }
}
