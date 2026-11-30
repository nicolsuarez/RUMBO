import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rumbo/core/di/injection_container.dart';
import 'package:rumbo/features/auth/domain/entities/rumbo_user.dart';
import 'package:rumbo/features/auth/presentation/bloc/auth/auth_bloc.dart';
import 'package:rumbo/features/routes/domain/entities/route_entity.dart';
import 'package:rumbo/features/routes/domain/repositories/route_repository.dart';
import 'package:rumbo/features/routes/domain/usecases/route_usecases.dart';
import 'package:rumbo/features/routes/presentation/bloc/routes_bloc.dart';
import 'package:rumbo/features/routes/presentation/screens/route_simulation_screen.dart';
import 'package:rumbo/features/safety/domain/entities/emergency_contact.dart';
import 'package:rumbo/features/safety/domain/entities/sos_alert.dart';
import 'package:rumbo/features/safety/domain/repositories/emergency_contact_repository.dart';
import 'package:rumbo/features/safety/domain/repositories/sos_alert_repository.dart';
import 'package:rumbo/features/safety/domain/usecases/get_emergency_contacts.dart';
import 'package:rumbo/features/safety/domain/usecases/register_sos_alert.dart';
import 'package:rumbo/features/safety/presentation/bloc/sos_alert_bloc.dart';

const _planId = '94100000-0000-4000-8000-000000000001';
const _routeId = '94200000-0000-4000-8000-000000000001';
const _otherRouteId = '94200000-0000-4000-8000-000000000002';

final _serverTime = DateTime(2025, 3, 17, 16, 28, 59);

RouteEntity _route({
  String id = _routeId,
  RouteStatus status = RouteStatus.paused,
}) => RouteEntity(
  id: id,
  enrollmentId: 'enrollment',
  userId: 'member',
  planId: _planId,
  startedAt: DateTime(2025),
  status: status,
  progress: 25,
  distanceKm: 1,
);

class _Auth extends Fake implements AuthBloc {
  @override
  AuthState get state => AuthAuthenticated(
    RumboUser(
      id: 'member',
      name: 'Prueba',
      email: 'member@example.test',
      phone: '',
      username: 'member',
      birthDate: DateTime(1990),
      role: 'participante',
      interests: const [],
    ),
  );
  @override
  Stream<AuthState> get stream => const Stream.empty();
}

class _Routes extends Fake implements RouteRepository {
  RouteEntity current = _route();
  @override
  Future<RouteEntity?> myRouteForPlan(String planId) async => current;
}

class _Alerts extends Fake implements SosAlertRepository {
  final calls = <(String, SosAlertTrigger)>[];
  Future<void>? pending;
  bool fail = false;
  bool persisted = false;

  @override
  Future<SosAlert> register(String routeId, SosAlertTrigger trigger) async {
    calls.add((routeId, trigger));
    await pending;
    if (fail) throw StateError('RPC sin confirmación de registro');
    persisted = true;
    return SosAlert(
      id: 'alerta-servidor',
      routeId: routeId,
      registeredAt: _serverTime,
      type: trigger.type,
    );
  }
}

class _Contacts extends Fake implements EmergencyContactRepository {
  _Contacts(this.alerts);
  final _Alerts alerts;
  bool fail = false;
  int calls = 0;

  @override
  Future<List<EmergencyContact>> getContacts() async {
    calls++;
    expect(
      alerts.persisted,
      isTrue,
      reason: 'Consultar solo después de guardar',
    );
    if (fail) throw StateError('Contactos no disponibles');
    return [];
  }
}

