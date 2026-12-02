import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

Color confidenceColor(String level) {
  return switch (level.toLowerCase()) {
    'high' => AppTheme.statusSuccess,
    'medium' => AppTheme.statusInfo,
    'low' => AppTheme.statusWarning,
    _ => AppTheme.statusError,
  };
}

String confidenceLabel(String level) {
  return switch (level.toLowerCase()) {
    'high' => 'High Confidence',
    'medium' => 'Medium Confidence',
    'low' => 'Low Confidence',
    _ => 'Insufficient Data',
  };
}

Color fitFeelColor(String feel) {
  return switch (feel.toLowerCase()) {
    'tight' => AppTheme.statusWarning,
    'relaxed' => AppTheme.statusInfo,
    'regular' => AppTheme.statusSuccess,
    _ => AppTheme.textMuted,
  };
}
