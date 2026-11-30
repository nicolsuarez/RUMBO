import '../../domain/entities/sos_alert.dart';

class SosAlertModel {
  const SosAlertModel._();

  static SosAlert fromJson(Map<String, dynamic> json) {
    if (json['estado'] != 'simulada' ||
        json['latitud'] != null ||
        json['longitud'] != null) {
      throw const FormatException('Se esperaba una alerta simulada sin GPS.');
    }
    return SosAlert(
      id: json['id_alerta'] as String,
      routeId: json['id_recorrido'] as String,
      registeredAt: DateTime.parse(json['fecha_hora'] as String),
      type: switch (json['tipo']) {
        'manual' => SosAlertType.manual,
        'desvio' => SosAlertType.deviation,
        _ => throw const FormatException('Tipo de alerta no reconocido.'),
      },
    );
  }
}
