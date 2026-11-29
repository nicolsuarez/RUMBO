import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../plans/domain/entities/plan_entity.dart';
import '../../../plans/presentation/screens/plan_detail_screen.dart';
import '../../../routes/domain/entities/route_simulation_rate.dart';
import '../../../routes/presentation/screens/route_simulation_screen.dart';
import '../../domain/entities/enrollment_entity.dart';
import '../bloc/enrollments_bloc.dart';

/// US-06 y US-07: lista persistente de las inscripciones del usuario.
class MyEnrollmentsScreen extends StatelessWidget {
  const MyEnrollmentsScreen({super.key, required this.onExplore});
  final VoidCallback onExplore;

  Future<void> _cancel(BuildContext context, EnrollmentEntity item) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar inscripción'),
        content: Text(
          '¿Quieres cancelar tu participación en '
          '${item.planTitle ?? 'este plan'}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );
    if (yes == true && context.mounted) {
      context.read<EnrollmentsBloc>().add(
        EnrollmentsCancelRequested(item.planId),
      );
    }
  }

  Future<void> _open(BuildContext context, EnrollmentEntity item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlanDetailScreen.byId(planId: item.planId),
      ),
    );
    if (context.mounted) {
      context.read<EnrollmentsBloc>().add(const EnrollmentsLoadRequested());
    }
  }

  bool _canStartRoute(EnrollmentEntity item) =>
      item.status == EnrollmentStatus.confirmed &&
      item.planStatus == PlanStatus.published &&
      RouteSimulationRate.hasDistance(item.planDistanceKm);

  Widget _routeAccess(BuildContext context, EnrollmentEntity item) {
    final canStart = _canStartRoute(item);
    if (!canStart && item.existingRouteId == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: OutlinedButton.icon(
        icon: const Icon(Icons.navigation_outlined),
        label: const Text('Consultar recorrido'),
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RouteSimulationScreen(
                planId: item.planId,
                userId: item.userId,
                title: item.planTitle ?? 'Recorrido',
                place: item.planPlace ?? '',
                canStart: canStart,
                totalDistanceKm: item.planDistanceKm,
              ),
            ),
          );
          if (context.mounted) {
            context.read<EnrollmentsBloc>().add(
              const EnrollmentsLoadRequested(),
            );
          }
        },
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<EnrollmentsBloc, EnrollmentsState>(
    builder: (context, state) {
      final items = state.mine;
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
        children: [
          const Text(
            'Mis planes',
            style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          const Text('Tus inscripciones guardadas en Supabase y su estado.'),
          const SizedBox(height: 10),
          Row(
            children: [
              Text('${items.length} inscripciones'),
              const Spacer(),
              TextButton.icon(
                onPressed: state.loading
                    ? null
                    : () => context.read<EnrollmentsBloc>().add(
                        const EnrollmentsLoadRequested(),
                      ),
                icon: const Icon(Icons.refresh),
                label: const Text('Actualizar'),
              ),
            ],
          ),
          if (state.loading) const LinearProgressIndicator(),
          if (state.error != null) ...[
            const SizedBox(height: 10),
            Text(
              'Error: ${state.error}',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (items.isEmpty && !state.loading) ...[
            const SizedBox(height: 24),
            const Icon(Icons.hiking_outlined, size: 55),
            const SizedBox(height: 12),
            const Center(child: Text('Aún no tienes inscripciones.')),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: onExplore,
              child: const Text('Explorar planes'),
            ),
          ],
          for (final item in items) ...[
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  ListTile(
                    title: Text(item.planTitle ?? 'Plan'),
                    subtitle: Text(
                      [
                        if (item.planPlace != null) item.planPlace!,
                        if (item.planStartsAt != null)
                          _date(item.planStartsAt!),
                        if (item.planStatus == PlanStatus.cancelled)
                          'Inscripción: ${_label(item.status).toLowerCase()} (historial)',
                      ].join(' · '),
                    ),
                    trailing: item.planStatus == PlanStatus.cancelled
                        ? Chip(
                            label: const Text('Plan cancelado'),
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.errorContainer,
                          )
                        : Chip(
                            label: Text(
                              item.status == EnrollmentStatus.cancelled
                                  ? 'Inscripción cancelada'
                                  : _label(item.status),
                            ),
                          ),
                    onTap: () => _open(context, item),
                  ),
                  _routeAccess(context, item),
                  if (item.isActive && item.planStatus != PlanStatus.cancelled)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          onPressed: state.busyPlanId != null
                              ? null
                              : () => _cancel(context, item),
                          child: Text(
                            item.status == EnrollmentStatus.pending
                                ? 'Retirar solicitud'
                                : 'Cancelar inscripción',
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

String _label(EnrollmentStatus status) => switch (status) {
  EnrollmentStatus.pending => 'Pendiente',
  EnrollmentStatus.confirmed => 'Confirmada',
  EnrollmentStatus.cancelled => 'Cancelada',
  EnrollmentStatus.rejected => 'Rechazada',
};

String _date(DateTime value) {
  final d = value.toLocal();
  return '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';
}
