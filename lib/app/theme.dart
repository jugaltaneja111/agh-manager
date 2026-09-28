import 'package:flutter/material.dart';

class AppTheme {
  const AppTheme._();

  static const Color seed = Color(0xFF2E9E7C);

  static ThemeData light() {
    return ThemeData(
      colorSchemeSeed: seed,
      useMaterial3: true,
      brightness: Brightness.light,
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }

  static ThemeData dark() {
    return ThemeData(
      colorSchemeSeed: seed,
      useMaterial3: true,
      brightness: Brightness.dark,
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }

  static Color statusColor(BuildContext context, {required bool ok}) {
    final scheme = Theme.of(context).colorScheme;
    return ok ? scheme.primary : scheme.error;
  }
}
