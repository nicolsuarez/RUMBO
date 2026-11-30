enum SosAlertType { manual, deviation }

/// Origen de la solicitud UI; no agrega campos a la alerta persistida.
enum SosAlertTrigger {
  manualConfirmed(SosAlertType.manual, true),
  deviationHelp(SosAlertType.deviation, true),
  deviationTimeout(SosAlertType.deviation, false);

  const SosAlertTrigger(this.type, this.confirmed);

  final SosAlertType type;
  final bool confirmed;
}

/// Registro simulado devuelto por el servidor, nunca una notificación real.
class SosAlert {
  const SosAlert({
    required this.id,
    required this.routeId,
    required this.registeredAt,
    required this.type,
  });

  final String id;
  final String routeId;
  final DateTime registeredAt;
  final SosAlertType type;
}
