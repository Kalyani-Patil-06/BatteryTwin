enum ComfortTier {
  l0None,
  l1Subtle,
  l2Moderate,
  l3Strong,
  l4Survival;

  String get code => switch (this) {
        ComfortTier.l0None => 'L0',
        ComfortTier.l1Subtle => 'L1',
        ComfortTier.l2Moderate => 'L2',
        ComfortTier.l3Strong => 'L3',
        ComfortTier.l4Survival => 'L4',
      };

  String get label => switch (this) {
        ComfortTier.l0None => 'Unchanged',
        ComfortTier.l1Subtle => 'Subtle',
        ComfortTier.l2Moderate => 'Moderate',
        ComfortTier.l3Strong => 'Strong',
        ComfortTier.l4Survival => 'Survival',
      };
}

enum LeverType {
  deferBackgroundSync,
  throttleAnalytics,
  relaxGpsInterval,
  dimScreen,
  pauseCameraPreview,
  adaptiveMapDim,
  capVideo720p,
  advisorySwitch4g,
  advisorySystemSaver,
}

class LeverAction {
  const LeverAction({
    required this.type,
    required this.title,
    required this.description,
    required this.tier,
    required this.comfortCost,
    required this.isAutomatedInRunner,
    required this.estimatedPowerSavedMw,
    this.minutesGained = 0.0,
    this.probabilityDelta = 0.0,
    this.isApplied = false,
  });

  final LeverType type;
  final String title;
  final String description;
  final ComfortTier tier;
  final double comfortCost;
  final bool isAutomatedInRunner;
  final double estimatedPowerSavedMw;
  final double minutesGained;
  final double probabilityDelta;
  final bool isApplied;

  double get efficiencyScore =>
      comfortCost <= 0 ? minutesGained : minutesGained / comfortCost;

  LeverAction copyWith({
    double? minutesGained,
    double? probabilityDelta,
    bool? isApplied,
  }) {
    return LeverAction(
      type: type,
      title: title,
      description: description,
      tier: tier,
      comfortCost: comfortCost,
      isAutomatedInRunner: isAutomatedInRunner,
      estimatedPowerSavedMw: estimatedPowerSavedMw,
      minutesGained: minutesGained ?? this.minutesGained,
      probabilityDelta: probabilityDelta ?? this.probabilityDelta,
      isApplied: isApplied ?? this.isApplied,
    );
  }
}
