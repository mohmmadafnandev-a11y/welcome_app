/// Route paths for StillCraft.
abstract final class AppRoutes {
  static const String root = '/';
  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String verifyEmail = '/verify-email';
  static const String terms = '/terms';
  static const String setup = '/setup';
  static const String authError = '/auth-error';
  static const String profile = '/profile';
  static const String appearance = '/settings/appearance';

  static const String billing = '/billing';
  static const String billingPlans = '/billing/plans';
  static const String billingCredits = '/billing/credits';
  static const String billingHistory = '/billing/history';

  static String billingPlanDetails(String planId) => '/billing/plans/$planId';

  static const String home = '/home';
  static const String gallery = '/gallery';
  static const String settings = '/settings';

  static const String projectsNew = '/projects/new';
  static const String stylePicker = '/style-picker';
  static const String archive = '/archive';

  static String projectDetails(String projectId) => '/projects/$projectId';
  static String projectEdit(String projectId) => '/projects/$projectId/edit';
  static String imageDetails(String imageId) => '/images/$imageId';
  static String imageEdit(String imageId) => '/images/$imageId/edit';
  static String editResult(String jobId) => '/edits/$jobId';
}
