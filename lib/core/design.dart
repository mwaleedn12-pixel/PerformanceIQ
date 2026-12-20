import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class AppColors {
  static const bg = Color(0xff080d1a),
      surface = Color(0xff0d1526),
      card = Color(0xff131c30),
      cyan = Color(0xff00988c),
      lime = Color(0xff00897b),
      muted = Color(0xff94a3b8),
      purple = Color(0xff8b5cf6);
}

final light = ValueNotifier(false);

abstract final class AppTheme {
  static ThemeData build(bool day) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.cyan,
      brightness: day ? Brightness.light : Brightness.dark,
      surface: day ? Colors.white : AppColors.surface,
      primary: day ? const Color(0xff00796f) : AppColors.cyan,
    );
    return ThemeData(
      fontFamily: 'Inter',
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xff092044),
        foregroundColor: Colors.white,
        elevation: 0,
      ),

      useMaterial3: true,
      cardTheme: CardThemeData(
        color: day ? Colors.white : AppColors.card,
        elevation: 0,
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(
          day ? Colors.white : AppColors.card,
        ),
      ),
      colorScheme: scheme,
      scaffoldBackgroundColor: day ? const Color(0xfff6f9fc) : AppColors.bg,
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: day ? Colors.white : AppColors.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(80, 48)),
      ),
    );
  }
}

class Launch extends StatefulWidget {
  const Launch(this.child, {super.key});
  final Widget child;
  @override
  State<Launch> createState() => _LaunchState();
}

class _LaunchState extends State<Launch> {
  int step = -1;
  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    final prefs = await SharedPreferences.getInstance();
    light.value = prefs.getBool('day') ?? true;
    await Future.delayed(const Duration(milliseconds: 1200));
    if (mounted) setState(() => step = prefs.getBool('intro') == true ? 4 : 0);
  }

  @override
  Widget build(BuildContext context) {
    if (step == 4) return widget.child;
    const topics = [
      'Discover cricket statistics',
      'Compare players and teams',
      'Explore predictions',
      'Ask the analyst',
    ];
    const details = [
      'Search historical scorecards and player form.',
      'Study matchups and head-to-head results.',
      'Check training coverage before using an estimate.',
      'Trace answers to the underlying dataset.',
    ];
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            colors: [Color(0xff103d61), AppColors.bg],
            radius: .85,
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 950),
                  builder: (_, v, child) => Transform.rotate(
                    angle: (v - 1) * 2,
                    child: Opacity(opacity: v, child: child),
                  ),
                  child: Icon(
                    step < 0
                        ? Icons.sports_cricket
                        : [
                            Icons.query_stats,
                            Icons.compare_arrows,
                            Icons.insights,
                            Icons.auto_awesome,
                          ][step],
                    size: 84,
                    color: AppColors.cyan,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  step < 0 ? 'PerformanceIQ' : topics[step],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  step < 0 ? 'Beyond the Score.' : details[step],
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xffcbddf0)),
                ),
                if (step >= 0) ...[
                  const SizedBox(height: 36),
                  LinearProgressIndicator(
                    value: (step + 1) / 4,
                    color: AppColors.lime,
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () async {
                      if (step == 3) {
                        (await SharedPreferences.getInstance()).setBool(
                          'intro',
                          true,
                        );
                      }
                      if (mounted) setState(() => step++);
                    },
                    child: Text(step == 3 ? 'Get started' : 'Next'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
