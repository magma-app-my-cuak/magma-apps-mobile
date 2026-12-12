class OfflineSafetyGuide {
  const OfflineSafetyGuide({
    required this.id,
    required this.title,
    required this.hazardType,
    required this.source,
    required this.beforeSteps,
    required this.duringSteps,
    required this.afterSteps,
  });

  final String id;
  final String title;
  final String hazardType;
  final String source;
  final List<String> beforeSteps;
  final List<String> duringSteps;
  final List<String> afterSteps;
}

class EmergencyHotline {
  const EmergencyHotline({
    required this.label,
    required this.number,
    required this.description,
  });

  final String label;
  final String number;
  final String description;
}
