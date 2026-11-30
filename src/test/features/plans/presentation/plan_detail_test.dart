import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rumbo/core/di/injection_container.dart';
import 'package:rumbo/features/auth/domain/entities/rumbo_user.dart';
import 'package:rumbo/features/auth/presentation/bloc/auth/auth_bloc.dart';
import 'package:rumbo/features/chat/domain/entities/message_entity.dart';
import 'package:rumbo/features/chat/domain/repositories/chat_repository.dart';
import 'package:rumbo/features/chat/domain/usecases/chat_usecases.dart';
import 'package:rumbo/features/chat/presentation/bloc/chat_bloc.dart';
import 'package:rumbo/features/chat/presentation/screens/chat_screen.dart';
import 'package:rumbo/features/enrollments/domain/entities/enrollment_entity.dart';
import 'package:rumbo/features/enrollments/domain/repositories/enrollment_repository.dart';
import 'package:rumbo/features/enrollments/domain/usecases/enrollment_usecases.dart';
import 'package:rumbo/features/enrollments/presentation/bloc/enrollments_bloc.dart';
import 'package:rumbo/features/enrollments/presentation/screens/my_enrollments_screen.dart';
import 'package:rumbo/features/enrollments/presentation/screens/organizer_requests_screen.dart';
import 'package:rumbo/features/plans/domain/entities/activity_type.dart';
import 'package:rumbo/features/plans/domain/entities/plan_entity.dart';
import 'package:rumbo/features/plans/domain/entities/plan_input.dart';
import 'package:rumbo/features/plans/domain/repositories/plan_image_repository.dart';
import 'package:rumbo/features/plans/domain/repositories/plan_repository.dart';
import 'package:rumbo/features/plans/domain/usecases/plan_usecases.dart';
import 'package:rumbo/features/plans/presentation/bloc/plans_bloc.dart';
import 'package:rumbo/features/plans/presentation/screens/plan_detail_screen.dart';

const a = '93100000-0000-4000-8000-000000000001';
const b = '93100000-0000-4000-8000-000000000002';

PlanEntity plan(
  String id, {
  String title = 'Detalle actual',
  String organizerId = 'owner',
  String? organizerName,
  PlanStatus status = PlanStatus.published,
  bool future = false,
}) => PlanEntity(
  id: id,
  organizerId: organizerId,
  organizerName: organizerName,
  title: title,
  description: 'Descripción',
  place: 'Cali',
  status: status,
  startsAt: DateTime.now().add(Duration(days: future ? 1 : -1)),
  createdAt: DateTime(2025),
  updatedAt: DateTime(2025),
);

class _Repo extends Fake implements PlanRepository {
  final rows = <String, PlanEntity>{};
  final pending = <String, Completer<PlanEntity>>{};
  final listed = [plan(a, title: 'Copia del listado', future: true)];
  @override
  Future<PlanEntity> getPlanById(String planId) async =>
      pending[planId]?.future ??
      rows[planId] ??
      (throw StateError('No disponible'));
  @override
  Future<List<PlanEntity>> getOrganizerPlans(String organizerId) async =>
      listed;
  @override
  Future<List<PlanEntity>> getPublishedPlans() async => listed;
  @override
  Future<List<ActivityType>> getActivityTypes() async => [];
  @override
  Future<PlanEntity> cancelPlan(String planId) async =>
      rows[planId] = plan(planId, status: PlanStatus.cancelled);
  @override
  Future<PlanEntity> updatePlan(
    String planId,
    PlanInput input, {
    required bool publish,
  }) async => rows[planId] = plan(
    planId,
    title: input.title,
    status: publish ? PlanStatus.published : PlanStatus.draft,
  );
}

class _Images extends Fake implements PlanImageRepository {}

class _Auth extends Fake implements AuthBloc {
  _Auth(this.userId);
  final String userId;
  @override
  AuthState get state => AuthAuthenticated(
    RumboUser(
      id: userId,
      name: 'Prueba',
      email: 'prueba@example.test',
      phone: '',
      username: 'prueba',
      birthDate: DateTime(1990),
      role: userId == 'owner' ? 'organizador' : 'participante',
      interests: const [],
    ),
  );
  @override
  Stream<AuthState> get stream => const Stream.empty();
}

