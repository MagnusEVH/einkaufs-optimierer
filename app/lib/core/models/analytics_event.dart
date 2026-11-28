// app/lib/core/models/analytics_event.dart

class AnalyticsEvent {
  final String? id;
  final String? userId;
  final String? sessionId;
  final String eventName;
  final String category;
  final Map<String, dynamic> properties;
  final DateTime createdAt;

  AnalyticsEvent({
    this.id,
    this.userId,
    this.sessionId,
    required this.eventName,
    required this.category,
    this.properties = const {},
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory AnalyticsEvent.fromJson(Map<String, dynamic> json) {
    return AnalyticsEvent(
      id: json['id'] as String?,
      userId: json['user_id'] as String?,
      sessionId: json['session_id'] as String?,
      eventName: json['event_name'] as String? ?? 'unknown',
      category: json['category'] as String? ?? 'general',
      properties: (json['properties'] as Map<String, dynamic>?) ?? {},
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (sessionId != null) 'session_id': sessionId,
      'event_name': eventName,
      'category': category,
      'properties': properties,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

