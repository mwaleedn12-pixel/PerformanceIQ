import 'package:flutter/foundation.dart';

import 'local.dart';
import 'supabase_config.dart';
import 'package:http/http.dart' as http;

final _cache = <Uri, (DateTime, http.Response)>{};
final _pending = <Uri, Future<http.Response>>{};
final usingOfflineArchive = ValueNotifier(false);

void invalidate() {
  _cache.clear();
  usingOfflineArchive.value = false;
}

Future<http.Response> get(Uri uri, {Map<String, String>? headers}) async {
  if (!SupabaseConfig.isConfigured) {
    usingOfflineArchive.value = true;
    return offline(uri);
  }
  final hit = _cache[uri];
  if (hit != null && DateTime.now().difference(hit.$1).inMinutes < 5) {
    return Future.value(hit.$2);
  }
  try {
    return await _pending.putIfAbsent(
      uri,
      () => _fetch(uri, headers).whenComplete(() => _pending.remove(uri)),
    );
  } catch (_) {
    usingOfflineArchive.value = true;
    return offline(uri);
  }
}

Future<http.Response> _fetch(Uri uri, Map<String, String>? headers) async {
  for (var n = 0; ; n++) {
    try {
      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 24));
      if (response.statusCode >= 500 && n == 0) continue;
      if (response.statusCode == 200 && response.bodyBytes.length < 4000000) {
        if (_cache.length >= 6) _cache.remove(_cache.keys.first);
        _cache[uri] = (DateTime.now(), response);
      }
      return response;
    } catch (_) {
      if (n > 0) rethrow;
      await Future.delayed(const Duration(milliseconds: 450));
    }
  }
}
