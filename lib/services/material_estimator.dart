import 'dart:math' as math;

enum StructureType {
  slab('RCC Slab / Beam (M20)', '1 : 1.5 : 3'),
  foundation('Foundation Concrete (M15)', '1 : 2 : 4'),
  column('Column / Heavy RCC (M25)', '1 : 1 : 2'),
  brickWall9('Brick Wall (9 inch)', '1 : 6 mortar'),
  brickWall45('Partition Wall (4.5 inch)', '1 : 4 mortar'),
  plaster('Cement Plaster (12 mm)', '1 : 4 mortar');

  const StructureType(this.label, this.ratioLabel);

  final String label;
  final String ratioLabel;
}

class MaterialEstimate {
  const MaterialEstimate({
    required this.structureType,
    required this.volumeCubicMeters,
    required this.cementBags,
    required this.sandCubicFeet,
    required this.aggregateCubicFeet,
    required this.bricks,
    required this.estimatedWaterLitres,
    required this.steelKg,
  });

  final StructureType structureType;
  final double volumeCubicMeters;
  final int cementBags;
  final double sandCubicFeet;
  final double aggregateCubicFeet;
  final int bricks;
  final int estimatedWaterLitres;
  final double steelKg;
}

class MaterialEstimator {
  static const double _cftPerCubicMeter = 35.3147;
  static const double _cementBagVolumeM3 = 0.0347;

  static MaterialEstimate calculate({
    required StructureType type,
    required double lengthMeters,
    required double widthMeters,
    required double heightMeters,
  }) {
    final wetVolume = math.max(0.0, lengthMeters * widthMeters * heightMeters);
    if (wetVolume == 0) {
      return MaterialEstimate(
        structureType: type,
        volumeCubicMeters: 0,
        cementBags: 0,
        sandCubicFeet: 0,
        aggregateCubicFeet: 0,
        bricks: 0,
        estimatedWaterLitres: 0,
        steelKg: 0,
      );
    }

    switch (type) {
      case StructureType.slab:
        return _concrete(type, wetVolume, 1, 1.5, 3, steelKgPerM3: 80);
      case StructureType.foundation:
        return _concrete(type, wetVolume, 1, 2, 4, steelKgPerM3: 45);
      case StructureType.column:
        return _concrete(type, wetVolume, 1, 1, 2, steelKgPerM3: 110);
      case StructureType.brickWall9:
        return _brickwork(type, wetVolume, mortarRatioSand: 6);
      case StructureType.brickWall45:
        return _brickwork(type, wetVolume, mortarRatioSand: 4);
      case StructureType.plaster:
        return _plaster(type, lengthMeters * widthMeters, heightMeters);
    }
  }

  static MaterialEstimate _concrete(
    StructureType type,
    double wetVolume,
    double c,
    double s,
    double a, {
    required double steelKgPerM3,
  }) {
    final dryVolume = wetVolume * 1.54;
    final sum = c + s + a;
    final cementM3 = dryVolume * (c / sum);
    final sandM3 = dryVolume * (s / sum);
    final aggM3 = dryVolume * (a / sum);
    final bags = (cementM3 / _cementBagVolumeM3).ceil();
    return MaterialEstimate(
      structureType: type,
      volumeCubicMeters: wetVolume,
      cementBags: bags,
      sandCubicFeet: sandM3 * _cftPerCubicMeter,
      aggregateCubicFeet: aggM3 * _cftPerCubicMeter,
      bricks: 0,
      estimatedWaterLitres: (bags * 25),
      steelKg: wetVolume * steelKgPerM3,
    );
  }

  static MaterialEstimate _brickwork(
    StructureType type,
    double volume, {
    required double mortarRatioSand,
  }) {
    // Standard modular brick with mortar: 0.2m x 0.1m x 0.1m => 500 bricks/m3
    final bricks = (volume * 500 * 1.05).ceil();
    final wetMortar = volume * 0.28;
    final dryMortar = wetMortar * 1.33;
    final sum = 1 + mortarRatioSand;
    final cementM3 = dryMortar * (1 / sum);
    final sandM3 = dryMortar * (mortarRatioSand / sum);
    final bags = (cementM3 / _cementBagVolumeM3).ceil();
    return MaterialEstimate(
      structureType: type,
      volumeCubicMeters: volume,
      cementBags: bags,
      sandCubicFeet: sandM3 * _cftPerCubicMeter,
      aggregateCubicFeet: 0,
      bricks: bricks,
      estimatedWaterLitres: (bags * 22),
      steelKg: 0,
    );
  }

  static MaterialEstimate _plaster(
    StructureType type,
    double areaSqM,
    double thicknessM,
  ) {
    final effectiveThickness = thicknessM > 0 ? thicknessM : 0.012;
    final wetVolume = areaSqM * effectiveThickness;
    final dryVolume = wetVolume * 1.33;
    const sum = 5.0; // 1 : 4
    final cementM3 = dryVolume * (1 / sum);
    final sandM3 = dryVolume * (4 / sum);
    final bags = (cementM3 / _cementBagVolumeM3).ceil();
    return MaterialEstimate(
      structureType: type,
      volumeCubicMeters: wetVolume,
      cementBags: bags,
      sandCubicFeet: sandM3 * _cftPerCubicMeter,
      aggregateCubicFeet: 0,
      bricks: 0,
      estimatedWaterLitres: (bags * 20),
      steelKg: 0,
    );
  }
}
