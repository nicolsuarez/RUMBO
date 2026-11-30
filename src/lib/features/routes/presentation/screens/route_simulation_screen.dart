import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../shared/components/kpi_card.dart';
import '../../../../shared/components/tag.dart';
import '../../../../shared/painters/map_painter.dart';
import '../../../../shared/theme/rumbo_colors.dart';
import '../../../auth/presentation/bloc/auth/auth_bloc.dart';
import '../../../safety/domain/entities/sos_alert.dart';
import '../../../safety/presentation/bloc/sos_alert_bloc.dart';
import '../../domain/entities/route_entity.dart';
import '../../domain/entities/route_simulation_rate.dart';
import '../bloc/routes_bloc.dart';

enum _DeviationResult { safe, needHelp, timeout }

/// Pantalla de seguimiento y simulación de recorrido.
class RouteSimulationScreen extends StatelessWidget {
  const RouteSimulationScreen({
    super.key,
    required this.planId,
    required this.userId,
    required this.title,
    required this.place,
    required this.canStart,
    this.totalDistanceKm,
  });

  final String planId;
  final String userId;
  final String title;
  final String place;
  final bool canStart;
  final double? totalDistanceKm;

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthBloc, AuthState>(
    builder: (context, session) {
      if (session is! AuthAuthenticated || session.user.id != userId) {
        return Scaffold(
          appBar: AppBar(title: const Text('Recorrido')),
          body: const Center(
            child: Text('Sesión no disponible. Vuelve a Mis planes.'),
          ),
        );
      }

      final allowed =
          canStart && RouteSimulationRate.hasDistance(totalDistanceKm);

      return BlocProvider<RoutesBloc>(
        key: ValueKey('$userId:$planId'),
        create: (_) => locator<RoutesBloc>()
          ..add(
            RoutesLoadRequested(
              planId,
              allowAutomaticProgress: allowed,
              totalDistanceKm: totalDistanceKm,
            ),
          ),
        child: BlocProvider<SosAlertBloc>(
          create: (_) => locator<SosAlertBloc>(),
          child: _RouteSimulationView(
            planId: planId,
            title: title,
            place: place,
            canStart: allowed,
            totalDistanceKm: totalDistanceKm,
          ),
        ),
      );
    },
  );
}

class _RouteSimulationView extends StatefulWidget {
  const _RouteSimulationView({
    required this.planId,
    required this.title,
    required this.place,
    required this.canStart,
    required this.totalDistanceKm,
  });

  final String planId;
  final String title;
  final String place;
  final bool canStart;
  final double? totalDistanceKm;

  @override
  State<_RouteSimulationView> createState() => _RouteSimulationViewState();
}

class _RouteSimulationViewState extends State<_RouteSimulationView> {
  bool _deviationAlert = true;
  bool _safetyBusy = false;
  RouteEntity? _pendingAlertRoute;

  @override
  Widget build(BuildContext context) =>
      BlocListener<SosAlertBloc, SosAlertState>(
        listener: _onAlertState,
        child: _buildRoute(),
      );

