import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/injection_container.dart';
import '../../../chat/presentation/bloc/chat_bloc.dart';
import '../../../chat/presentation/screens/chat_screen.dart';

import '../../../auth/presentation/bloc/auth/auth_bloc.dart';
import '../../../enrollments/domain/entities/enrollment_entity.dart';
import '../../../enrollments/presentation/bloc/enrollments_bloc.dart';

import '../../../../shared/components/avatar_stack.dart';
import '../../../../shared/components/kpi_card.dart';
import '../../../../shared/components/section_title.dart';
import '../../../../shared/components/tag.dart';
import '../../../../shared/theme/rumbo_colors.dart';
import '../../../../shared/utils/name_utils.dart';
import '../../domain/entities/plan_entity.dart';
import '../bloc/plans_bloc.dart';
import '../components/hero_art.dart';
import '../components/plan_artwork.dart';
import '../models/plan.dart';
import 'plan_editor_page.dart';

/// Detalle visual único de RUMBO.
///
/// [PlanDetailScreen.byId] y [PlanDetailScreen.fromEntity] consultan el mismo
/// detalle por UUID. El constructor legado conserva el flujo de la maqueta.
class PlanDetailScreen extends StatefulWidget {
  const PlanDetailScreen({
    super.key,
    required Plan plan,
    required this.organizerOwnPlan,
    required this.joined,
    required bool Function() onJoinToggle,
    required VoidCallback onOpenChat,
    this.onStartRoute,
  }) : _legacyPlan = plan,
       _id = null,
       _realPlan = null,
       _onJoinToggle = onJoinToggle,
       _onOpenChat = onOpenChat;

  const PlanDetailScreen.fromEntity({
    super.key,
    required PlanEntity plan,
    this.organizerOwnPlan = false,
  }) : _realPlan = plan,
       _id = null,
       _legacyPlan = null,
       joined = false,
       _onJoinToggle = null,
       _onOpenChat = null,
       onStartRoute = null;

  const PlanDetailScreen.byId({
    super.key,
    required String planId,
    this.organizerOwnPlan = false,
  }) : _id = planId,
       _realPlan = null,
       _legacyPlan = null,
       joined = false,
       _onJoinToggle = null,
       _onOpenChat = null,
       onStartRoute = null;

  final Plan? _legacyPlan;
  final PlanEntity? _realPlan;
  final String? _id;
  String? get _planId => _id ?? _realPlan?.id;
  final bool organizerOwnPlan;
  final bool joined;
  final bool Function()? _onJoinToggle;
  final VoidCallback? _onOpenChat;
  final VoidCallback? onStartRoute;

