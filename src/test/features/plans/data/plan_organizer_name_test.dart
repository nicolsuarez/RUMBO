import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rumbo/features/plans/data/datasources/supabase_plan_data_source.dart';
import 'package:rumbo/features/plans/data/models/plan_model.dart';
import 'package:rumbo/features/plans/data/repositories/supabase_plan_repository.dart';
import 'package:rumbo/features/plans/domain/entities/plan_input.dart';
import 'package:rumbo/features/plans/domain/repositories/plan_image_repository.dart';
import 'package:rumbo/features/plans/domain/usecases/plan_usecases.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _id = '94100000-0000-4000-8000-000000000001';
const _owner = '94000000-0000-4000-8000-000000000001';
const _row = {
  'id_plan': _id,
  'id_organizador': _owner,
  'titulo': 'Caminata',
  'descripcion': 'Salida de prueba',
  'lugar': 'Cali',
  'estado': 'publicado',
  'created_at': '2026-11-01T00:00:00Z',
  'updated_at': '2026-11-01T00:00:00Z',
};

class _Images extends Fake implements PlanImageRepository {}

void main() {
  test(
    'el nombre se mapea como dato opcional y no se serializa al guardar',
    () {
      expect(PlanModel.fromJson(_row).organizerName, isNull);
      expect(
        PlanModel.fromJson(
          _row,
          organizerName: '  Ana Organiza  ',
        ).organizerName,
        'Ana Organiza',
      );
      final input = PlanModel.inputJson(
        const PlanInput(
          title: 'Caminata',
          description: 'Salida',
          place: 'Cali',
        ),
      );
      expect(input.keys, isNot(contains('nombre_organizador')));
      expect(input.values, isNot(contains('Ana Organiza')));
    },
  );

  group('detalle con HTTP simulado, sin Supabase remoto', () {
    late SupabasePlanRepository repository;
    late List<String> rpcIds;
    late List<String?> planFilters;
    bool failName = false;
    bool failPlan = false;
    String? name;

    setUp(() async {
      rpcIds = [];
      planFilters = [];
      failName = false;
      failPlan = false;
      name = 'Ana Organiza';

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        final response = request.response;
        response.headers.contentType = ContentType.json;
        if (request.method == 'POST' &&
            request.uri.path ==
                '/rest/v1/rpc/consultar_nombre_organizador_plan') {
          final params =
              jsonDecode(await utf8.decoder.bind(request).join()) as Map;
          rpcIds.add(params['p_plan_id'] as String);
          if (failName) {
            response.statusCode = 404;
            response.write('{"code":"PGRST202","message":"RPC no disponible"}');
          } else {
            response.write(jsonEncode(name));
          }
        } else if (request.method == 'GET' &&
            request.uri.path == '/rest/v1/plan') {
          final filter = request.uri.queryParameters['id_plan'];
          planFilters.add(filter);
          if (failPlan) {
            response.statusCode = 406;
            response.write('{"code":"PGRST116","message":"Sin fila visible"}');
          } else {
            response.write(jsonEncode(filter == null ? [_row] : _row));
          }
        } else {
          response.statusCode = 404;
          response.write('{"message":"Petición inesperada"}');
        }
        await response.close();
      });

      final client = SupabaseClient(
        'http://127.0.0.1:${server.port}',
        'local-test',
      );
      addTearDown(client.dispose);
      repository = SupabasePlanRepository(
        SupabasePlanDataSource(client),
        _Images(),
      );
    });

    test(
      'el caso de uso consulta el nombre por UUID y lo vuelve a leer',
      () async {
        final getPlan = GetPlanByIdUseCase(repository);
        final plan = await getPlan(_id);
        expect(plan.organizerId, _owner);
        expect(plan.organizerName, 'Ana Organiza');
        name = 'Ana Actualizada';
        expect((await getPlan(_id)).organizerName, 'Ana Actualizada');
        name = null;
        expect((await getPlan(_id)).organizerName, isNull);
        failName = true;
        expect((await getPlan(_id)).organizerName, isNull);
        expect(planFilters, List.filled(4, 'eq.$_id'));
        expect(rpcIds, List.filled(4, _id));
      },
    );

    test(
      'los listados no solicitan nombres y una fila no visible no llega a la RPC',
      () async {
        expect(
          (await repository.getPublishedPlans()).single.organizerName,
          isNull,
        );
        expect(
          (await repository.getOrganizerPlans(_owner)).single.organizerName,
          isNull,
        );
        failPlan = true;
        await expectLater(
          repository.getPlanById(_id),
          throwsA(isA<PostgrestException>()),
        );
        expect(planFilters, [null, null, 'eq.$_id']);
        expect(rpcIds, isEmpty);
      },
    );
  });
}
