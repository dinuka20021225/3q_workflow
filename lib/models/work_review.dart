import 'date_value.dart';

enum ReviewState {
  headPending('Pending Head Review'),
  ownerPending('Pending Owner Approval'),
  changesRequested('Changes Requested'),
  approved('Approved');

  const ReviewState(this.label);
  final String label;

  bool get pending => this == headPending || this == ownerPending;

  static ReviewState? read(Object? value) =>
      values.where((state) => state.name == value).firstOrNull;
}

enum ReviewAction { submit, approve, requestChanges }

enum ReviewEventType {
  submitted('Submitted for review'),
  headApproved('Approved by Department Head'),
  ownerApproved('Approved by Owner'),
  ownerApprovedDirectly('Approved directly by Owner · Head review skipped'),
  changesRequested('Changes requested');

  const ReviewEventType(this.label);
  final String label;
}

class ReviewEvent {
  const ReviewEvent(this.type, this.actorId, this.at, this.comment);

  final ReviewEventType type;
  final String actorId;
  final DateTime? at;
  final String? comment;

  static ReviewEvent? read(Map<String, dynamic> data) {
    final type = ReviewEventType.values
        .where((event) => event.name == data['action'])
        .firstOrNull;
    final actor = data['actorId'];
    if (type == null || actor is! String) return null;
    return ReviewEvent(
      type,
      actor,
      dateValue(data['at']),
      data['comment'] as String?,
    );
  }
}

class EmployeeTaskReview {
  /// [events] are in chronological order.
  EmployeeTaskReview({
    required Iterable<ReviewEvent> events,
    required String employeeId,
    required DateTime dayStart,
    required DateTime dayEnd,
  }) {
    final employeeEvents = <ReviewEvent>[];
    var employeeSubmitted = false;
    // Review actions belong to the employee who submitted that round.
    for (final event in events) {
      final at = event.at;
      if (at == null || !at.isBefore(dayEnd)) continue;
      if (event.type == ReviewEventType.submitted) {
        employeeSubmitted = event.actorId == employeeId;
      }
      if (!employeeSubmitted) continue;
      employeeEvents.add(event);
      final onDay = !at.isBefore(dayStart);
      if (event.type == ReviewEventType.submitted) {
        _submissions++;
        if (onDay) _submissionsOnDay++;
      } else if (event.type == ReviewEventType.changesRequested) {
        _changeRequests++;
        if (onDay) _changeRequestsOnDay++;
      }
    }
    this.events = List.unmodifiable(employeeEvents);
  }

  late final List<ReviewEvent> events;
  int _submissions = 0;
  int _changeRequests = 0;
  int _submissionsOnDay = 0;
  int _changeRequestsOnDay = 0;

  int get submissions => _submissions;
  int get changeRequests => _changeRequests;
  int get submissionsOnDay => _submissionsOnDay;
  int get changeRequestsOnDay => _changeRequestsOnDay;
  bool get hasActivityOnDay => submissionsOnDay + changeRequestsOnDay > 0;
}
