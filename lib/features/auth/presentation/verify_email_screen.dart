import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/failures.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../../services/auth/auth_providers.dart';
import '../application/auth_flow.dart';
import 'widgets/auth_widgets.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  Timer? _ticker;
  int _cooldown = 0;
  bool _resending = false;
  bool _checking = false;
  String? _errorMessage;
  String? _notice;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _ticker?.cancel();
    setState(() => _cooldown = 60);
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _cooldown--;
        if (_cooldown <= 0) timer.cancel();
      });
    });
  }

  Future<void> _resend() async {
    if (_resending || _cooldown > 0) return;
    setState(() {
      _resending = true;
      _errorMessage = null;
      _notice = null;
    });
    try {
      await ref.read(authServiceProvider).sendEmailVerification();
      if (mounted) {
        setState(() => _notice = 'Verification email sent again.');
        _startCooldown();
      }
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'We could not send the email. Try again shortly.';
        });
      }
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _checkVerified() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _errorMessage = null;
      _notice = null;
    });
    try {
      final user = await ref.read(authServiceProvider).reloadUser();
      if (!mounted) return;
      if (user?.emailVerified == true) {
        ref.invalidate(authStateProvider);
      } else {
        setState(() {
          _notice =
              'We have not detected verification yet. '
              'Open the link in your email first, then try again.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'We could not check your verification. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _signOut() async {
    await ref.read(accountControllerProvider).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final flow = ref.watch(authFlowProvider);
    final email = flow.user?.email ?? 'your email address';

    return AuthScaffold(
      title: 'Verify your email',
      subtitle: 'One quick step to secure your studio.',
      content: [
        if (_errorMessage != null) ...[
          AuthErrorBanner(message: _errorMessage!),
          const SizedBox(height: AppSpacing.md),
        ],
        if (_notice != null) ...[
          AuthInlineMessage(message: _notice!),
          const SizedBox(height: AppSpacing.md),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surfaceLow,
            borderRadius: AppRadii.allMd,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.mark_email_unread_outlined,
                    size: 20,
                    color: colors.onSurface,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Link sent to $email',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '1. Open the verification email from Firebase.\n'
                '2. Tap the verification link.\n'
                '3. Return here and confirm.',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ScPrimaryButton(
          label: "I've verified my email",
          loading: _checking,
          onPressed: _checkVerified,
        ),
        const SizedBox(height: AppSpacing.sm),
        ScSecondaryButton(
          label: _cooldown > 0
              ? 'Resend available in ${_cooldown}s'
              : 'Resend verification email',
          loading: _resending,
          onPressed: (_resending || _cooldown > 0) ? null : _resend,
        ),
      ],
      footer: AuthFooterLink(
        leading: 'Wrong email?',
        action: 'Use a different account',
        onTap: _signOut,
      ),
    );
  }
}
