import 'package:flutter/material.dart';

const forestPrimary = Color(0xFF1B5E3F); // Deep Forest Green (Primary Brand)
const forestSecondary = Color(0xFF2E7D56); // Medium Green Accent
const forestSage = Color(0xFFE8F5E9); // Soft Sage / Pale Mint background tint
const ink = Color(0xFF1E293B); // Dark Slate Grey for high-contrast primary text
const slate = Color(0xFF64748B); // Slate Grey for secondary text
const surface = Color(0xFFFFFFFF); // Pure, crisp White
const scaffoldBg = Color(0xFFF8FAF9); // Subtle off-white background

// Backward-compatibility aliases
const forest = Color(0xFF1B5E3F);
const mint = Color(0xFFE8F5E9);
const honey = Color(0xFF1B5E3F);
const honeyDark = Color(0xFF1B5E3F);
const honeyLight = Color(0xFFE8F5E9);

// Same colours as the dark dashboard, for screens shown inside it.
const darkText = Color(0xFFE0E0E0);
const darkMuted = Color(0xFF9E9E9E);
const darkGreen = Color(0xFF4CAF50);
const darkAmber = Color(0xFFFFC107);
const darkRed = Color(0xFFEF5350);

/// Picks [dark] inside the dark dashboard and [light] everywhere else.
Color themed(BuildContext context, Color light, Color dark) =>
    Theme.of(context).brightness == Brightness.dark ? dark : light;

ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true,
    primaryColor: forestPrimary,
    scaffoldBackgroundColor: scaffoldBg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: forestPrimary,
      primary: forestPrimary,
      onPrimary: Colors.white,
      primaryContainer: forestSage,
      onPrimaryContainer: const Color(0xFF0F3E26),
      secondary: forestSecondary,
      onSecondary: Colors.white,
      surface: surface,
      onSurface: ink,
      brightness: Brightness.light,
    ),
    textTheme: const TextTheme(
      displaySmall: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        color: ink,
        letterSpacing: -0.5,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        color: ink,
        letterSpacing: -0.3,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: ink,
        letterSpacing: -0.2,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: ink,
        letterSpacing: 0,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        color: ink,
        letterSpacing: 0,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: slate,
        letterSpacing: 0,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        color: slate,
        letterSpacing: 0,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: surface,
      foregroundColor: ink,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: ink,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: surface,
      elevation: 3,
      shadowColor: const Color(0x14000000),
      indicatorColor: forestSage,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: forestPrimary, size: 24);
        }
        return const IconThemeData(color: slate, size: 24);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: forestPrimary,
          );
        }
        return const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: slate,
        );
      }),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: surface,
      selectedItemColor: forestPrimary,
      unselectedItemColor: slate,
      selectedLabelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 3,
      shadowColor: const Color(0x1A000000),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: forestPrimary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: forestPrimary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: forestPrimary,
        side: const BorderSide(color: forestPrimary, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: forestPrimary,
      thumbColor: forestPrimary,
      overlayColor: forestPrimary.withValues(alpha: 0.12),
      inactiveTrackColor: forestPrimary.withValues(alpha: 0.2),
    ),
  );
}
