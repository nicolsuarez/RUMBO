import '../entities/sos_alert.dart';
import '../repositories/sos_alert_repository.dart';

class RegisterSosAlert {
  const RegisterSosAlert(this.repository);

  final SosAlertRepository repository;

  Future<SosAlert> call(String routeId, SosAlertTrigger trigger) =>
      repository.register(routeId, trigger);
}
