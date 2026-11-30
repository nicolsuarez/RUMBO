import '../../domain/entities/sos_alert.dart';
import '../../domain/repositories/sos_alert_repository.dart';
import '../datasources/supabase_sos_alert_data_source.dart';
import '../models/sos_alert_model.dart';

class SupabaseSosAlertRepository implements SosAlertRepository {
  const SupabaseSosAlertRepository(this.source);

  final SupabaseSosAlertDataSource source;

  @override
  Future<SosAlert> register(String routeId, SosAlertTrigger trigger) async {
    final alert = SosAlertModel.fromJson(
      await source.register(
        routeId: routeId,
        type: switch (trigger.type) {
          SosAlertType.manual => 'manual',
          SosAlertType.deviation => 'desvio',
        },
        confirmed: trigger.confirmed,
      ),
    );
    if (alert.routeId != routeId || alert.type != trigger.type) {
      throw const FormatException('La alerta no corresponde a la solicitud.');
    }
    return alert;
  }
}
