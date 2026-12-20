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
  late String? format = widget.player.formats.firstOrNull;
  double? scenario;
  String? venueScenario, opponentScenario;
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
            final formEffect = m['slope'] * x;
            final venueEffects = Map<String, dynamic>.from(
              m['venue_effects'] ?? {},
            );
            final opponentEffects = Map<String, dynamic>.from(
              m['opponent_effects'] ?? {},
            );
            final contextPrefix = '${widget.player.playerId}|$format|';
            final venues =
                venueEffects.keys
                    .where((key) => key.startsWith(contextPrefix))
                    .map((key) => key.substring(contextPrefix.length))
                    .toList()
                  ..sort();
            final opponents =
                opponentEffects.keys
                    .where((key) => key.startsWith(contextPrefix))
                    .map((key) => key.substring(contextPrefix.length))
                    .toSet()
                    .toList()
                  ..sort();
            final venueEffect =
                (venueEffects['$contextPrefix${venueScenario ?? ''}'] as num?)
                    ?.toDouble() ??
                0.0;
            final opponentEffect =
                (opponentEffects['$contextPrefix${opponentScenario ?? ''}']
                        as num?)
                    ?.toDouble() ??
                0.0;
            final contextualY = (y + venueEffect + opponentEffect).clamp(
              0,
              double.infinity,
            );
            return Column(
              children: [
                FilledButton(
                  onPressed: () => setState(() => reveal = true),
                  child: const Text('Generate prediction'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: venueScenario,
                  decoration: const InputDecoration(
                    labelText: 'Venue scenario',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('No venue adjustment'),
                    ),
                    for (final venue in venues)
                      DropdownMenuItem(value: venue, child: Text(venue)),
                  ],
                  onChanged: (value) => setState(() => venueScenario = value),
                ),
                DropdownButtonFormField<String>(
                  initialValue: opponentScenario,
                  decoration: const InputDecoration(
                    labelText: 'Opponent scenario',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('No opponent adjustment'),
                    ),
                    for (final opponent in opponents)
                      DropdownMenuItem(value: opponent, child: Text(opponent)),
                  ],
                  onChanged: (value) =>
                      setState(() => opponentScenario = value),
                ),
                if (venues.isEmpty || opponents.isEmpty)
                  const Text(
                    'Context adjustments appear only when training history has at least five examples for that venue or opponent.',
                  ),
                if (reveal)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Estimated next-innings runs',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            contextualY.toStringAsFixed(1),
                            style: Theme.of(context).textTheme.headlineLarge,
                          ),
                          const SizedBox(height: 12),
                          const Text('Factors used by this model'),
                          const SizedBox(height: 6),
                          _FactorRow(
                            label: 'Recent form (last five mean)',
                            value: '${x.toStringAsFixed(1)} runs',
                          ),
                          _FactorRow(
                            label: 'Recent-form contribution',
                            value: '${formEffect.toStringAsFixed(1)} runs',
                          ),
                          _FactorRow(
                            label: 'Historical model baseline',
                            value:
                                '${(m['intercept'] as num).toStringAsFixed(1)} runs',
                          ),
                          if (venueScenario != null)
                            _FactorRow(
                              label: 'Venue adjustment • $venueScenario',
                              value:
                                  '${venueEffect >= 0 ? '+' : ''}${venueEffect.toStringAsFixed(1)} runs',
                            ),
                          if (opponentScenario != null)
                            _FactorRow(
                              label: 'Opponent adjustment • $opponentScenario',
                              value:
                                  '${opponentEffect >= 0 ? '+' : ''}${opponentEffect.toStringAsFixed(1)} runs',
                            ),
                          const SizedBox(height: 8),
                          const Text(
                            'Estimate = recent-form contribution + historical baseline. Other context, such as venue and opponent, is not included in this model.',
                          ),
                        ],
                      ),
                    ),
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
                    'Scenario: ${(m["slope"] * (scenario ?? x) + m["intercept"] + venueEffect + opponentEffect).clamp(0, double.infinity).toStringAsFixed(1)} runs, including selected context.',
                  ),
                ],
                Text(
                  'Trained ${m["trained"]} through ${m["through"]}. Linear regression • historical PSL T20 only. Held-out ${m["test_size"]} examples from ${m["split"]}. MAE ${m["mae"].toStringAsFixed(2)}, context-adjusted MAE ${m["context_mae"].toStringAsFixed(2)}, RMSE ${m["rmse"].toStringAsFixed(2)}, mean baseline MAE ${m["baseline_mae"].toStringAsFixed(2)} runs. Historical errors are not confidence bounds.',
                ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _FactorRow extends StatelessWidget {
  const _FactorRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(value, style: Theme.of(context).textTheme.titleSmall),
      ],
    ),
  );
}
