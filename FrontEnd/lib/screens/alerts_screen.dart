import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({
    super.key,
    required this.alerts,
    this.hiveNames = const {},
  });
  final List<Alert> alerts;
  final Map<String, String> hiveNames;

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  String _selectedFilter = 'All';

  List<Alert> get _filteredAlerts {
    if (_selectedFilter == 'All') return widget.alerts;
    return widget.alerts.where((a) {
      final sev = a.severity.toLowerCase();
      switch (_selectedFilter) {
        case 'Critical':
          return sev == 'critical' || sev == 'high';
        case 'Warning':
          return sev == 'warning' || sev == 'medium';
        case 'Info':
          return sev == 'info' || sev == 'low';
        default:
          return true;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Title bar ───────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
              child: Row(
                children: [
                  Icon(Icons.notifications_active_rounded,
                      color: themed(context, const Color(0xFF1B5E3F), darkGreen),
                      size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Alerts',
                        style: Theme.of(context).textTheme.displaySmall),
                  ),
                  TextButton(
                    onPressed: () {},
                    child: Text(
                      'View all',
                      style: TextStyle(
                          color: themed(context, slate, darkMuted), fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

            // ── Filter chips ────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildChip('All', const Color(0xFF1B5E3F), null),
                    const SizedBox(width: 8),
                    _buildChip(
                        'Critical', const Color(0xFFDC2626), Icons.error_rounded),
                    const SizedBox(width: 8),
                    _buildChip('Warning', const Color(0xFFD97706), Icons.warning_amber_rounded),
                    const SizedBox(width: 8),
                    _buildChip(
                        'Info', const Color(0xFF2563EB), Icons.info_outline_rounded),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // ── Alert list ──────────────────────────────────────────────
            Expanded(
              child: _filteredAlerts.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.notifications_off_outlined,
                              size: 48, color: themed(context, slate, darkMuted).withAlpha(120)),
                          const SizedBox(height: 12),
                          Text(
                            'No ${_selectedFilter.toLowerCase()} alerts',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: _filteredAlerts.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) => _AlertTile(
                        alert: _filteredAlerts[index],
                        hiveName: widget.hiveNames[
                                _filteredAlerts[index].hiveId] ??
                            'Unknown hive',
                      ),
                    ),
            ),
          ],
        ),
      );

  Widget _buildChip(String label, Color color, IconData? icon) {
    final isSelected = _selectedFilter == label;
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? Colors.white : color,
              ),
            ),
            const SizedBox(width: 7),
          ],
          Text(label),
        ],
      ),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedFilter = label),
      selectedColor: color,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : color,
        fontWeight: FontWeight.w700,
        fontSize: 13,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected ? color : const Color(0xFFE2E8F0),
          width: 1.5,
        ),
      ),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.alert, required this.hiveName});
  final Alert alert;
  final String hiveName;

  @override
  Widget build(BuildContext context) {
    final color = alert.severity == 'Critical' || alert.severity == 'High'
        ? themed(context, const Color(0xFFDC2626), darkRed)
        : alert.severity == 'Warning' || alert.severity == 'Medium'
            ? themed(context, honey, darkAmber)
            : themed(context, forest, darkGreen);

    final IconData icon;
    if (alert.severity == 'Critical' || alert.severity == 'High') {
      icon = Icons.error_rounded;
    } else if (alert.severity == 'Warning' || alert.severity == 'Medium') {
      icon = Icons.warning_amber_rounded;
    } else {
      icon = Icons.check_circle_rounded;
    }

    final timeAgo = _formatTimeAgo(alert.timestamp);

    return Card(
      elevation: 2,
      shadowColor: const Color(0x14000000),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withAlpha(22),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Icon(icon, color: color, size: 22),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hiveName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: themed(context, ink, darkText),
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    alert.message,
                    style: TextStyle(color: themed(context, slate, darkMuted), fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  timeAgo,
                  style: TextStyle(
                    color: themed(context, slate, darkMuted),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Icon(Icons.chevron_right_rounded,
                    color: themed(context, slate, darkMuted).withAlpha(120), size: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTimeAgo(DateTime timestamp) {
    final diff = DateTime.now().difference(timestamp);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}
