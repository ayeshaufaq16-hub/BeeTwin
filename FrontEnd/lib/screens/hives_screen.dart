import 'package:flutter/material.dart';

import '../models.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../widgets.dart';
import 'hive_details_screen.dart';

class HivesScreen extends StatelessWidget {
  const HivesScreen({super.key, this.canNavigate = true});
  final bool canNavigate;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Hive>>(
    future: ApiService().getHives(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return const Center(child: Text('Unable to load hives.'));
      }
      final hives = snapshot.data ?? const <Hive>[];
      return _HivesContent(hives: hives, canNavigate: canNavigate);
    },
  );
}

class _HivesContent extends StatelessWidget {
  const _HivesContent({required this.hives, this.canNavigate = true});
  final List<Hive> hives;
  final bool canNavigate;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('My hives', style: Theme.of(context).textTheme.displaySmall),
              const SizedBox(height: 5),
              Text(
                '${hives.length} hives • ${hives.where((h) => h.healthScore >= 80).length} healthy',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),

        // ── Hero banner ─────────────────────────────────────────────────
        Container(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              colors: [Color(0xFF0F3E26), Color(0xFF165934), Color(0xFF1B6E3F)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F3E26).withAlpha(60),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Icon(Icons.hive_rounded, color: Colors.white, size: 24),
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Stronger together',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Healthy colonies. Higher yields.',
                      style: TextStyle(
                        color: Color(0xFFBBF7D0),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withAlpha(180),
                size: 24,
              ),
            ],
          ),
        ),

        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: hives.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) => _HiveTile(
              hive: hives[index],
              canNavigate: canNavigate,
            ),
          ),
        ),
      ],
    ),
  );
}

class _HiveTile extends StatelessWidget {
  const _HiveTile({required this.hive, this.canNavigate = true});
  final Hive hive;
  final bool canNavigate;

  Color _scoreColor(BuildContext context) => themed(
    context,
    healthColor(hive.healthScore),
    hive.healthScore >= 50 ? darkGreen : darkRed,
  );

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      onTap: canNavigate
          ? () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => HiveDetailsScreen(hive: hive)))
          : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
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
          fontWeight: FontWeight.w700,
          color: themed(context, ink, darkText),
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 2),
          Text(
            hive.location.isNotEmpty ? '${hive.status} • ${hive.location}' : hive.status,
            style: TextStyle(color: themed(context, slate, darkMuted), fontWeight: FontWeight.w500, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            hive.healthScore >= 70 ? 'On Track' : 'At Risk',
            style: TextStyle(
              color: hive.healthScore >= 70
                  ? themed(context, const Color(0xFF16A34A), darkGreen)
                  : themed(context, const Color(0xFFDC2626), darkRed),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _scoreColor(context).withAlpha(15),
              border: Border.all(color: _scoreColor(context), width: 2),
            ),
            child: Center(
              child: Text(
                '${hive.healthScore.toInt()}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _scoreColor(context),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            color: themed(context, slate, darkMuted).withAlpha(120),
            size: 20,
          ),
        ],
      ),
    ),
  );
}
