import 'package:flutter/material.dart';

import 'theme.dart';

class HealthGauge extends StatelessWidget {
  const HealthGauge({
    super.key,
    required this.value,
    this.size = 150,
    this.color = forest,
    this.label = 'HEALTHY',
  });
  final double value;
  final double size;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CircularProgressIndicator(
            value: value / 100,
            strokeWidth: 12,
            strokeCap: StrokeCap.round,
            backgroundColor: const Color(0xFFE8F5E9),
            color: color,
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${value.toInt()}%',
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w900,
                color: ink,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: color,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      ?action,
    ],
  );
}

Color healthColor(double score) => score >= 80
    ? const Color(0xFF1B5E3F)
    : score >= 50
    ? const Color(0xFF2E7D56)
    : const Color(0xFFEF4444);
