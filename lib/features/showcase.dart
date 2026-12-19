import 'mesh.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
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
      /* Local registry remains available offline. */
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

String modelFor(PlayerRecord player) {
  final specific = PlayerImageService.source(
    PlayerImageService.registry.value[player.playerId]?['model_url'],
  );
  final color =
      (player.team.contains('Pakistan') || player.team.contains('Multan'))
      ? 'green'
      : (player.team.contains('Australia') || player.team.contains('Peshawar'))
      ? 'gold'
      : 'blue';
  return specific ?? 'assets/models/generic/$color.glb';
}

class Showcase extends StatefulWidget {
  const Showcase(this.player, {super.key});
  final PlayerRecord player;
  @override
  State<Showcase> createState() => _ShowcaseState();
}

class _ShowcaseState extends State<Showcase> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      SegmentedButton<int>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 0, label: Text('Photo')),
          ButtonSegment(value: 1, label: Text('3D view')),
          ButtonSegment(value: 2, label: Text('Stats')),
        ],
        selected: {tab},
        onSelectionChanged: (s) => setState(() => tab = s.first),
      ),
      const SizedBox(height: 14),
      if (tab == 0)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const RadialGradient(
              colors: [Color(0xff12658a), AppColors.card],
            ),
          ),
          child: Center(child: PlayerAvatar(widget.player, radius: 74)),
        ),
      if (tab == 1) PlayerModelViewer(widget.player),
      const SizedBox(height: 12),
    ],
  );
}

class PlayerModelViewer extends StatefulWidget {
  const PlayerModelViewer(this.player, {super.key, this.full = false});
  final PlayerRecord player;
  final bool full;
  @override
  State<PlayerModelViewer> createState() => _ViewerState();
}

class _ViewerState extends State<PlayerModelViewer> {
  bool spin = false;
  int angle = 0, revision = 0;
  @override
  Widget build(BuildContext context) {
    final p = widget.player, src = modelFor(p);
    final supported =
        kIsWeb ||
        [
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          src.startsWith('assets/models/generic/')
              ? 'Representative avatar • ${p.name}'
              : p.name,
        ),
        if (!supported && !src.startsWith('assets/models/generic/')) ...[
          PlayerAvatar(p, radius: 52),
          const Text('Open on Android for the interactive model.'),
        ] else ...[
          Container(
            height: widget.full ? MediaQuery.sizeOf(context).height * .67 : 340,
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                colors: [Color(0xff12466e), AppColors.bg],
              ),
            ),
            child: src.startsWith('assets/models/generic/')
                ? KitStage(src, spin, angle, key: ValueKey((angle, revision)))
                : ModelViewer(
                    key: ValueKey((spin, angle, revision)),
                    src: src,
                    alt:
                        'Cricket player with bat • drag to rotate, pinch to zoom',
                    autoRotate: spin,
                    cameraControls: true,
                    shadowIntensity: 1,
                    cameraOrbit: '${angle}deg 84deg auto',
                    backgroundColor: Colors.transparent,
                  ),
          ),
          Wrap(
            children: [
              IconButton(
                tooltip: 'Auto rotation',
                onPressed: () => setState(() => spin = !spin),
                icon: Icon(spin ? Icons.pause : Icons.play_arrow),
              ),
              IconButton(
                tooltip: 'Reset camera',
                onPressed: () => setState(() {
                  angle = 0;
                  spin = false;
                  revision++;
                }),
                icon: const Icon(Icons.restart_alt),
              ),
              IconButton(
                tooltip: 'Front or back',
                onPressed: () => setState(() {
                  spin = false;
                  angle = 180 - angle;
                }),
                icon: const Icon(Icons.flip),
              ),
              if (!widget.full)
                IconButton(
                  tooltip: 'Full screen',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(),
                        body: SingleChildScrollView(
                          child: PlayerModelViewer(p, full: true),
                        ),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.fullscreen),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
