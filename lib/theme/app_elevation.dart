// lib/theme/app_elevation.dart
// Ombres douces dérivées de AppColors.shadow.

import 'package:flutter/widgets.dart';

abstract final class AppElevation {
  static const List<BoxShadow> level0 = <BoxShadow>[];

  static List<BoxShadow> level1(Color shadow) => [
        BoxShadow(
          color: shadow,
          blurRadius: 12,
          offset: const Offset(0, 4),
          spreadRadius: -2,
        ),
      ];

  static List<BoxShadow> level2(Color shadow) => [
        BoxShadow(
          color: shadow,
          blurRadius: 24,
          offset: const Offset(0, 10),
          spreadRadius: -4,
        ),
      ];

  static List<BoxShadow> level3(Color shadow) => [
        BoxShadow(
          color: shadow,
          blurRadius: 40,
          offset: const Offset(0, 16),
          spreadRadius: -6,
        ),
      ];

  static List<BoxShadow> of(int level, Color shadow) {
    switch (level) {
      case 0:
        return level0;
      case 1:
        return level1(shadow);
      case 2:
        return level2(shadow);
      default:
        return level3(shadow);
    }
  }
}
