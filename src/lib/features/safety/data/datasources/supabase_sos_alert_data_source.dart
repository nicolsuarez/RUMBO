import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseSosAlertDataSource {
  const SupabaseSosAlertDataSource(this._client);

  final SupabaseClient _client;

  Future<Map<String, dynamic>> register({
    required String routeId,
    required String type,
    required bool confirmed,
  }) async {
    final data = await _client
        .rpc(
          'registrar_alerta_sos',
          params: {
            'p_recorrido_id': routeId,
            'p_tipo': type,
            'p_confirmado': confirmed,
          },
        )
        .retry(
          enabled: false,
        ); // Un resultado incierto no debe duplicar la alerta.
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is List && data.length == 1 && data.first is Map) {
      return Map<String, dynamic>.from(data.first as Map);
    }
    throw const FormatException('Respuesta de alerta SOS inválida.');
  }
}
