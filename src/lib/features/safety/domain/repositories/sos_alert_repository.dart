import '../entities/sos_alert.dart';

abstract class SosAlertRepository {
  Future<SosAlert> register(String routeId, SosAlertTrigger trigger);
}
