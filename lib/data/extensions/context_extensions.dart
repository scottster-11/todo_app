import 'package:flutter/material.dart';

extension ContextExtensions on BuildContext {
  bool get isDesktop {
    final width = MediaQuery.of(this).size.width;
    return width >= 600;
  }

  Color get primaryColor {
    return Theme.of(this).colorScheme.primary;
  }
}