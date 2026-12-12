import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/failures.dart';
import '../../../core/config/remember_me.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/inputs/sc_text_field.dart';
import '../../../services/auth/auth_providers.dart';
import '../domain/auth_validators.dart';
import 'widgets/auth_widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _rememberStore = RememberMeStore();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscure = true;
  bool _rememberMe = true;
  bool _busy = false;
  String? _emailError;
  String? _passwordError;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _rememberStore.read().then((value) {
      if (mounted) setState(() => _rememberMe = value);
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final emailError = validateEmail(_emailController.text);
    final passwordError = validatePassword(_passwordController.text);
    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
      _errorMessage = null;
    });
    if (emailError != null || passwordError != null) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(authServiceProvider)
          .signIn(
            email: _emailController.text,
            password: _passwordController.text,
          );
      await _rememberStore.write(_rememberMe);
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Something went wrong. Please try again.';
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
      await _rememberStore.write(_rememberMe);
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
      title: 'Welcome back',
      subtitle: 'Continue creating.',
      content: [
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
            obscure: _obscure,
            enabled: !_busy,
            focusNode: _passwordFocus,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onToggle: () => setState(() => _obscure = !_obscure),
            onSubmitted: _submit,
          ),
        ),
        if (_passwordError != null) ...[
          const SizedBox(height: 6),
          Text(
            _passwordError!,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.error),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: Checkbox(
                value: _rememberMe,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _rememberMe = value ?? true),
                side: BorderSide(color: colors.outline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                activeColor: colors.primary,
                checkColor: colors.onPrimary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Remember me',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(width: 8),
            AuthTextLink(
              label: 'Forgot password',
              onTap: _busy ? () {} : () => context.push('/forgot-password'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        ScPrimaryButton(label: 'Login', loading: _busy, onPressed: _submit),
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
              shape: const RoundedRectangleBorder(borderRadius: AppRadii.allMd),
              textStyle: Theme.of(context).textTheme.labelLarge,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.onSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    'G',
                    style: TextStyle(
                      color: colors.canvas,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Flexible(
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
        if (!environment.googleConfigured) ...[
          const SizedBox(height: 8),
          const AuthInlineMessage(
            message: 'Google sign-in is not configured in this build.',
          ),
        ],
      ],
      footer: AuthFooterLink(
        leading: 'New to StillCraft?',
        action: 'Create account',
        onTap: _busy ? () {} : () => context.push('/register'),
      ),
    );
  }
}
