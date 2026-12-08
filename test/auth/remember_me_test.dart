import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stillcraft/core/config/remember_me.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('remember me defaults to enabled', () async {
    expect(await RememberMeStore().read(), isTrue);
  });

  test('the stored choice survives a new store instance', () async {
    await RememberMeStore().write(false);
    expect(await RememberMeStore().read(), isFalse);

    await RememberMeStore().write(true);
    expect(await RememberMeStore().read(), isTrue);
  });
}
