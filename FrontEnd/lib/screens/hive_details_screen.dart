import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../widgets.dart';
import 'digital_twin_screen.dart';
import 'prediction_screen.dart';

class HiveDetailsScreen extends StatelessWidget {
  const HiveDetailsScreen({super.key, required this.hive});
  final Hive hive;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 4,
    child: Scaffold(
      appBar: AppBar(
        title: Text(hive.name),
        actions: [
          IconButton(onPressed: () {}, icon: const Icon(Icons.more_horiz)),
        ],
      ),
      body: Column(
        children: [
          Container(
            height: 145,
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                colors: [Color(0xFF1B5E3F), Color(0xFF2E7D56)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x331B5E3F),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Stack(
              children: [
                const Positioned(
                  right: 20,
                  bottom: 10,
                  child: Icon(Icons.hive_rounded, size: 105, color: Color(0x33FFFFFF)),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        hive.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${hive.status} colony  ·  Last synced 2 min ago',
                        style: const TextStyle(
                          color: Color(0xFFE8F5E9),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          TabBar(
            indicatorColor: const Color(0xFF1B5E3F),
            indicatorWeight: 3,
            labelColor: const Color(0xFF1B5E3F),
            unselectedLabelColor: slate,
            labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
            tabs: const [
              Tab(text: 'Overview'),
              Tab(text: 'Sensors'),
              Tab(text: 'Activity'),
              Tab(text: 'Logs'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _Overview(hive: hive),
                _Sensors(hiveId: hive.id),
                _Activity(hiveId: hive.id),
                _Logs(hiveId: hive.id),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Overview extends StatelessWidget {
  const _Overview({required this.hive});
  final Hive hive;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      // ── Health gauge card ───────────────────────────────────────────
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              HealthGauge(value: hive.healthScore, size: 125),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Stable trend',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'All core sensors\nare reporting.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),

      // ── 2×2 Sensor telemetry grid ───────────────────────────────────
      FutureBuilder<Map<String, dynamic>>(
        future: ApiService().getHiveStatus(hive.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 190,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final readingJson = snapshot.data?['latest_reading'];
          final reading = (readingJson is Map)
              ? SensorReading.fromJson(
                  Map<String, dynamic>.from(readingJson),
                )
              : SensorReading(
                  temperature: 34.2,
                  humidity: 58.0,
                  weight: 42.6,
                  soundActivity: 65.0,
                  co2Level: 420.0,
                  timestamp: DateTime.now(),
                );
          return Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _SensorTile(
                      icon: Icons.thermostat_rounded,
                      label: 'Temperature',
                      value: '${reading.temperature.toStringAsFixed(1)}°C',
                      color: const Color(0xFFEA580C),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SensorTile(
                      icon: Icons.water_drop_rounded,
                      label: 'Humidity',
                      value: '${reading.humidity.toInt()}%',
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _SensorTile(
                      icon: Icons.monitor_weight_outlined,
                      label: 'Weight',
                      value: '${reading.weight.toStringAsFixed(1)} kg',
                      color: const Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SensorTile(
                      icon: Icons.graphic_eq_rounded,
                      label: 'Sound Activity',
                      value: reading.soundActivity >= 70 ? 'Active' : 'Normal',
                      color: const Color(0xFF16A34A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Full-width CO₂ row
              _SensorTile(
                icon: Icons.eco_rounded,
                label: 'CO₂',
                value: '${reading.co2Level.toInt()} ppm',
                color: const Color(0xFF059669),
                trailing: Icon(
                  Icons.show_chart_rounded,
                  color: const Color(0xFF059669).withAlpha(100),
                  size: 32,
                ),
              ),
            ],
          );
        },
      ),
      const SizedBox(height: 18),

      // ── Action buttons ──────────────────────────────────────────────
      FilledButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => DigitalTwinScreen(hive: hive)),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF1B5E3F),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: const Icon(Icons.view_in_ar_outlined),
        label: const Text('Open Digital Twin'),
      ),
      const SizedBox(height: 10),
      FilledButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PredictionScreen(hive: hive)),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF1B5E3F),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: const Icon(Icons.auto_graph_rounded),
        label: const Text('View predictions'),
      ),
    ],
  );
}

class _SensorTile extends StatelessWidget {
  const _SensorTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.trailing,
  });
  final IconData icon;
  final String label, value;
  final Color color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE2E8F0)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0A000000),
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withAlpha(22),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(child: Icon(icon, color: color, size: 22)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: slate,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class _Sensors extends StatelessWidget {
  const _Sensors({required this.hiveId});
  final String hiveId;
  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: ApiService().getHiveStatus(hiveId),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      final readingJson = snapshot.data?['latest_reading'];
      if (readingJson is! Map) {
        return const Center(child: Text('No sensor readings yet.'));
      }
      final reading = SensorReading.fromJson(
        Map<String, dynamic>.from(readingJson),
      );
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Live readings', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          _Metric(
            icon: Icons.thermostat,
            label: 'Temperature',
            value: '${reading.temperature}°C',
            note: 'Ideal range',
          ),
          _Metric(
            icon: Icons.water_drop_outlined,
            label: 'Humidity',
            value: '${reading.humidity.toInt()}%',
            note: 'Within range',
          ),
          _Metric(
            icon: Icons.monitor_weight_outlined,
            label: 'Weight',
            value: '${reading.weight} kg',
            note: 'Growing steadily',
          ),
          _Metric(
            icon: Icons.graphic_eq,
            label: 'Sound activity',
            value: '${reading.soundActivity.toInt()}%',
            note: 'Strong activity',
          ),
          _Metric(
            icon: Icons.air,
            label: 'CO2 level',
            value: '${reading.co2Level.toInt()} ppm',
            note: 'Normal',
          ),
        ],
      );
    },
  );
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.label,
    required this.value,
    required this.note,
  });
  final IconData icon;
  final String label, value, note;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFFE8F5E9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Icon(icon, color: const Color(0xFF1B5E3F), size: 22),
        ),
      ),
      title: Text(
        label,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      ),
      subtitle: Text(
        note,
        style: TextStyle(color: slate, fontSize: 13),
      ),
      trailing: Text(
        value,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
          color: ink,
        ),
      ),
    ),
  );
}

