import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rumbo/features/safety/data/datasources/supabase_sos_alert_data_source.dart';
import 'package:rumbo/features/safety/data/models/sos_alert_model.dart';
import 'package:rumbo/features/safety/data/repositories/supabase_sos_alert_repository.dart';
import 'package:rumbo/features/safety/domain/entities/sos_alert.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _routeId = '94200000-0000-4000-8000-000000000001';
const _alertId = '94300000-0000-4000-8000-000000000001';
const _row = {
  'id_alerta': _alertId,
  'id_recorrido': _routeId,
  'fecha_hora': '2025-03-17T16:28:59-05:00',
  'tipo': 'desvio',
  'estado': 'simulada',
  'latitud': null,
  'longitud': null,
};

void main() {
  test(
    'el modelo no acepta una alerta con coordenadas o estado no simulado',
    () {
      expect(
        () => SosAlertModel.fromJson({..._row, 'latitud': 5}),
        throwsFormatException,
      );
      expect(
        () => SosAlertModel.fromJson({..._row, 'estado': 'enviada'}),
        throwsFormatException,
      );
    },
  );

  test(
    'RPC simulada: conserva UUID y fecha y distingue los tres orígenes sin reintentar',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final calls = <(String, String, Map<String, dynamic>)>[];
      var unavailable = false;
      server.listen((request) async {
        final params =
            jsonDecode(await utf8.decoder.bind(request).join())
                as Map<String, dynamic>;
        calls.add((request.method, request.uri.path, params));
        final response = request.response;
        response.headers.contentType = ContentType.json;
        if (unavailable) {
          response.statusCode = 503;
          response.write('{"code":"PGRST002","message":"No disponible"}');
        } else {
          final row = {..._row, 'tipo': params['p_tipo']};
          response.write(jsonEncode(calls.length.isEven ? [row] : row));
        }
        await response.close();
      });
      final client = SupabaseClient(
        'http://127.0.0.1:${server.port}',
        'local-test',
      );
      addTearDown(client.dispose);
      final repository = SupabaseSosAlertRepository(
        SupabaseSosAlertDataSource(client),
      );

      for (final (trigger, type, confirmed) in [
        (SosAlertTrigger.manualConfirmed, 'manual', true),
        (SosAlertTrigger.deviationHelp, 'desvio', true),
        (SosAlertTrigger.deviationTimeout, 'desvio', false),
      ]) {
        final result = await repository.register(_routeId, trigger);
        expect(result.id, _alertId);
        expect(result.routeId, _routeId);
        expect(result.type, trigger.type);
        expect(result.registeredAt, DateTime.utc(2025, 3, 17, 21, 28, 59));
        final (method, path, params) = calls.last;
        expect(method, 'POST');
        expect(path, '/rest/v1/rpc/registrar_alerta_sos');
        expect(params, {
          'p_recorrido_id': _routeId,
          'p_tipo': type,
          'p_confirmado': confirmed,
        });
      }
      unavailable = true;
      await expectLater(
        repository.register(_routeId, SosAlertTrigger.deviationTimeout),
        throwsA(isA<PostgrestException>()),
      );
      expect(calls, hasLength(4));
    },
  );
}
