import '../../features/chat/data/datasources/supabase_chat_data_source.dart';
import '../../features/chat/data/repositories/supabase_chat_repository.dart';
import '../../features/chat/domain/repositories/chat_repository.dart';
import '../../features/chat/domain/usecases/chat_usecases.dart';
import '../../features/chat/presentation/bloc/chat_bloc.dart';

import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// AUTH
import '../../features/auth/data/datasources/supabase_auth_data_source.dart';
import '../../features/auth/data/repositories/supabase_auth_repository.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/auth_usecases.dart';
import '../../features/auth/domain/usecases/check_username_availability_usecase.dart';
import '../../features/auth/domain/usecases/session_usecases.dart';
import '../../features/auth/presentation/bloc/auth/auth_bloc.dart';
import '../../features/auth/presentation/bloc/login/login_bloc.dart';
import '../../features/auth/presentation/bloc/register/register_bloc.dart';

// PLANS
import '../../features/plans/data/datasources/supabase_plan_data_source.dart';
import '../../features/plans/data/datasources/supabase_plan_image_data_source.dart';
import '../../features/plans/data/repositories/supabase_plan_repository.dart';
import '../../features/plans/data/repositories/supabase_plan_image_repository.dart';
import '../../features/plans/domain/repositories/plan_repository.dart';
import '../../features/plans/domain/repositories/plan_image_repository.dart';
import '../../features/plans/domain/usecases/plan_usecases.dart';
import '../../features/plans/presentation/bloc/plans_bloc.dart';

// ENROLLMENTS
import '../../features/enrollments/data/datasources/supabase_enrollment_data_source.dart';
import '../../features/enrollments/data/repositories/supabase_enrollment_repository.dart';
import '../../features/enrollments/domain/repositories/enrollment_repository.dart';
import '../../features/enrollments/domain/usecases/enrollment_usecases.dart';
import '../../features/enrollments/presentation/bloc/enrollments_bloc.dart';
import '../../features/routes/data/datasources/supabase_route_data_source.dart';
import '../../features/routes/data/repositories/supabase_route_repository.dart';
import '../../features/routes/domain/repositories/route_repository.dart';
import '../../features/routes/domain/usecases/route_usecases.dart';
import '../../features/routes/presentation/bloc/routes_bloc.dart';

// SAFETY - CONTACTOS DE EMERGENCIA
import '../../features/safety/data/datasources/supabase_emergency_contact_data_source.dart';
import '../../features/safety/data/repositories/emergency_contact_repository_impl.dart';
import '../../features/safety/domain/repositories/emergency_contact_repository.dart';
import '../../features/safety/domain/usecases/get_emergency_contacts.dart';
import '../../features/safety/domain/usecases/create_emergency_contact.dart';
import '../../features/safety/domain/usecases/update_emergency_contact.dart';
import '../../features/safety/domain/usecases/delete_emergency_contact.dart';
import '../../features/safety/presentation/bloc/emergency_contact_bloc.dart';
import '../../features/safety/data/datasources/supabase_sos_alert_data_source.dart';
import '../../features/safety/data/repositories/supabase_sos_alert_repository.dart';
import '../../features/safety/domain/repositories/sos_alert_repository.dart';
import '../../features/safety/domain/usecases/register_sos_alert.dart';
import '../../features/safety/presentation/bloc/sos_alert_bloc.dart';

/// Contenedor compartido de dependencias de RUMBO.
final GetIt locator = GetIt.instance;

