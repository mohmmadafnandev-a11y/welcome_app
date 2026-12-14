import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/motion/sc_page_transition.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/states/sc_empty_state.dart';
import '../../features/auth/application/auth_flow.dart';
import '../../features/auth/presentation/auth_error_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/setup_required_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/terms_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import '../../features/billing/presentation/billing_overview_screen.dart';
import '../../features/billing/presentation/credit_history_screen.dart';
import '../../features/billing/presentation/plan_details_screen.dart';
import '../../features/billing/presentation/plans_screen.dart';
import '../../features/billing/presentation/purchase_credits_screen.dart';
import '../../features/gallery/presentation/gallery_screen.dart';
import '../../features/generation/presentation/edit_result_screen.dart';
import '../../features/generation/presentation/generated_image_screen.dart';
import '../../features/generation/presentation/image_editor_screen.dart';
import '../../features/generation/domain/style_selection.dart';
import '../../features/generation/presentation/style_picker_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/legal/legal_content.dart';
import '../../features/legal/legal_document_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/projects/presentation/archive_screen.dart';
import '../../features/projects/presentation/project_details_screen.dart';
import '../../features/projects/presentation/project_editor_screen.dart';
import '../../features/settings/presentation/appearance_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../shell/app_shell.dart';
import 'app_routes.dart';

const Set<String> _authRoutes = {
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.forgotPassword,
};

const Set<String> _onboardingRoutes = {
  AppRoutes.root,
  AppRoutes.splash,
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.forgotPassword,
  AppRoutes.verifyEmail,
  AppRoutes.terms,
  AppRoutes.setup,
  AppRoutes.authError,
};

