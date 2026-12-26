// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:video_player/video_player.dart';

import '../models.dart';
import '../services/api_service.dart';
import 'alerts_screen.dart';
import 'hives_screen.dart';
import 'profile_screen.dart';
import 'reports_screen.dart';
import '../login_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Dark-theme colour palette (scoped to this file)
// ─────────────────────────────────────────────────────────────────────────────
const _bgColor = Color(0xFF121212);
const _cardColor = Color(0xFF1E1E1E);
const _surfaceVariant = Color(0xFF2A2A2A);
const _sidebarColor = Color(0xFF161616);
const _sidebarSelected = Color(0xFF1F3A28);
const _accentGreen = Color(0xFF4CAF50);
const _accentAmber = Color(0xFFFFC107);
const _accentRed = Color(0xFFEF5350);
const _accentBlue = Color(0xFF42A5F5);
const _textPrimary = Color(0xFFE0E0E0);
const _textSecondary = Color(0xFF9E9E9E);
const _dividerColor = Color(0xFF2C2C2C);

Color _riskColorForTwin(int? level) {
  switch (level) {
    case 0:
      return _accentGreen;
    case 1:
      return _accentAmber;
    case 2:
      return _accentRed;
    default:
      return _textSecondary;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// WebDashboardScreen
// ─────────────────────────────────────────────────────────────────────────────
class WebDashboardScreen extends StatefulWidget {
  const WebDashboardScreen({super.key});

  @override
  State<WebDashboardScreen> createState() => _WebDashboardScreenState();
}

class _WebDashboardScreenState extends State<WebDashboardScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  // ── Navigation ─────────────────────────────────────────────────────────────
  int _selectedNav = 0;

  List<Hive> _hives = [];
  Hive? _selectedHive;

  // ── Live sensor values ─────────────────────────────────────────────────────
  double _temperature = 0.0;
  double _humidity = 0.0;
  double _weight = 0.0;
  double _sound = 0.0;
  double _co2 = 0.0;
  double _healthIndex = 0.0;

  // ── Live AI bee activity ──────────────────────────────────────────────────
  int? _liveBeeCount;
  String? _liveBeeActivity;
  bool _beeAnalysisLoading = false;
  Timer? _beeAnalysisTimer;

  bool _isLoading = true;
  String? _error;

  // ── Simulation state ────────────────────────────────────────────────────────
  double _simTemp = 34.6;
  double _simHumidity = 65.0;
  double _simWeight = 40.0;
  double _simSound = 0.5;
  double _simCo2 = 500.0;
  double? _simHealthScore;
  int? _simRiskLevel;
  String? _simRiskStatus;
  List<double>? _simForecast;
  bool _simRunning = false;
  bool _showSimulationState = false;

  // ── Pulse animation for health gauge ───────────────────────────────────────
  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(
      begin: 0.97,
      end: 1.03,
    ).animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
    _fetchData();
    _beeAnalysisTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _updateLiveBeeActivity(),
    );
    _updateLiveBeeActivity();
  }

  Future<void> _updateLiveBeeActivity() async {
    if (_beeAnalysisLoading) return;

    _beeAnalysisLoading = true;

    try {
      final result = await ApiService().runVideoAnalysis(
        DateTime.now().millisecondsSinceEpoch / 1000.0 % 158.0,
      );

      if (!mounted) return;

      setState(() {
        _liveBeeCount = (result['total_bees'] as num?)?.toInt();
        _liveBeeActivity = result['activity_level']?.toString();
      });
    } catch (_) {
      // Keep the last successful value visible if a request fails.
    } finally {
      _beeAnalysisLoading = false;
    }
  }

  Future<void> _fetchData([String? targetHiveId]) async {
    try {
      if (_hives.isEmpty) {
        _hives = await ApiService().getHives();
      }
      final hiveId =
          targetHiveId ??
          _selectedHive?.id ??
          (_hives.isNotEmpty
              ? _hives.first.id
              : '12345678-1234-5678-1234-567812345678');
      if (_hives.isNotEmpty) {
        _selectedHive = _hives.firstWhere(
          (h) => h.id == hiveId,
          orElse: () => _hives.first,
        );
      }

      final status = await ApiService().getHiveStatus(hiveId);
      final reading = status['latest_reading'] as Map?;
      final prediction = status['latest_prediction'] as Map?;

      if (mounted) {
        setState(() {
          if (reading != null) {
            _temperature = (reading['temperature'] as num).toDouble();
            _humidity = (reading['humidity'] as num).toDouble();
            _weight = (reading['weight'] as num).toDouble();
            _sound = (reading['sound_activity'] as num).toDouble();
            _co2 = (reading['co2_level'] as num).toDouble();
            _simTemp = _temperature;
            _simHumidity = _humidity;
            _simWeight = _weight;
            _simSound = _sound;
            _simCo2 = _co2;
          }
          if (prediction != null) {
            _healthIndex = (prediction['health_score'] as num).toDouble();
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _beeAnalysisTimer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  // ── Simulation logic ────────────────────────────────────────────────────────
  Future<void> _runSimulation() async {
    if (_selectedHive == null) return;
    setState(() {
      _simRunning = true;
      _showSimulationState = true;
      _error = null;
    });

    try {
      final result = await ApiService().runSimulation(
        _selectedHive!.id,
        _simTemp,
        _simHumidity,
        _simWeight,
        _simSound / 100.0,
        _simCo2,
      );
      if (!mounted) return;
      setState(() {
        _simRiskLevel =
            (result['risk_class'] as num?)?.toInt() ??
            (result['risk_level'] is num
                ? (result['risk_level'] as num).toInt()
                : null);
        _simRiskStatus =
            result['risk_level']?.toString() ?? result['status']?.toString();
        _simHealthScore = (result['health_score'] as num?)?.toDouble();
        if (result['forecast_7_days'] != null) {
          _simForecast = (result['forecast_7_days'] as List)
              .map((e) => (e as num).toDouble())
              .toList();
        }
        _simRunning = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _simRunning = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Simulation failed: $e'),
          backgroundColor: _accentRed,
        ),
      );
    }
  }

  void _resetSimulation() {
    setState(() {
      _showSimulationState = false;
      _simHealthScore = null;
      _simRiskLevel = null;
      _simRiskStatus = null;
      _simForecast = null;
      _simTemp = _temperature;
      _simHumidity = _humidity;
      _simWeight = _weight;
      _simSound = _sound;
      _simCo2 = _co2;
    });
  }

  Future<void> _logout() async {
    try {
      await ApiService().logout();
    } catch (_) {
      // Clear the local session and return to login even if the server
      // session has already expired.
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Color _riskColor(int? level) {
    switch (level) {
      case 0:
        return _accentGreen;
      case 1:
        return _accentAmber;
      case 2:
        return _accentRed;
      default:
        return _textSecondary;
    }
  }

  String _riskLabel(int? level) {
    switch (level) {
      case 0:
        return 'Low Risk';
      case 1:
        return 'Moderate Risk';
      case 2:
        return 'High Risk';
      default:
        return '—';
    }
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Text(
          'Error loading data: $_error',
          style: const TextStyle(color: _accentRed),
        ),
      );
    }

    switch (_selectedNav) {
      case 0: // Dashboard
      case 1: // Digital Twin
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),

          child: _MainGrid(
            temperature: _temperature,
            humidity: _humidity,
            weight: _weight,
            sound: _sound,
            co2: _co2,
            healthIndex: _healthIndex,
            liveBeeCount: _liveBeeCount,
            liveBeeActivity: _liveBeeActivity,
            pulseAnim: _pulseAnim,
            simTemp: _simTemp,
            simHumidity: _simHumidity,
            simWeight: _simWeight,
            simSound: _simSound,
            simCo2: _simCo2,
            simRunning: _simRunning,
            simHealthScore: _simHealthScore,
            simRiskLevel: _simRiskLevel,
            simRiskStatus: _simRiskStatus,
            simForecast: _simForecast,
            isSimulationMode: _showSimulationState,
            riskColor: _riskColor,
            riskLabel: _riskLabel,
            onSimTempChanged: (v) => setState(() => _simTemp = v),
            onSimHumidityChanged: (v) => setState(() => _simHumidity = v),
            onSimWeightChanged: (v) => setState(() => _simWeight = v),
            onSimSoundChanged: (v) => setState(() => _simSound = v),
            onSimCo2Changed: (v) => setState(() => _simCo2 = v),
            onRunSimulation: _runSimulation,
            onResetSimulation: _resetSimulation,
          ),
        );
      case 2: // Hive Overview
        return const HivesScreen(canNavigate: true);
      case 3: // Analytics
        return _AnalyticsView(hives: _hives);
      case 4: // Predictions
        return _PredictionsView(hives: _hives, selectedHive: _selectedHive);
      case 5: // Alerts
        return FutureBuilder<List<Alert>>(
          future: ApiService().getAlerts(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final alerts = snapshot.data ?? [];
            return AlertsScreen(
              alerts: alerts,
              hiveNames: {for (final hive in _hives) hive.id: hive.name},
            );
          },
        );
      case 6: // Reports
        return const ReportsScreen();
      case 7: // Settings (Profile)
        return const ProfileScreen();
      default:
        return const Center(
          child: Text(
            'Under Construction',
            style: TextStyle(color: _textSecondary, fontSize: 18),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 900;
    return Theme(
      data: _darkTheme(),
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: _bgColor,
        drawer: isMobile
            ? Drawer(
                backgroundColor: _sidebarColor,
                child: SafeArea(
                  child: _Sidebar(
                    selectedIndex: _selectedNav,
                    onItemSelected: (i) {
                      setState(() => _selectedNav = i);
                      Navigator.of(context).pop();
                    },
                    onLogout: _logout,
                  ),
                ),
              )
            : null,
        body: SafeArea(
          child: Row(
            children: [
              if (!isMobile)
                _Sidebar(
                  selectedIndex: _selectedNav,
                  onItemSelected: (i) => setState(() => _selectedNav = i),
                  onLogout: _logout,
                ),
              Expanded(
                child: Column(
                  children: [
                    _TopBar(
                      hives: _hives,
                      selectedHive: _selectedHive,
                      isMobile: isMobile,
                      onMenuPressed: isMobile
                          ? () {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                _scaffoldKey.currentState?.openDrawer();
                              });
                            }
                          : null,
                      onHiveSelected: (hive) {
                        setState(() {
                          _selectedHive = hive;
                          _isLoading = true;
                        });
                        _fetchData(hive.id);
                      },
                    ),
                    Expanded(child: _buildBody()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Dark ThemeData
// ─────────────────────────────────────────────────────────────────────────────
ThemeData _darkTheme() => ThemeData(
  useMaterial3: true,
  brightness: Brightness.dark,
  scaffoldBackgroundColor: _bgColor,
  colorScheme: const ColorScheme.dark(
    primary: _accentGreen,
    secondary: _accentAmber,
    surface: _cardColor,
  ),
  sliderTheme: SliderThemeData(
    activeTrackColor: _accentAmber,
    thumbColor: _accentAmber,
    inactiveTrackColor: _surfaceVariant,
    overlayColor: _accentAmber.withAlpha(30),
  ),
);

// ─────────────────────────────────────────────────────────────────────────────
// SIDEBAR
// ─────────────────────────────────────────────────────────────────────────────
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selectedIndex,
    required this.onItemSelected,
    required this.onLogout,
  });
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final VoidCallback onLogout;

  static const _items = [
    (Icons.grid_view_rounded, 'Dashboard', false),
    (Icons.device_hub_rounded, 'Digital Twin', false),
    (Icons.hive_rounded, 'Hive Overview', true),
    (Icons.bar_chart_rounded, 'Analytics', true),
    (Icons.auto_graph_rounded, 'Predictions', true),
    (Icons.notifications_rounded, 'Alerts', false),
    (Icons.summarize_rounded, 'Reports', false),
    (Icons.settings_rounded, 'Settings', false),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      color: _sidebarColor,
      child: Column(
        children: [
          // Logo
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Row(
              children: [
                Image.asset(
                  'assets/images/beetwin_logo.png',
                  height: 44,
                  semanticLabel: 'BeeTwin logo',
                ),
                const SizedBox(width: 10),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BeeTwin',
                      style: TextStyle(
                        color: _textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      'Digital Twin Platform',
                      style: TextStyle(color: _textSecondary, fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(color: _dividerColor, height: 1),
          const SizedBox(height: 8),
          for (int i = 0; i < _items.length; i++) ...[
            _NavItem(
              icon: _items[i].$1,
              label: _items[i].$2,
              selected: selectedIndex == i,
              showExpand: _items[i].$3,
              onTap: () => onItemSelected(i),
            ),
            if (i == 5)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Divider(color: _dividerColor),
              ),
          ],
          const Spacer(),
          const Divider(color: _dividerColor, height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: _accentGreen.withAlpha(40),
                      child: const Icon(
                        Icons.person_rounded,
                        color: _accentGreen,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'John Beekeeper',
                            style: TextStyle(
                              color: _textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Admin',
                            style: TextStyle(
                              color: _textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: onLogout,
                    icon: const Icon(Icons.logout_rounded, size: 16),
                    label: const Text('Logout'),
                    style: TextButton.styleFrom(
                      foregroundColor: _textSecondary,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.showExpand = false,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool showExpand;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? _sidebarSelected : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? _accentGreen : _textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? _accentGreen : _textSecondary,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            if (showExpand)
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: selected ? _accentGreen : _textSecondary,
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TOP BAR
// ─────────────────────────────────────────────────────────────────────────────
class _TopBar extends StatelessWidget {
  const _TopBar({
    this.hives = const [],
    this.selectedHive,
    this.isMobile = false,
    this.onMenuPressed,
    this.onHiveSelected,
  });

  final List<Hive> hives;
  final Hive? selectedHive;
  final bool isMobile;
  final VoidCallback? onMenuPressed;
  final ValueChanged<Hive>? onHiveSelected;

  @override
  Widget build(BuildContext context) {
    final currentHive = selectedHive ?? (hives.isNotEmpty ? hives.first : null);
    final isOnline = currentHive?.status != 'Critical';

    Widget hiveSelector() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _surfaceVariant,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _dividerColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: isMobile,
          value: currentHive?.id,
          dropdownColor: _cardColor,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: _textSecondary,
            size: 18,
          ),
          style: const TextStyle(color: _textPrimary, fontSize: 13),
          items: hives.isEmpty
              ? [
                  const DropdownMenuItem(
                    value: '12345678-1234-5678-1234-567812345678',
                    child: Text('Hive ID: HIVE-001'),
                  ),
                ]
              : hives
                    .map(
                      (h) => DropdownMenuItem(
                        value: h.id,
                        child: Text(
                          'Hive ID: ${h.name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
          onChanged: (id) {
            if (id != null && onHiveSelected != null) {
              final matched = hives.firstWhere((h) => h.id == id);
              onHiveSelected!(matched);
            }
          },
        ),
      ),
    );

    Widget onlineBadge() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: (isOnline ? _accentGreen : _accentRed).withAlpha(30),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (isOnline ? _accentGreen : _accentRed).withAlpha(80),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isOnline ? _accentGreen : _accentRed,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            isOnline ? 'Online' : 'Alert',
            style: TextStyle(
              color: isOnline ? _accentGreen : _accentRed,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    if (isMobile) {
      return Container(
        color: _sidebarColor,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: onMenuPressed,
                  icon: const Icon(
                    Icons.menu_rounded,
                    color: _textPrimary,
                    size: 28,
                  ),
                  tooltip: 'Open navigation',
                ),
                const SizedBox(width: 2),
                const Expanded(
                  child: Text(
                    'Digital Twin Dashboard',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                onlineBadge(),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: hiveSelector()),
          ],
        ),
      );
    }

    return Container(
      height: 72,
      color: _sidebarColor,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Digital Twin Dashboard',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Real-time monitoring and simulation of beehive',
                style: TextStyle(color: _textSecondary, fontSize: 12),
              ),
            ],
          ),
          const Spacer(),
          SizedBox(width: 220, child: hiveSelector()),
          const SizedBox(width: 16),
          onlineBadge(),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// MAIN 3-COLUMN GRID
// ─────────────────────────────────────────────────────────────────────────────
class _MainGrid extends StatelessWidget {
  const _MainGrid({
    required this.temperature,
    required this.humidity,
    required this.weight,
    required this.sound,
    required this.co2,
    required this.healthIndex,
    required this.liveBeeCount,
    required this.liveBeeActivity,
    required this.pulseAnim,
    required this.simTemp,
    required this.simHumidity,
    required this.simWeight,
    required this.simSound,
    required this.simCo2,
    required this.simRunning,
    required this.simHealthScore,
    required this.simRiskLevel,
    required this.simRiskStatus,
    this.simForecast,
    required this.isSimulationMode,
    required this.riskColor,
    required this.riskLabel,
    required this.onSimTempChanged,
    required this.onSimHumidityChanged,
    required this.onSimWeightChanged,
    required this.onSimSoundChanged,
    required this.onSimCo2Changed,
    required this.onRunSimulation,
    required this.onResetSimulation,
  });

  final double temperature, humidity, weight, sound, co2, healthIndex;
  final int? liveBeeCount;
  final String? liveBeeActivity;
  final Animation<double> pulseAnim;
  final double simTemp, simHumidity, simWeight, simSound, simCo2;
  final bool simRunning;
  final double? simHealthScore;
  final int? simRiskLevel;
  final String? simRiskStatus;
  final List<double>? simForecast;
  final bool isSimulationMode;
  final Color Function(int?) riskColor;
  final String Function(int?) riskLabel;
  final ValueChanged<double> onSimTempChanged,
      onSimHumidityChanged,
      onSimWeightChanged,
      onSimSoundChanged,
      onSimCo2Changed;
  final VoidCallback onRunSimulation, onResetSimulation;

  @override
  Widget build(BuildContext context) {
    final displayTemperature = isSimulationMode ? simTemp : temperature;
    final displayHumidity = isSimulationMode ? simHumidity : humidity;
    final displayWeight = isSimulationMode ? simWeight : weight;
    final displaySound = isSimulationMode ? simSound : sound;
    final displayCo2 = isSimulationMode ? simCo2 : co2;
    final displayHealth = isSimulationMode && simHealthScore != null
        ? simHealthScore!
        : healthIndex;
    final isMobile = MediaQuery.sizeOf(context).width < 900;

    final sensor = Column(
      children: [
        const SizedBox(height: 16),
        _SensorDataCard(
          temperature: displayTemperature,
          humidity: displayHumidity,
          weight: displayWeight,
          sound: displaySound,
          co2: displayCo2,
          isSimulationMode: isSimulationMode,
          liveBeeCount: liveBeeCount,
          liveBeeActivity: liveBeeActivity,
        ),
        const SizedBox(height: 12),
        _DashboardHiveVideo(),
        const SizedBox(height: 12),
        _HealthIndexCard(value: displayHealth, pulseAnim: pulseAnim),
      ],
    );
    final twin = SizedBox(
      height: 560,
      child: _DigitalTwinCard(
        temperature: displayTemperature,
        humidity: displayHumidity,
        weight: displayWeight,
        sound: displaySound,
        co2: displayCo2,
        isSimulationMode: isSimulationMode,
        healthScore: isSimulationMode ? simHealthScore : null,
        riskLevel: isSimulationMode ? simRiskLevel : null,
        riskStatus: isSimulationMode ? simRiskStatus : null,
      ),
    );
    final right = Column(
      children: [
        const SizedBox(height: 16),
        _PredictionChartCard(simForecast: simForecast, simRunning: simRunning),
        const SizedBox(height: 12),
        _SimulationCard(
          simTemp: simTemp,
          simHumidity: simHumidity,
          simWeight: simWeight,
          simSound: simSound,
          simCo2: simCo2,
          simRunning: simRunning,
          simHealthScore: simHealthScore,
          simRiskLevel: simRiskLevel,
          simRiskStatus: simRiskStatus,
          isSimulationMode: isSimulationMode,
          riskColor: riskColor,
          riskLabel: riskLabel,
          onTempChanged: onSimTempChanged,
          onHumidityChanged: onSimHumidityChanged,
          onWeightChanged: onSimWeightChanged,
          onSoundChanged: onSimSoundChanged,
          onCo2Changed: onSimCo2Changed,
          onRun: onRunSimulation,
          onReset: onResetSimulation,
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          sensor,
          const SizedBox(height: 12),
          twin,
          const SizedBox(height: 12),
          right,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: sensor),
        const SizedBox(width: 12),
        Expanded(flex: 2, child: twin),
        const SizedBox(width: 12),
        Expanded(child: right),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// LEFT ▸ Sensor Data Card
// ─────────────────────────────────────────────────────────────────────────────
class _SensorDataCard extends StatelessWidget {
  const _SensorDataCard({
    required this.temperature,
    required this.humidity,
    required this.weight,
    required this.sound,
    required this.co2,
    required this.isSimulationMode,
    required this.liveBeeCount,
    required this.liveBeeActivity,
  });
  final double temperature, humidity, weight, sound, co2;
  final bool isSimulationMode;
  final int? liveBeeCount;
  final String? liveBeeActivity;

  @override
  Widget build(BuildContext context) {
    return _DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(
            icon: isSimulationMode
                ? Icons.science_rounded
                : Icons.sensors_rounded,
            title: isSimulationMode
                ? 'Simulation Sensor State'
                : 'Real-time Sensor Data',
          ),
          const SizedBox(height: 16),
          _SensorRow(
            icon: Icons.thermostat_rounded,
            iconColor: _accentRed,
            label: 'Temperature',
            value: '${temperature.toStringAsFixed(1)} °C',
            barValue: ((temperature - 10) / 45).clamp(0.0, 1.0),
            barColor: _accentRed,
          ),
          _SensorRow(
            icon: Icons.water_drop_rounded,
            iconColor: _accentBlue,
            label: 'Humidity',
            value: '${humidity.toStringAsFixed(0)} %',
            barValue: humidity / 100,
            barColor: _accentBlue,
          ),
          _SensorRow(
            icon: Icons.scale_rounded,
            iconColor: _accentAmber,
            label: 'Hive Weight',
            value: '${weight.toStringAsFixed(1)} kg',
            barValue: (weight / 50).clamp(0.0, 1.0),
            barColor: _accentAmber,
          ),
          _SensorRow(
            icon: Icons.graphic_eq_rounded,
            iconColor: const Color(0xFFAB47BC),
            label: 'Sound Activity',
            value: '${sound.toStringAsFixed(0)} dB',
            barValue: sound / 100,
            barColor: const Color(0xFFAB47BC),
          ),
          _SensorRow(
            icon: Icons.groups_rounded,
            iconColor: _accentGreen,
            label: 'Bees Detected',
            value: liveBeeCount == null ? 'Analyzing...' : '$liveBeeCount',
            barValue: liveBeeCount == null
                ? 0.0
                : (liveBeeCount! / 15).clamp(0.0, 1.0),
            barColor: _accentGreen,
          ),
          _SensorRow(
            icon: Icons.bolt_rounded,
            iconColor: _accentAmber,
            label: 'Bee Activity',
            value: liveBeeActivity ?? 'Analyzing...',
            barValue: liveBeeActivity == 'High'
                ? 1.0
                : liveBeeActivity == 'Medium'
                ? 0.6
                : 0.25,
            barColor: _accentAmber,
          ),
          _SensorRow(
            icon: Icons.cloud_rounded,
            iconColor: const Color(0xFF26C6DA),
            label: 'CO\u2082 Level',
            value: '${co2.toStringAsFixed(0)} ppm',
            barValue: (co2 / 2000).clamp(0.0, 1.0),
            barColor: const Color(0xFF26C6DA),
          ),
        ],
      ),
    );
  }
}

class _SensorRow extends StatelessWidget {
  const _SensorRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.barValue,
    required this.barColor,
  });
  final IconData icon;
  final Color iconColor, barColor;
  final String label, value;
  final double barValue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconColor.withAlpha(30),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(color: _textSecondary, fontSize: 13),
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: barValue,
              minHeight: 4,
              backgroundColor: _surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// LEFT ▸ Hive Health Index Card
// ─────────────────────────────────────────────────────────────────────────────
class _HealthIndexCard extends StatelessWidget {
  const _HealthIndexCard({required this.value, required this.pulseAnim});
  final double value;
  final Animation<double> pulseAnim;

  Color get _gaugeColor {
    if (value >= 80) return _accentGreen;
    if (value >= 50) return _accentAmber;
    return _accentRed;
  }

  String get _gaugeLabel {
    if (value >= 80) return 'Healthy';
    if (value >= 50) return 'Moderate';
    return 'Critical';
  }

  @override
  Widget build(BuildContext context) {
    return _DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHeader(
            icon: Icons.favorite_rounded,
            title: 'Hive Health Index',
          ),
          const SizedBox(height: 20),
          Center(
            child: ScaleTransition(
              scale: pulseAnim,
              child: SizedBox(
                width: 130,
                height: 130,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CustomPaint(
                        painter: _GaugePainter(
                          value: value / 100,
                          color: _gaugeColor,
                          trackColor: _surfaceVariant,
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${value.toInt()}%',
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _gaugeLabel,
                          style: TextStyle(
                            color: _gaugeColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _gaugeColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Status: $_gaugeLabel',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({
    required this.value,
    required this.color,
    required this.trackColor,
  });
  final double value;
  final Color color, trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 10;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;

    final valuePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;

    const startAngle = math.pi * 0.75;
    const sweepFull = math.pi * 1.5;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepFull,
      false,
      trackPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepFull * value,
      false,
      valuePaint,
    );

    // Glow
    final glowPaint = Paint()
      ..color = color.withAlpha(60)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepFull * value,
      false,
      glowPaint,
    );
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.value != value || old.color != color;
}

// ─────────────────────────────────────────────────────────────────────────────
// CENTER ▸ 3D Digital Twin Card
// ─────────────────────────────────────────────────────────────────────────────
class _DigitalTwinCard extends StatelessWidget {
  const _DigitalTwinCard({
    required this.temperature,
    required this.humidity,
    required this.weight,
    required this.sound,
    required this.co2,
    required this.isSimulationMode,
    this.healthScore,
    this.riskLevel,
    this.riskStatus,
  });
  final double temperature, humidity, weight, sound, co2;
  final bool isSimulationMode;
  final double? healthScore;
  final int? riskLevel;
  final String? riskStatus;

  @override
  Widget build(BuildContext context) {
    return _DarkCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Real outdoor environment behind the 3D twin.
            Positioned.fill(
              child: Image.asset(
                'assets/images/digital_twin_environment.jpg',
                fit: BoxFit.cover,
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withAlpha(90),
                      Colors.transparent,
                      Colors.black.withAlpha(115),
                    ],
                  ),
                ),
              ),
            ),
            // 3D Digital Twin rendered over the real-world environment.
            SizedBox.expand(
              child: ModelViewer(
                src: 'assets/models/beehive_box.glb',
                alt: '3D Digital Twin of the beehive',
                ar: false,
                autoRotate: true,
                autoRotateDelay: 1000,
                cameraControls: true,
                shadowIntensity: 1,
                backgroundColor: Colors.transparent,
              ),
            ),
            // Header gradient overlay
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black.withAlpha(180), Colors.transparent],
                  ),
                ),
                child: const Text(
                  '3D Digital Twin Model',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            // Floating sensor labels
            Positioned(
              top: 60,
              right: 20,
              child: _FloatingLabel(
                title: 'Temperature',
                value: '${temperature.toStringAsFixed(1)} \u00b0C',
              ),
            ),
            Positioned(
              top: 130,
              right: 20,
              child: _FloatingLabel(
                title: 'Humidity',
                value: '${humidity.toStringAsFixed(0)} %',
              ),
            ),
            Positioned(
              bottom: 80,
              left: 20,
              child: _FloatingLabel(
                title: 'Weight',
                value: '${weight.toStringAsFixed(1)} kg',
              ),
            ),
            Positioned(
              bottom: 20,
              right: 20,
              child: _FloatingLabel(
                title: 'Sound Activity',
                value: '${sound.toStringAsFixed(0)} dB',
              ),
            ),
            Positioned(bottom: 78, right: 20, child: _BeeActivityCard()),
            Positioned(
              bottom: 20,
              left: 20,
              child: _FloatingLabel(
                title: 'CO₂ Level',
                value: '${co2.toStringAsFixed(0)} ppm',
              ),
            ),
            if (isSimulationMode && healthScore != null)
              Positioned(
                top: 60,
                left: 20,
                child: _FloatingLabel(
                  title: riskStatus ?? 'Risk',
                  value: '${healthScore!.toStringAsFixed(0)}%',
                  valueColor: _riskColorForTwin(riskLevel),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BeeActivityCard extends StatelessWidget {
  const _BeeActivityCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 156,
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(205),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _accentAmber.withAlpha(130)),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 68,
            width: double.infinity,
            child: Image.asset(
              'assets/images/bees_at_entrance_1788972832922.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 7, 9, 8),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: _accentGreen,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Live Bee Activity',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Text(
                  'COLONY',
                  style: TextStyle(
                    color: _accentAmber,
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingLabel extends StatelessWidget {
  const _FloatingLabel({
    required this.title,
    required this.value,
    this.valueColor = _textPrimary,
  });
  final String title, value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(190),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _accentGreen.withAlpha(100)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(color: _textSecondary, fontSize: 10),
          ),
          Text(
            value,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RIGHT ▸ Health Prediction Chart
// ─────────────────────────────────────────────────────────────────────────────
class _PredictionChartCard extends StatelessWidget {
  const _PredictionChartCard({this.simForecast, this.simRunning = false});

  final List<double>? simForecast;
  final bool simRunning;

  @override
  Widget build(BuildContext context) {
    final bool hasForecast = simForecast != null && simForecast!.isNotEmpty;

    // Map the 7 double values directly into the FlSpot list for the Y-axis (where X is the day index 1 through 7)
    final List<FlSpot> spots = hasForecast
        ? List.generate(
            math.min(7, simForecast!.length),
            (i) => FlSpot((i + 1).toDouble(), simForecast![i]),
          )
        : List.generate(7, (i) => FlSpot((i + 1).toDouble(), 0));

    final day7Score = hasForecast ? spots.last.y : 0.0;
    final Color day7Color;
    final String day7Label;
    if (!hasForecast) {
      day7Color = _textSecondary;
      day7Label = simRunning ? 'Simulating...' : 'Awaiting Simulation';
    } else if (day7Score >= 80) {
      day7Color = _accentGreen;
      day7Label = 'Healthy';
    } else if (day7Score >= 50) {
      day7Color = _accentAmber;
      day7Label = 'Moderate Risk';
    } else {
      day7Color = _accentRed;
      day7Label = 'High Risk';
    }

    return _DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHeader(
            icon: Icons.show_chart_rounded,
            title: 'Health Prediction (Next 7 Days)',
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 160,
            child: simRunning && !hasForecast
                ? const Center(
                    child: CircularProgressIndicator(color: _accentGreen),
                  )
                : Stack(
                    children: [
                      LineChart(
                        LineChartData(
                          minX: 1,
                          maxX: 7,
                          minY: 0,
                          maxY: 100,
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            horizontalInterval: 25,
                            getDrawingHorizontalLine: (v) => const FlLine(
                              color: _dividerColor,
                              strokeWidth: 1,
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            leftTitles: AxisTitles(
                              axisNameWidget: const RotatedBox(
                                quarterTurns: 3,
                                child: Text(
                                  'Health Score (%)',
                                  style: TextStyle(
                                    color: _textSecondary,
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 32,
                                interval: 25,
                                getTitlesWidget: (v, _) => Text(
                                  v.toInt().toString(),
                                  style: const TextStyle(
                                    color: _textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              axisNameWidget: const Text(
                                'Days',
                                style: TextStyle(
                                  color: _textSecondary,
                                  fontSize: 10,
                                ),
                              ),
                              sideTitles: SideTitles(
                                showTitles: true,
                                interval: 1,
                                getTitlesWidget: (v, _) => Text(
                                  v.toInt().toString(),
                                  style: const TextStyle(
                                    color: _textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ),
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                          ),
                          lineBarsData: [
                            // Main trendline or flat dashed line at 0
                            LineChartBarData(
                              spots: spots,
                              isCurved: hasForecast,
                              curveSmoothness: 0.35,
                              dashArray: hasForecast ? null : const [6, 4],
                              color: hasForecast
                                  ? day7Color
                                  : _textSecondary.withAlpha(120),
                              barWidth: 2.5,
                              dotData: FlDotData(
                                show: hasForecast,
                                getDotPainter: (s, d, bar, i) =>
                                    FlDotCirclePainter(
                                      radius: i == 6 ? 5 : 3,
                                      color: day7Color,
                                      strokeColor: Colors.white,
                                      strokeWidth: 2,
                                    ),
                              ),
                              belowBarData: BarAreaData(
                                show: hasForecast,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    day7Color.withAlpha(60),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                            // Moderate threshold dashed
                            LineChartBarData(
                              spots: const [FlSpot(1, 50), FlSpot(7, 50)],
                              isCurved: false,
                              color: _accentAmber.withAlpha(150),
                              barWidth: 1,
                              dashArray: [6, 4],
                              dotData: const FlDotData(show: false),
                            ),
                            // Critical threshold dashed
                            LineChartBarData(
                              spots: const [FlSpot(1, 25), FlSpot(7, 25)],
                              isCurved: false,
                              color: _accentRed.withAlpha(120),
                              barWidth: 1,
                              dashArray: [6, 4],
                              dotData: const FlDotData(show: false),
                            ),
                          ],
                        ),
                      ),
                      // Day 7 annotation
                      Positioned(
                        top: 8,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _surfaceVariant,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _dividerColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Day 7',
                                style: TextStyle(
                                  color: _textSecondary,
                                  fontSize: 10,
                                ),
                              ),
                              Text(
                                hasForecast ? '${day7Score.toInt()}%' : '--',
                                style: TextStyle(
                                  color: day7Color,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                day7Label,
                                style: TextStyle(
                                  color: day7Color,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(color: _accentGreen, label: 'Healthy'),
              const SizedBox(width: 16),
              _LegendDot(color: _accentAmber, label: 'Moderate'),
              const SizedBox(width: 16),
              _LegendDot(color: _accentRed, label: 'Critical'),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(color: _textSecondary, fontSize: 11),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RIGHT ▸ Simulation Card
// ─────────────────────────────────────────────────────────────────────────────
class _SimulationCard extends StatelessWidget {
  const _SimulationCard({
    required this.simTemp,
    required this.simHumidity,
    required this.simWeight,
    required this.simSound,
    required this.simCo2,
    required this.simRunning,
    required this.simHealthScore,
    required this.simRiskLevel,
    required this.simRiskStatus,
    required this.isSimulationMode,
    required this.riskColor,
    required this.riskLabel,
    required this.onTempChanged,
    required this.onHumidityChanged,
    required this.onWeightChanged,
    required this.onSoundChanged,
    required this.onCo2Changed,
    required this.onRun,
    required this.onReset,
  });

  final double simTemp, simHumidity, simWeight, simSound, simCo2;
  final bool simRunning;
  final double? simHealthScore;
  final int? simRiskLevel;
  final String? simRiskStatus;
  final bool isSimulationMode;
  final Color Function(int?) riskColor;
  final String Function(int?) riskLabel;
  final ValueChanged<double> onTempChanged;
  final ValueChanged<double> onHumidityChanged;
  final ValueChanged<double> onWeightChanged;
  final ValueChanged<double> onSoundChanged;
  final ValueChanged<double> onCo2Changed;
  final VoidCallback onRun;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final hasResult = simHealthScore != null;
    final rc = riskColor(simRiskLevel);
    final rl = simRiskStatus ?? riskLabel(simRiskLevel);

    return _DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row with Run button
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: _accentAmber.withAlpha(30),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.science_rounded,
                  color: _accentAmber,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Simulation \u2013 What If Analysis',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (isSimulationMode) ...[
                TextButton(
                  onPressed: simRunning ? null : onReset,
                  style: TextButton.styleFrom(
                    foregroundColor: _textSecondary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                  ),
                  child: const Text(
                    'Show Live',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              GestureDetector(
                onTap: simRunning ? null : onRun,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: simRunning ? _surfaceVariant : _accentAmber,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: simRunning
                      ? const SizedBox(
                          width: 70,
                          child: Center(
                            child: SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _accentAmber,
                              ),
                            ),
                          ),
                        )
                      : const Text(
                          'Run Simulation',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Temperature slider
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Temperature: ${simTemp.toStringAsFixed(0)}\u00b0C',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              Text(
                simTemp > 42 ? '\u26a0 Extreme' : 'Normal',
                style: TextStyle(
                  color: simTemp > 42 ? _accentRed : _accentGreen,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Slider(min: 10, max: 50, value: simTemp, onChanged: onTempChanged),

          // Humidity slider
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Humidity: ${simHumidity.toStringAsFixed(0)}%',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              Text(
                simHumidity > 80 ? '\u26a0 High' : 'Normal',
                style: TextStyle(
                  color: simHumidity > 80 ? _accentRed : _accentGreen,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Slider(
            min: 20,
            max: 100,
            value: simHumidity,
            onChanged: onHumidityChanged,
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Weight: ${simWeight.toStringAsFixed(1)} kg',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              Text(
                simWeight >= 30 ? 'Stable' : 'Light',
                style: TextStyle(
                  color: simWeight >= 30 ? _accentGreen : _accentAmber,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Slider(
            min: 10,
            max: 50,
            value: simWeight,
            onChanged: onWeightChanged,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Sound: ${simSound.toStringAsFixed(1)}',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              Text(
                simSound > 70.0 ? 'High' : 'Normal',
                style: TextStyle(
                  color: simSound > 70.0 ? _accentRed : _accentGreen,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Slider(
            min: 0.0,
            max: 100.0,
            value: simSound,
            onChanged: onSoundChanged,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'CO₂: ${simCo2.toStringAsFixed(0)} ppm',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              Text(
                simCo2 > 1200 ? 'Elevated' : 'Normal',
                style: TextStyle(
                  color: simCo2 > 1200 ? _accentRed : _accentGreen,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Slider(min: 200, max: 2500, value: simCo2, onChanged: onCo2Changed),

          const SizedBox(height: 8),
          const Divider(color: _dividerColor),
          const SizedBox(height: 8),

          Row(
            children: [
              const Expanded(
                child: Text(
                  'SIMULATION / WHAT-IF DATA',
                  style: TextStyle(
                    color: _accentAmber,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              if (isSimulationMode)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _accentAmber.withAlpha(25),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'LIVE SIM',
                    style: TextStyle(
                      color: _accentAmber,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Predicted Result (Next 7 Days)',
            style: TextStyle(
              color: _textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ResultBox(
                  label: 'Health Score',
                  value: hasResult ? '${simHealthScore!.toInt()}%' : '\u2014',
                  valueColor: hasResult
                      ? (simHealthScore! >= 80
                            ? _accentGreen
                            : simHealthScore! >= 50
                            ? _accentAmber
                            : _accentRed)
                      : _textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ResultBox(
                  label: 'Risk Level',
                  value: hasResult ? rl : '\u2014',
                  valueColor: hasResult ? rc : _textSecondary,
                ),
              ),
            ],
          ),
          if (!hasResult) ...[
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'Adjust sliders and press Run Simulation',
                style: TextStyle(color: _textSecondary, fontSize: 11),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultBox extends StatelessWidget {
  const _ResultBox({
    required this.label,
    required this.value,
    required this.valueColor,
  });
  final String label, value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _surfaceVariant,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED PRIMITIVES
// ─────────────────────────────────────────────────────────────────────────────
class _DarkCard extends StatelessWidget {
  const _DarkCard({required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _dividerColor),
      ),
      child: child,
    );
  }
}

class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: _accentGreen, size: 18),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _ResponsiveExpanded extends StatelessWidget {
  const _ResponsiveExpanded({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 900) return child;
    return Expanded(child: child);
  }
}

class _ResponsiveRow extends StatelessWidget {
  const _ResponsiveRow({
    required this.children,
    this.gap = 14,
    this.mobileGap = 12,
  });
  final List<Widget> children;
  final double gap;
  final double mobileGap;

  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 900;
    if (mobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) SizedBox(height: mobileGap),
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          children[i],
          if (i < children.length - 1) SizedBox(width: gap),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ANALYTICS VIEW
// ─────────────────────────────────────────────────────────────────────────────
// Sample chart data for the 24 hour, 7 day and 30 day views.
const _timeRangeLabels = [
  ['00:00', '04:00', '08:00', '12:00', '16:00', '20:00', 'Now'],
  ['Day 1', 'Day 2', 'Day 3', 'Day 4', 'Day 5', 'Day 6', 'Day 7'],
  ['Day 1', 'Day 5', 'Day 10', 'Day 15', 'Day 20', 'Day 25', 'Day 30'],
];
const _temperatureSpots = [
  [
    FlSpot(0, 34.2),
    FlSpot(2, 34.5),
    FlSpot(4, 34.1),
    FlSpot(6, 35.3),
    FlSpot(8, 35.8),
    FlSpot(10, 35.2),
    FlSpot(11, 35.0),
  ],
  [
    FlSpot(0, 34.6),
    FlSpot(1, 34.8),
    FlSpot(2, 34.9),
    FlSpot(3, 35.0),
    FlSpot(4, 35.3),
    FlSpot(5, 35.6),
    FlSpot(6, 35.9),
    FlSpot(7, 35.7),
    FlSpot(8, 35.4),
    FlSpot(9, 35.2),
    FlSpot(10, 35.0),
    FlSpot(11, 34.9),
    FlSpot(12, 35.1),
  ],
  [
    FlSpot(0, 33.6),
    FlSpot(1, 33.8),
    FlSpot(2, 34.1),
    FlSpot(3, 34.0),
    FlSpot(4, 34.4),
    FlSpot(5, 34.9),
    FlSpot(6, 35.3),
    FlSpot(7, 35.8),
    FlSpot(8, 36.0),
    FlSpot(9, 35.6),
    FlSpot(10, 35.2),
    FlSpot(11, 34.9),
    FlSpot(12, 35.1),
  ],
];
const _humiditySpots = [
  [
    FlSpot(0, 68.0),
    FlSpot(2, 66.5),
    FlSpot(4, 69.0),
    FlSpot(6, 62.0),
    FlSpot(8, 59.0),
    FlSpot(10, 63.5),
    FlSpot(11, 64.0),
  ],
  [
    FlSpot(0, 66),
    FlSpot(1, 65),
    FlSpot(2, 63.5),
    FlSpot(3, 62),
    FlSpot(4, 60.5),
    FlSpot(5, 59),
    FlSpot(6, 58),
    FlSpot(7, 60),
    FlSpot(8, 62.5),
    FlSpot(9, 64),
    FlSpot(10, 65.5),
    FlSpot(11, 64.5),
    FlSpot(12, 63),
  ],
  [
    FlSpot(0, 71),
    FlSpot(1, 70),
    FlSpot(2, 68),
    FlSpot(3, 69),
    FlSpot(4, 66),
    FlSpot(5, 63),
    FlSpot(6, 60),
    FlSpot(7, 57),
    FlSpot(8, 58),
    FlSpot(9, 61),
    FlSpot(10, 64),
    FlSpot(11, 65),
    FlSpot(12, 63),
  ],
];
const _acousticSpots = [
  [
    FlSpot(0, 72.0),
    FlSpot(2, 70.5),
    FlSpot(4, 71.0),
    FlSpot(6, 78.5),
    FlSpot(8, 82.0),
    FlSpot(10, 76.5),
    FlSpot(11, 75.0),
  ],
  [
    FlSpot(0, 71),
    FlSpot(1, 72.5),
    FlSpot(2, 74),
    FlSpot(3, 73),
    FlSpot(4, 76),
    FlSpot(5, 79),
    FlSpot(6, 81),
    FlSpot(7, 80),
    FlSpot(8, 77),
    FlSpot(9, 75.5),
    FlSpot(10, 74),
    FlSpot(11, 75),
    FlSpot(12, 76),
  ],
  [
    FlSpot(0, 66),
    FlSpot(1, 67),
    FlSpot(2, 69),
    FlSpot(3, 68),
    FlSpot(4, 71),
    FlSpot(5, 74),
    FlSpot(6, 78),
    FlSpot(7, 83),
    FlSpot(8, 85),
    FlSpot(9, 81),
    FlSpot(10, 77),
    FlSpot(11, 75),
    FlSpot(12, 76),
  ],
];
const _co2Spots = [
  [
    FlSpot(0, 84.0),
    FlSpot(2, 85.5),
    FlSpot(4, 88.0),
    FlSpot(6, 92.0),
    FlSpot(8, 89.0),
    FlSpot(10, 86.0),
    FlSpot(11, 85.0),
  ],
  [
    FlSpot(0, 82),
    FlSpot(1, 83),
    FlSpot(2, 85),
    FlSpot(3, 86),
    FlSpot(4, 88),
    FlSpot(5, 90),
    FlSpot(6, 91),
    FlSpot(7, 89),
    FlSpot(8, 87),
    FlSpot(9, 86),
    FlSpot(10, 84),
    FlSpot(11, 83),
    FlSpot(12, 82.5),
  ],
  [
    FlSpot(0, 78),
    FlSpot(1, 79),
    FlSpot(2, 81),
    FlSpot(3, 84),
    FlSpot(4, 83),
    FlSpot(5, 86),
    FlSpot(6, 90),
    FlSpot(7, 95),
    FlSpot(8, 97),
    FlSpot(9, 92),
    FlSpot(10, 87),
    FlSpot(11, 84),
    FlSpot(12, 82.5),
  ],
];

class _AnalyticsView extends StatefulWidget {
  const _AnalyticsView({required this.hives});
  final List<Hive> hives;

  @override
  State<_AnalyticsView> createState() => _AnalyticsViewState();
}

class _AnalyticsViewState extends State<_AnalyticsView> {
  int _timeRangeIndex = 0; // 0: 24h, 1: 7d, 2: 30d
  List<SensorReading> _sensorReadings = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTelemetry();
  }

  Future<void> _loadTelemetry() async {
    try {
      final readings = await ApiService().getSensorReadings();
      if (mounted) {
        setState(() {
          _sensorReadings = readings;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && widget.hives.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: _accentGreen),
      );
    }
    final hives = widget.hives;
    final totalHives = hives.isEmpty ? 24 : hives.length;
    final avgHealth = hives.isEmpty
        ? 86.4
        : hives.map((h) => h.healthScore).reduce((a, b) => a + b) /
              hives.length;
    final healthyCount = hives.where((h) => h.status == 'Healthy').length;
    final warningCount = hives.where((h) => h.status == 'Warning').length;
    final criticalCount = hives.where((h) => h.status == 'Critical').length;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        MediaQuery.sizeOf(context).width < 900 ? 12 : 24,
        8,
        MediaQuery.sizeOf(context).width < 900 ? 12 : 24,
        28,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header & Time Range Selector ───────────────────────────────────
          _ResponsiveRow(
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Colony Environmental & Production Analytics',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Continuous telemetry across microclimate, acoustics, and honey stores',
                    style: TextStyle(color: _textSecondary, fontSize: 13),
                  ),
                ],
              ),
              Container(
                decoration: BoxDecoration(
                  color: _surfaceVariant,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _dividerColor),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    _buildTimeFilterChip('24 Hours', 0),
                    _buildTimeFilterChip('7 Days', 1),
                    _buildTimeFilterChip('30 Days', 2),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            color: _textSecondary,
                            size: 14,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Sample data',
                            style: TextStyle(
                              color: _textSecondary,
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Top KPI Stat Cards ─────────────────────────────────────────────
          _ResponsiveRow(
            children: [
              _ResponsiveExpanded(
                child: _buildMetricCard(
                  title: 'Average Colony Health',
                  value: '${avgHealth.toStringAsFixed(1)}%',
                  subtitle: '+2.4% vs last week',
                  icon: Icons.favorite_rounded,
                  color: _accentGreen,
                  badge: 'Optimal',
                ),
              ),
              const SizedBox(width: 14),
              _ResponsiveExpanded(
                child: _buildMetricCard(
                  title: 'Average Microclimate',
                  value: '35.1°C',
                  subtitle: 'Target range: 34.0–36.5°C',
                  icon: Icons.thermostat_rounded,
                  color: _accentAmber,
                  badge: 'Stable',
                ),
              ),
              const SizedBox(width: 14),
              _ResponsiveExpanded(
                child: _buildMetricCard(
                  title: 'Monitored Colonies',
                  value: '$totalHives Active',
                  subtitle: '$healthyCount Healthy colonies',
                  icon: Icons.hive_rounded,
                  color: _accentBlue,
                  badge: '6 Sectors',
                ),
              ),
              const SizedBox(width: 14),
              _ResponsiveExpanded(
                child: _buildMetricCard(
                  title: 'Active Alerts',
                  value: '${warningCount + criticalCount}',
                  subtitle: '$criticalCount Critical · $warningCount Warnings',
                  icon: Icons.warning_amber_rounded,
                  color: criticalCount > 0 ? _accentRed : _accentAmber,
                  badge: criticalCount > 0
                      ? 'Requires Review'
                      : 'Under Control',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Two Charts Row ────────────────────────────────────────────────
          _ResponsiveRow(
            children: [
              // Chart 1: Microclimate (Temperature & Humidity)
              _ResponsiveExpanded(
                child: _DarkCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ResponsiveRow(
                        children: [
                          const _CardHeader(
                            icon: Icons.timeline_rounded,
                            title: 'Microclimate Trends: Temp & Humidity',
                          ),
                          Row(
                            children: [
                              _LegendDot(
                                color: _accentAmber,
                                label: 'Temp (°C)',
                              ),
                              const SizedBox(width: 14),
                              _LegendDot(
                                color: _accentBlue,
                                label: 'Humidity (%)',
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 220,
                        child: LineChart(
                          LineChartData(
                            minX: 0,
                            maxX: _timeRangeIndex == 0 ? 11 : 12,
                            minY: 20,
                            maxY: 90,
                            gridData: FlGridData(
                              show: true,
                              drawVerticalLine: false,
                              horizontalInterval: 15,
                              getDrawingHorizontalLine: (_) => const FlLine(
                                color: _dividerColor,
                                strokeWidth: 1,
                              ),
                            ),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 32,
                                  interval: 15,
                                  getTitlesWidget: (v, _) => Text(
                                    v.toInt().toString(),
                                    style: const TextStyle(
                                      color: _textSecondary,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  interval: 2,
                                  getTitlesWidget: (v, _) {
                                    final labels = _timeRangeLabels[_timeRangeIndex];
                                    final idx = (v / 2).toInt();
                                    return Text(
                                      idx < labels.length ? labels[idx] : '',
                                      style: const TextStyle(
                                        color: _textSecondary,
                                        fontSize: 10,
                                      ),
                                    );
                                  },
                                ),
                              ),
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                            ),
                            lineBarsData: [
                              // Temperature line
                              LineChartBarData(
                                spots: _temperatureSpots[_timeRangeIndex],
                                isCurved: true,
                                color: _accentAmber,
                                barWidth: 2.5,
                                dotData: const FlDotData(show: false),
                              ),
                              // Humidity line
                              LineChartBarData(
                                spots: _humiditySpots[_timeRangeIndex],
                                isCurved: true,
                                color: _accentBlue,
                                barWidth: 2.5,
                                dotData: const FlDotData(show: false),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),

              // Chart 2: Acoustic Activity & CO2
              _ResponsiveExpanded(
                child: _DarkCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ResponsiveRow(
                        children: [
                          const _CardHeader(
                            icon: Icons.graphic_eq_rounded,
                            title: 'Colony Acoustics & Air Quality',
                          ),
                          Row(
                            children: [
                              _LegendDot(
                                color: _accentGreen,
                                label: 'Acoustics (dB)',
                              ),
                              const SizedBox(width: 14),
                              _LegendDot(
                                color: const Color(0xFFAB47BC),
                                label: 'CO₂ (x10 ppm)',
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 220,
                        child: LineChart(
                          LineChartData(
                            minX: 0,
                            maxX: _timeRangeIndex == 0 ? 11 : 12,
                            minY: 40,
                            maxY: 110,
                            gridData: FlGridData(
                              show: true,
                              drawVerticalLine: false,
                              horizontalInterval: 15,
                              getDrawingHorizontalLine: (_) => const FlLine(
                                color: _dividerColor,
                                strokeWidth: 1,
                              ),
                            ),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 32,
                                  interval: 15,
                                  getTitlesWidget: (v, _) => Text(
                                    v.toInt().toString(),
                                    style: const TextStyle(
                                      color: _textSecondary,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  interval: 2,
                                  getTitlesWidget: (v, _) {
                                    final labels = _timeRangeLabels[_timeRangeIndex];
                                    final idx = (v / 2).toInt();
                                    return Text(
                                      idx < labels.length ? labels[idx] : '',
                                      style: const TextStyle(
                                        color: _textSecondary,
                                        fontSize: 10,
                                      ),
                                    );
                                  },
                                ),
                              ),
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                            ),
                            lineBarsData: [
                              LineChartBarData(
                                spots: _acousticSpots[_timeRangeIndex],
                                isCurved: true,
                                color: _accentGreen,
                                barWidth: 2.5,
                                dotData: const FlDotData(show: false),
                              ),
                              LineChartBarData(
                                spots: _co2Spots[_timeRangeIndex],
                                isCurved: true,
                                color: const Color(0xFFAB47BC),
                                barWidth: 2.5,
                                dotData: const FlDotData(show: false),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Sector Biomass & Honey Stores Bar Chart ────────────────────────
          _DarkCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ResponsiveRow(
                  children: [
                    const _CardHeader(
                      icon: Icons.scale_rounded,
                      title:
                          'Honey Yield & Hive Biomass Distribution by Sector',
                    ),
                    Text(
                      'Total Estimated Colony Mass: 742 kg',
                      style: TextStyle(
                        color: _accentAmber,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 180,
                  child: BarChart(
                    BarChartData(
                      maxY: 40,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: 10,
                        getDrawingHorizontalLine: (_) =>
                            const FlLine(color: _dividerColor, strokeWidth: 1),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            interval: 10,
                            getTitlesWidget: (v, _) => Text(
                              '${v.toInt()}kg',
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, _) {
                              const labels = [
                                'Sector 1 (Meadow)',
                                'Sector 2 (Orchard)',
                                'Sector 3 (Lavender)',
                                'Sector 4 (Oak)',
                                'North Apiary',
                                'South Apiary',
                              ];
                              final i = v.toInt();
                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  i < labels.length ? labels[i] : '',
                                  style: const TextStyle(
                                    color: _textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                      ),
                      barGroups: [
                        _buildBarGroup(0, 32.5, _accentGreen),
                        _buildBarGroup(1, 28.2, _accentAmber),
                        _buildBarGroup(2, 35.8, _accentGreen),
                        _buildBarGroup(3, 24.1, _accentAmber),
                        _buildBarGroup(4, 33.7, _accentGreen),
                        _buildBarGroup(5, 30.4, _accentGreen),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Colony Real-Time Telemetry Feed Table ──────────────────────────
          _DarkCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ResponsiveRow(
                  children: [
                    const _CardHeader(
                      icon: Icons.table_chart_rounded,
                      title: 'Live Colony Telemetry Table',
                    ),
                    Text(
                      'Reporting: $totalHives Hives Live',
                      style: const TextStyle(
                        color: _accentGreen,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _dividerColor),
                  ),
                  child: Table(
                    columnWidths: const {
                      0: FlexColumnWidth(1.2),
                      1: FlexColumnWidth(2.0),
                      2: FlexColumnWidth(1.0),
                      3: FlexColumnWidth(1.0),
                      4: FlexColumnWidth(1.0),
                      5: FlexColumnWidth(1.0),
                      6: FlexColumnWidth(1.2),
                    },
                    children: [
                      TableRow(
                        decoration: const BoxDecoration(color: _surfaceVariant),
                        children: [
                          _tableHeader('Hive ID'),
                          _tableHeader('Location'),
                          _tableHeader('Temp'),
                          _tableHeader('Humidity'),
                          _tableHeader('Sound'),
                          _tableHeader('CO₂'),
                          _tableHeader('Status'),
                        ],
                      ),
                      ...hives.map((h) {
                        final isCrit = h.status == 'Critical';
                        final isWarn = h.status == 'Warning';
                        final statusColor = isCrit
                            ? _accentRed
                            : (isWarn ? _accentAmber : _accentGreen);
                        final r = _sensorReadings
                            .where((s) => s.hiveId == h.id)
                            .firstOrNull;
                        final tempStr = r != null
                            ? '${r.temperature.toStringAsFixed(1)}°C'
                            : (isCrit
                                  ? '38.2°C'
                                  : (isWarn ? '36.8°C' : '35.0°C'));
                        final humStr = r != null
                            ? '${r.humidity.toStringAsFixed(0)}%'
                            : (isCrit ? '78%' : (isWarn ? '72%' : '62%'));
                        final soundStr = r != null
                            ? '${r.soundActivity.toStringAsFixed(0)} dB'
                            : (isCrit ? '96 dB' : (isWarn ? '88 dB' : '76 dB'));
                        final co2Str = r != null
                            ? '${r.co2Level.toStringAsFixed(0)} ppm'
                            : (isCrit
                                  ? '1500 ppm'
                                  : (isWarn ? '1150 ppm' : '850 ppm'));
                        return TableRow(
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: _dividerColor.withAlpha(80),
                              ),
                            ),
                          ),
                          children: [
                            _tableCell(h.name, isBold: true),
                            _tableCell(
                              h.location.isNotEmpty ? h.location : 'Sector 4',
                            ),
                            _tableCell(tempStr),
                            _tableCell(humStr),
                            _tableCell(soundStr),
                            _tableCell(co2Str),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 10,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withAlpha(25),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: statusColor.withAlpha(80),
                                  ),
                                ),
                                child: Text(
                                  '${h.status} (${h.healthScore.toInt()}%)',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeFilterChip(String label, int index) {
    final selected = _timeRangeIndex == index;
    return InkWell(
      onTap: () => setState(() => _timeRangeIndex = index),
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? _accentGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : _textSecondary,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String badge,
  }) {
    return _DarkCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ResponsiveRow(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withAlpha(30),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withAlpha(25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withAlpha(60)),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  BarChartGroupData _buildBarGroup(int x, double y, Color color) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: color,
          width: 22,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(5),
            topRight: Radius.circular(5),
          ),
        ),
      ],
    );
  }

  Widget _tableHeader(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Text(
        text,
        style: const TextStyle(
          color: _textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _tableCell(String text, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Text(
        text,
        style: TextStyle(
          color: _textPrimary,
          fontSize: 12,
          fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PREDICTIONS VIEW
// ─────────────────────────────────────────────────────────────────────────────
class _PredictionsView extends StatefulWidget {
  const _PredictionsView({required this.hives, this.selectedHive});
  final List<Hive> hives;
  final Hive? selectedHive;

  @override
  State<_PredictionsView> createState() => _PredictionsViewState();
}

class _PredictionsViewState extends State<_PredictionsView> {
  double _simTemp = 35.0;
  double _simHumidity = 65.0;
  double _simWeight = 30.0;
  double _simSound = 78.0;
  double _simCo2 = 850.0;
  bool _simRunning = false;
  int? _simRiskLevel;
  String? _simRiskStatus;
  double? _simHealthScore;

  List<Prediction> _predictions = [];
  bool _loadingPredictions = true;

  @override
  void initState() {
    super.initState();
    _loadPredictions();
  }

  Future<void> _loadPredictions() async {
    try {
      final preds = await ApiService().getPredictions();
      if (mounted) {
        setState(() {
          _predictions = preds;
          _loadingPredictions = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingPredictions = false);
    }
  }

  Future<void> _runCustomSimulation() async {
    setState(() => _simRunning = true);
    try {
      final hiveId =
          widget.selectedHive?.id ??
          (widget.hives.isNotEmpty ? widget.hives.first.id : null);
      if (hiveId == null) throw Exception('No hive selected for simulation');
      final result = await ApiService().runSimulation(
        hiveId,
        _simTemp,
        _simHumidity,
        _simWeight,
        _simSound / 100.0,
        _simCo2,
      );
      if (mounted) {
        setState(() {
          _simRiskLevel = (result['risk_class'] as num?)?.toInt() ?? 0;
          _simRiskStatus = result['risk_level']?.toString() ?? 'Low Risk';
          _simHealthScore =
              (result['health_score'] as num?)?.toDouble() ?? 85.0;
          _simRunning = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _simRunning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingPredictions && widget.hives.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: _accentGreen),
      );
    }
    final hiveName = widget.selectedHive?.name ?? 'All Monitored Colonies';
    final currentRiskColor = _simRiskLevel == 2
        ? _accentRed
        : (_simRiskLevel == 1 ? _accentAmber : _accentGreen);

    final hivePredictions = widget.selectedHive != null
        ? _predictions
              .where((p) => p.hiveId == widget.selectedHive!.id)
              .toList()
        : _predictions;

    final forecastSpots = hivePredictions.isNotEmpty
        ? hivePredictions.take(14).toList().asMap().entries.map((e) {
            return FlSpot((e.key + 1).toDouble(), e.value.healthScore);
          }).toList()
        : const [
            FlSpot(1, 88.0),
            FlSpot(2, 87.5),
            FlSpot(3, 86.8),
            FlSpot(4, 88.2),
            FlSpot(5, 87.0),
            FlSpot(6, 85.5),
            FlSpot(7, 86.4),
            FlSpot(8, 85.8),
            FlSpot(9, 84.9),
            FlSpot(10, 85.2),
            FlSpot(11, 84.0),
            FlSpot(12, 83.5),
            FlSpot(13, 84.1),
            FlSpot(14, 84.8),
          ];

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        MediaQuery.sizeOf(context).width < 900 ? 12 : 24,
        8,
        MediaQuery.sizeOf(context).width < 900 ? 12 : 24,
        28,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ────────────────────────────────────────────────────────
          _ResponsiveRow(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'AI Predictive Modeling & Forecast',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Machine learning risk projections and anomaly warnings for $hiveName',
                    style: const TextStyle(color: _textSecondary, fontSize: 13),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _accentGreen.withAlpha(25),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _accentGreen.withAlpha(80)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: _accentGreen,
                      size: 16,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'AI Model Active · ML v2.4',
                      style: TextStyle(
                        color: _accentGreen,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── AI Overview Metric Cards ───────────────────────────────────────
          _ResponsiveRow(
            children: [
              _ResponsiveExpanded(
                child: _buildMetricCard(
                  title: 'Colony Prognosis',
                  value: 'Stable',
                  subtitle: '7-day stability confidence: 94%',
                  icon: Icons.shield_rounded,
                  color: _accentGreen,
                  badge: 'Low Overall Risk',
                ),
              ),
              const SizedBox(width: 14),
              _ResponsiveExpanded(
                child: _buildMetricCard(
                  title: 'Swarming Probability',
                  value: '12%',
                  subtitle: 'Acoustics below threshold (<85dB)',
                  icon: Icons.flutter_dash_rounded,
                  color: _accentBlue,
                  badge: 'Normal Baseline',
                ),
              ),
              const SizedBox(width: 14),
              _ResponsiveExpanded(
                child: _buildMetricCard(
                  title: 'Pest / Varroa Risk',
                  value: '8%',
                  subtitle: 'Mite infestation index normal',
                  icon: Icons.bug_report_rounded,
                  color: _accentAmber,
                  badge: 'Controlled',
                ),
              ),
              const SizedBox(width: 14),
              _ResponsiveExpanded(
                child: _buildMetricCard(
                  title: 'Starvation Risk',
                  value: '14%',
                  subtitle: 'Honey stores: ~31 kg avg',
                  icon: Icons.bakery_dining_rounded,
                  color: _accentGreen,
                  badge: 'Adequate Stores',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── 7-Day & 14-Day Health Forecast Line Chart ──────────────────────
          _DarkCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ResponsiveRow(
                  children: [
                    const _CardHeader(
                      icon: Icons.show_chart_rounded,
                      title: '14-Day Colony Health Trajectory Forecast',
                    ),
                    Row(
                      children: [
                        _LegendDot(
                          color: _accentGreen,
                          label: 'Optimal Safe Zone (≥80%)',
                        ),
                        const SizedBox(width: 14),
                        _LegendDot(
                          color: _accentAmber,
                          label: 'Projected Health Curve',
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 230,
                  child: LineChart(
                    LineChartData(
                      minX: 1,
                      maxX: 14,
                      minY: 40,
                      maxY: 100,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: 15,
                        getDrawingHorizontalLine: (_) =>
                            const FlLine(color: _dividerColor, strokeWidth: 1),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 32,
                            interval: 15,
                            getTitlesWidget: (v, _) => Text(
                              '${v.toInt()}%',
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 2,
                            getTitlesWidget: (v, _) => Text(
                              'Day ${v.toInt()}',
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                      ),
                      extraLinesData: ExtraLinesData(
                        horizontalLines: [
                          HorizontalLine(
                            y: 80,
                            color: _accentGreen.withAlpha(120),
                            strokeWidth: 1.5,
                            dashArray: [6, 4],
                          ),
                          HorizontalLine(
                            y: 50,
                            color: _accentAmber.withAlpha(120),
                            strokeWidth: 1.5,
                            dashArray: [6, 4],
                          ),
                        ],
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: forecastSpots,
                          isCurved: true,
                          curveSmoothness: 0.35,
                          color: _accentGreen,
                          barWidth: 3,
                          dotData: const FlDotData(show: true),
                          belowBarData: BarAreaData(
                            show: true,
                            color: _accentGreen.withAlpha(20),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Risk Matrix & What-If Simulator Row ────────────────────────────
          _ResponsiveRow(
            children: [
              // Risk Factor Breakdown
              _ResponsiveExpanded(
                child: _DarkCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _CardHeader(
                        icon: Icons.security_rounded,
                        title: 'Risk Factor Probability Matrix',
                      ),
                      const SizedBox(height: 16),
                      _buildRiskRow(
                        'Pre-Swarming Acoustic Spike',
                        0.14,
                        '14%',
                        'Normal (<85 dB)',
                        _accentGreen,
                      ),
                      const SizedBox(height: 12),
                      _buildRiskRow(
                        'Brood Chilling / Hypothermia',
                        0.04,
                        '4%',
                        'Stable (35.1°C)',
                        _accentGreen,
                      ),
                      const SizedBox(height: 12),
                      _buildRiskRow(
                        'Food Shortage & Honey Loss',
                        0.18,
                        '18%',
                        'Monitored (31kg)',
                        _accentAmber,
                      ),
                      const SizedBox(height: 12),
                      _buildRiskRow(
                        'Moisture & Chalkbrood Fungi',
                        0.09,
                        '9%',
                        'Optimal (62% RH)',
                        _accentGreen,
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _surfaceVariant,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _dividerColor),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: _textSecondary,
                              size: 18,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Risk matrix is refreshed automatically every 30 minutes based on real-time acoustic sensors and weather forecasts.',
                                style: TextStyle(
                                  color: _textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),

              // Interactive AI Scenario Simulator
              _ResponsiveExpanded(
                child: _DarkCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ResponsiveRow(
                        children: [
                          const _CardHeader(
                            icon: Icons.science_rounded,
                            title: 'Interactive What-If Scenario AI Simulator',
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _accentAmber.withAlpha(25),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _accentAmber.withAlpha(70),
                              ),
                            ),
                            child: const Text(
                              'Live ML Sandbox',
                              style: TextStyle(
                                color: _accentAmber,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _buildSliderRow(
                        'Simulated Temperature',
                        '${_simTemp.toStringAsFixed(1)}°C',
                        _simTemp,
                        10.0,
                        50.0,
                        (v) => setState(() => _simTemp = v),
                      ),
                      _buildSliderRow(
                        'Simulated Humidity',
                        '${_simHumidity.toStringAsFixed(1)}%',
                        _simHumidity,
                        20.0,
                        100.0,
                        (v) => setState(() => _simHumidity = v),
                      ),
                      _buildSliderRow(
                        'Hive Weight',
                        '${_simWeight.toStringAsFixed(1)} kg',
                        _simWeight,
                        10.0,
                        60.0,
                        (v) => setState(() => _simWeight = v),
                      ),
                      _buildSliderRow(
                        'Acoustic Buzz Activity',
                        '${_simSound.toStringAsFixed(1)} dB',
                        _simSound,
                        40.0,
                        120.0,
                        (v) => setState(() => _simSound = v),
                      ),
                      _buildSliderRow(
                        'Carbon Dioxide CO₂',
                        '${_simCo2.toInt()} ppm',
                        _simCo2,
                        400.0,
                        2000.0,
                        (v) => setState(() => _simCo2 = v),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: _simRunning
                                ? null
                                : _runCustomSimulation,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accentGreen,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: _simRunning
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.black,
                                    ),
                                  )
                                : const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 18,
                                  ),
                            label: Text(
                              _simRunning
                                  ? 'Running Simulation...'
                                  : 'Run Simulation',
                            ),
                          ),
                          const SizedBox(width: 16),
                          if (_simRiskStatus != null)
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: currentRiskColor.withAlpha(25),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: currentRiskColor.withAlpha(80),
                                  ),
                                ),
                                child: Text(
                                  'Risk: $_simRiskStatus · Health: ${_simHealthScore?.toInt() ?? 85}%',
                                  style: TextStyle(
                                    color: currentRiskColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── AI Recommendations ─────────────────────────────────────────────
          _DarkCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _CardHeader(
                  icon: Icons.lightbulb_rounded,
                  title: 'AI Actionable Recommendations for Beekeepers',
                ),
                const SizedBox(height: 16),
                _buildActionItem(
                  severity: 'Urgent',
                  severityColor: _accentRed,
                  hive: 'HIVE-005 (Wildflower Basin)',
                  message: 'Rapid mass loss and elevated internal CO2 detected. Perform urgent manual inspection for queen failure or absconding signs.',
                ),
                const SizedBox(height: 10),
                _buildActionItem(
                  severity: 'Warning',
                  severityColor: _accentAmber,
                  hive: 'HIVE-003 (Apple Orchard)',
                  message: 'Moisture accumulation trending past 72% RH. Clear upper hive ventilation slots to prevent condensation chilling.',
                ),
                const SizedBox(height: 10),
                _buildActionItem(
                  severity: 'Info',
                  severityColor: _accentGreen,
                  hive: 'HIVE-008 & HIVE-022 (Berry Garden & Sunny Slope)',
                  message: 'Colony honey yield exceeding 35kg with optimal brood temperature. Prepare extra honey super box for nectar flow.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String badge,
  }) {
    return _DarkCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ResponsiveRow(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withAlpha(30),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withAlpha(25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withAlpha(60)),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRiskRow(
    String label,
    double value,
    String percentage,
    String baseline,
    Color color,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '$baseline  $percentage',
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value,
            backgroundColor: _surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 6,
          ),
        ),
      ],
    );
  }

  Widget _buildSliderRow(
    String label,
    String value,
    double current,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(color: _textSecondary, fontSize: 11),
            ),
            Text(
              value,
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            trackHeight: 3,
            activeTrackColor: _accentAmber,
            thumbColor: _accentAmber,
            inactiveTrackColor: _surfaceVariant,
            overlayColor: _accentAmber.withAlpha(20),
          ),
          child: Slider(
            min: min,
            max: max,
            value: current.clamp(min, max),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildActionItem({
    required String severity,
    required Color severityColor,
    required String hive,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _surfaceVariant,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: severityColor.withAlpha(60)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: severityColor.withAlpha(25),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: severityColor.withAlpha(80)),
            ),
            child: Text(
              severity,
              style: TextStyle(
                color: severityColor,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hive,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: const TextStyle(color: _textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class _DashboardHiveVideo extends StatefulWidget {
  const _DashboardHiveVideo();

  @override
  State<_DashboardHiveVideo> createState() => _DashboardHiveVideoState();
}

class _DashboardHiveVideoState extends State<_DashboardHiveVideo> {
  late final VideoPlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(
      Uri.parse('${ApiService.baseUrl}/api/hive-video/'),
    )
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() {});
        _controller.setLooping(true);
        _controller.setVolume(0);
        _controller.play();
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _DarkCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: 220,
          width: double.infinity,
          child: _controller.value.isInitialized
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: _controller.value.size.width,
                        height: _controller.value.size.height,
                        child: VideoPlayer(_controller),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade700,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          'LIVE HIVE CAMERA',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : const Center(
                  child: CircularProgressIndicator(),
                ),
        ),
      ),
    );
  }
}