/// Registra las dependencias de autenticación.
void registerAuthDependencies(SupabaseClient client) {
  if (locator.isRegistered<AuthRepository>()) return;

  if (!locator.isRegistered<SupabaseClient>()) {
    locator.registerSingleton<SupabaseClient>(client);
  }

  locator.registerLazySingleton(
    () => SupabaseAuthDataSource(locator<SupabaseClient>()),
  );

  locator.registerLazySingleton<AuthRepository>(
    () => SupabaseAuthRepository(locator<SupabaseAuthDataSource>()),
  );

  locator.registerLazySingleton(
    () => HasSessionUseCase(locator<AuthRepository>()),
  );

  locator.registerLazySingleton(
    () => ObserveSessionUseCase(locator<AuthRepository>()),
  );

  locator.registerLazySingleton(
    () => GetCurrentProfileUseCase(locator<AuthRepository>()),
  );

  locator.registerLazySingleton(
    () => SignOutUseCase(locator<AuthRepository>()),
  );

  locator.registerLazySingleton(() => SignInUseCase(locator<AuthRepository>()));

  locator.registerLazySingleton(() => SignUpUseCase(locator<AuthRepository>()));

  locator.registerLazySingleton(
    () => CheckUsernameAvailabilityUseCase(locator<AuthRepository>()),
  );

  locator.registerFactory(
    () => AuthBloc(
      hasSession: locator<HasSessionUseCase>(),
      observeSession: locator<ObserveSessionUseCase>(),
      getCurrentProfile: locator<GetCurrentProfileUseCase>(),
      signOut: locator<SignOutUseCase>(),
    ),
  );

  locator.registerFactory(() => LoginBloc(signIn: locator<SignInUseCase>()));

  locator.registerFactory(
    () => RegisterBloc(
      signUp: locator<SignUpUseCase>(),
      checkUsername: locator<CheckUsernameAvailabilityUseCase>(),
    ),
  );
}

/// Registra las dependencias de planes.
void registerPlansDependencies(SupabaseClient client) {
  if (locator.isRegistered<PlanRepository>()) return;

  if (!locator.isRegistered<SupabaseClient>()) {
    locator.registerSingleton<SupabaseClient>(client);
  }

  locator.registerLazySingleton<SupabasePlanDataSource>(
    () => SupabasePlanDataSource(locator<SupabaseClient>()),
  );

  locator.registerLazySingleton<SupabasePlanImageDataSource>(
    () => SupabasePlanImageDataSource(locator<SupabaseClient>()),
  );

  locator.registerLazySingleton<PlanImageRepository>(
    () => SupabasePlanImageRepository(locator<SupabasePlanImageDataSource>()),
  );

  locator.registerLazySingleton<PlanRepository>(
    () => SupabasePlanRepository(
      locator<SupabasePlanDataSource>(),
      locator<PlanImageRepository>(),
    ),
  );

  locator.registerLazySingleton(
    () => GetPublishedPlansUseCase(locator<PlanRepository>()),
  );

  locator.registerLazySingleton(
    () => GetOrganizerPlansUseCase(locator<PlanRepository>()),
  );

  locator.registerLazySingleton(
    () => GetPlanByIdUseCase(locator<PlanRepository>()),
  );

  locator.registerLazySingleton(
    () => GetActivityTypesUseCase(locator<PlanRepository>()),
  );

  locator.registerLazySingleton(
    () => CreatePlanUseCase(
      locator<PlanRepository>(),
      locator<PlanImageRepository>(),
    ),
  );

  locator.registerLazySingleton(
    () => UpdatePlanUseCase(
      locator<PlanRepository>(),
      locator<PlanImageRepository>(),
    ),
  );

  locator.registerLazySingleton(
    () => CancelPlanUseCase(locator<PlanRepository>()),
  );

  locator.registerLazySingleton(
    () => FinishPlanUseCase(locator<PlanRepository>()),
  );

  locator.registerLazySingleton(
    () => DeleteDraftUseCase(
      locator<PlanRepository>(),
      locator<PlanImageRepository>(),
    ),
  );

  locator.registerFactory(
    () => PlansBloc(
      getPlanById: locator<GetPlanByIdUseCase>(),
      getPublishedPlans: locator<GetPublishedPlansUseCase>(),
      getOrganizerPlans: locator<GetOrganizerPlansUseCase>(),
      getActivityTypes: locator<GetActivityTypesUseCase>(),
      createPlan: locator<CreatePlanUseCase>(),
      updatePlan: locator<UpdatePlanUseCase>(),
      cancelPlan: locator<CancelPlanUseCase>(),
      finishPlan: locator<FinishPlanUseCase>(),
      deleteDraft: locator<DeleteDraftUseCase>(),
    ),
  );
}