class _Enrollments extends Fake implements EnrollmentsBloc {
  _Enrollments({this.confirmed = false});
  final bool confirmed;
  final requested = <String>[];
  @override
  void add(EnrollmentsEvent event) =>
      requested.add((event as EnrollmentsPlanRequested).planId);
  @override
  EnrollmentsState get state => EnrollmentsState(
    ownByPlan: {
      if (confirmed)
        a: EnrollmentEntity(
          id: 'enrollment',
          userId: 'member',
          planId: a,
          status: EnrollmentStatus.confirmed,
          enrolledAt: DateTime(2025),
        ),
    },
    availabilityByPlan: const {
      a: PlanAvailability(occupied: 0, capacity: 3, pendingRequests: 0),
    },
  );
  @override
  Stream<EnrollmentsState> get stream => const Stream.empty();
}

class _EnrollmentRows extends Fake implements EnrollmentRepository {
  _EnrollmentRows(this.rows);
  final Map<String, EnrollmentEntity> rows;
  @override
  Future<List<EnrollmentEntity>> myEnrollments() async => rows.values.toList();
  @override
  Future<EnrollmentEntity?> myEnrollmentForPlan(String planId) async =>
      rows[planId];
  @override
  Future<List<EnrollmentEntity>> pendingRequests(String planId) async => [
    if (rows[planId]?.status == EnrollmentStatus.pending) rows[planId]!,
  ];
  @override
  Future<PlanAvailability> availabilityForPlan(String planId) async {
    if (!rows.containsKey(planId)) throw StateError('UUID inesperado: $planId');
    return const PlanAvailability(occupied: 1, capacity: 3, pendingRequests: 0);
  }
}

class _ChatReads extends Fake implements ChatRepository {
  _ChatReads(this.allowedId);
  final String allowedId;
  final checks = <String>[];
  @override
  Future<bool> canAccessChat(String planId) async {
    checks.add(planId);
    return planId == allowedId;
  }

  @override
  Future<List<MessageEntity>> getMessages(String planId) async {
    if (planId != allowedId) throw StateError('Conversación incorrecta');
    return [];
  }
}

