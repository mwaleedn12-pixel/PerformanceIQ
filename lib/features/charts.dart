import 'package:flutter/material.dart';

class SeriesBars extends StatelessWidget {
  const SeriesBars(this.title, this.values, {super.key});
  final String title;
  final List<int> values;
  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const Text('No observations');
    final max = values.fold<int>(1, (a, b) => a > b ? a : b);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            const SizedBox(height: 12),
            SizedBox(
              height: 98,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (i, v) in values.indexed)
                    Expanded(
                      child: Tooltip(
                        triggerMode: TooltipTriggerMode.tap,
                        message: '${i + 1} • $v',
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              FittedBox(
                                child: Text(
                                  '$v',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 350),
                                height: 72 * v / max,
                                decoration: BoxDecoration(
                                  color: v == max
                                      ? Theme.of(context).colorScheme.tertiary
                                      : Theme.of(context).colorScheme.primary,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Text(
              'Cricsheet • tap a bar for its value',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SeriesWorm extends StatelessWidget {
  const SeriesWorm(this.title, this.values, {super.key});
  final String title;
  final List<int> values;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title),
          const SizedBox(height: 8),
          SizedBox(
            height: 140,
            width: double.infinity,
            child: CustomPaint(
              painter: _WormPainter(
                values,
                Theme.of(context).colorScheme.primary,
                Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
          Text(
            'Cumulative score by over • final ${values.isEmpty ? 0 : values.last} runs',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

class _WormPainter extends CustomPainter {
  _WormPainter(this.values, this.line, this.grid);
  final List<int> values;
  final Color line, grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final bounds = Rect.fromLTRB(4, 6, size.width - 8, size.height - 8);
    final maxScore = values.fold<int>(
      1,
      (max, value) => value > max ? value : max,
    );
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = bounds.bottom - bounds.height * i / 3;
      canvas.drawLine(
        Offset(bounds.left, y),
        Offset(bounds.right, y),
        gridPaint,
      );
    }
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(
          values.length == 1
              ? bounds.left
              : bounds.left + bounds.width * i / (values.length - 1),
          bounds.bottom - bounds.height * values[i] / maxScore,
        ),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant _WormPainter old) =>
      old.values != values || old.line != line || old.grid != grid;
}

Widget overChart(Map innings) {
  final runs = <int>[], cumulative = <int>[], falls = <String>[];
  int total = 0;
  for (final over in innings['overs'] ?? []) {
    int n = 0;
    for (final ball in over['deliveries'] ?? []) {
      final r = ball['runs']?['total'];
      if (r is! int) continue;
      n += r;
      total += r;
      for (final w in ball['wickets'] ?? []) {
        if (w['kind'] != 'retired hurt') {
          falls.add('$total • ${w["player_out"]} (${w["kind"]})');
        }
      }
    }
    runs.add(n);
    cumulative.add(total);
  }
  return Column(
    children: [
      SeriesBars('Runs by over • ${innings["team"]}', runs),
      SeriesWorm('Innings worm • ${innings["team"]}', cumulative),
      if (falls.isNotEmpty)
        ExpansionTile(
          title: const Text('Fall of wickets'),
          children: [for (final w in falls) ListTile(title: Text(w))],
        ),
    ],
  );
}
