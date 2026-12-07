import 'package:flutter/material.dart';

const navy = Color(0xFF0E1630);
const navyLight = Color(0xFF1D2B55);
const gold = Color(0xFFD4AF37);
const soft = Color(0xFFB8C0D8);

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: gold,
    brightness: Brightness.dark,
    primary: gold,
    surface: navy,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: navy,
    appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: Colors.white, elevation: 0),
    cardTheme: CardThemeData(
      color: navyLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
    ),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: Color(0xFF0A1024)),
  );
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const GlassCard({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(18), child: child),
      ),
    );
  }
}
