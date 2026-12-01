import 'package:flutter/material.dart';

class FontSizeProvider extends ChangeNotifier {
  static const Map<String, double> presets = {
    'Normal': 1.15,
    'Large': 1.8,
    'Extra Large': 2.2,
  };

  // Default to Large so text is readable on phones without any setup.
  double _scaleFactor = 1.8;

  double get scaleFactor => _scaleFactor;

  void setScaleFactor(double factor) {
    if (_scaleFactor != factor) {
      _scaleFactor = factor;
      notifyListeners();
    }
  }

  // Kept for compatibility. It never changes the user's choice.
  void initForScreenSize(double screenWidth) {}
}