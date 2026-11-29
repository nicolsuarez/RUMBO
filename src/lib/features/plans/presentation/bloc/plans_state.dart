part of 'plans_bloc.dart';

class PlanDetailState {
  const PlanDetailState.loading(this.id) : plan = null, error = null;
  PlanDetailState.loaded(PlanEntity result)
    : id = result.id,
      plan = result,
      error = null;
  const PlanDetailState.failed(this.id, String reason)
    : plan = null,
      error = reason;

  final String id;
  final PlanEntity? plan;
  final String? error;
}

class PlansState {
  const PlansState({
    this.loading = false,
    this.saving = false,
    this.published = const [],
    this.mine = const [],
    this.activities = const [],
    this.detail,
    this.error,
    this.message,
  });

  final bool loading;
  final bool saving;
  final List<PlanEntity> published;
  final List<PlanEntity> mine;
  final List<ActivityType> activities;
  final PlanDetailState? detail;
  final String? error;
  final String? message;

  PlansState copyWith({
    bool? loading,
    bool? saving,
    List<PlanEntity>? published,
    List<PlanEntity>? mine,
    List<ActivityType>? activities,
    PlanDetailState? detail,
    String? error,
    String? message,
  }) => PlansState(
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    published: published ?? this.published,
    mine: mine ?? this.mine,
    activities: activities ?? this.activities,
    detail: detail ?? this.detail,
    error: error,
    message: message,
  );
}