/// Pure redirect policy, exported for tests.
String? authRedirect(AuthFlowState flow, String location) {
  switch (flow.stage) {
    case AuthStage.setupRequired:
      return location == AppRoutes.setup ? null : AppRoutes.setup;
    case AuthStage.loading:
      if (flow.user != null && !_onboardingRoutes.contains(location)) {
        return null;
      }
      return location == AppRoutes.splash ? null : AppRoutes.splash;
    case AuthStage.error:
      return location == AppRoutes.authError ? null : AppRoutes.authError;
    case AuthStage.signedOut:
      return _authRoutes.contains(location) ? null : AppRoutes.login;
    case AuthStage.unverified:
      return location == AppRoutes.verifyEmail ? null : AppRoutes.verifyEmail;
    case AuthStage.needsTerms:
      if (location == AppRoutes.terms || location.startsWith('/legal')) {
        return null;
      }
      return AppRoutes.terms;
    case AuthStage.ready:
      if (_onboardingRoutes.contains(location)) {
        return AppRoutes.home;
      }
      return null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);
  ref.listen<AuthFlowState>(authFlowProvider, (previous, next) {
    if (previous?.stage != next.stage) {
      refresh.value++;
    }
  });

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      return authRedirect(ref.read(authFlowProvider), state.uri.path);
    },
    routes: [
      GoRoute(
        path: AppRoutes.root,
        pageBuilder: (context, state) =>
            scFadePage(state, const SplashScreen()),
      ),
      GoRoute(
        path: AppRoutes.splash,
        pageBuilder: (context, state) =>
            scFadePage(state, const SplashScreen()),
      ),
      GoRoute(
        path: AppRoutes.login,
        pageBuilder: (context, state) => scFadePage(state, const LoginScreen()),
      ),
      GoRoute(
        path: AppRoutes.register,
        pageBuilder: (context, state) =>
            scSlidePage(state, const RegisterScreen()),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        pageBuilder: (context, state) =>
            scSlidePage(state, const ForgotPasswordScreen()),
      ),
      GoRoute(
        path: AppRoutes.verifyEmail,
        pageBuilder: (context, state) =>
            scFadePage(state, const VerifyEmailScreen()),
      ),
      GoRoute(
        path: AppRoutes.terms,
        pageBuilder: (context, state) => scFadePage(state, const TermsScreen()),
      ),
      GoRoute(
        path: AppRoutes.setup,
        pageBuilder: (context, state) =>
            scFadePage(state, const SetupRequiredScreen()),
      ),
      GoRoute(
        path: AppRoutes.authError,
        pageBuilder: (context, state) =>
            scFadePage(state, const AuthErrorScreen()),
      ),
      GoRoute(
        path: '/legal/:document',
        pageBuilder: (context, state) {
          final id = state.pathParameters['document'];
          final document = id == privacyDocument.id
              ? privacyDocument
              : termsDocument;
          return scSlidePage(state, LegalDocumentScreen(document: document));
        },
      ),
      GoRoute(
        path: AppRoutes.profile,
        pageBuilder: (context, state) =>
            scSlidePage(state, const ProfileScreen()),
      ),
      GoRoute(
        path: AppRoutes.appearance,
        pageBuilder: (context, state) =>
            scSlidePage(state, const AppearanceScreen()),
      ),
      GoRoute(
        path: AppRoutes.billing,
        pageBuilder: (context, state) =>
            scSlidePage(state, const BillingOverviewScreen()),
      ),
      GoRoute(
        path: AppRoutes.billingPlans,
        pageBuilder: (context, state) =>
            scSlidePage(state, const PlansScreen()),
      ),
      GoRoute(
        path: '/billing/plans/:planId',
        pageBuilder: (context, state) => scSlidePage(
          state,
          PlanDetailsScreen(planId: state.pathParameters['planId']!),
        ),
      ),
      GoRoute(
        path: AppRoutes.billingCredits,
        pageBuilder: (context, state) =>
            scSlidePage(state, const PurchaseCreditsScreen()),
      ),
      GoRoute(
        path: AppRoutes.billingHistory,
        pageBuilder: (context, state) =>
            scSlidePage(state, const CreditHistoryScreen()),
      ),
      GoRoute(
        path: AppRoutes.stylePicker,
        pageBuilder: (context, state) => scSlidePage(
          state,
          StylePickerScreen(
            initial: state.extra is StyleSelection
                ? state.extra as StyleSelection
                : null,
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.projectsNew,
        pageBuilder: (context, state) =>
            scRisePage(state, const ProjectEditorScreen.create()),
      ),
      GoRoute(
        path: '/projects/:projectId/edit',
        pageBuilder: (context, state) => scRisePage(
          state,
          ProjectEditorScreen.edit(
            projectId: state.pathParameters['projectId']!,
          ),
        ),
      ),
      GoRoute(
        path: '/projects/:projectId',
        pageBuilder: (context, state) => scSlidePage(
          state,
          ProjectDetailsScreen(projectId: state.pathParameters['projectId']!),
        ),
      ),
      GoRoute(
        path: '/images/:imageId/edit',
        pageBuilder: (context, state) => scRisePage(
          state,
          ImageEditorScreen(imageId: state.pathParameters['imageId']!),
        ),
      ),
      GoRoute(
        path: '/images/:imageId',
        pageBuilder: (context, state) => scFadePage(
          state,
          GeneratedImageScreen(imageId: state.pathParameters['imageId']!),
        ),
      ),
      GoRoute(
        path: '/edits/:jobId',
        pageBuilder: (context, state) => scRisePage(
          state,
          EditResultScreen(jobId: state.pathParameters['jobId']!),
        ),
      ),
      GoRoute(
        path: AppRoutes.archive,
        pageBuilder: (context, state) =>
            scSlidePage(state, const ArchiveScreen()),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.gallery,
                builder: (context, state) => const GalleryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => const _RouteNotFoundScreen(),
  );
});

class _RouteNotFoundScreen extends StatelessWidget {
  const _RouteNotFoundScreen();

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ScEmptyState(
            icon: Icons.explore_off_outlined,
            title: 'This screen does not exist',
            message: 'The link may be old or mistyped. Return to your studio.',
            action: Builder(
              builder: (context) => SizedBox(
                width: 240,
                child: FilledButton(
                  onPressed: () => context.go(AppRoutes.home),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Go to Home'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
