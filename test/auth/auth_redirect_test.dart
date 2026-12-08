import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/app/router/app_router.dart';
import 'package:stillcraft/features/auth/application/auth_flow.dart';

void main() {
  AuthFlowState state(AuthStage stage) => AuthFlowState(stage: stage);

  test('missing configuration routes to setup', () {
    expect(authRedirect(state(AuthStage.setupRequired), '/home'), '/setup');
    expect(authRedirect(state(AuthStage.setupRequired), '/setup'), isNull);
  });

  test('unknown auth state shows splash while loading', () {
    expect(authRedirect(state(AuthStage.loading), '/home'), '/splash');
    expect(authRedirect(state(AuthStage.loading), '/splash'), isNull);
  });

  test('signed out users are limited to auth routes', () {
    expect(authRedirect(state(AuthStage.signedOut), '/home'), '/login');
    expect(authRedirect(state(AuthStage.signedOut), '/login'), isNull);
    expect(authRedirect(state(AuthStage.signedOut), '/register'), isNull);
    expect(
      authRedirect(state(AuthStage.signedOut), '/forgot-password'),
      isNull,
    );
  });

  test('unverified users are held on verification', () {
    expect(authRedirect(state(AuthStage.unverified), '/home'), '/verify-email');
    expect(authRedirect(state(AuthStage.unverified), '/verify-email'), isNull);
  });

  test('terms gate blocks the application', () {
    expect(authRedirect(state(AuthStage.needsTerms), '/home'), '/terms');
    expect(authRedirect(state(AuthStage.needsTerms), '/terms'), isNull);
    expect(authRedirect(state(AuthStage.needsTerms), '/legal/terms'), isNull);
  });

  test('completed onboarding cannot return to auth routes', () {
    expect(authRedirect(state(AuthStage.ready), '/login'), '/home');
    expect(authRedirect(state(AuthStage.ready), '/terms'), '/home');
    expect(authRedirect(state(AuthStage.ready), '/home'), isNull);
    expect(authRedirect(state(AuthStage.ready), '/settings'), isNull);
  });

  test('session errors surface a retry screen', () {
    expect(authRedirect(state(AuthStage.error), '/home'), '/auth-error');
    expect(authRedirect(state(AuthStage.error), '/auth-error'), isNull);
  });
}
