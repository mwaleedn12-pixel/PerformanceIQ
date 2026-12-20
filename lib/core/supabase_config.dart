import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  const SupabaseConfig._();
  static const _project = 'https://otwpzuezgnqnjhsurswk.supabase.co';
  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: _project,
  );
  static const _provided = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: url == _project
        ? 'sb_publishable_T_2Kl5UGwy5Dz8Ak29DHmg_UDZbvRTL'
        : '',
  );
  static const _storage = 'iq.cloud.public.$url';
  static bool _connected = false;
  static bool get isConfigured => _connected;
  static String publishableKey = '';
  static bool get remoteArchive =>
      isConfigured && const bool.fromEnvironment('REMOTE_ARCHIVE');

  static bool publicKey(String value) {
    if (RegExp(r'^sb_publishable_[a-zA-Z0-9_-]{12,}$').hasMatch(value)) {
      return true;
    }
    final parts = value.split('.');
    if (parts.length != 3) return false;
    try {
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return claims['role'] == 'anon' &&
          claims['ref'] == Uri.parse(url).host.split('.').first;
    } catch (_) {
      return false;
    }
  }

  static Future<void> restore() async {
    final key = _provided.isNotEmpty
        ? _provided
        : (await SharedPreferences.getInstance()).getString(_storage) ?? '';
    if (publicKey(key)) await _initialize(key);
  }

  static Future<void> connect(String key) async {
    if (!publicKey(key) || Uri.parse(url).scheme != 'https') {
      throw const FormatException();
    }
    final response = await http
        .get(Uri.parse('$url/auth/v1/settings'), headers: {'apikey': key})
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200 || jsonDecode(response.body) is! Map) {
      throw StateError('Project rejected key');
    }
    await _initialize(key);
    await (await SharedPreferences.getInstance()).setString(_storage, key);
  }

  static Future<void> _initialize(String key) async {
    if (_connected || Uri.parse(url).scheme != 'https') return;
    await Supabase.initialize(url: url, publishableKey: key);
    publishableKey = key;
    _connected = true;
  }
}
