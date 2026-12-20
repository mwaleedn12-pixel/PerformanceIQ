import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/account.dart';
import '../core/design.dart';
import '../models/player_record.dart';

class PlayerImageService {
  static final registry = ValueNotifier(<String, Map<String, dynamic>>{});

  static Future<void> load() async {
    void add(List rows) {
      registry.value = {
        ...registry.value,
        for (final row in rows)
          row['player_id'] as String: Map<String, dynamic>.from(row),
      };
    }

    add(
      jsonDecode(
        await rootBundle.loadString('assets/images/players/registry.json'),
      ),
    );
    try {
      if (db != null) add(await db!.from('player_assets').select());
    } catch (_) {
      // Keep the bundled registry available when the remote table is offline.
    }
  }

  static String? source(dynamic value) =>
      value is String &&
          (value.startsWith('https://') || value.startsWith('assets/'))
      ? value
      : null;
}

class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar(this.player, {super.key, this.radius = 23});

  final PlayerRecord player;
  final double radius;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: PlayerImageService.registry,
    builder: (_, rows, child) {
      final row = rows[player.playerId];
      final url =
          PlayerImageService.source(
            row?[radius > 50 ? 'full_body_url' : 'thumbnail_url'],
          ) ??
          PlayerImageService.source(row?['portrait_url']);
      final fallback = CircleAvatar(
        radius: radius,
        backgroundColor: const Color(0xff12395a),
        child: Text(
          player.initials,
          style: TextStyle(
            color: AppColors.cyan,
            fontSize: radius * .55,
            fontWeight: FontWeight.w900,
          ),
        ),
      );
      if (url == null) return fallback;
      return Tooltip(
        message: row?['attribution'] ?? player.name,
        child: ClipOval(
          child: SizedBox.square(
            dimension: radius * 2,
            child: Image(
              image: url.startsWith('assets/')
                  ? AssetImage(url)
                  : NetworkImage(url) as ImageProvider,
              fit: BoxFit.cover,
              frameBuilder: (_, child, frame, sync) =>
                  frame == null ? fallback : child,
              errorBuilder: (_, error, stack) => fallback,
            ),
          ),
        ),
      );
    },
  );
}

class Showcase extends StatelessWidget {
  const Showcase(this.player, {super.key});

  final PlayerRecord player;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const RadialGradient(
        colors: [Color(0xff12658a), AppColors.card],
      ),
    ),
    child: Center(child: PlayerAvatar(player, radius: 74)),
  );
}
