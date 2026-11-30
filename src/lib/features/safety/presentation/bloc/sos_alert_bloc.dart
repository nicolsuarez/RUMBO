import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/emergency_contact.dart';
import '../../domain/entities/sos_alert.dart';
import '../../domain/usecases/get_emergency_contacts.dart';
import '../../domain/usecases/register_sos_alert.dart';

final class SosAlertRequested {
  const SosAlertRequested(this.routeId, this.trigger);

  final String routeId;
  final SosAlertTrigger trigger;
}

sealed class SosAlertState {
  const SosAlertState();
}

final class SosAlertInitial extends SosAlertState {
  const SosAlertInitial();
}

final class SosAlertRegistering extends SosAlertState {
  const SosAlertRegistering();
}

final class SosAlertRegistered extends SosAlertState {
  const SosAlertRegistered(this.alert, {required this.contacts});

  final SosAlert alert;

  /// Null indica que no se pudieron consultar; una lista vacía es válida.
  final List<EmergencyContact>? contacts;
}

final class SosAlertFailure extends SosAlertState {
  const SosAlertFailure();
}

class SosAlertBloc extends Bloc<SosAlertRequested, SosAlertState> {
  SosAlertBloc({
    required RegisterSosAlert registerAlert,
    required GetEmergencyContacts getContacts,
  }) : super(const SosAlertInitial()) {
    on<SosAlertRequested>((event, emit) async {
      if (state is SosAlertRegistering) return;
      emit(const SosAlertRegistering());

      final SosAlert alert;
      try {
        alert = await registerAlert(event.routeId, event.trigger);
      } catch (_) {
        if (!emit.isDone) emit(const SosAlertFailure());
        return;
      }
      if (emit.isDone) return;

      List<EmergencyContact>? contacts;
      try {
        contacts = await getContacts();
      } catch (_) {
        // El registro ya existe. Un fallo de contactos no lo revierte ni lo reintenta.
      }
      if (!emit.isDone) emit(SosAlertRegistered(alert, contacts: contacts));
    });
  }
}
