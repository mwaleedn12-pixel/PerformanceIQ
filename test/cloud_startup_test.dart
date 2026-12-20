import 'package:flutter_test/flutter_test.dart';
import 'package:performance_iq/core/account.dart';
import 'package:performance_iq/core/supabase_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('a fresh install initializes auth without saved API settings', () async {
    SharedPreferences.setMockInitialValues({});
    await SupabaseConfig.restore();
    expect(db?.auth, isNotNull);
    expect(SupabaseConfig.publishableKey, startsWith('sb_publishable_'));
    await Supabase.instance.dispose();
  });
}
