import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:performance_iq/core/supabase_config.dart';
import 'package:performance_iq/core/account.dart';
import 'package:performance_iq/core/inflate_web.dart';

void main() {
  test('rejects private or wrong-project keys before any request', () {
    String token(String role, String ref) =>
        'a.${base64Url.encode(utf8.encode(jsonEncode({'role': role, 'ref': ref})))}.b';
    final ref = Uri.parse(SupabaseConfig.url).host.split('.').first;
    expect(SupabaseConfig.publicKey('sb_secret_do_not_store'), isFalse);
    expect(SupabaseConfig.publicKey(token('service_role', ref)), isFalse);
    expect(SupabaseConfig.publicKey(token('anon', 'elsewhere')), isFalse);
    expect(SupabaseConfig.publicKey(token('anon', ref)), isTrue);
  });
  test(
    'cloud verification checks nested values independently of jsonb key order',
    () {
      final a = {
        'players': ['a', 'b'],
        'flags': {'day': true},
      };
      expect(
        Account.sameSettings(a, {
          'flags': {'day': true},
          'players': ['a', 'b'],
        }),
        isTrue,
      );
      expect(
        Account.sameSettings(a, {
          'flags': {'day': false},
          'players': ['a', 'b'],
        }),
        isFalse,
      );
      expect(
        Account.sameSettings(a, {
          'players': ['a'],
        }),
        isFalse,
      );
    },
  );
  test('web gzip reader validates compressed bytes', () {
    expect(
      utf8.decode(
        inflateArchive([
          31,
          139,
          8,
          0,
          0,
          0,
          0,
          0,
          0,
          3,
          203,
          72,
          205,
          201,
          201,
          7,
          0,
          134,
          166,
          16,
          54,
          5,
          0,
          0,
          0,
        ]),
      ),
      'hello',
    );
  });
}