void main() {
  late _Routes routes;
  late RoutesBloc routesBloc;
  late _Alerts alerts;
  late SosAlertBloc sosBloc;
  late _Contacts contacts;

  setUp(() {
    routes = _Routes();
    alerts = _Alerts();
    contacts = _Contacts(alerts);
    locator.registerFactory<RoutesBloc>(
      () => routesBloc = RoutesBloc(
        getMyRouteForPlan: GetMyRouteForPlanUseCase(routes),
        startRoute: StartRouteUseCase(routes),
        updateRouteProgress: UpdateRouteProgressUseCase(routes),
        pauseRoute: PauseRouteUseCase(routes),
        resumeRoute: ResumeRouteUseCase(routes),
        finishRoute: FinishRouteUseCase(routes),
      ),
    );
    locator.registerFactory<SosAlertBloc>(
      () => sosBloc = SosAlertBloc(
        registerAlert: RegisterSosAlert(alerts),
        getContacts: GetEmergencyContacts(contacts),
      ),
    );
    addTearDown(() async {
      await locator.unregister<RoutesBloc>();
      await locator.unregister<SosAlertBloc>();
    });
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: _Auth(),
        child: const MaterialApp(
          home: RouteSimulationScreen(
            planId: _planId,
            userId: 'member',
            title: 'Sendero',
            place: 'Cali',
            canStart: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> startDeviation(WidgetTester tester) async {
    final button = find.text('Simular salida del corredor');
    await tester.scrollUntilVisible(button, 250);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('¡Te alejaste de la ruta!'), findsOneWidget);
  }

  testWidgets(
    'manual exige confirmación y muestra el reporte solo después de guardar, aun sin contactos',
    (tester) async {
      routes.current = _route(status: RouteStatus.active);
      final response = Completer<void>();
      alerts.pending = response.future;
      await open(tester);
      await tester.tap(find.text('SOS'));
      await tester.pumpAndSettle();
      expect(alerts.calls, isEmpty);
      await tester.tap(find.text('Confirmar SOS'));
      await tester.pumpAndSettle();
      expect(alerts.calls, [(_routeId, SosAlertTrigger.manualConfirmed)]);
      expect(sosBloc.state, isA<SosAlertRegistering>());
      expect(contacts.calls, 0);
      expect(find.text('Alerta SOS simulada'), findsNothing);

      // La vista y el BLoC cubren activaciones repetidas durante la misma petición.
      expect(
        tester
            .widget<FloatingActionButton>(
              find.widgetWithText(FloatingActionButton, 'SOS'),
            )
            .onPressed,
        isNull,
      );
      sosBloc.add(
        const SosAlertRequested(_routeId, SosAlertTrigger.manualConfirmed),
      );
      await tester.pump();
      response.complete();
      await tester.pumpAndSettle();
      expect(alerts.calls, hasLength(1));
      expect(contacts.calls, 1);
      expect(find.text('Alerta SOS simulada'), findsOneWidget);
      expect(find.text('Tipo: SOS manual'), findsOneWidget);
      expect(find.text('Estado de la alerta: simulada'), findsOneWidget);
      expect(find.text('Recorrido: Sendero'), findsOneWidget);
      expect(find.text('Fecha: 17/03/2025'), findsOneWidget);
      expect(find.text('Hora: 16:28:59'), findsOneWidget);
      expect(find.textContaining('No tienes contactos'), findsOneWidget);
      expect(find.text('SIMULACIÓN - NO ENVIADO REALMENTE'), findsOneWidget);
    },
  );

  testWidgets('cancelar SOS manual no registra ni consulta contactos', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('SOS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(alerts.calls, isEmpty);
    expect(contacts.calls, 0);
  });

  testWidgets('Estoy bien cancela el contador sin registrar', (tester) async {
    await open(tester);
    await startDeviation(tester);
    await tester.tap(find.text('Estoy bien'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 11));
    expect(alerts.calls, isEmpty);
  });

  testWidgets(
    'Necesito ayuda registra sin otro diálogo aunque falle la lectura de contactos',
    (tester) async {
      contacts.fail = true;
      await open(tester);
      await startDeviation(tester);
      await tester.tap(find.text('Necesito ayuda'));
      await tester.pumpAndSettle();
      expect(alerts.calls, [(_routeId, SosAlertTrigger.deviationHelp)]);
      expect(find.text('Confirmar SOS'), findsNothing);
      expect(find.text('Tipo: Alerta por desvío'), findsOneWidget);
      expect(
        find.text('No fue posible consultar los contactos registrados.'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 11));
      expect(alerts.calls, hasLength(1));
    },
  );

  testWidgets(
    'al vencer el contador se registra sin confirmar y una pulsación tardía no duplica',
    (tester) async {
      await open(tester);
      await startDeviation(tester);
      final lateTap = tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Necesito ayuda'))
          .onPressed!;
      await tester.pump(const Duration(seconds: 9));
      expect(alerts.calls, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      lateTap();
      await tester.pumpAndSettle();
      expect(alerts.calls, [(_routeId, SosAlertTrigger.deviationTimeout)]);
      expect(find.text('Confirmar SOS'), findsNothing);
      expect(find.text('Alerta SOS simulada'), findsOneWidget);
    },
  );

  for (final (message, route) in [
    ('cambia', _route(id: _otherRouteId)),
    ('finaliza', _route(status: RouteStatus.finished)),
  ]) {
    testWidgets(
      'no se registra si el recorrido original $message durante el contador',
      (tester) async {
        await open(tester);
        await startDeviation(tester);
        routes.current = route;
        routesBloc.add(
          const RoutesLoadRequested(_planId, allowAutomaticProgress: false),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 10));
        await tester.pumpAndSettle();
        expect(
          find.text('El recorrido original ya no está en curso.'),
          findsOneWidget,
        );
        expect(alerts.calls, isEmpty);
      },
    );
  }

  testWidgets('fallo RPC no muestra éxito ni reintenta ni consulta contactos', (
    tester,
  ) async {
    alerts.fail = true;
    await open(tester);
    await startDeviation(tester);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(
      find.text('No se pudo confirmar el registro de la alerta simulada.'),
      findsOneWidget,
    );
    expect(find.text('Alerta SOS simulada'), findsNothing);
    expect(alerts.calls, [(_routeId, SosAlertTrigger.deviationTimeout)]);
    expect(contacts.calls, 0);
  });
}
