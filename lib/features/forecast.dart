import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/player_record.dart';

class Forecast extends StatefulWidget {
  const Forecast(this.player, {super.key});
  final PlayerRecord player;
  @override
  State<Forecast> createState() => _ForecastState();
}

class _ForecastState extends State<Forecast> {
  late final future = rootBundle
      .loadString('assets/models/forecast.json')
      .then((s) => jsonDecode(s) as Map);
  late String? format = widget.player.formats.contains('T20')
      ? 'T20'
      : widget.player.formats.firstOrNull;
  double? scenario;
  bool reveal = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Run forecast')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          widget.player.name,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const Text(
          'Next appearance as striker • match runs, excluding super overs',
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final f in widget.player.formats)
              ChoiceChip(
                label: Text(f),
                selected: f == format,
                onSelected: (_) => setState(() {
                  format = f;
                  reveal = false;
                }),
              ),
          ],
        ),
        FutureBuilder(
          future: future,
          builder: (_, s) {
            if (s.hasError) return const Text('Model asset unavailable.');
            if (!s.hasData) return const LinearProgressIndicator();
            final m = s.data!;
            if (m.isEmpty) {
              return const Text(
                'Model not trained. Run ml/train_model.py on a Cricsheet archive, then rebuild.',
              );
            }
            final x = m['features']['${widget.player.playerId}|$format'];
            if (x == null) {
              return const Text(
                'Select a format with at least five recorded batting appearances in training data.',
              );
            }
            final y = (m['slope'] * x + m['intercept'] as num).clamp(
              0,
              double.infinity,
            );
            return Column(
              children: [
                FilledButton(
                  onPressed: () => setState(() => reveal = true),
                  child: const Text('Generate prediction'),
                ),
                if (reveal)
                  Text(
                    '${y.toStringAsFixed(1)} expected runs • last five mean $x',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                if (reveal) ...[
                  Text(
                    'What if the last five averaged ${(scenario ?? x).toStringAsFixed(1)} runs?',
                  ),
                  Slider(
                    min: 0,
                    max: 150,
                    value: (scenario ?? (x as num).toDouble()).clamp(
                      0.0,
                      150.0,
                    ),
                    onChanged: (v) => setState(() => scenario = v),
                  ),
                  Text(
                    'Scenario: ${(m["slope"] * (scenario ?? x) + m["intercept"]).toStringAsFixed(1)} runs. Only recent form changes.',
                  ),
                ],
                Text(
                  'Trained ${m["trained"]} through ${m["through"]}. Linear regression • historical PSL T20 only. Held-out ${m["test_size"]} examples from ${m["split"]}. MAE ${m["mae"].toStringAsFixed(2)}, RMSE ${m["rmse"].toStringAsFixed(2)}, mean baseline MAE ${m["baseline_mae"].toStringAsFixed(2)} runs. Historical errors are not confidence bounds.',
                ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
