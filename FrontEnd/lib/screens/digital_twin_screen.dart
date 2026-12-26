import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:video_player/video_player.dart';

import '../models.dart';
import '../services/api_service.dart';
import '../services/ml_service.dart';
import '../theme.dart';
import '../widgets.dart';

class DigitalTwinScreen extends StatefulWidget {
  const DigitalTwinScreen({super.key, required this.hive});
  final Hive hive;
  @override
  State<DigitalTwinScreen> createState() => _DigitalTwinScreenState();
}

class _DigitalTwinScreenState extends State<DigitalTwinScreen> {
  int mode = 0;

  double temperature = 34;
  double humidity = 65;
  double weight = 40;
  double sound = 0.5;
  double co2 = 500;

  bool backendLoading = true;
  String? backendError;

  bool simulationLoading = false;
  Map<String, dynamic>? simulationResult;
  String? simulationError;

  double simulatedHealth = 82;
  String riskStatus = 'Healthy';
  List<double>? _simForecast;
  late final VideoPlayerController _videoController;
  bool _videoReady = false;
  Timer? _beeAnalysisTimer;
  int? _liveBeeCount;
  String? _liveBeeActivity;
  bool _beeAnalysisLoading = false;

  @override
  void initState() {
    super.initState();
    simulatedHealth = widget.hive.healthScore;
    riskStatus = widget.hive.status;
    _videoController = VideoPlayerController.networkUrl(
      Uri.parse('${ApiService.baseUrl}/api/hive-video/'),
    )
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() => _videoReady = true);
        _videoController.setLooping(true);
        _videoController.play();
        _startBeeAnalysis();
      });
    _loadBackendStatus();
  }

  Future<void> _updateLiveBeeCount() async {
    if (!_videoReady || _beeAnalysisLoading) return;

    final position = _videoController.value.position;
    final duration = _videoController.value.duration;

    if (duration.inMilliseconds <= 0) return;

    _beeAnalysisLoading = true;

    try {
      final result = await ApiService().runVideoAnalysis(
        position.inMilliseconds / 1000.0,
      );

      if (!mounted) return;

      setState(() {
        _liveBeeCount = (result['total_bees'] as num?)?.toInt();
        _liveBeeActivity = result['activity_level']?.toString();
      });
    } catch (_) {
      // Keep the last successful live count visible if one request fails.
    } finally {
      _beeAnalysisLoading = false;
    }
  }

  void _startBeeAnalysis() {
    _beeAnalysisTimer?.cancel();

    _beeAnalysisTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _updateLiveBeeCount(),
    );

    _updateLiveBeeCount();
  }

  @override
  void dispose() {
    _videoController.dispose();
    super.dispose();
  }

  Future<void> _loadBackendStatus() async {
    try {
      final result = await ApiService().getHiveStatus(widget.hive.id);

      final reading = result['latest_reading'];
      final prediction = result['latest_prediction'];

      if (!mounted) return;

      setState(() {
        if (reading is Map) {
          temperature =
              (reading['temperature'] as num?)?.toDouble() ?? temperature;
          humidity =
              (reading['humidity'] as num?)?.toDouble() ?? humidity;
          weight =
              (reading['weight'] as num?)?.toDouble() ?? weight;
          sound =
              (reading['sound_activity'] as num?)?.toDouble() ?? sound;
          co2 =
              (reading['co2_level'] as num?)?.toDouble() ?? co2;
        }

        if (prediction is Map) {
          simulatedHealth =
              (prediction['health_score'] as num?)?.toDouble() ??
              simulatedHealth;
          riskStatus =
              prediction['risk_level']?.toString() ?? riskStatus;
        }

        backendLoading = false;
        backendError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        backendLoading = false;
        backendError = 'Unable to load hive data.';
      });
    }
  }

  Future<void> _runSimulation() async {
    double simulatedWeight = weight;
    double simulatedSound = sound;
    double simulatedCo2 = co2;

    if (temperature < 15.0 || temperature > 42.0) {
      simulatedWeight = 15.0;
      simulatedSound = 0.9;
    }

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

    setState(() {
      simulationLoading = true;
      simulationError = null;
    });

    try {
      final result = await MLService.runHiveSimulation(widget.hive.id, sensorData);

      final level = result['risk_level'] == 'Low' ? 0 : result['risk_level'] == 'Medium' ? 1 : 2;

      final healthScore =
          (result['health_score'] as num?)?.toDouble() ??
          switch (level) {
            0 => 85.0,
            1 => 65.0,
            _ => 35.0,
          };

      List<double>? forecast;

      if (result['forecast_7_days'] is List) {
        forecast = (result['forecast_7_days'] as List)
            .map((e) => (e as num).toDouble())
            .toList();
      }

      if (!mounted) return;

      setState(() {
        simulationResult = {
          ...result,
          'health_score': healthScore,
        };
        simulatedHealth = healthScore;
        riskStatus = result['status']?.toString() ?? 'Unknown risk';
        _simForecast = forecast;
        simulationLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        simulationError =
            'Simulation failed. Check the backend connection.';
        simulationLoading = false;
      });
    }
  }

  Future<void> fetchPrediction() => _runSimulation();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Digital twin'),
    ),
    body: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          children: [
            SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                label: Text('3D View'),
                icon: Icon(Icons.view_in_ar_outlined),
              ),
              ButtonSegment(
                value: 1,
                label: Text('Health Trend'),
                icon: Icon(Icons.show_chart),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (selected) =>
                setState(() => mode = selected.first),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: mode == 0 ? 422 : 360,
            child: mode == 0
                ? Column(
                    children: [
                      _LiveHiveVideo(
                        controller: _videoController,
                        ready: _videoReady,
                      ),
                      const SizedBox(height: 12),
                      _TwinModel(
                        hive: widget.hive,
                        health: simulatedHealth,
                      ),
                    ],
                  )
                : _HealthTrend(
                    hiveId: widget.hive.id,
                    simForecast: _simForecast,
                    simLoading: simulationLoading,
                  ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.black12),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.pest_control,
                    color: Colors.amber,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Live Bee Activity',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _liveBeeCount == null
                            ? 'Analyzing video...'
                            : '${_liveBeeCount!} bees detected',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_liveBeeActivity != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _liveBeeActivity!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _SimulationPanel(
            temperature: temperature,
            humidity: humidity,
            loading: simulationLoading,
            result: simulationResult,
            error: simulationError,
            onTemperatureChanged: (value) =>
                setState(() => temperature = value),
            onHumidityChanged: (value) =>
                setState(() => humidity = value),
            onRun: _runSimulation,
          ),
          const SizedBox(height: 18),
          HealthGauge(
            value: simulatedHealth,
            size: 142,
            color: healthColor(simulatedHealth),
            label: riskStatus.toUpperCase(),
          ),
          const SizedBox(height: 8),
            Text(
            '${widget.hive.name} · live health index',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          ],
        ),
      ),
    ),
  );
}

