import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/api_service.dart';
import '../theme.dart';

class PredictionScreen extends StatefulWidget {
  const PredictionScreen({
    super.key,
    this.hive,
    this.hiveId,
    this.predictions = const [],
  });

  final Hive? hive;
  final String? hiveId;
  final List<Prediction> predictions;

  @override
  State<PredictionScreen> createState() => _PredictionScreenState();
}

class _PredictionScreenState extends State<PredictionScreen> {
  final ApiService _apiService = ApiService();

  Hive? _currentHive;
  List<Hive> _allHives = [];
  List<Prediction> _history = [];
  SensorReading? _latestReading;
  List<Alert> _alerts = [];
  bool _loading = true;
  String? _error;

  // Simulation state
  double _simTemp = 34.0;
  double _simHumidity = 60.0;
  double _simWeight = 40.0;
  double _simSound = 350.0;
  double _simCO2 = 800.0;
  bool _simulating = false;
  List<double>? _simForecast;
  double? _simHealthScore;
  String? _simRiskStatus;

  @override
  void initState() {
    super.initState();
    _currentHive = widget.hive;
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // 1. Load all hives if not already loaded
      final hives = await _apiService.getHives();
      _allHives = hives;

      // 2. Determine target hive
      if (_currentHive == null) {
        if (widget.hiveId != null) {
          _currentHive = hives.firstWhere(
            (h) => h.id == widget.hiveId,
            orElse: () => hives.isNotEmpty ? hives.first : _currentHive!,
          );
        } else if (hives.isNotEmpty) {
          _currentHive = hives.first;
        }
      } else {
        // Refresh _currentHive with latest info from hives list
        final match = hives.where((h) => h.id == _currentHive!.id);
        if (match.isNotEmpty) {
          _currentHive = match.first;
        }
      }

      if (_currentHive == null) {
        setState(() {
          _loading = false;
          _error = 'No hive found to display predictions.';
        });
        return;
      }

      // 3. Load hive status with 7-day prediction history
      final status = await _apiService.getHiveStatus(_currentHive!.id);

      final rawHistory = (status['history'] as List? ?? [])
          .whereType<Map>()
          .map((item) => Prediction.fromJson(Map<String, dynamic>.from(item)))
          .where((p) => p.predictedDate != null)
          .toList();

      rawHistory.sort((a, b) {
        if (a.predictedDate == null || b.predictedDate == null) return 0;
        return a.predictedDate!.compareTo(b.predictedDate!);
      });

      if (status['latest_reading'] is Map) {
        _latestReading = SensorReading.fromJson(
          Map<String, dynamic>.from(status['latest_reading']),
        );
        _simTemp = _latestReading!.temperature;
        _simHumidity = _latestReading!.humidity;
        _simWeight = _latestReading!.weight;
        _simSound = _latestReading!.soundActivity;
        _simCO2 = _latestReading!.co2Level;
      }

      if (status['unread_alerts'] is List) {
        _alerts = (status['unread_alerts'] as List)
            .whereType<Map>()
            .map((item) => Alert.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }

      setState(() {
        _history = rawHistory.isNotEmpty ? rawHistory : widget.predictions;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (widget.predictions.isNotEmpty) {
          _history = widget.predictions;
          _loading = false;
        } else {
          _error = 'Failed to load predictions: $e';
          _loading = false;
        }
      });
    }
  }

  Future<void> _switchHive(Hive hive) async {
    if (_currentHive?.id == hive.id) return;
    setState(() {
      _currentHive = hive;
      _simForecast = null;
      _simHealthScore = null;
      _simRiskStatus = null;
    });
    await _loadData();
  }