class _Activity extends StatefulWidget {
  const _Activity({required this.hiveId});
  final String hiveId;

  @override
  State<_Activity> createState() => _ActivityState();
}

class _ActivityState extends State<_Activity> {
  final ImagePicker _picker = ImagePicker();
  bool _loading = false;
  Uint8List? _pickedImageBytes;
  String? _pickedImageName;
  Uint8List? _annotatedImageBytes;
  int? _totalBees;
  int? _visibleBees;
  int? _occludedBees;
  String? _activityLevel;
  int? _entranceBees;
  String? _entranceActivity;

  Future<void> _pickAndInspectImage() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );

      if (pickedFile == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image selection was cancelled.'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }

      final bytes = await pickedFile.readAsBytes();
      final filename =
          pickedFile.name.isNotEmpty ? pickedFile.name : 'sample_hive.jpg';

      setState(() {
        _pickedImageBytes = bytes;
        _pickedImageName = filename;
        _annotatedImageBytes = null;
        _loading = true;
        _totalBees = null;
        _visibleBees = null;
        _occludedBees = null;
        _activityLevel = null;
        _entranceBees = null;
        _entranceActivity = null;
      });

      final result = await ApiService().runVisionInspection(
        bytes,
        filename: filename,
      );

      if (!mounted) return;

      // Extract Base64 annotated image if returned by the backend
      Uint8List? annotatedBytes;
      final rawAnnotated = result['annotated_image'] ??
          result['image_base64'] ??
          result['base64_image'] ??
          result['annotated_frame'];
      if (rawAnnotated is String && rawAnnotated.isNotEmpty) {
        try {
          final cleanBase64 = rawAnnotated.contains(',')
              ? rawAnnotated.split(',').last
              : rawAnnotated;
          annotatedBytes = base64Decode(cleanBase64.trim());
        } catch (_) {
          annotatedBytes = null;
        }
      }

      setState(() {
        _annotatedImageBytes = annotatedBytes;
        _totalBees = (result['total_bees'] as num?)?.toInt() ?? 0;
        _visibleBees = (result['visible_bees'] as num?)?.toInt() ?? 0;
        _occludedBees = (result['occluded_bees'] as num?)?.toInt() ?? 0;
        _activityLevel = result['activity_level']?.toString() ?? 'Unknown';
        _entranceBees = (result['entrance_bees'] as num?)?.toInt() ?? 0;
        _entranceActivity = result['entrance_activity']?.toString() ?? 'Unknown';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Vision inspection failed: $e'),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Color _activityColor(String? level) {
    switch (level?.toLowerCase()) {
      case 'high':
        return const Color(0xFFEF4444); // Vibrant Coral Red
      case 'medium':
        return const Color(0xFFF59E0B); // Vibrant Honey Amber
      case 'low':
        return const Color(0xFF10B981); // Vibrant Meadow Emerald
      default:
        return const Color(0xFF94A3B8); // Slate
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // 1. Image preview / upload placeholder
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: _annotatedImageBytes != null || _pickedImageBytes != null
                    ? Image.memory(
                        _annotatedImageBytes ?? _pickedImageBytes!,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        decoration: BoxDecoration(
                          color: mint.withAlpha(80),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: honey.withAlpha(100),
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x14000000),
                                      blurRadius: 10,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.add_photo_alternate_rounded,
                                  size: 28,
                                  color: honeyDark,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Select Hive Inspection Photo',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: ink,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Pick an entrance or comb photo to inspect',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: slate,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              if (_pickedImageBytes != null)
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withAlpha(160),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _annotatedImageBytes != null
                              ? Icons.auto_awesome_rounded
                              : Icons.photo_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _annotatedImageBytes != null
                              ? 'YOLOv8 Annotated'
                              : (_pickedImageName ?? 'User Photo'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_loading)
                Positioned.fill(
                  child: Container(
                    color: Colors.black54,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(
                            color: Color(0xFF1B5E3F),
                            strokeWidth: 3,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Analyzing with YOLOv8 AI...',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Sending image to vision inspection API',
                            style: TextStyle(
                              color: Colors.white.withAlpha(200),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Primary "Select Image from Gallery" / "Inspect" button
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton.icon(
            onPressed: _loading ? null : _pickAndInspectImage,
            icon: _loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    _pickedImageBytes == null
                        ? Icons.photo_library_rounded
                        : Icons.refresh_rounded,
                  ),
            label: Text(
              _loading
                  ? 'Inspecting image...'
                  : _pickedImageBytes == null
                      ? 'Select Image from Gallery'
                      : 'Choose Different Image',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1B5E3F),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // 3. Row of four metric cards (Total, Visible, Occluded, Activity Level)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              SizedBox(
                width: 130,
                child: _InspectionMetricCard(
                  icon: Icons.hive_rounded,
                  title: 'Total',
                  value: _totalBees != null ? '$_totalBees' : '--',
                  color: const Color(0xFF1B5E3F),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 130,
                child: _InspectionMetricCard(
                  icon: Icons.visibility_rounded,
                  title: 'Visible',
                  value: _visibleBees != null ? '$_visibleBees' : '--',
                  color: forest,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 130,
                child: _InspectionMetricCard(
                  icon: Icons.blur_on_rounded,
                  title: 'Occluded',
                  value: _occludedBees != null ? '$_occludedBees' : '--',
                  color: const Color(0xFFF97316),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 130,
                child: _InspectionMetricCard(
                  icon: Icons.bolt_rounded,
                  title: 'Activity',
                  value: _activityLevel ?? '--',
                  color: _activityColor(_activityLevel),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 130,
                child: _InspectionMetricCard(
                  icon: Icons.login_rounded,
                  title: 'Entrance',
                  value: _entranceBees != null ? '$_entranceBees' : '--',
                  color: _activityColor(_entranceActivity),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // 4. Activity telemetry timeline header
        Text(
          'Telemetry Activity Timeline',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
        const SizedBox(height: 10),

        // 5. Embedded history list
        _HiveHistoryContent(hiveId: widget.hiveId),
      ],
    );
  }
}

class _InspectionMetricCard extends StatelessWidget {
  const _InspectionMetricCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 3,
      shadowColor: const Color(0x14000000),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withAlpha(30),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Icon(icon, size: 18, color: color),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: TextStyle(
                fontSize: 11,
                color: slate,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _HiveHistoryContent extends StatelessWidget {
  const _HiveHistoryContent({required this.hiveId});
  final String hiveId;

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: ApiService().getHiveStatus(hiveId),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (snapshot.hasError) {
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: Text('Unable to load timeline.')),
        );
      }
      final items = (snapshot.data?['timeline'] as List? ?? [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (items.isEmpty) {
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: Text('No activity timeline yet.')),
        );
      }
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final reading = SensorReading.fromJson(items[index]);
          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: mint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.timeline_rounded, color: honeyDark, size: 20),
              ),
              title: Text(
                'Hive activity · ${reading.soundActivity.toInt()}%',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${reading.temperature.toStringAsFixed(1)}°C · '
                '${reading.humidity.toStringAsFixed(1)}% humidity',
                style: const TextStyle(color: slate),
              ),
              trailing: Text(
                _formatTime(reading.timestamp),
                style: const TextStyle(color: slate, fontWeight: FontWeight.w600),
              ),
            ),
          );
        },
      );
    },
  );
}

class _Logs extends StatelessWidget {
  const _Logs({required this.hiveId});
  final String hiveId;

  @override
  Widget build(BuildContext context) => _HiveHistoryList(
    hiveId: hiveId,
    emptyMessage: 'No sensor logs yet.',
    itemBuilder: (context, item) {
      final reading = SensorReading.fromJson(item);
      return Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: mint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.sensors_rounded, color: honeyDark, size: 20),
          ),
          title: Text(
            '${reading.weight.toStringAsFixed(1)} kg · '
            '${reading.co2Level.toInt()} ppm CO2',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            'Temperature ${reading.temperature.toStringAsFixed(1)}°C',
            style: const TextStyle(color: slate),
          ),
          trailing: Text(
            _formatTime(reading.timestamp),
            style: const TextStyle(color: slate, fontWeight: FontWeight.w600),
          ),
        ),
      );
    },
  );
}

class _HiveHistoryList extends StatelessWidget {
  const _HiveHistoryList({
    required this.hiveId,
    required this.emptyMessage,
    required this.itemBuilder,
  });

  final String hiveId;
  final String emptyMessage;
  final Widget Function(BuildContext, Map<String, dynamic>) itemBuilder;

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: ApiService().getHiveStatus(hiveId),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return const Center(child: Text('Unable to load hive history.'));
      }
      final items = (snapshot.data?['timeline'] as List? ?? [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (items.isEmpty) return Center(child: Text(emptyMessage));
      return ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) => itemBuilder(context, items[index]),
      );
    },
  );
}

String _formatTime(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
