import 'package:flutter/material.dart';

class FontSizeProvider extends ChangeNotifier {
  // User-selected scale. 1.0 = Normal, 1.3 = Large, 1.6 = Extra Large.
  double _scaleFactor = 1.0;

  double get scaleFactor => _scaleFactor;

  void setScaleFactor(double factor) {
    if (_scaleFactor != factor) {
      _scaleFactor = factor;
      notifyListeners();
    }
  }

  // Kept for compatibility. It no longer overrides the user's font-size
  // choice; it only makes sure the scale is valid.
  void initForScreenSize(double screenWidth) {
    if (_scaleFactor < 1.0) {
      _scaleFactor = 1.0;
      notifyListeners();
    }
  }
}