/// Registro independiente para Persona 2.
void registerEnrollmentsDependencies(SupabaseClient client) {
  if (locator.isRegistered<EnrollmentRepository>()) return;

  if (!locator.isRegistered<SupabaseClient>()) {
    locator.registerSingleton<SupabaseClient>(client);
  }

  locator.registerLazySingleton<SupabaseEnrollmentDataSource>(
    () => SupabaseEnrollmentDataSource(locator<SupabaseClient>()),
  );

  locator.registerLazySingleton<EnrollmentRepository>(
    () => SupabaseEnrollmentRepository(locator<SupabaseEnrollmentDataSource>()),
  );

  locator.registerLazySingleton(
    () => EnrollInPlanUseCase(locator<EnrollmentRepository>()),
  );

  locator.registerLazySingleton(
    () => GetMyEnrollmentsUseCase(locator<EnrollmentRepository>()),
  );

  locator.registerLazySingleton(
    () => CancelEnrollmentUseCase(locator<EnrollmentRepository>()),
  );

  locator.registerLazySingleton(
    () => CheckPlanAvailabilityUseCase(locator<EnrollmentRepository>()),
  );

  locator.registerLazySingleton(
    () => GetMyEnrollmentForPlanUseCase(locator<EnrollmentRepository>()),
  );

  locator.registerLazySingleton(
    () => GetPendingRequestsUseCase(locator<EnrollmentRepository>()),
  );

  locator.registerLazySingleton(
    () => ResolveEnrollmentRequestUseCase(locator<EnrollmentRepository>()),
  );

  locator.registerFactory(
    () => EnrollmentsBloc(
      enrollInPlan: locator<EnrollInPlanUseCase>(),
      getMyEnrollments: locator<GetMyEnrollmentsUseCase>(),
      cancelEnrollment: locator<CancelEnrollmentUseCase>(),
      checkPlanAvailability: locator<CheckPlanAvailabilityUseCase>(),
      getMyEnrollmentForPlan: locator<GetMyEnrollmentForPlanUseCase>(),
      getPendingRequests: locator<GetPendingRequestsUseCase>(),
      resolveEnrollmentRequest: locator<ResolveEnrollmentRequestUseCase>(),
    ),
  );
}

/// Registra las dependencias de recorridos.
void registerRoutesDependencies(SupabaseClient client) {
  if (locator.isRegistered<RouteRepository>()) return;

  if (!locator.isRegistered<SupabaseClient>()) {
    locator.registerSingleton<SupabaseClient>(client);
  }

  locator.registerLazySingleton(
    () => SupabaseRouteDataSource(locator<SupabaseClient>()),
  );

  locator.registerLazySingleton<RouteRepository>(
    () => SupabaseRouteRepository(locator<SupabaseRouteDataSource>()),
  );

  locator.registerLazySingleton(
    () => GetMyRouteForPlanUseCase(locator<RouteRepository>()),
  );

  locator.registerLazySingleton(
    () => GetMyActiveRouteUseCase(locator<RouteRepository>()),
  );

  locator.registerLazySingleton(
    () => StartRouteUseCase(locator<RouteRepository>()),
  );

  locator.registerLazySingleton(
    () => UpdateRouteProgressUseCase(locator<RouteRepository>()),
  );

  locator.registerLazySingleton(
    () => PauseRouteUseCase(locator<RouteRepository>()),
  );

  locator.registerLazySingleton(
    () => ResumeRouteUseCase(locator<RouteRepository>()),
  );

  locator.registerLazySingleton(
    () => FinishRouteUseCase(locator<RouteRepository>()),
  );

  locator.registerFactory(
    () => RoutesBloc(
      getMyRouteForPlan: locator<GetMyRouteForPlanUseCase>(),
      startRoute: locator<StartRouteUseCase>(),
      updateRouteProgress: locator<UpdateRouteProgressUseCase>(),
      pauseRoute: locator<PauseRouteUseCase>(),
      resumeRoute: locator<ResumeRouteUseCase>(),
      finishRoute: locator<FinishRouteUseCase>(),
    ),
  );
}

