import 'package:flutter/material.dart';

import '../models.dart';
import '../services/api_service.dart';
import '../services/ml_service.dart';
import '../theme.dart';
import '../widgets.dart';

Color getRiskColor(int? level) {
  switch (level) {
    case 0:
      return const Color(0xFF10B981); // Emerald
    case 1:
      return const Color(0xFFF59E0B); // Honey Amber
    case 2:
      return const Color(0xFFEF4444); // Coral Red
    default:
      return const Color(0xFF94A3B8); // Slate
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.onOpenHives});
  final VoidCallback onOpenHives;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int? riskLevel;
  String? riskStatus;
  double temperature = 35.0;
  double humidity = 45.5;

  // Create a Future variable to hold the network request
  late Future<List<Hive>> _hivesFuture;

  @override
  void initState() {
    super.initState();
    // Fetch the hives only once when the screen initializes
    _hivesFuture = ApiService().getHives();
  }

  Future<void> fetchPrediction() async {
    // Start with healthy baselines
    double simulatedWeight = 40.0;
    double simulatedSound = 0.5;
    double simulatedCo2 = 500.0;

    // Only simulate a starving/distressed hive if temperatures are TRULY extreme
    if (temperature < 15.0 || temperature > 42.0) {
      simulatedWeight = 15.0;
      simulatedSound = 0.9;
    }

    // Only spike CO2 if humidity is extremely high
    if (humidity > 80.0) {
      simulatedCo2 = 1800.0;
    }

    final sensorData = <String, double>{
      'temperature': temperature,
      'humidity': humidity,
      'weight': simulatedWeight,
      'sound': simulatedSound,
      'co2': simulatedCo2,
    };

    // ... try/catch block remains exactly the same

    try {
      final result = await MLService.getHiveRisk(sensorData);
      if (!mounted) return;
      setState(() {
        riskLevel = (result['risk_level'] as num?)?.toInt();
        riskStatus = result['status']?.toString();
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Prediction failed: $error')));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Hive>>(
    // Use the stored Future instead of calling the API directly
    future: _hivesFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return _ErrorState(message: 'Unable to load hives.');
      }
      return Scaffold(
        appBar: AppBar(
          title: const Text('BeeTwin'),
          actions: [
            IconButton(
              icon: const Icon(Icons.more_vert),
              tooltip: 'About Us',
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('About Us'),
                  content: const Text(
                    'BeeTwin helps beekeepers understand hive health with live sensor data and predictive insights.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        body: _DashboardContent(
          hives: snapshot.data ?? const [],
          onOpenHives: widget.onOpenHives,
          riskLevel: riskLevel,
          riskStatus: riskStatus,
          temperature: temperature,
          humidity: humidity,
          onFetchPrediction: fetchPrediction,
          onTemperatureChanged: (value) => setState(() => temperature = value),
          onHumidityChanged: (value) => setState(() => humidity = value),
        ),
      );
    },
  );
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.hives,
    required this.onOpenHives,
    required this.riskLevel,
    required this.riskStatus,
    required this.temperature,
    required this.humidity,
    required this.onFetchPrediction,
    required this.onTemperatureChanged,
    required this.onHumidityChanged,
  });
  final List<Hive> hives;
  final VoidCallback onOpenHives;
  final int? riskLevel;
  final String? riskStatus;
  final double temperature;
  final double humidity;
  final VoidCallback onFetchPrediction;
  final ValueChanged<double> onTemperatureChanged;
  final ValueChanged<double> onHumidityChanged;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Hero header banner ───────────────────────────────────────
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/header_bg.jpg',
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    errorBuilder: (context, error, stackTrace) => Image.network(
                      'https://images.unsplash.com/photo-1558642452-9d2a7deb7f62?q=80&w=800',
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      errorBuilder: (context, error, stackTrace) => Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF0F3E26), Color(0xFF165934)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.black.withAlpha(200),
                          Colors.black.withAlpha(90),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.6, 1.0],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Good morning,',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        'John Beekeeper',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Healthy hives. A brighter future. 🐝',
                        style: TextStyle(
                          color: Color(0xFFDDDDDD),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                const SectionTitle('Colony overview'),
                const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.65,
            children: [
              _KpiCard(
                label: 'Total hives',
                value: '${hives.length}',
                icon: Icons.hive_rounded,
                color: const Color(0xFF1B5E3F),
              ),
              _KpiCard(
                label: 'Healthy',
                value:
                    '${hives.where((hive) => hive.healthScore >= 80).length}',
                icon: Icons.check_circle_rounded,
                color: forest,
              ),
              _KpiCard(
                label: 'Warning',
                value:
                    '${hives.where((hive) => hive.healthScore >= 50 && hive.healthScore < 80).length}',
                icon: Icons.warning_amber_rounded,
                color: honey,
              ),
              _KpiCard(
                label: 'Critical',
                value: '${hives.where((hive) => hive.healthScore < 50).length}',
                icon: Icons.error_outline_rounded,
                color: const Color(0xFFEF4444),
              ),
            ],
          ),
          const SizedBox(height: 26),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  const SectionTitle('Overall health'),
                  const SizedBox(height: 22),
                  const HealthGauge(value: 82, size: 170),
                  const SizedBox(height: 16),
                  Text(
                    'Your colonies are tracking well today.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: getRiskColor(riskLevel).withAlpha(30),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('AI hive risk'),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Temperature'),
                        Text('${temperature.toStringAsFixed(1)}°C'),
                      ],
                    ),
                    Slider(
                      min: 10,
                      max: 50,
                      value: temperature,
                      activeColor: const Color(0xFF1B5E3F),
                      thumbColor: const Color(0xFF1B5E3F),
                      inactiveColor: const Color(0xFF1B5E3F).withValues(alpha: 0.2),
                      onChanged: onTemperatureChanged,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Humidity'),
                        Text('${humidity.toStringAsFixed(1)}%'),
                      ],
                    ),
                    Slider(
                      min: 20,
                      max: 100,
                      value: humidity,
                      activeColor: const Color(0xFF1B5E3F),
                      thumbColor: const Color(0xFF1B5E3F),
                      inactiveColor: const Color(0xFF1B5E3F).withValues(alpha: 0.2),
                      onChanged: onHumidityChanged,
                    ),
                    Text(
                      riskStatus == null
                          ? 'Run a prediction using sensor data'
                          : 'Risk level $riskLevel · $riskStatus',
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: onFetchPrediction,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1B5E3F),
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Run Simulation'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 26),
          SectionTitle(
            'Your hives',
            action: TextButton(
              onPressed: onOpenHives,
              child: const Text('View all'),
            ),
          ),
          const SizedBox(height: 12),
          ...hives
              .take(3)
              .map(
                (hive) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _MiniHive(hive: hive),
                ),
              ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(message, style: Theme.of(context).textTheme.bodyLarge),
    ),
  );
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
  final String label, value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withAlpha(30),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Icon(icon, color: color, size: 22),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: ink,
                    fontSize: 20,
                  ),
                ),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: slate,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _MiniHive extends StatelessWidget {
  const _MiniHive({required this.hive});
  final Hive hive;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFFE8F5E9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(
          child: Icon(Icons.hive_rounded, color: Color(0xFF1B5E3F), size: 24),
        ),
      ),
      title: Text(
        hive.name,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        hive.status,
        style: TextStyle(color: slate, fontWeight: FontWeight.w500),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: healthColor(hive.healthScore).withAlpha(30),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '${hive.healthScore.toInt()}%',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: healthColor(hive.healthScore),
            fontSize: 13,
          ),
        ),
      ),
    ),
  );
}
