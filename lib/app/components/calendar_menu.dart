import 'package:material_ui/material_ui.dart';

import '../../config/theme/calendar_surfaces.dart';

PopupMenuItem<T> calendarOption<T>(
  T value,
  String label,
  IconData icon, {
  bool destructive = false,
}) => PopupMenuItem<T>(
  value: value,
  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
  child: Builder(
    builder: (context) {
      final theme = Theme.of(context);
      final tone = destructive
          ? theme.colorScheme.error
          : CalendarSurfaces.accent(theme.brightness == Brightness.dark);
      return Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: tone, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: destructive ? tone : theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      );
    },
  ),
);