void main() {
  late _Repo repo;
  late PlansBloc bloc;
  void init() {
    repo = _Repo();
    final images = _Images();
    bloc = PlansBloc(
      getPlanById: GetPlanByIdUseCase(repo),
      getPublishedPlans: GetPublishedPlansUseCase(repo),
      getOrganizerPlans: GetOrganizerPlansUseCase(repo),
      getActivityTypes: GetActivityTypesUseCase(repo),
      createPlan: CreatePlanUseCase(repo, images),
      updatePlan: UpdatePlanUseCase(repo, images),
      cancelPlan: CancelPlanUseCase(repo),
      finishPlan: FinishPlanUseCase(repo),
      deleteDraft: DeleteDraftUseCase(repo, images),
    );
    addTearDown(() => bloc.close());
  }

  Future<PlansState> dispatch(
    PlansEvent event,
    bool Function(PlansState) until,
  ) {
    final result = bloc.stream.firstWhere(until);
    bloc.add(event);
    return result;
  }

  Widget screen(
    Widget child,
    EnrollmentsBloc enrollments, {
    String userId = 'member',
  }) => MultiBlocProvider(
    providers: [
      BlocProvider<PlansBloc>.value(value: bloc),
      BlocProvider<AuthBloc>.value(value: _Auth(userId)),
      BlocProvider<EnrollmentsBloc>.value(value: enrollments),
    ],
    child: MaterialApp(home: child),
  );

  testWidgets(
    'el nombre del organizador sigue al UUID y no se reutiliza si falta',
    (tester) async {
      init();
      final enrollments = _Enrollments();
      repo.rows[a] = plan(a, organizerName: 'Ana Organiza');
      final next = repo.pending[b] = Completer<PlanEntity>();

      Future<void> open(String planId) => tester.pumpWidget(
        screen(PlanDetailScreen.byId(planId: planId), enrollments),
      );

      await open(a);
      await tester.pumpAndSettle();
      expect(find.text('Ana Organiza'), findsOneWidget);
      expect(find.text('AO'), findsOneWidget);

      await open(b);
      await tester.pump();
      expect(find.text('Ana Organiza'), findsNothing);
      next.complete(
        plan(b, organizerId: 'owner-b', organizerName: 'Bruno Ríos'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bruno Ríos'), findsOneWidget);
      expect(find.text('BR'), findsOneWidget);
      expect(find.text('Organizador del plan'), findsOneWidget);
      expect(find.text('Ana Organiza'), findsNothing);

      repo.rows[a] = plan(a);
      await open(a);
      await tester.pumpAndSettle();
      expect(find.text('Nombre no disponible'), findsOneWidget);
      expect(find.text('Ana Organiza'), findsNothing);
      expect(find.text('Bruno Ríos'), findsNothing);
    },
  );

  Future<void> verifyChat(
    WidgetTester tester,
    String planId,
    String userId,
  ) async {
    final chat = _ChatReads(planId);
    locator.registerFactory<ChatBloc>(
      () => ChatBloc(
        canAccessChat: CanAccessChat(chat),
        getMessages: GetMessages(chat),
        sendMessage: SendMessage(chat),
      ),
    );
    addTearDown(() => locator.unregister<ChatBloc>());
    final open = find.text('Abrir chat del grupo');
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    final page = tester.widget<ChatScreen>(find.byType(ChatScreen));
    expect(page.planId, planId);
    expect(page.currentUserId, userId);
    expect(chat.checks, [planId]);
    expect(find.text('No hay mensajes todavía.'), findsOneWidget);
  }

  EnrollmentsBloc loadEnrollments(_EnrollmentRows rows) {
    final enrollments = EnrollmentsBloc(
      enrollInPlan: EnrollInPlanUseCase(rows),
      getMyEnrollments: GetMyEnrollmentsUseCase(rows),
      cancelEnrollment: CancelEnrollmentUseCase(rows),
      checkPlanAvailability: CheckPlanAvailabilityUseCase(rows),
      getMyEnrollmentForPlan: GetMyEnrollmentForPlanUseCase(rows),
      getPendingRequests: GetPendingRequestsUseCase(rows),
      resolveEnrollmentRequest: ResolveEnrollmentRequestUseCase(rows),
    )..add(const EnrollmentsLoadRequested());
    addTearDown(enrollments.close);
    return enrollments;
  }

  for (final membership in [
    EnrollmentStatus.confirmed,
    EnrollmentStatus.pending,
  ]) {
    testWidgets(
      'Actualizar Mis planes muestra la cancelación sin cambiar $membership',
      (tester) async {
        init();
        EnrollmentEntity item(PlanStatus status) => EnrollmentEntity(
          id: 'inscripción-a',
          planId: a,
          userId: 'member',
          status: membership,
          planStatus: status,
          planTitle: 'Salida A',
          planDistanceKm: 5,
          enrolledAt: DateTime(2025),
        );
        final rows = _EnrollmentRows({
          a: item(PlanStatus.published),
          b: EnrollmentEntity(
            id: 'inscripción-b',
            planId: b,
            userId: 'member',
            status: EnrollmentStatus.cancelled,
            planStatus: PlanStatus.published,
            planTitle: 'Salida B',
            enrolledAt: DateTime(2025),
          ),
        });
        final enrollments = loadEnrollments(rows);
        final confirmed = membership == EnrollmentStatus.confirmed;
        final action = find.text(
          confirmed ? 'Cancelar inscripción' : 'Retirar solicitud',
        );
        await tester.pumpWidget(
          screen(
            Scaffold(body: MyEnrollmentsScreen(onExplore: () {})),
            enrollments,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Plan cancelado'), findsNothing);
        expect(action, findsOneWidget);
        expect(
          find.text('Consultar recorrido'),
          confirmed ? findsOneWidget : findsNothing,
        );
        expect(find.text('Inscripción cancelada'), findsOneWidget);

        rows.rows[a] = item(PlanStatus.cancelled);
        repo.rows[a] = plan(a, status: PlanStatus.cancelled, future: true);
        await tester.tap(find.text('Actualizar'));
        await tester.pumpAndSettle();
        expect(find.text('Plan cancelado'), findsOneWidget);
        expect(
          find.text(
            confirmed
                ? 'Inscripción: confirmada (historial)'
                : 'Inscripción: pendiente (historial)',
          ),
          findsOneWidget,
        );
        expect(find.text('Inscripción cancelada'), findsOneWidget);
        expect(action, findsNothing);
        expect(find.text('Consultar recorrido'), findsNothing);
        await tester.tap(find.text('Salida A'));
        await tester.pumpAndSettle();
        expect(find.text('Plan cancelado'), findsOneWidget);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        expect(find.textContaining('cupos disponibles'), findsNothing);
        expect(find.text('Quiénes van'), findsNothing);
        expect(action, findsNothing);
        expect(
          find.text('Abrir chat del grupo'),
          confirmed ? findsOneWidget : findsNothing,
        );
      },
    );
  }

  testWidgets(
    'solicitudes: refrescar después de la cancelación conserva la fila y retira las acciones',
    (tester) async {
      init();
      EnrollmentEntity request(PlanStatus status) => EnrollmentEntity(
        id: 'inscripción',
        userId: 'participante',
        planId: a,
        status: EnrollmentStatus.pending,
        enrolledAt: DateTime(2025),
        planStatus: status,
      );
      final rows = _EnrollmentRows({a: request(PlanStatus.published)});
      await tester.pumpWidget(
        screen(
          OrganizerRequestsScreen(plan: plan(a, future: true)),
          loadEnrollments(rows),
          userId: 'owner',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aprobar'), findsOneWidget);
      rows.rows[a] = request(PlanStatus.cancelled);
      await tester.tap(find.text('Actualizar solicitudes'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Solicitud pendiente (historial)'),
        findsOneWidget,
      );
      expect(find.text('Aprobar'), findsNothing);
      expect(find.text('Rechazar'), findsNothing);
    },
  );

  for (final (status, otherMembership) in [
    (PlanStatus.published, EnrollmentStatus.pending),
    (PlanStatus.cancelled, EnrollmentStatus.cancelled),
    (PlanStatus.finished, EnrollmentStatus.rejected),
  ]) {
    testWidgets(
      'Mis planes → detalle $status → chat confirmado; la inscripción $otherMembership de otro plan no da acceso',
      (tester) async {
        init();
        final rows = _EnrollmentRows({
          for (final id in [a, b])
            id: EnrollmentEntity(
              id: 'inscripción-$id',
              userId: 'member',
              planId: id,
              status: id == a ? EnrollmentStatus.confirmed : otherMembership,
              enrolledAt: DateTime(2025),
              planTitle: 'Inscripción $id',
              planStatus: status,
              existingRouteId: id == a && status == PlanStatus.cancelled
                  ? 'recorrido-anterior'
                  : null,
            ),
        });
        final enrollments = loadEnrollments(rows);
        repo.rows[a] = plan(a, status: status, title: 'Ruta A');
        repo.rows[b] = plan(b, status: status, title: 'Ruta B');
        await tester.pumpWidget(
          screen(
            Scaffold(body: MyEnrollmentsScreen(onExplore: () {})),
            enrollments,
          ),
        );
        await tester.pumpAndSettle();
        expect(bloc.state.published, isEmpty);
        expect(bloc.state.mine, isEmpty);
        if (status == PlanStatus.cancelled) {
          expect(find.text('Consultar recorrido'), findsOneWidget);
        }
        await tester.tap(find.text('Inscripción $a'));
        await tester.pumpAndSettle();
        expect(find.text('Ruta A'), findsOneWidget);
        expect(enrollments.state.ownByPlan[a], same(rows.rows[a]));
        expect(enrollments.state.availabilityByPlan[a]?.capacity, 3);
        await verifyChat(tester, a, 'member');
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Mis planes'), findsOneWidget);
        await tester.tap(find.text('Inscripción $b'));
        await tester.pumpAndSettle();
        expect(find.text('Ruta B'), findsOneWidget);
        expect(find.text('Ruta A'), findsNothing);
        expect(enrollments.state.ownByPlan[b]?.status, otherMembership);
        expect(find.text('Abrir chat del grupo'), findsNothing);
      },
    );
  }

  testWidgets(
    'el propietario sin inscripción accede al chat de su plan finalizado',
    (tester) async {
      init();
      repo.rows[a] = plan(a, status: PlanStatus.finished);
      await tester.pumpWidget(
        screen(
          const PlanDetailScreen.byId(planId: a),
          _Enrollments(),
          userId: 'owner',
        ),
      );
      await tester.pumpAndSettle();
      await verifyChat(tester, a, 'owner');
    },
  );

  testWidgets(
    'entrada directa por UUID sin listados: un confirmado conserva el acceso al chat del plan cancelado',
    (tester) async {
      init();
      repo.rows[a] = plan(a, status: PlanStatus.cancelled);
      await tester.pumpWidget(
        screen(
          const PlanDetailScreen.byId(planId: a),
          _Enrollments(confirmed: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Detalle actual'), findsOneWidget);
      expect(find.text('Abrir chat del grupo'), findsOneWidget);
    },
  );

  for (final status in [
    PlanStatus.published,
    PlanStatus.cancelled,
    PlanStatus.finished,
  ]) {
    test('lee $status ya iniciado por UUID con listados vacíos', () async {
      init();
      repo.rows[a] = plan(a, status: status);
      final result = await dispatch(
        const PlansDetailRequested(a),
        (s) => s.detail?.plan != null,
      );
      expect(result.detail?.plan, same(repo.rows[a]));
      expect(result.published, isEmpty);
      expect(result.mine, isEmpty);
    });
    testWidgets(
      '$status ya iniciado: muestra resultado fresco y no permite nueva inscripción',
      (tester) async {
        init();
        repo.rows[a] = plan(a, status: status);
        bloc.add(const PlansLoadRequested(organizerId: 'owner'));
        await tester.pump();
        expect(bloc.state.mine, isNotEmpty);
        final enrollments = _Enrollments();
        await tester.pumpWidget(
          screen(
            PlanDetailScreen.fromEntity(plan: repo.listed.single),
            enrollments,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Detalle actual'), findsOneWidget);
        expect(find.text('Copia del listado'), findsNothing);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        expect(find.text('Unirme al plan'), findsNothing);
        expect(enrollments.requested, [a]);
        await tester.pumpWidget(
          screen(const PlanDetailScreen.byId(planId: b), enrollments),
        );
        await tester.pumpAndSettle();
        expect(find.text('Detalle actual'), findsNothing);
        expect(find.text('No se pudo consultar este plan.'), findsOneWidget);
        expect(enrollments.requested, [a]);
      },
    );
  }

  test(
    'otro UUID sin fila visible descarta el resultado anterior desde la carga',
    () async {
      init();
      repo.rows[a] = plan(a);
      await dispatch(
        const PlansDetailRequested(a),
        (s) => s.detail?.plan != null,
      );
      final pending = repo.pending[b] = Completer();
      final loading = await dispatch(
        const PlansDetailRequested(b),
        (s) => s.detail?.id == b,
      );
      expect(loading.detail?.plan, isNull);
      final failed = bloc.stream.firstWhere((s) => s.detail?.error != null);
      pending.completeError(StateError('Sin fila visible'));
      expect((await failed).detail?.id, b);
      expect(bloc.state.detail?.plan, isNull);
    },
  );

  for (final failLate in [false, true]) {
    test(
      'ignora respuesta tardía (error: $failLate) tras abrir otro plan',
      () async {
        init();
        final pending = repo.pending[a] = Completer();
        repo.rows[b] = plan(b);
        await dispatch(const PlansDetailRequested(a), (s) => s.detail?.id == a);
        await dispatch(
          const PlansDetailRequested(b),
          (s) => s.detail?.plan?.id == b,
        );
        if (failLate) {
          pending.completeError(StateError('Respuesta tardía'));
        } else {
          pending.complete(plan(a));
        }
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.detail?.plan, same(repo.rows[b]));
        expect(bloc.state.detail?.error, isNull);
      },
    );
  }

  test(
    'editar y cancelar actualizan el detalle aunque el listado siga obsoleto',
    () async {
      init();
      repo.rows[a] = plan(a, status: PlanStatus.draft);
      final lists = await dispatch(
        const PlansLoadRequested(organizerId: 'owner'),
        (s) => s.mine.isNotEmpty,
      );
      final detail = await dispatch(
        const PlansDetailRequested(a),
        (s) => s.detail?.plan != null,
      );
      expect(detail.mine, same(lists.mine));
      expect(detail.published, same(lists.published));
      await dispatch(
        PlansSaveRequested(
          id: a,
          publish: true,
          input: PlanInput(
            title: 'Editado',
            place: 'Cali',
            description: 'Nueva',
            startsAt: DateTime.now().add(const Duration(days: 1)),
            activityTypeId: 1,
            mode: PlanMode.public,
            minParticipants: 1,
            maxParticipants: 3,
            budgetPerPerson: 0,
          ),
        ),
        (s) => s.message == 'Plan publicado',
      );
      expect(bloc.state.detail?.plan?.title, 'Editado');
      await dispatch(
        const PlansCancelRequested(a),
        (s) => s.message == 'Plan cancelado',
      );
      expect(bloc.state.detail?.plan?.status, PlanStatus.cancelled);
      expect(bloc.state.published.single.title, 'Copia del listado');
    },
  );
}
