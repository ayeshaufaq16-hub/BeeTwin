import 'package:flutter/material.dart';

import '../models.dart';
import '../services/api_service.dart';

// Summary report built only from hives, readings and alerts in the database.
const _card = Color(0xFF1E1E1E);
const _line = Color(0xFF2C2C2C);
const _text = Color(0xFFE0E0E0);
const _muted = Color(0xFF9E9E9E);
const _green = Color(0xFF4CAF50);
const _amber = Color(0xFFFFC107);
const _red = Color(0xFFEF5350);
const _blue = Color(0xFF42A5F5);

Color _statusColor(String status) => switch (status) {
  'Healthy' => _green,
  'Warning' => _amber,
  'Critical' => _red,
  _ => _muted,
};

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late Future<(List<HiveReport>, List<Alert>)> _report = _load();

  Future<(List<HiveReport>, List<Alert>)> _load() async {
    final api = ApiService();
    final (hives, alerts) = await (api.getHiveReports(), api.getAlerts()).wait;
    hives.sort((a, b) => a.hive.healthScore.compareTo(b.hive.healthScore));
    return (hives, alerts);
  }

  void _refresh() => setState(() {
    _report = _load();
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(List<HiveReport>, List<Alert>)>(
      future: _report,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(color: _green));
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'The report could not be loaded.',
                  style: TextStyle(color: _text, fontSize: 16),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _refresh,
                  child: const Text('Try again'),
                ),
              ],
            ),
          );
        }
        final (hives, alerts) = snapshot.data!;
        return _ReportBody(hives: hives, alerts: alerts, onRefresh: _refresh);
      },
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({
    required this.hives,
    required this.alerts,
    required this.onRefresh,
  });

  final List<HiveReport> hives;
  final List<Alert> alerts;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 900;
    int count(String status) =>
        hives.where((h) => h.hive.status == status).length;
    final average = hives.isEmpty
        ? null
        : hives.map((h) => h.hive.healthScore).reduce((a, b) => a + b) /
              hives.length;
    final names = {for (final h in hives) h.hive.id: h.hive.name};
    final stats = [
      ('Total hives', '${hives.length}', Icons.hive_rounded, _blue),
      (
        'Average health',
        average == null ? '–' : '${average.toStringAsFixed(1)}%',
        Icons.favorite_rounded,
        _green,
      ),
      ('Healthy', '${count('Healthy')}', Icons.check_circle_rounded, _green),
      ('Warning', '${count('Warning')}', Icons.warning_rounded, _amber),
      ('Critical', '${count('Critical')}', Icons.error_rounded, _red),
    ];

    return LayoutBuilder(
      builder: (context, box) {
        final pad = mobile ? 12.0 : 24.0;
        final columns = mobile ? 2 : 5;
        final width = (box.maxWidth - pad * 2 - 12 * (columns - 1)) / columns;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(pad, 8, pad, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hive Health Report',
                          style: TextStyle(
                            color: _text,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Summary of stored hive records. Prototype data.',
                          style: TextStyle(color: _muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh report',
                    onPressed: onRefresh,
                    icon: const Icon(Icons.refresh_rounded, color: _green),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final (label, value, icon, color) in stats)
                    SizedBox(
                      width: width,
                      child: _Panel(
                        child: Row(
                          children: [
                            Icon(icon, color: color, size: 24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    value,
                                    style: const TextStyle(
                                      color: _text,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    label,
                                    style: const TextStyle(
                                      color: _muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _Panel(
                title: 'Current alerts',
                child: alerts.isEmpty
                    ? const Text(
                        'No alerts.',
                        style: TextStyle(color: _muted, fontSize: 13),
                      )
                    : Column(
                        children: [
                          for (final alert in alerts)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.circle,
                                    size: 10,
                                    color: _statusColor(alert.severity),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${names[alert.hiveId] ?? 'Hive'}: ${alert.message}',
                                      style: const TextStyle(
                                        color: _text,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  _Status(alert.severity),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 16),
              _Panel(
                title: 'All hives, lowest health first',
                child: Column(
                  children: [
                    if (!mobile) const _WideRow.header(),
                    for (final h in hives)
                      mobile ? _MobileRow(h) : _WideRow(h),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.title});
  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null) ...[
          Text(
            title!,
            style: const TextStyle(
              color: _text,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
        ],
        child,
      ],
    ),
  );
}

class _Status extends StatelessWidget {
  const _Status(this.status);
  final String status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: _statusColor(status).withAlpha(36),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      status,
      style: TextStyle(
        color: _statusColor(status),
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

List<String> _readingText(SensorReading? r) => r == null
    ? const ['–', '–', '–', '–']
    : [
        '${r.temperature.toStringAsFixed(1)} °C',
        '${r.humidity.toStringAsFixed(0)}%',
        '${r.weight.toStringAsFixed(1)} kg',
        '${r.co2Level.toStringAsFixed(0)} ppm',
      ];

class _WideRow extends StatelessWidget {
  const _WideRow(HiveReport this.report);
  const _WideRow.header() : report = null;
  final HiveReport? report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final style = TextStyle(
      color: r == null ? _muted : _text,
      fontSize: 13,
      fontWeight: r == null ? FontWeight.w700 : FontWeight.w500,
    );
    final cells = r == null
        ? const [
            'Hive', 'Location', 'Health', //
            'Temperature', 'Humidity', 'Weight', 'CO₂',
          ]
        : [
            r.hive.name,
            r.hive.location,
            '${r.hive.healthScore.toStringAsFixed(1)}%',
            ..._readingText(r.latest),
          ];
    const flex = [3, 6, 3, 3, 3, 3, 3];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: flex[i],
              child: Text(cells[i], style: style),
            ),
          SizedBox(
            width: 90,
            child: r == null
                ? Text('Status', style: style)
                : Align(
                    alignment: Alignment.centerLeft,
                    child: _Status(r.hive.status),
                  ),
          ),
        ],
      ),
    );
  }
}

class _MobileRow extends StatelessWidget {
  const _MobileRow(this.report);
  final HiveReport report;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: _line)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${report.hive.name}  ·  ${report.hive.healthScore.toStringAsFixed(1)}%',
                style: const TextStyle(
                  color: _text,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _Status(report.hive.status),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          _readingText(report.latest).join('  ·  '),
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
      ],
    ),
  );
}
