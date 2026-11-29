# RUMBO - Sprint 3: Módulo Chat

## 1. Alcance

Responsable: Persona 2.

Historias de usuario implementadas:

- US3-01 / PB-26: Acceso al chat del plan.
- US3-02 / PB-27: Enviar y consultar mensajes.

El módulo permite la comunicación entre el organizador
propietario de un plan y sus participantes confirmados.

## 2. Arquitectura

La implementación sigue Clean Architecture, BLoC
e inyección de dependencias mediante get_it.

### Domain

- MessageEntity
- ChatRepository
- CanAccessChat
- GetMessages
- SendMessage

La capa de dominio define los contratos y valida
el contenido de los mensajes.

### Data

- MessageModel
- SupabaseChatDataSource
- SupabaseChatRepository

El repositorio delega las operaciones de persistencia
al DataSource, evitando consultas directas desde
el repositorio o la presentación.

### Presentation

- ChatBloc
- ChatEvent
- ChatState
- ChatScreen

La interfaz representa los estados de carga,
conversación vacía, acceso restringido, envío y error.

## 3. Persistencia

Se utiliza la tabla public.mensaje de Supabase.

Campos:

- id_mensaje
- id_plan
- id_usuario
- contenido
- fecha_hora

Funciones RPC utilizadas:

- puede_acceder_chat
- consultar_mensajes_plan

La migración existente se conserva sin modificaciones:

20261126000200_create_chat.sql

Los mensajes se recuperan ordenados por fecha e
identificador y se consultan nuevamente después
de cada envío exitoso.

## 4. Autorización

El acceso se concede únicamente a:

- El organizador propietario del plan.
- Los participantes con inscripción confirmada.

Las inscripciones pendientes, rechazadas o canceladas
no conceden acceso al chat.

La interfaz verifica la elegibilidad y el BLoC consulta
la autorización mediante Supabase.

Las políticas RLS establecidas en la migración
controlan la lectura e inserción de mensajes.

El identificador del remitente se obtiene de la
sesión autenticada.

## 5. Validaciones

- No se permiten mensajes vacíos.
- No se permiten mensajes compuestos solo por espacios.
- Longitud máxima de 2000 caracteres.
- Se bloquean envíos simultáneos desde el BLoC.
- Se informa al usuario cuando una operación falla.

## 6. Integración

Las dependencias se registran mediante
registerChatDependencies en injection_container.dart.

El registro se ejecuta desde main.dart.

El acceso al chat se integra en PlanDetailScreen
utilizando identificadores reales de planes.

## 7. Pruebas automatizadas

Resultados obtenidos durante el desarrollo:

| Capa | Pruebas | Resultado |
| --- | ---: | --- |
| Domain | 11 | Aprobadas |
| Data | 3 | Aprobadas |
| Presentation | 7 | Aprobadas |
| Total Chat | 21 | Aprobadas |
| Suite general RUMBO | 66 | Aprobadas |

Comandos de ejecución:

flutter test test/features/chat
flutter test

Las pruebas unitarias utilizan repositorios simulados
para verificar el comportamiento del dominio y BLoC.

## 8. Pruebas manuales

Escenarios reportados como satisfactorios:

- Envío de mensajes.
- Persistencia al reabrir la conversación.
- Consulta desde otra cuenta autorizada.
- Restricción visual para usuarios no autorizados.
- Validación de mensajes vacíos.

Las pruebas directas de las políticas RLS mediante
peticiones al backend quedan pendientes de verificación.

## 9. Limitaciones y alcance futuro

El chat utiliza actualización manual y recarga después
del envío.

La actualización en tiempo real (PB-28) es opcional
y no forma parte del alcance obligatorio del MVP.

## 10. Control de versiones

Rama: feature/sprint3-chat

Rama destino del Pull Request: develop.