  Widget _buildRoute() => BlocBuilder<RoutesBloc, RoutesState>(
    builder: (context, state) {
      final route = state.route;
      final bloc = context.read<RoutesBloc>();
      final progress = route?.progress;

      final percent = progress == null
          ? '—'
          : '${progress.toStringAsFixed(2)}%';

      final label = switch (route?.status) {
        RouteStatus.active => 'Ruta en curso',
        RouteStatus.paused => 'Ruta pausada',
        RouteStatus.finished => 'Ruta finalizada',
        null => 'Sin iniciar',
      };

      final remaining =
          progress == null ||
              route!.status == RouteStatus.finished ||
              !widget.canStart
          ? '—'
          : '${(((100 - progress) / bloc.effectiveProgressStep).ceil() * bloc.tickInterval.inSeconds / 60).ceil()} min';

      final canAlert =
          state.phase == RoutesPhase.ready &&
          (route?.isInProgress ?? false) &&
          !_safetyBusy;

      return Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                widget.place,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: RumboColors.musgo,
                ),
              ),
            ],
          ),
          actions: const [
            Padding(
              padding: EdgeInsets.only(right: 12),
              child: Tag('Simulación', warn: true),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (state.isBusy || state.phase == RoutesPhase.initial)
              const LinearProgressIndicator(),

            if (state.error != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No se pudo completar la operación.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      Text(state.error!),
                      TextButton.icon(
                        onPressed: () {
                          bloc.add(
                            RoutesLoadRequested(
                              widget.planId,
                              allowAutomaticProgress: widget.canStart,
                              totalDistanceKm: widget.totalDistanceKm,
                            ),
                          );
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Volver a consultar'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],

            Stack(
              children: [
                DemoMap(
                  height: 500,
                  progressPercent: state.route?.progress ?? 0,
                ),
                Positioned(top: 14, left: 14, child: _MapPill(text: label)),
                Positioned(top: 14, right: 14, child: _MapPill(text: percent)),
                Positioned(
                  bottom: 16,
                  left: 14,
                  child: _MapPill(
                    icon: Icons.timer_outlined,
                    text: remaining == '—'
                        ? 'Sin estimación'
                        : '$remaining simulados',
                  ),
                ),

                // Botón SOS simulado.
                Positioned(
                  bottom: 16,
                  right: 14,
                  child: FloatingActionButton(
                    heroTag: 'route_sos',
                    backgroundColor: canAlert
                        ? RumboColors.alerta
                        : Colors.grey,
                    foregroundColor: Colors.white,
                    onPressed: canAlert ? _confirmManualSos : null,
                    tooltip: 'Simular alerta SOS',
                    child: const Text(
                      'SOS',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: KpiCard(
                    value: route == null
                        ? '—'
                        : '${route.distanceKm.toStringAsFixed(2)} km',
                    label: 'distancia simulada registrada',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: KpiCard(
                    value: remaining,
                    label: 'tiempo simulado restante',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            LinearProgressIndicator(
              value: progress == null ? 0.0 : progress / 100,
            ),

            const SizedBox(height: 10),

            if (state.canStart && widget.canStart)
              FilledButton.icon(
                onPressed: () {
                  bloc.add(const RoutesStartRequested());
                },
                icon: const Icon(Icons.navigation_outlined),
                label: const Text('Iniciar recorrido simulado'),
              ),

            if (state.canStart && !widget.canStart)
              const Text(
                'No hay recorrido disponible. Se requiere un '
                'plan publicado con distancia mayor a 0 y una '
                'inscripción confirmada.',
              ),

            if (route != null && route.isInProgress) ...[
              if (!widget.canStart)
                const Text(
                  'El plan o la inscripción ya no permite '
                  'continuar. Puedes finalizar el recorrido.',
                ),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: !_safetyBusy && state.canPause
                          ? () {
                              bloc.add(const RoutesPauseRequested());
                            }
                          : !_safetyBusy && state.canResume && widget.canStart
                          ? () {
                              bloc.add(const RoutesResumeRequested());
                            }
                          : null,
                      icon: Icon(
                        route.status == RouteStatus.paused
                            ? Icons.play_arrow
                            : Icons.pause,
                      ),
                      label: Text(
                        route.status == RouteStatus.paused
                            ? 'Reanudar'
                            : 'Pausar',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: state.canFinish && !_safetyBusy
                          ? _confirmFinish
                          : null,
                      child: const Text('Finalizar recorrido'),
                    ),
                  ),
                ],
              ),
            ],

            if (route?.status == RouteStatus.finished)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.check_circle_outline),
                  title: Text('Recorrido finalizado'),
                  subtitle: Text(
                    'El avance final quedó guardado. '
                    'No se puede reiniciar.',
                  ),
                ),
              ),

            const SizedBox(height: 10),

            // Simulación de desviación.
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _deviationAlert,
                      onChanged: canAlert
                          ? (value) {
                              setState(() {
                                _deviationAlert = value;
                              });
                            }
                          : null,
                      title: const Text(
                        'Alerta automática por desvío',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Simulación local del desvío. '
                        'No utiliza GPS real.',
                      ),
                    ),
                    OutlinedButton(
                      onPressed: canAlert && _deviationAlert
                          ? _showDeviation
                          : null,
                      child: const Text('Simular salida del corredor'),
                    ),
                    const Text(
                      'Las alertas de prueba no se envían '
                      'a emergencias.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: RumboColors.musgo,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              'Mapa ilustrativo y progreso simulado. '
              'No utilizan GPS real. Las alertas se guardan como simuladas. '
              'No se envían notificaciones a servicios de emergencia ni a terceros.',
              textAlign: TextAlign.center,
              style: TextStyle(color: RumboColors.musgo, fontSize: 11.5),
            ),
          ],
        ),
      );
    },
  );

  Future<void> _confirmFinish() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finalizar recorrido'),
        content: const Text(
          'Se conservará el avance alcanzado. '
          'No podrás reanudarlo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Finalizar'),
          ),
        ],
      ),
    );

    if (!mounted || yes != true) return;

    context.read<RoutesBloc>().add(const RoutesFinishRequested());
  }

  Future<void> _showDeviation() async {
    final route = _beginSafety();
    if (route == null) return;
    final result = await showDialog<_DeviationResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _DeviationCountdownDialog(),
    );

    if (!mounted) return;

    if (result == _DeviationResult.needHelp ||
        result == _DeviationResult.timeout) {
      _registerAlert(
        route,
        result == _DeviationResult.needHelp
            ? SosAlertTrigger.deviationHelp
            : SosAlertTrigger.deviationTimeout,
      );
    } else {
      _endSafety();
      if (result != _DeviationResult.safe) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Alerta cancelada.')));
    }
  }

  Future<void> _confirmManualSos() async {
    final route = _beginSafety();
    if (route == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.sos, color: RumboColors.alerta, size: 40),
        title: const Text('Simular alerta SOS'),
        content: const Text(
          '¿Confirmas que necesitas ayuda durante este recorrido? '
          'La alerta se guardará como simulada. No se enviarán notificaciones reales.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (ModalRoute.of(dialogContext)?.isCurrent == true) {
                Navigator.pop(dialogContext, false);
              }
            },
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: RumboColors.alerta),
            onPressed: () {
              if (ModalRoute.of(dialogContext)?.isCurrent == true) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Confirmar SOS'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (confirmed != true) {
      _endSafety();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Simulación de alerta cancelada.')),
      );
      return;
    }
    _registerAlert(route, SosAlertTrigger.manualConfirmed);
  }

  RouteEntity? _beginSafety() {
    if (_safetyBusy) return null;
    final state = context.read<RoutesBloc>().state;
    final route = state.route;
    if (state.phase != RoutesPhase.ready ||
        route == null ||
        !route.isInProgress) {
      return null;
    }
    setState(() => _safetyBusy = true);
    return route;
  }

  void _endSafety() {
    if (!mounted) return;
    _pendingAlertRoute = null;
    setState(() => _safetyBusy = false);
  }

  void _registerAlert(RouteEntity origin, SosAlertTrigger trigger) {
    final current = context.read<RoutesBloc>().state.route;
    if (current == null || current.id != origin.id || !current.isInProgress) {
      _endSafety();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El recorrido original ya no está en curso.'),
        ),
      );
      return;
    }
    _pendingAlertRoute = current;
    context.read<SosAlertBloc>().add(SosAlertRequested(origin.id, trigger));
  }

  Future<void> _onAlertState(BuildContext context, SosAlertState state) async {
    if (state is SosAlertFailure) {
      _endSafety();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo confirmar el registro de la alerta simulada.',
          ),
        ),
      );
    } else if (state is SosAlertRegistered) {
      final route = _pendingAlertRoute;
      try {
        if (route != null && route.id == state.alert.routeId) {
          await _showAlertReport(route, state);
        }
      } finally {
        _endSafety();
      }
    }
  }

  Future<void> _showAlertReport(
    RouteEntity route,
    SosAlertRegistered state,
  ) async {
    final contacts = state.contacts;
    final now = state.alert.registeredAt.toLocal();

    final date =
        '${now.day.toString().padLeft(2, '0')}/'
        '${now.month.toString().padLeft(2, '0')}/'
        '${now.year}';

    final time =
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';

    final alertType = state.alert.type == SosAlertType.manual
        ? 'SOS manual'
        : 'Alerta por desvío';

    final simulatedMessage =
        'RUMBO: ${widget.title}. Se ha generado una alerta de ayuda '
        'durante el recorrido. Ubicación de referencia: ${widget.place}. '
        'Esta es una notificación de demostración.';

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.mark_email_read_outlined,
          color: Colors.green,
          size: 42,
        ),
        title: const Text('Alerta SOS simulada'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'La alerta se guardó en RUMBO como simulada. El envío solo se representa en esta pantalla.',
                ),
                const SizedBox(height: 14),
                Text('Tipo: $alertType'),
                const Text('Estado de la alerta: simulada'),
                Text('Recorrido: ${widget.title}'),
                Text('Ubicación de referencia: ${widget.place}'),
                Text('Distancia: ${route.distanceKm.toStringAsFixed(2)} km'),
                Text('Avance: ${route.progress.toStringAsFixed(2)}%'),
                Text('Fecha: $date'),
                Text('Hora: $time'),
                const SizedBox(height: 16),
                const Text(
                  'CONTACTOS DE EMERGENCIA',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (contacts == null)
                  const Text(
                    'No fue posible consultar los contactos registrados.',
                  )
                else if (contacts.isEmpty)
                  const Text(
                    'No tienes contactos de emergencia registrados. '
                    'No hay destinatarios para simular el envío.',
                  )
                else
                  ...contacts.map(
                    (contact) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            contact.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text('Teléfono: ${contact.phone}'),
                          Text(
                            'Parentesco: '
                            '${contact.relationship?.isNotEmpty == true ? contact.relationship : 'No especificado'}',
                          ),
                          const Text(
                            'Estado: envío simulado',
                            style: TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'MENSAJE DE NOTIFICACIÓN',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(simulatedMessage),
                const SizedBox(height: 14),
                const Text(
                  'SIMULACIÓN - NO ENVIADO REALMENTE',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: RumboColors.alerta,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'No se envió SMS, WhatsApp ni otra notificación. '
                  'Los datos del contacto solo se muestran para '
                  'representar cómo sería el envío desde RUMBO.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }
}

/// Etiquetas flotantes del mapa.
class _MapPill extends StatelessWidget {
  final IconData? icon;
  final String text;

  const _MapPill({this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [BoxShadow(blurRadius: 12, color: Colors.black12)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: RumboColors.monte2),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: RumboColors.tinta,
            ),
          ),
        ],
      ),
    );
  }
}

