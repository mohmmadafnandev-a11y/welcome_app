import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/app/bootstrap.dart';
import 'package:stillcraft/core/config/app_environment.dart';
import 'package:stillcraft/features/billing/application/billing_providers.dart';
import 'package:stillcraft/features/billing/data/billing_failures.dart';
import 'package:stillcraft/features/generation/application/generation_providers.dart';
import 'package:stillcraft/features/generation/data/generation_failures.dart';
import 'package:stillcraft/services/auth/auth_providers.dart';

import '../support/fakes.dart';

AppEnvironment _missing() {
  return const AppEnvironment(
    firebaseOptions: null,
    supabaseUrl: '',
    supabaseKey: '',
    googleServerClientId: '',
  );
}

void main() {
  test('a fully configured environment is ready', () {
    final environment = testEnvironment();
    expect(environment.ready, isTrue);
    expect(environment.missingConfiguration, isEmpty);
    expect(hasFirebaseOptions(environment), isTrue);
  });

  test('missing configuration lists what the app cannot start without', () {
    final environment = _missing();
    expect(environment.ready, isFalse);
    expect(
      environment.missingConfiguration,
      containsAll([
        'FIREBASE_API_KEY',
        'FIREBASE_APP_ID',
        'FIREBASE_MESSAGING_SENDER_ID',
        'FIREBASE_PROJECT_ID',
        'SUPABASE_URL',
        'SUPABASE_ANON_KEY',
      ]),
    );
  });

  test('an initialization failure is never treated as ready', () {
    final broken = testEnvironment().copyWithInitializationError('boom');
    expect(broken.ready, isFalse);
    expect(broken.initializationError, 'boom');
  });

  test('bootstrap does not initialize Firebase without options', () async {
    final environment = await bootstrapApp();
    expect(environment.ready, isFalse);
  });

  test(
    'missing configuration fails closed instead of faking a backend',
    () async {
      final container = ProviderContainer(
        overrides: [appEnvironmentProvider.overrideWithValue(_missing())],
      );
      addTearDown(container.dispose);

      final billing = container.read(billingRepositoryProvider);
      await expectLater(
        billing.fetchSummary(),
        throwsA(
          isA<BillingFailure>().having(
            (failure) => failure.code,
            'code',
            BillingFailureCode.notConfigured,
          ),
        ),
      );

      final generation = container.read(generationRepositoryProvider);
      await expectLater(
        generation.startGeneration(
          projectId: 'project-1',
          jobId: 'job-1',
          clientRequestId: 'request-1',
        ),
        throwsA(
          isA<GenerationFailure>().having(
            (failure) => failure.code,
            'code',
            GenerationFailureCode.notConfigured,
          ),
        ),
      );
    },
  );
}
