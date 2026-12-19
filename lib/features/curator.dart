import 'package:flutter/material.dart';
import '../core/account.dart';
import '../models/player_record.dart';

class Curator extends StatefulWidget {
  const Curator(this.players, {super.key});
  final List<PlayerRecord> players;
  @override
  State<Curator> createState() => _CuratorState();
}

class _CuratorState extends State<Curator> {
  late final coverage = db!.from('data_coverage').select().single();
  final role = TextEditingController();
  PlayerRecord? current;
  String? message;
  @override
  void dispose() {
    role.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Data management')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Cricsheet • public archive coverage'),
        FutureBuilder(
          future: coverage,
          builder: (_, s) {
            if (s.hasError) {
              return const Text('Check the data coverage migration.');
            }
            if (!s.hasData) return const LinearProgressIndicator();
            return Column(
              children: [
                for (final e in s.data!.entries)
                  ListTile(
                    title: Text(e.key.replaceAll('_', ' ')),
                    subtitle: Text(e.value?.toString() ?? 'Unavailable'),
                  ),
              ],
            );
          },
        ),
        Autocomplete<PlayerRecord>(
          displayStringForOption: (p) => p.name,
          optionsBuilder: (v) => widget.players
              .where(
                (p) =>
                    p.playerId != null &&
                    p.name.toLowerCase().contains(v.text.toLowerCase()),
              )
              .take(12),
          onSelected: (p) => setState(() {
            current = p;
            role.text = p.role ?? '';
            message = null;
          }),
        ),
        if (current != null) ...[
          Text('Editing ${current!.name} • ${current!.playerId}'),
          TextField(
            controller: role,
            decoration: const InputDecoration(
              labelText: 'Verified playing role',
            ),
            maxLength: 60,
          ),
          FilledButton(
            onPressed: () async {
              final p = current!, v = role.text.trim();
              if (v.isEmpty) return;
              try {
                await db!
                    .from('cricket_players')
                    .update({'role': v})
                    .eq('player_id', p.playerId!)
                    .select('player_id')
                    .single();
                if (mounted) {
                  setState(
                    () => message =
                        'Updated ${p.name}. Pull to refresh the directory.',
                  );
                }
              } catch (_) {
                if (mounted) {
                  setState(
                    () => message = 'Update failed. Check role and policies.',
                  );
                }
              }
            },
            child: const Text('Update role'),
          ),
        ],
        if (message != null) Text(message!),
      ],
    ),
  );
}
