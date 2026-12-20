import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_config.dart';

SupabaseClient? get db =>
    SupabaseConfig.isConfigured ? Supabase.instance.client : null;

class Account {
  Account(this.id);
  final String? id;
  bool loaded = false;
  Future<void> pending = Future.value();
  Map<String, dynamic> data = {};
  String get key => 'iq.${id ?? "guest"}';
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      data = jsonDecode(prefs.getString(key) ?? '{}');
      loaded = true;
      return;
    }
    final row = await db!
        .from('profiles')
        .select('settings')
        .eq('user_id', id!)
        .maybeSingle()
        .timeout(const Duration(seconds: 12));
    if (row != null) data = Map.from(row['settings']);
    loaded = true;
  }

  Future<void> checkRemote() async {
    if (id == null || db?.auth.currentUser?.id != id) {
      throw StateError('Session changed');
    }
    final row = await db!
        .from('profiles')
        .select('settings')
        .eq('user_id', id!)
        .single()
        .timeout(const Duration(seconds: 12));
    if (!sameSettings(row['settings'], data)) {
      throw StateError('Settings mismatch');
    }
  }

  static bool sameSettings(dynamic a, dynamic b) {
    if (a is Map && b is Map) {
      return a.length == b.length &&
          a.keys.every(
            (key) => b.containsKey(key) && sameSettings(a[key], b[key]),
          );
    }
    if (a is List && b is List) {
      return a.length == b.length &&
          a.asMap().entries.every((e) => sameSettings(e.value, b[e.key]));
    }
    return a == b;
  }

  Future<void> save() {
    final snapshot = jsonEncode(data);
    final next = pending.then((_) => _write(snapshot));
    pending = next.catchError((Object _) {});
    return next;
  }

  Future<void> _write(String snapshot) async {
    if (id == null) {
      await (await SharedPreferences.getInstance()).setString(key, snapshot);
      return;
    }
    if (!loaded || db?.auth.currentUser?.id != id) {
      throw StateError('Session changed');
    }
    await db!
        .from('profiles')
        .upsert({
          'user_id': id,
          'settings': jsonDecode(snapshot),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .timeout(const Duration(seconds: 12));
  }
}

Account account = Account(null);
