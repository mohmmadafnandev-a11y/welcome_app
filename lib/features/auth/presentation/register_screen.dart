import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/failures.dart';
import '../../../core/config/remember_me.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/inputs/sc_text_field.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/profile/profile_providers.dart';
import '../domain/auth_validators.dart';
import 'widgets/auth_widgets.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _rememberStore = RememberMeStore();
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _busy = false;
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final nameError = validateFullName(_nameController.text);
    final emailError = validateEmail(_emailController.text);
    final passwordError = validatePassword(_passwordController.text);
    final confirmError = validateConfirmPassword(
      _confirmController.text,
      _passwordController.text,
    );

    setState(() {
      _nameError = nameError;
      _emailError = emailError;
      _passwordError = passwordError;
      _confirmError = confirmError;
      _errorMessage = null;
    });
    if (nameError != null ||
        emailError != null ||
        passwordError != null ||
        confirmError != null) {
      return;
    }

    setState(() => _busy = true);
    try {
      final user = await ref
          .read(authServiceProvider)
          .register(
            fullName: _nameController.text.trim(),
            email: _emailController.text,
            password: _passwordController.text,
          );
      await _rememberStore.write(true);
      try {
        await ref.read(profileServiceProvider).ensureProfile(user);
      } catch (_) {
        // The profile is re-synchronised after verification; registration must
        // not fail because the profile write was temporarily unavailable.
      }
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'We could not create your account. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _googleSignIn() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorMessage = null;
    });
    try {
      await ref.read(authServiceProvider).signInWithGoogle();
      await _rememberStore.write(true);
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Google sign-in could not be completed.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final environment = ref.watch(appEnvironmentProvider);

    return AuthScaffold(
      title: 'Create your account',
      subtitle: 'Start building better thumbnails.',
      showBack: true,
      content: [
        if (_errorMessage != null) ...[
          AuthErrorBanner(message: _errorMessage!),
          const SizedBox(height: AppSpacing.md),
        ],
        AuthField(
          label: 'Full name',
          field: ScTextField(
            controller: _nameController,
            hintText: 'Alex Mercer',
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            focusNode: _nameFocus,
            enabled: !_busy,
            errorText: _nameError,
            onSubmitted: (_) => _emailFocus.requestFocus(),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AuthField(
          label: 'Email',
          field: ScTextField(
            controller: _emailController,
            hintText: 'creator@stillcraft.studio',
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            focusNode: _emailFocus,
            enabled: !_busy,
            errorText: _emailError,
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AuthField(
          label: 'Password',
          field: AuthPasswordField(
            controller: _passwordController,
            obscure: _obscurePassword,
            enabled: !_busy,
            focusNode: _passwordFocus,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            onToggle: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            onSubmitted: () => _confirmFocus.requestFocus(),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _passwordError ?? 'Minimum 8 characters',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: _passwordError == null
                ? colors.onSurfaceVariant
                : colors.error,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AuthField(
          label: 'Confirm password',
          field: AuthPasswordField(
            controller: _confirmController,
            obscure: _obscureConfirm,
            enabled: !_busy,
            focusNode: _confirmFocus,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
            onSubmitted: _submit,
          ),
        ),
        if (_confirmError != null) ...[
          const SizedBox(height: 6),
          Text(
            _confirmError!,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.error),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        ScPrimaryButton(
          label: 'Create account',
          loading: _busy,
          onPressed: _submit,
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 52,
          child: OutlinedButton(
            onPressed: (_busy || !environment.googleConfigured)
                ? null
                : _googleSignIn,
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.onSurface,
              backgroundColor: colors.surfaceHigh,
              side: BorderSide(
                color: colors.outlineVariant.withValues(alpha: 0.7),
              ),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              textStyle: Theme.of(context).textTheme.labelLarge,
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    'Continue with Google',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      footer: AuthFooterLink(
        leading: 'Existing account?',
        action: 'Log in',
        onTap: _busy ? () {} : () => context.pop(),
      ),
    );
  }
}
