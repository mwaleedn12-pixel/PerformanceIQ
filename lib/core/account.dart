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
        .maybeSingle();
    if (row != null) data = Map.from(row['settings']);
    loaded = true;
  }

  Future<void> save() {
    final snapshot = jsonEncode(data);
    final next = pending.then((_) => _write(snapshot));
    pending = next.catchError((Object _) {});
    return next;
  }

  Future<bool> saveReport({
    required String? oldTitle,
    required String title,
    required String content,
    bool delete = false,
  }) async {
    if (id == null) {
      final reports = Map<String, dynamic>.from(data['reports'] ?? {});
      if (!delete && title != oldTitle && reports.containsKey(title)) {
        return false;
      }
      if (oldTitle != null) reports.remove(oldTitle);
      if (!delete) reports[title] = content;
      data['reports'] = reports;
      await save();
      return true;
    }
    if (!loaded || db?.auth.currentUser?.id != id) {
      throw StateError('Session changed');
    }
    final saved = await db!.rpc(
      'save_profile_report',
      params: {
        'p_old_title': oldTitle,
        'p_title': title,
        'p_content': content,
        'p_delete': delete,
      },
    );
    if (saved != true) return false;
    final row = await db!
        .from('profiles')
        .select('settings')
        .eq('user_id', id!)
        .single();
    data = Map<String, dynamic>.from(row['settings']);
    return true;
  }

  Future<void> _write(String snapshot) async {
    if (id == null) {
      await (await SharedPreferences.getInstance()).setString(key, snapshot);
      return;
    }
    if (!loaded || db?.auth.currentUser?.id != id) {
      throw StateError('Session changed');
    }
    await db!.from('profiles').upsert({
      'user_id': id,
      'settings': jsonDecode(snapshot),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }
}

Account account = Account(null);