  Future<void> _runSimulation() async {
    if (_currentHive == null) return;
    setState(() {
      _simulating = true;
    });

    try {
      final result = await _apiService.runSimulation(
        _currentHive!.id,
        _simTemp,
        _simHumidity,
        _simWeight,
        _simSound,
        _simCO2,
      );

      debugPrint('Simulation Response: $result');

      List<double>? forecast;
      if (result['forecast_7_days'] != null &&
          result['forecast_7_days'] is List) {
        forecast = (result['forecast_7_days'] as List)
            .map((e) => (e as num).toDouble())
            .toList();
      }

      final healthScore = (result['health_score'] as num?)?.toDouble() ??
          (result['risk_level'] == 'Low'
              ? 85.0
              : result['risk_level'] == 'Medium'
                  ? 65.0
                  : 45.0);

      final riskStatus = result['status']?.toString() ?? 'Moderate Risk';

      if (!mounted) return;
      setState(() {
        _simForecast = forecast;
        _simHealthScore = healthScore;
        _simRiskStatus = riskStatus;
        _simulating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _simulating = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Simulation error: $e')),
      );
    }
  }

  void _resetSimulation() {
    setState(() {
      _simForecast = null;
      _simHealthScore = null;
      _simRiskStatus = null;
      if (_latestReading != null) {
        _simTemp = _latestReading!.temperature;
        _simHumidity = _latestReading!.humidity;
        _simWeight = _latestReading!.weight;
        _simSound = _latestReading!.soundActivity;
        _simCO2 = _latestReading!.co2Level;
      }
    });
  }

  String _generateDynamicRecommendation({
    required String hiveName,
    required double score,
    required String riskLevel,
    required double avgScore,
  }) {
    // If active alerts exist for this hive
    if (_alerts.isNotEmpty) {
      final alertMsg = _alerts.first.message;
      return 'Attention for $hiveName: Active warning detected ($alertMsg). '
          'Colony health index projected at ${score.toStringAsFixed(0)}% ($riskLevel). '
          'Inspect brood nest, verify queen activity, and check environmental ventilation within 24 hours.';
    }

    if (score < 50 ||
        riskLevel.toLowerCase().contains('high') ||
        riskLevel.toLowerCase().contains('critical')) {
      return 'Urgent advisory for $hiveName: Health projection shows elevated risk (${score.toStringAsFixed(0)}% · $riskLevel). '
          'Potential thermal or acoustic imbalance detected. Inspect colony immediately for queen status, pest pressure, and ensure adequate hive ventilation.';
    } else if (score < 80 ||
        riskLevel.toLowerCase().contains('medium') ||
        riskLevel.toLowerCase().contains('moderate') ||
        riskLevel.toLowerCase().contains('warning')) {
      return 'Advisory for $hiveName: Colony metrics indicate moderate risk (${score.toStringAsFixed(0)}% · $riskLevel) '
          'with a 7-day average of ${avgScore.toStringAsFixed(0)}%. Monitor honey reserves, check entrance flight rates, and schedule follow-up inspection within 48 hours.';
    } else {
      return 'Optimal condition for $hiveName: Colony vitality is robust (${score.toStringAsFixed(0)}% · $riskLevel) '
          'with a 7-day average of ${avgScore.toStringAsFixed(0)}%. Sensor telemetry confirms stable temperature regulation and acoustic harmony. Maintain standard maintenance routine.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prediction & simulation'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh data',
            onPressed: _loadData,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline, size: 48, color: Colors.red),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _loadData,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    // 1. Determine active scores (simulated vs historical)
    final isSimulated = _simForecast != null && _simForecast!.isNotEmpty;
    final List<double> scores;
    if (isSimulated) {
      scores = _simForecast!;
    } else {
      scores = _history.map((p) => p.healthScore).toList();
    }

    final double avgScore = scores.isNotEmpty
        ? scores.reduce((a, b) => a + b) / scores.length
        : 75.0;

    // 2. Day 7 prediction data
    final double day7Score = scores.isNotEmpty ? scores.last : 70.0;
    final String day7Risk;
    if (isSimulated && _simRiskStatus != null) {
      day7Risk = _simRiskStatus!;
    } else if (_history.isNotEmpty && _history.last.riskLevel.isNotEmpty) {
      final raw = _history.last.riskLevel;
      day7Risk = raw.toLowerCase().contains('low')
          ? 'Low Risk'
          : raw.toLowerCase().contains('medium') ||
                  raw.toLowerCase().contains('mod')
              ? 'Moderate Risk'
              : 'High Risk';
    } else {
      day7Risk = day7Score >= 80
          ? 'Low Risk'
          : day7Score >= 50
              ? 'Moderate Risk'
              : 'High Risk';
    }

    // Colors & icon based on day 7 risk
    final Color riskBgColor;
    final Color riskTextColor;
    final IconData riskIcon;

    if (day7Score >= 80 || day7Risk.toLowerCase().contains('low')) {
      riskBgColor = const Color(0xFFE8F5E9);
      riskTextColor = const Color(0xFF1B5E20);
      riskIcon = Icons.trending_up_rounded;
    } else if (day7Score >= 50 ||
        day7Risk.toLowerCase().contains('mod') ||
        day7Risk.toLowerCase().contains('med')) {
      riskBgColor = const Color(0xFFFFF5D9);
      riskTextColor = const Color(0xFF9A6C0A);
      riskIcon = Icons.insights_rounded;
    } else {
      riskBgColor = const Color(0xFFFFEBEE);
      riskTextColor = const Color(0xFFC62828);
      riskIcon = Icons.warning_amber_rounded;
    }

    final hiveName = _currentHive?.name ?? 'Hive';

    final recommendationText = _generateDynamicRecommendation(
      hiveName: hiveName,
      score: day7Score,
      riskLevel: day7Risk,
      avgScore: avgScore,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        // Hive Selector Dropdown / Bar
        if (_allHives.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(
              children: [
                const Icon(Icons.hive, size: 20, color: forest),
                const SizedBox(width: 10),
                const Text(
                  'Selected Hive: ',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: _currentHive?.id,
                      items: _allHives.map((hive) {
                        return DropdownMenuItem<String>(
                          value: hive.id,
                          child: Text(
                            '${hive.name} (${hive.status})',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (selectedId) {
                        if (selectedId != null) {
                          final selected =
                              _allHives.firstWhere((h) => h.id == selectedId);
                          _switchHive(selected);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),

        Text(
          '7-day health forecast',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 5),
        Text(
          isSimulated
              ? 'Simulated projection for $hiveName based on what-if parameters'
              : 'A projection based on recent sensor patterns for $hiveName',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 18),

        // DIGITAL TWIN CHART CARD (Screenshot 2 Style)
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isSimulated
                          ? '7-day simulated forecast'
                          : '7-day health trend',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: forest.withAlpha(20),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Avg ${avgScore.toStringAsFixed(0)}%',
                        style: const TextStyle(
                          color: forest,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 225,
                  child: scores.isEmpty
                      ? Center(
                          child: Text(
                            'No forecast data available.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        )
                      : LineChart(
                          LineChartData(
                            minY: 0,
                            maxY: 100,
                            minX: 0,
                            maxX: (scores.length - 1).toDouble(),
                            lineTouchData: LineTouchData(
                              touchTooltipData: LineTouchTooltipData(
                                getTooltipItems: (touchedSpots) {
                                  return touchedSpots.map((spot) {
                                    final idx = spot.spotIndex;
                                    String label = 'Day ${idx + 1}';
                                    if (!isSimulated &&
                                        idx < _history.length &&
                                        _history[idx].predictedDate != null) {
                                      final dt = _history[idx].predictedDate!;
                                      label = '${dt.month}/${dt.day}';
                                    }
                                    return LineTooltipItem(
                                      '$label\n${spot.y.toStringAsFixed(1)}%',
                                      const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    );
                                  }).toList();
                                },
                              ),
                            ),
                            gridData: FlGridData(
                              show: true,
                              drawVerticalLine: false,
                              horizontalInterval: 25,
                              getDrawingHorizontalLine: (_) => FlLine(
                                color: Colors.black.withAlpha(18),
                                strokeWidth: 1,
                              ),
                            ),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 38,
                                  interval: 25,
                                  getTitlesWidget: (value, meta) =>
                                      SideTitleWidget(
                                    axisSide: meta.axisSide,
                                    child: Text(
                                      '${value.toInt()}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 26,
                                  interval: 1,
                                  getTitlesWidget: (value, meta) {
                                    final index = value.round();
                                    if (index < 0 || index >= scores.length) {
                                      return const SizedBox.shrink();
                                    }
                                    String text = 'Day ${index + 1}';
                                    if (!isSimulated &&
                                        index < _history.length &&
                                        _history[index].predictedDate != null) {
                                      final date =
                                          _history[index].predictedDate!;
                                      text = '${date.month}/${date.day}';
                                    }
                                    return SideTitleWidget(
                                      axisSide: meta.axisSide,
                                      child: Text(
                                        text,
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            lineBarsData: [
                              LineChartBarData(
                                spots: [
                                  for (var i = 0; i < scores.length; i++)
                                    FlSpot(i.toDouble(), scores[i]),
                                ],
                                isCurved: true,
                                color: forest,
                                barWidth: 3.5,
                                dotData: const FlDotData(show: true),
                                belowBarData: BarAreaData(
                                  show: true,
                                  color: forest.withAlpha(25),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // DAY 7 PREDICTION CARD (Dynamic)
        Card(
          color: riskBgColor,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Icon(
                  riskIcon,
                  color: riskTextColor,
                  size: 32,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Day 7 prediction',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          if (isSimulated) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: riskTextColor.withAlpha(30),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'SIMULATED',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: riskTextColor,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${day7Score.toStringAsFixed(0)}% · $day7Risk',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: riskTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // AI RECOMMENDATION CARD (Dynamic)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.psychology_outlined,
                      size: 20,
                      color: forest,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'AI recommendation',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  recommendationText,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        height: 1.45,
                      ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // WHAT-IF SIMULATION PANEL
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'What-If Scenario Simulation',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (isSimulated)
                      TextButton.icon(
                        onPressed: _resetSimulation,
                        icon: const Icon(Icons.restore_rounded, size: 16),
                        label: const Text('Reset',
                            style: TextStyle(fontSize: 12)),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Adjust ambient parameters to simulate future forecast changes for $hiveName:',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Temperature:'),
                    Text(
                      '${_simTemp.toStringAsFixed(1)} °C',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Slider(
                  value: _simTemp,
                  min: 15,
                  max: 45,
                  divisions: 60,
                  label: '${_simTemp.toStringAsFixed(1)} °C',
                  onChanged: (val) => setState(() => _simTemp = val),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Humidity:'),
                    Text(
                      '${_simHumidity.toStringAsFixed(1)} %',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Slider(
                  value: _simHumidity,
                  min: 20,
                  max: 100,
                  divisions: 80,
                  label: '${_simHumidity.toStringAsFixed(1)} %',
                  onChanged: (val) => setState(() => _simHumidity = val),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Weight:'),
                    Text(
                      '${_simWeight.toStringAsFixed(1)} kg',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Slider(
                  value: _simWeight.clamp(10.0, 100.0),
                  min: 10,
                  max: 100,
                  divisions: 90,
                  label: '${_simWeight.toStringAsFixed(1)} kg',
                  onChanged: (val) => setState(() => _simWeight = val),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Sound:'),
                    Text(
                      '${_simSound.toStringAsFixed(0)} Hz',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Slider(
                  value: _simSound.clamp(100.0, 800.0),
                  min: 100,
                  max: 800,
                  divisions: 70,
                  label: '${_simSound.toStringAsFixed(0)} Hz',
                  onChanged: (val) => setState(() => _simSound = val),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('CO₂:'),
                    Text(
                      '${_simCO2.toStringAsFixed(0)} ppm',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Slider(
                  value: _simCO2.clamp(300.0, 2500.0),
                  min: 300,
                  max: 2500,
                  divisions: 110,
                  label: '${_simCO2.toStringAsFixed(0)} ppm',
                  onChanged: (val) => setState(() => _simCO2 = val),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _simulating ? null : _runSimulation,
                    icon: _simulating
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      _simulating
                          ? 'Running ML Simulation...'
                          : 'Run Simulation Forecast',
                    ),
                  ),
                ),
                if (isSimulated && _simHealthScore != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: riskBgColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Simulated Baseline: ${_simHealthScore!.toStringAsFixed(0)}%  ·  $_simRiskStatus',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: riskTextColor,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
