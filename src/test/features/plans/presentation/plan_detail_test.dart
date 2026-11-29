import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rumbo/features/auth/domain/entities/rumbo_user.dart';
import 'package:rumbo/features/auth/presentation/bloc/auth/auth_bloc.dart';
import 'package:rumbo/features/enrollments/domain/entities/enrollment_entity.dart';
import 'package:rumbo/features/enrollments/presentation/bloc/enrollments_bloc.dart';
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
  PlanStatus status = PlanStatus.published,
  bool future = false,
}) => PlanEntity(
  id: id,
  organizerId: 'owner',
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
  @override
  AuthState get state => AuthAuthenticated(
    RumboUser(
      id: 'member',
      name: 'Prueba',
      email: 'prueba@example.test',
      phone: '',
      username: 'prueba',
      birthDate: DateTime(1990),
      role: 'participante',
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

  Widget screen(Widget child, _Enrollments enrollments) => MultiBlocProvider(
    providers: [
      BlocProvider<PlansBloc>.value(value: bloc),
      BlocProvider<AuthBloc>.value(value: _Auth()),
      BlocProvider<EnrollmentsBloc>.value(value: enrollments),
    ],
    child: MaterialApp(home: child),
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