/// Dependencias de contactos de emergencia y alertas SOS simuladas.
void registerSafetyDependencies(SupabaseClient client) {
  if (locator.isRegistered<EmergencyContactRepository>()) return;

  if (!locator.isRegistered<SupabaseClient>()) {
    locator.registerSingleton<SupabaseClient>(client);
  }

  // DataSource
  locator.registerLazySingleton<SupabaseEmergencyContactDataSource>(
    () => SupabaseEmergencyContactDataSource(locator<SupabaseClient>()),
  );

  // Repository
  locator.registerLazySingleton<EmergencyContactRepository>(
    () => EmergencyContactRepositoryImpl(
      locator<SupabaseEmergencyContactDataSource>(),
    ),
  );

  // Use cases
  locator.registerLazySingleton(
    () => GetEmergencyContacts(locator<EmergencyContactRepository>()),
  );

  locator.registerLazySingleton(
    () => CreateEmergencyContact(locator<EmergencyContactRepository>()),
  );

  locator.registerLazySingleton(
    () => UpdateEmergencyContact(locator<EmergencyContactRepository>()),
  );

  locator.registerLazySingleton(
    () => DeleteEmergencyContact(locator<EmergencyContactRepository>()),
  );

  // BLoC
  locator.registerFactory(
    () => EmergencyContactBloc(
      getEmergencyContacts: locator<GetEmergencyContacts>(),
      createEmergencyContact: locator<CreateEmergencyContact>(),
      updateEmergencyContact: locator<UpdateEmergencyContact>(),
      deleteEmergencyContact: locator<DeleteEmergencyContact>(),
    ),
  );

  locator.registerLazySingleton(
    () => SupabaseSosAlertDataSource(locator<SupabaseClient>()),
  );
  locator.registerLazySingleton<SosAlertRepository>(
    () => SupabaseSosAlertRepository(locator<SupabaseSosAlertDataSource>()),
  );
  locator.registerLazySingleton(
    () => RegisterSosAlert(locator<SosAlertRepository>()),
  );
  locator.registerFactory(
    () => SosAlertBloc(
      registerAlert: locator<RegisterSosAlert>(),
      getContacts: locator<GetEmergencyContacts>(),
    ),
  );
}

/// Registra las dependencias del modulo Chat.
void registerChatDependencies(SupabaseClient client) {
  if (locator.isRegistered<ChatRepository>()) return;

  if (!locator.isRegistered<SupabaseClient>()) {
    locator.registerSingleton<SupabaseClient>(client);
  }

  locator.registerLazySingleton<SupabaseChatDataSource>(
    () => SupabaseChatDataSource(locator<SupabaseClient>()),
  );

  locator.registerLazySingleton<ChatRepository>(
    () => SupabaseChatRepository(locator<SupabaseChatDataSource>()),
  );

  locator.registerLazySingleton<CanAccessChat>(
    () => CanAccessChat(locator<ChatRepository>()),
  );

  locator.registerLazySingleton<GetMessages>(
    () => GetMessages(locator<ChatRepository>()),
  );

  locator.registerLazySingleton<SendMessage>(
    () => SendMessage(locator<ChatRepository>()),
  );

  locator.registerFactory<ChatBloc>(
    () => ChatBloc(
      canAccessChat: locator<CanAccessChat>(),
      getMessages: locator<GetMessages>(),
      sendMessage: locator<SendMessage>(),
    ),
  );
}
