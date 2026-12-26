import 'package:flutter/material.dart';

import 'login_screen.dart';
import 'models.dart';
import 'screens/alerts_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/hives_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/web_dashboard.dart';
import 'services/api_service.dart';

void main() => runApp(const BeeTwinApp());

ThemeData buildSmartBeekeepingTheme() {
  const forestPrimary = Color(0xFF1B5E3F); // Deep Forest Green (Primary Brand)
  const forestSecondary = Color(0xFF2E7D56); // Medium Green Accent
  const forestSage = Color(0xFFE8F5E9); // Soft Sage / Pale Mint background tint
  const darkSlate = Color(0xFF1E293B); // Dark Slate Grey (primary text)
  const slateGrey = Color(0xFF64748B); // Slate Grey (secondary text)
  const pureWhite = Color(0xFFFFFFFF); // Pure Crisp White
  const scaffoldBg = Color(0xFFF8FAF9); // Subtle off-white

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
      secondaryContainer: forestSage,
      onSecondaryContainer: const Color(0xFF0F3E26),
      surface: pureWhite,
      onSurface: darkSlate,
      brightness: Brightness.light,
    ),
    cardTheme: CardThemeData(
      color: pureWhite,
      elevation: 3, // Elevation 2 to 4 for subtle drop shadow
      shadowColor: const Color(0x1F000000), // Subtle, crisp drop shadow
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    textTheme: const TextTheme(
      displaySmall: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        color: darkSlate,
        letterSpacing: -0.5,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        color: darkSlate,
        letterSpacing: -0.3,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: darkSlate,
        letterSpacing: -0.2,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: darkSlate,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: darkSlate,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: darkSlate,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: slateGrey,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        color: slateGrey,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: darkSlate,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: pureWhite,
      foregroundColor: darkSlate,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: darkSlate,
        letterSpacing: -0.3,
      ),
      iconTheme: IconThemeData(color: darkSlate),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: pureWhite,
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
        return const IconThemeData(color: slateGrey, size: 24);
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
          color: slateGrey,
        );
      }),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: pureWhite,
      selectedItemColor: forestPrimary,
      unselectedItemColor: slateGrey,
      selectedLabelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: forestPrimary,
        foregroundColor: Colors.white,
        elevation: 1,
        shadowColor: const Color(0x331B5E3F),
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
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: forestPrimary,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: const Color(0xFFF1F5F9),
      selectedColor: forestSage,
      secondarySelectedColor: forestSage,
      labelStyle: const TextStyle(fontSize: 12, color: darkSlate),
      secondaryLabelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: forestPrimary,
      ),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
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

class BeeTwinApp extends StatelessWidget {
  const BeeTwinApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'BeeTwin',
    debugShowCheckedModeBanner: false,
    theme: buildSmartBeekeepingTheme(),
    home: const AuthGate(),
  );
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _loading = true;
  bool _authenticated = false;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    try {
      await ApiService.initializeSession();
      final user = await ApiService().getCurrentUser();
      if (!mounted) return;
      setState(() {
        _authenticated = user['authenticated'] == true;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _authenticated = false;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!_authenticated) {
      return const LoginScreen();
    }

    return const WebDashboardScreen();
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  late Future<List<Alert>> _alertsFuture;

  @override
  void initState() {
    super.initState();
    _alertsFuture = ApiService().getAlerts();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          DashboardScreen(
            onOpenHives: () => setState(() => _selectedIndex = 1),
          ),
          const HivesScreen(),
          FutureBuilder<List<Alert>>(
            future: _alertsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return const AlertsScreen(alerts: []);
              }
              return AlertsScreen(alerts: snapshot.data ?? const []);
            },
          ),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: Color(0xFFF1F5F9), width: 1.0),
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x0C000000),
              blurRadius: 10,
              offset: Offset(0, -3),
            ),
          ],
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) =>
              setState(() => _selectedIndex = index),
          backgroundColor: Colors.white,
          elevation: 0,
          indicatorColor: const Color(0xFFE8F5E9),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded, color: Color(0xFF1B5E3F)),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.hive_outlined),
              selectedIcon: Icon(Icons.hive_rounded, color: Color(0xFF1B5E3F)),
              label: 'Hives',
            ),
            NavigationDestination(
              icon: Icon(Icons.notifications_none_rounded),
              selectedIcon: Icon(Icons.notifications_rounded, color: Color(0xFF1B5E3F)),
              label: 'Alerts',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded, color: Color(0xFF1B5E3F)),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
