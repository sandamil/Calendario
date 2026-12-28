import 'package:material_ui/material_ui.dart';

IconData weatherIcon(int code) => switch (code) {
  0 => Icons.wb_sunny_outlined,
  1 || 2 => Icons.cloud_queue,
  3 => Icons.cloud,
  45 || 48 => Icons.foggy,
  51 ||
  53 ||
  55 ||
  56 ||
  57 ||
  61 ||
  63 ||
  65 ||
  66 ||
  67 ||
  80 ||
  81 ||
  82 => Icons.water_drop_outlined,
  71 || 73 || 75 || 77 || 85 || 86 => Icons.ac_unit,
  95 || 96 || 99 => Icons.thunderstorm_outlined,
  _ => Icons.thermostat,
};
