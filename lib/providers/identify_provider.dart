import 'package:flutter/foundation.dart';
import '../models/mineral.dart';
import '../models/physical_criteria.dart';

/// Holds optional step-by-step physical test observations and optional photo path.
class IdentifyProvider extends ChangeNotifier {
  static const int totalSteps = 7;

  int _currentStep = 0;
  String? _imagePath;
  HardnessTestResult _hardnessTest = HardnessTestResult.unknown;
  String? _luster;
  MagneticBehavior _magneticBehavior = MagneticBehavior.unknown;
  final List<String> _colors = [];
  String? _streak;
  CleavageObservation _cleavage = CleavageObservation.unknown;
  String? _fracture;
  String? _transparency;
  SpecificGravityLevel _specificGravityLevel = SpecificGravityLevel.unknown;
  MaterialType? _materialTypeFilter;

  int get currentStep => _currentStep;
  String? get imagePath => _imagePath;
  HardnessTestResult get hardnessTest => _hardnessTest;
  String? get luster => _luster;
  MagneticBehavior get magneticBehavior => _magneticBehavior;
  List<String> get colors => List.unmodifiable(_colors);
  String? get streak => _streak;
  CleavageObservation get cleavage => _cleavage;
  String? get fracture => _fracture;
  String? get transparency => _transparency;
  SpecificGravityLevel get specificGravityLevel => _specificGravityLevel;
  MaterialType? get materialTypeFilter => _materialTypeFilter;

  bool get isLastStep => _currentStep == totalSteps - 1;

  PhysicalCriteria toCriteria() => PhysicalCriteria(
        hardnessTest: _hardnessTest,
        luster: _luster,
        colors: List<String>.from(_colors),
        streak: _streak,
        magneticBehavior: _magneticBehavior,
        cleavage: _cleavage,
        fracture: _fracture,
        transparency: _transparency,
        specificGravityLevel: _specificGravityLevel,
        materialTypeFilter: _materialTypeFilter,
      );

  bool get hasAnyInput =>
      toCriteria().knownFeatureCount > 0 ||
      (_imagePath != null && _imagePath!.isNotEmpty);

  void setImagePath(String? path) {
    _imagePath = path;
    notifyListeners();
  }

  void setHardnessTest(HardnessTestResult value) {
    _hardnessTest = value;
    notifyListeners();
  }

  void setLuster(String? value) {
    _luster = value;
    notifyListeners();
  }

  void setMagneticBehavior(MagneticBehavior value) {
    _magneticBehavior = value;
    notifyListeners();
  }

  void toggleColor(String color) {
    if (_colors.contains(color)) {
      _colors.remove(color);
    } else {
      _colors.add(color);
    }
    notifyListeners();
  }

  void setStreak(String? value) {
    _streak = value;
    notifyListeners();
  }

  void setCleavage(CleavageObservation value) {
    _cleavage = value;
    notifyListeners();
  }

  void setFracture(String? value) {
    _fracture = value;
    notifyListeners();
  }

  void setTransparency(String? value) {
    _transparency = value;
    notifyListeners();
  }

  void setSpecificGravityLevel(SpecificGravityLevel value) {
    _specificGravityLevel = value;
    notifyListeners();
  }

  void setMaterialTypeFilter(MaterialType? filter) {
    _materialTypeFilter = filter;
    notifyListeners();
  }

  void goToStep(int step) {
    if (step >= 0 && step < totalSteps) {
      _currentStep = step;
      notifyListeners();
    }
  }

  void nextStep() {
    if (_currentStep < totalSteps - 1) {
      _currentStep++;
      notifyListeners();
    }
  }

  void previousStep() {
    if (_currentStep > 0) {
      _currentStep--;
      notifyListeners();
    }
  }

  void reset() {
    _currentStep = 0;
    _imagePath = null;
    _hardnessTest = HardnessTestResult.unknown;
    _luster = null;
    _magneticBehavior = MagneticBehavior.unknown;
    _colors.clear();
    _streak = null;
    _cleavage = CleavageObservation.unknown;
    _fracture = null;
    _transparency = null;
    _specificGravityLevel = SpecificGravityLevel.unknown;
    _materialTypeFilter = null;
    notifyListeners();
  }
}
