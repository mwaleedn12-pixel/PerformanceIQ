import 'package:flutter/material.dart';

class TeamMark extends StatelessWidget {
  const TeamMark(this.teamName, {super.key, this.size = 44});

  final String teamName;
  final double size;

  String get initials {
    final parts = teamName
        .split(RegExp(r'[^A-Za-z0-9]+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '🏏';
    if (parts.length == 1 && parts.first.length <= 3) {
      return parts.first.toUpperCase();
    }
    return parts.take(3).map((part) => part[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(size * .3),
        border: Border.all(color: colors.primary.withValues(alpha: .35)),
      ),
      child: Text(
        initials,
        maxLines: 1,
        style: TextStyle(
          color: colors.onPrimaryContainer,
          fontWeight: FontWeight.w900,
          fontSize: size * .28,
          letterSpacing: -.3,
        ),
      ),
    );
  }
}