/// Diálogo de cuenta regresiva para desviaciones.
class _DeviationCountdownDialog extends StatefulWidget {
  const _DeviationCountdownDialog();

  @override
  State<_DeviationCountdownDialog> createState() =>
      _DeviationCountdownDialogState();
}

class _DeviationCountdownDialogState extends State<_DeviationCountdownDialog> {
  static const int countdownSeconds = 10;

  int remainingSeconds = countdownSeconds;
  Timer? countdownTimer;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();

    countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _resolved) return;

      if (remainingSeconds <= 1) {
        _resolve(_DeviationResult.timeout);
        return;
      }

      setState(() {
        remainingSeconds--;
      });
    });
  }

  void _resolve(_DeviationResult result) {
    if (!mounted || _resolved) return;
    _resolved = true;
    countdownTimer?.cancel();
    final dialogRoute = ModalRoute.of<_DeviationResult>(context);
    final navigator = dialogRoute?.navigator;
    if (dialogRoute == null || navigator == null) return;
    if (dialogRoute.isCurrent) {
      navigator.pop(result);
    } else if (dialogRoute.isActive) {
      // Si otra ruta cubre el diálogo, cerrar solo este diálogo.
      navigator.removeRoute(dialogRoute, result);
    }
  }

  @override
  void dispose() {
    countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        icon: const Icon(
          Icons.warning_amber_rounded,
          color: RumboColors.alerta,
          size: 48,
        ),
        title: const Text(
          '¡Te alejaste de la ruta!',
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Detectamos una desviación simulada. '
              '¿Te encuentras bien?',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Text(
              '$remainingSeconds',
              style: const TextStyle(
                fontSize: 54,
                fontWeight: FontWeight.w900,
                color: RumboColors.alerta,
              ),
            ),
            const Text(
              'segundos restantes',
              style: TextStyle(color: RumboColors.musgo),
            ),
            const SizedBox(height: 14),
            LinearProgressIndicator(
              value: remainingSeconds / countdownSeconds,
              minHeight: 7,
              color: RumboColors.alerta,
            ),
            const SizedBox(height: 16),
            const Text(
              'Si no respondes, se guardará automáticamente una alerta '
              'simulada por desvío. No se enviarán notificaciones reales.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => _resolve(_DeviationResult.needHelp),
            child: const Text('Necesito ayuda'),
          ),
          FilledButton(
            onPressed: () => _resolve(_DeviationResult.safe),
            child: const Text('Estoy bien'),
          ),
        ],
      ),
    );
  }
}
