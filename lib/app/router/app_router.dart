import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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

/// A quiet full-screen rise used by the create and edit flows.
Page<void> _editorPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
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
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (context, state) => const VerifyEmailScreen(),
      ),
      GoRoute(
        path: AppRoutes.terms,
        builder: (context, state) => const TermsScreen(),
      ),
      GoRoute(
        path: AppRoutes.setup,
        builder: (context, state) => const SetupRequiredScreen(),
      ),
      GoRoute(
        path: AppRoutes.authError,
        builder: (context, state) => const AuthErrorScreen(),
      ),
      GoRoute(
        path: '/legal/:document',
        builder: (context, state) {
          final id = state.pathParameters['document'];
          final document = id == privacyDocument.id
              ? privacyDocument
              : termsDocument;
          return LegalDocumentScreen(document: document);
        },
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.appearance,
        builder: (context, state) => const AppearanceScreen(),
      ),
      GoRoute(
        path: AppRoutes.billing,
        builder: (context, state) => const BillingOverviewScreen(),
      ),
      GoRoute(
        path: AppRoutes.billingPlans,
        builder: (context, state) => const PlansScreen(),
      ),
      GoRoute(
        path: '/billing/plans/:planId',
        builder: (context, state) =>
            PlanDetailsScreen(planId: state.pathParameters['planId']!),
      ),
      GoRoute(
        path: AppRoutes.billingCredits,
        builder: (context, state) => const PurchaseCreditsScreen(),
      ),
      GoRoute(
        path: AppRoutes.billingHistory,
        builder: (context, state) => const CreditHistoryScreen(),
      ),
      GoRoute(
        path: AppRoutes.projectsNew,
        pageBuilder: (context, state) =>
            _editorPage(state, const ProjectEditorScreen.create()),
      ),
      GoRoute(
        path: '/projects/:projectId/edit',
        pageBuilder: (context, state) => _editorPage(
          state,
          ProjectEditorScreen.edit(
            projectId: state.pathParameters['projectId']!,
          ),
        ),
      ),
      GoRoute(
        path: '/projects/:projectId',
        builder: (context, state) =>
            ProjectDetailsScreen(projectId: state.pathParameters['projectId']!),
      ),
      GoRoute(
        path: '/images/:imageId/edit',
        pageBuilder: (context, state) => _editorPage(
          state,
          ImageEditorScreen(imageId: state.pathParameters['imageId']!),
        ),
      ),
      GoRoute(
        path: '/images/:imageId',
        builder: (context, state) =>
            GeneratedImageScreen(imageId: state.pathParameters['imageId']!),
      ),
      GoRoute(
        path: '/edits/:jobId',
        pageBuilder: (context, state) => _editorPage(
          state,
          EditResultScreen(jobId: state.pathParameters['jobId']!),
        ),
      ),
      GoRoute(
        path: AppRoutes.archive,
        builder: (context, state) => const ArchiveScreen(),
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
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text(
          'This screen does not exist.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    ),
  );
});
