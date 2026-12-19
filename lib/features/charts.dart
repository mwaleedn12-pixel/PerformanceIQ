import 'package:flutter/material.dart';
import '../core/design.dart';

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
                                      ? AppColors.lime
                                      : AppColors.cyan,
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
            const Text(
              'Cricsheet • tap a bar for its value',
              style: TextStyle(fontSize: 11, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

Widget overChart(Map innings) {
  final runs = <int>[], falls = <String>[];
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
  }
  return Column(
    children: [
      SeriesBars('Runs by over • ${innings["team"]}', runs),
      if (falls.isNotEmpty)
        ExpansionTile(
          title: const Text('Fall of wickets'),
          children: [for (final w in falls) ListTile(title: Text(w))],
        ),
    ],
  );
}
