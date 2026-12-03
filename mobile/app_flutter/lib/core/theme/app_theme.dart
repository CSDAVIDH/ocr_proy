import 'package:flutter/material.dart';

class AppTheme {
  const AppTheme._();

  static final ThemeData theme = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF123D3A),
      primary: const Color(0xFF123D3A),
      secondary: const Color(0xFF167A65),
      surface: Colors.white,
    ),
    useMaterial3: true,
    scaffoldBackgroundColor: const Color(0xFFF6F8F7),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
  );

  static final ThemeData errorTheme = ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B5B)),
    useMaterial3: true,
  );
}