class _LiveHiveVideo extends StatelessWidget {
  const _LiveHiveVideo({
    required this.controller,
    required this.ready,
  });

  final VideoPlayerController controller;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 170,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: ready
          ? Stack(
              children: [
                Center(
                  child: AspectRatio(
                    aspectRatio: controller.value.aspectRatio,
                    child: VideoPlayer(controller),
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
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.circle,
                          color: Colors.white,
                          size: 8,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'LIVE HIVE CAMERA',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : const Center(
              child: CircularProgressIndicator(),
            ),
    );
  }
}

class _TwinModel extends StatelessWidget {
  const _TwinModel({
    required this.hive,
    required this.health,
  });

  final Hive hive;
  final double health;

  String get state {
    if (health >= 70) return 'Healthy';
    if (health >= 40) return 'Warning';
    return 'Critical';
  }

  Color get stateColor {
    if (health >= 70) return const Color(0xFF16A34A);
    if (health >= 40) return const Color(0xFFF59E0B);
    return const Color(0xFFDC2626);
  }

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    height: 240,
    decoration: BoxDecoration(
      color: Color.alphaBlend(
        stateColor.withAlpha(24),
        const Color(0xFFE7F1E5),
      ),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: stateColor.withAlpha(110),
        width: 2,
      ),
    ),
    child: Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: ModelViewer(
            src: 'assets/models/beehive_box.glb',
            alt: '${hive.name} 3D model',
            autoRotate: true,
            cameraControls: true,
            backgroundColor: const Color(0xFFE7F1E5),
          ),
        ),
        Positioned(
          top: 14,
          left: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: stateColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$state · ${health.toStringAsFixed(0)}%',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _SimulationPanel extends StatelessWidget {
  const _SimulationPanel({
    required this.temperature,
    required this.humidity,
    required this.loading,
    required this.result,
    required this.error,
    required this.onTemperatureChanged,
    required this.onHumidityChanged,
    required this.onRun,
  });

  final double temperature;
  final double humidity;
  final bool loading;
  final Map<String, dynamic>? result;
  final String? error;
  final ValueChanged<double> onTemperatureChanged;
  final ValueChanged<double> onHumidityChanged;
  final VoidCallback onRun;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What-If Analysis',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          _SliderField(
            label: 'Temperature',
            value: temperature,
            min: 10,
            max: 50,
            suffix: '°C',
            onChanged: onTemperatureChanged,
          ),
          _SliderField(
            label: 'Humidity',
            value: humidity,
            min: 20,
            max: 100,
            suffix: '%',
            onChanged: onHumidityChanged,
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: loading ? null : onRun,
              icon: loading
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.play_arrow_rounded),
              label: Text(loading ? 'Running simulation...' : 'Run Simulation'),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(error!, style: TextStyle(color: Colors.red.shade700)),
          ],
          if (result != null) ...[
            const SizedBox(height: 12),
            Text(
              'Simulated health: ${result!['health_score'] ?? '--'}%  ·  ${result!['risk_level'] ?? 'Unknown'} risk',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ],
      ),
    ),
  );
}