  @override
  State<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends State<PlanDetailScreen> {
  late bool _joined;
  PlanDetailState? _detailBeforeRequest;

  @override
  void initState() {
    super.initState();
    _joined = widget.joined;
    _requestDetail();
  }

  void _requestDetail() {
    final id = widget._planId;
    if (id == null) return;
    final bloc = context.read<PlansBloc>();
    _detailBeforeRequest = bloc.state.detail;
    bloc.add(PlansDetailRequested(id));
  }

  @override
  void didUpdateWidget(covariant PlanDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._planId != widget._planId) _requestDetail();
    if (oldWidget.joined != widget.joined) {
      _joined = widget.joined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = widget._planId;
    if (id == null) {
      // El flujo temporal de Mis planes no necesita PlansBloc.
      return _detail(context, real: null, legacy: widget._legacyPlan!);
    }

    return BlocConsumer<PlansBloc, PlansState>(
      listenWhen: (previous, current) =>
          previous.detail != current.detail && current.detail?.plan?.id == id,
      listener: (context, _) =>
          context.read<EnrollmentsBloc>().add(EnrollmentsPlanRequested(id)),
      builder: (context, state) {
        final detail =
            state.detail?.id == id && state.detail != _detailBeforeRequest
            ? state.detail
            : null;
        final current = detail?.plan;
        if (current == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Detalle del plan')),
            body: Center(
              child: detail?.error == null
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('No se pudo consultar este plan.'),
                        TextButton(
                          onPressed: _requestDetail,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
            ),
          );
        }
        String? activityName;
        for (final activity in state.activities) {
          if (activity.id == current.activityTypeId) {
            activityName = activity.name;
            break;
          }
        }
        return BlocBuilder<EnrollmentsBloc, EnrollmentsState>(
          builder: (context, enrollments) => _detail(
            context,
            real: current,
            legacy: null,
            activityName: activityName,
            enrollments: enrollments,
          ),
        );
      },
    );
  }

  Widget _detail(
    BuildContext context, {
    required PlanEntity? real,
    required Plan? legacy,
    String? activityName,
    EnrollmentsState? enrollments,
  }) {
    final title = real?.title ?? legacy!.titulo;
    final organizerName = real?.organizerName;
    final hasOrganizerName = organizerName != null && organizerName.isNotEmpty;
    final cancelled = real?.status == PlanStatus.cancelled;
    final place = real?.place ?? legacy!.lugar;
    final description = real?.description ?? legacy!.descripcion;
    final difficulty = real == null
        ? legacy!.dificultad
        : switch (real.difficulty) {
            PlanDifficulty.easy => 'Suave',
            PlanDifficulty.medium => 'Media',
            PlanDifficulty.hard => 'Exigente',
            null => null,
          };
    final distance = real == null
        ? legacy!.distancia
        : real.distanceKm == null
        ? null
        : '${_formatDistance(real.distanceKm!)} km';
    final date = real == null ? legacy!.fecha : _formatDate(real.startsAt);
    final price = real == null
        ? legacy!.precio == 'Gratis'
              ? 'Gratis'
              : legacy!.precio
        : _formatBudget(real.budgetPerPerson);
    final tags = real == null
        ? legacy!.tags
        : <String>[
            if (activityName != null) activityName,
            if (difficulty != null) difficulty,
            if (real.mode != null)
              real.mode == PlanMode.private ? 'Privado' : 'Público',
            if (real.status != PlanStatus.published) _statusLabel(real.status),
          ];

    final metrics = <({String value, String label})>[
      if (distance != null) (value: distance, label: 'distancia'),
      if (difficulty != null) (value: difficulty, label: 'dificultad'),
      if (real != null && real.maxParticipants != null)
        (value: '${real.maxParticipants}', label: 'cupos máx.'),
    ];

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 250,
            pinned: true,
            foregroundColor: Colors.white,
            flexibleSpace: FlexibleSpaceBar(
              background: real == null
                  ? HeroArt(plan: legacy!, showText: false)
                  : PlanArtwork(plan: real),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 145),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (tags.isNotEmpty)
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: tags
                          .map(
                            (value) => Tag(
                              value,
                              warn: value == 'Exigente' || value == 'Cancelado',
                            ),
                          )
                          .toList(),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(place, style: const TextStyle(color: RumboColors.musgo)),
                  if (metrics.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        for (var i = 0; i < metrics.length; i++) ...[
                          if (i != 0) const SizedBox(width: 8),
                          Expanded(
                            child: KpiCard(
                              value: metrics[i].value,
                              label: metrics[i].label,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (real != null)
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: RumboColors.monte2,
                          child: hasOrganizerName
                              ? Text(
                                  initials(organizerName),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                              : const Icon(
                                  Icons.person_outline,
                                  color: Colors.white,
                                ),
                        ),
                        title: Text(
                          hasOrganizerName
                              ? organizerName
                              : 'Nombre no disponible',
                        ),
                        subtitle: const Text('Organizador del plan'),
                        trailing: const Tag('Organiza'),
                      ),
                    )
                  else
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: RumboColors.monte2,
                          child: Text(
                            initials(legacy!.organizador),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          legacy!.organizador,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(legacy!.rolOrganizador),
                        trailing: const Tag('Organiza'),
                      ),
                    ),
                  const SectionTitle('Cómo es la salida'),
                  Text(description, style: const TextStyle(height: 1.62)),
                  const SectionTitle('Información de la actividad'),
                  Card(
                    child: Column(
                      children: [
                        _infoRow(Icons.event_outlined, 'Fecha y hora', date),
                        if (real != null && real.mode != null && !cancelled)
                          _infoRow(
                            Icons.lock_outline,
                            'Modalidad',
                            real.mode == PlanMode.private
                                ? 'Privado · requiere aprobación'
                                : 'Público · inscripción directa',
                          ),
                        if (real != null)
                          _infoRow(
                            Icons.people_outline,
                            'Participantes',
                            'Mín. ${real.minParticipants ?? 'Por definir'} · '
                                'máx. ${real.maxParticipants ?? 'Por definir'}',
                          ),
                        _infoRow(
                          Icons.payments_outlined,
                          'Presupuesto estimado por persona',
                          price,
                        ),
                      ],
                    ),
                  ),
                  if (legacy != null && legacy.llevar.isNotEmpty) ...[
                    const SectionTitle('Qué llevar'),
                    for (final item in legacy.llevar)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('•  '),
                            Expanded(child: Text(item)),
                          ],
                        ),
                      ),
                  ],
                  if (real != null)
                    _buildChatAccess(context, real, enrollments),
                  if (cancelled)
                    const Card(
                      child: ListTile(
                        title: Text('El organizador canceló esta actividad.'),
                        subtitle: Text(
                          'Las inscripciones se conservan como historial.',
                        ),
                      ),
                    )
                  else ...[
                    const SectionTitle('Quiénes van'),
                    real == null
                        ? _legacyParticipants(legacy!)
                        : Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Cupos ocupados: '
                                    '${enrollments?.availabilityByPlan[real.id]?.occupied.toString() ?? '...'} '
                                    '/ ${real.maxParticipants?.toString() ?? 'Por definir'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    enrollments?.availabilityByPlan[real.id] ==
                                            null
                                        ? 'Consultando disponibilidad...'
                                        : '${enrollments!.availabilityByPlan[real.id]!.remaining} cupos disponibles',
                                    style: const TextStyle(
                                      color: RumboColors.musgo,
                                    ),
                                  ),
                                  if (enrollments
                                          ?.ownByPlan[real.id]
                                          ?.isActive ==
                                      true) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      enrollments!.ownByPlan[real.id]!.status ==
                                              EnrollmentStatus.pending
                                          ? 'Tu solicitud está pendiente de aprobación.'
                                          : 'Tu inscripción está confirmada.',
                                    ),
                                  ],
                                  if (real.minParticipants != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Mínimo para realizar la actividad: '
                                      '${real.minParticipants} personas.',
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomSheet: _bottomBar(
        context,
        real: real,
        legacy: legacy,
        price: price,
        enrollments: enrollments,
      ),
      floatingActionButton:
          legacy != null && _joined && widget.onStartRoute != null
          ? FloatingActionButton.extended(
              onPressed: widget.onStartRoute,
              icon: const Icon(Icons.navigation_outlined),
              label: const Text('Iniciar ruta'),
            )
          : null,
    );
  }

  Widget _buildChatAccess(
    BuildContext context,
    PlanEntity plan,
    EnrollmentsState? enrollments,
  ) {
    final authState = context.watch<AuthBloc>().state;

    if (authState is! AuthAuthenticated) {
      return const SizedBox.shrink();
    }

    final userId = authState.user.id;

    final isOwner = plan.organizerId == userId;

    final isConfirmed =
        enrollments?.ownByPlan[plan.id]?.status == EnrollmentStatus.confirmed;

    if (!isOwner && !isConfirmed) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Chat del grupo'),
        OutlinedButton.icon(
          icon: const Icon(Icons.chat_bubble_outline),
          label: const Text('Abrir chat del grupo'),
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => BlocProvider<ChatBloc>(
                  create: (_) => locator<ChatBloc>(),
                  child: ChatScreen.forPlan(
                    planId: plan.id,
                    currentUserId: userId,
                    planTitle: plan.title,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _infoRow(IconData icon, String label, String value) => ListTile(
    leading: Icon(icon, color: RumboColors.monte2),
    title: Text(label, style: const TextStyle(fontSize: 12)),
    subtitle: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
  );

  Widget _legacyParticipants(Plan plan) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const AvatarStack(),
              Text(
                '${plan.van} de ${plan.cupos} cupos',
                style: const TextStyle(color: RumboColors.musgo, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: plan.cupos > 0
                ? (plan.van / plan.cupos).clamp(0.0, 1.0)
                : 0.0,
            minHeight: 6,
            borderRadius: BorderRadius.circular(10),
          ),
          const SizedBox(height: 9),
          const Text(
            'Inscripciones temporales de la maqueta. '
            'Se reemplazarán por Enrollments.',
            style: TextStyle(color: RumboColors.musgo, fontSize: 12.5),
          ),
        ],
      ),
    ),
  );

  Widget _bottomBar(
    BuildContext context, {
    required PlanEntity? real,
    required Plan? legacy,
    required String price,
    EnrollmentsState? enrollments,
  }) {
    final enrollment = real == null ? null : enrollments?.ownByPlan[real.id];
    final availability = real == null
        ? null
        : enrollments?.availabilityByPlan[real.id];
    final authState = context.read<AuthBloc>().state;
    final ownsReal =
        real != null &&
        (widget.organizerOwnPlan ||
            (authState is AuthAuthenticated &&
                authState.user.id == real.organizerId));
    final isBusy = real != null && enrollments?.busyPlanId == real.id;
    final hasFutureStart = real?.startsAt?.isAfter(DateTime.now()) == true;
    final canEditReal =
        real != null &&
        ownsReal &&
        (real.status == PlanStatus.draft ||
            real.status == PlanStatus.published);
    final isLegacy = legacy != null;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          boxShadow: const [BoxShadow(blurRadius: 16, color: Colors.black12)],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    price,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                  Text(
                    real != null
                        ? 'por persona · estimado'
                        : 'presupuesto estimado',
                    style: const TextStyle(
                      color: RumboColors.musgo,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              flex: 2,
              child: FilledButton(
                onPressed: isLegacy
                    ? _legacyJoinAction
                    : canEditReal
                    ? () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: const Text('Editar plan')),
                            body: PlanEditorPage(initial: real),
                          ),
                        ),
                      )
                    : real == null ||
                          real.status != PlanStatus.published ||
                          ownsReal ||
                          isBusy ||
                          availability == null
                    ? null
                    : enrollment?.isActive == true
                    ? () => _cancelRealEnrollment(real)
                    : !hasFutureStart || availability.isFull
                    ? null
                    : () {
                        // La fecha puede haber pasado con el detalle abierto.
                        if (!real.startsAt!.isAfter(DateTime.now())) {
                          setState(() {});
                          return;
                        }
                        context.read<EnrollmentsBloc>().add(
                          EnrollmentsJoinRequested(real.id),
                        );
                      },
                child: Text(
                  isLegacy
                      ? widget.organizerOwnPlan
                            ? 'Gestionar inscritos'
                            : _joined
                            ? 'Desunirme'
                            : legacy!.van >= legacy!.cupos
                            ? 'Sin cupos'
                            : 'Unirme al plan'
                      : canEditReal
                      ? 'Editar plan'
                      : real?.status == PlanStatus.cancelled
                      ? 'Plan cancelado'
                      : isBusy
                      ? 'Procesando...'
                      : enrollment?.status == EnrollmentStatus.pending
                      ? 'Retirar solicitud'
                      : enrollment?.status == EnrollmentStatus.confirmed
                      ? 'Cancelar inscripción'
                      : ownsReal
                      ? 'Tu plan'
                      : real!.status != PlanStatus.published
                      ? _statusLabel(real.status)
                      : !hasFutureStart
                      ? 'Inscripciones cerradas'
                      : availability == null
                      ? 'Consultando cupos...'
                      : availability.isFull
                      ? 'Sin cupos'
                      : real.mode == PlanMode.private
                      ? 'Solicitar cupo'
                      : 'Unirme al plan',
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cancelRealEnrollment(PlanEntity plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancelar inscripción'),
        content: Text('¿Quieres cancelar tu inscripción en ${plan.title}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancelar inscripción'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    context.read<EnrollmentsBloc>().add(EnrollmentsCancelRequested(plan.id));
  }

  Future<void> _legacyJoinAction() async {
    final plan = widget._legacyPlan!;
    if (widget.organizerOwnPlan) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vista de gestión del plan.')),
      );
      return;
    }
    final success = widget._onJoinToggle?.call() ?? false;
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay cupos disponibles.')),
      );
      return;
    }
    setState(() => _joined = !_joined);
    if (!_joined) return;
    final openChat = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Te uniste al plan'),
        content: Text(
          'Ya eres parte del grupo de ${plan.titulo}. '
          'Puedes abrir el chat del grupo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cerrar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Abrir chat'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (openChat == true) widget._onOpenChat?.call();
  }
}

String _formatDate(DateTime? date) {
  if (date == null) return 'Por definir';
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$day/$month/${local.year} · $hour:$minute';
}

String _formatDistance(double km) {
  if (km == km.roundToDouble()) return km.toStringAsFixed(0);
  return km.toStringAsFixed(1);
}

String _formatBudget(double? amount) {
  if (amount == null) return 'Por definir';
  if (amount == 0) return 'Gratis';
  final digits = amount
      .toStringAsFixed(0)
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return '\$$digits COP';
}

String _statusLabel(PlanStatus status) => switch (status) {
  PlanStatus.draft => 'Borrador',
  PlanStatus.published => 'Publicado',
  PlanStatus.cancelled => 'Cancelado',
  PlanStatus.finished => 'Finalizado',
};
