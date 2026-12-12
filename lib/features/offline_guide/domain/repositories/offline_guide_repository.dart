import '../entities/offline_safety_guide.dart';

abstract class OfflineGuideRepository {
  List<OfflineSafetyGuide> getSafetyGuides();
  List<EmergencyHotline> getEmergencyHotlines();
}