class _SliderField extends StatelessWidget {
  const _SliderField({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.suffix,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String suffix;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [Text(label), Text('${value.toStringAsFixed(0)}$suffix')],
      ),
      Slider(
        value: value,
        min: min,
        max: max,
        divisions: (max - min).round(),
        label: '${value.toStringAsFixed(0)}$suffix',
        onChanged: onChanged,
      ),
    ],
  );
}

class _HealthTrend extends StatelessWidget {
  const _HealthTrend({
    required this.hiveId,
    this.simForecast,
    this.simLoading = false,
  });
  final String hiveId;
  final List<double>? simForecast;
  final bool simLoading;

  @override
  Widget build(BuildContext context) {
    if (simLoading) {
      return const Card(
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (simForecast != null && simForecast!.isNotEmpty) {
      final scores = simForecast!;
      final average = scores.reduce((a, b) => a + b) / scores.length;
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '7-day simulated forecast',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    'Avg ${average.toStringAsFixed(0)}%',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Expanded(
                child: LineChart(
                  LineChartData(
                    minY: 0,
                    maxY: 100,
                    minX: 1,
                    maxX: 7,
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
                          getTitlesWidget: (value, meta) => SideTitleWidget(
                            axisSide: meta.axisSide,
                            child: Text(
                              '${value.toInt()}',
                              style: const TextStyle(fontSize: 10, color: Colors.black54),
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
                            final day = value.round();
                            if (day < 1 || day > scores.length) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              axisSide: meta.axisSide,
                              child: Text('Day $day'),
                            );
                          },
                        ),
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (var index = 0; index < scores.length; index++)
                            FlSpot((index + 1).toDouble(), scores[index]),
                        ],
                        isCurved: true,
                        color: forest,
                        barWidth: 3,
                        dotData: const FlDotData(show: true),
                        belowBarData: BarAreaData(
                          show: true,
                          color: forest.withAlpha(22),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return FutureBuilder<Map<String, dynamic>>(
      future: ApiService().getHiveStatus(hiveId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const _TrendMessage('Unable to load health trend.');
        }

        final history = (snapshot.data?['history'] as List? ?? [])
            .whereType<Map>()
            .map((item) => Prediction.fromJson(Map<String, dynamic>.from(item)))
            .where((prediction) => prediction.predictedDate != null)
            .toList();

        if (history.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '7-day health trend',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'Awaiting Simulation',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: LineChart(
                      LineChartData(
                        minY: 0,
                        maxY: 100,
                        minX: 1,
                        maxX: 7,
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
                              getTitlesWidget: (value, meta) => SideTitleWidget(
                                axisSide: meta.axisSide,
                                child: Text(
                                  '${value.toInt()}',
                                  style: const TextStyle(fontSize: 10, color: Colors.black54),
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
                                final day = value.round();
                                if (day < 1 || day > 7) {
                                  return const SizedBox.shrink();
                                }
                                return SideTitleWidget(
                                  axisSide: meta.axisSide,
                                  child: Text('Day $day'),
                                );
                              },
                            ),
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: [
                              for (var i = 1; i <= 7; i++)
                                FlSpot(i.toDouble(), 0),
                            ],
                            isCurved: false,
                            dashArray: [4, 4],
                            color: Colors.grey.shade400,
                            barWidth: 2,
                            dotData: const FlDotData(show: false),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final scores = history
            .map((prediction) => prediction.healthScore)
            .toList();
        final average =
            scores.reduce((left, right) => left + right) / scores.length;
        return Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '7-day health trend',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Avg ${average.toStringAsFixed(0)}%',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Expanded(
                  child: LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: 100,
                      minX: 0,
                      maxX: (history.length - 1).toDouble(),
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
                            getTitlesWidget: (value, meta) => SideTitleWidget(
                              axisSide: meta.axisSide,
                              child: Text(
                                '${value.toInt()}',
                                style: const TextStyle(fontSize: 10, color: Colors.black54),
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
                              if (index < 0 || index >= history.length) {
                                return const SizedBox.shrink();
                              }
                              final date = history[index].predictedDate!;
                              return SideTitleWidget(
                                axisSide: meta.axisSide,
                                child: Text('${date.month}/${date.day}'),
                              );
                            },
                          ),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: [
                            for (var index = 0; index < scores.length; index++)
                              FlSpot(index.toDouble(), scores[index]),
                          ],
                          isCurved: true,
                          color: forest,
                          barWidth: 3,
                          dotData: const FlDotData(show: true),
                          belowBarData: BarAreaData(
                            show: true,
                            color: forest.withAlpha(22),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TrendMessage extends StatelessWidget {
  const _TrendMessage(this.message);
  final String message;

  @override
  Widget build(BuildContext context) =>
      Card(child: Center(child: Text(message)));
}
