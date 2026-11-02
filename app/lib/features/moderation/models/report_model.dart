enum ReportTargetType {
  post,
  vendor,
}

class ReportModel {
  final String id;
  final String reporterId;
  final ReportTargetType targetType;
  final String targetId;
  final String targetTitle;
  final String reason;
  final String? description;
  final DateTime createdAt;
  final String status; // 'pending', 'reviewed', 'resolved'

  ReportModel({
    required this.id,
    required this.reporterId,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    required this.reason,
    this.description,
    this.status = 'pending',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'reporter_id': reporterId,
      'target_type': targetType.name,
      'target_id': targetId,
      'target_title': targetTitle,
      'reason': reason,
      'description': description,
      'status': status,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ReportModel.fromJson(Map<String, dynamic> json) {
    return ReportModel(
      id: json['id'] as String,
      reporterId: (json['reporter_id'] ?? json['reporterId']) as String,
      targetType: (json['target_type'] ?? json['targetType']) == 'vendor'
          ? ReportTargetType.vendor
          : ReportTargetType.post,
      targetId: (json['target_id'] ?? json['targetId']) as String,
      targetTitle: (json['target_title'] ?? json['targetTitle']) as String,
      reason: json['reason'] as String,
      description: json['description'] as String?,
      status: (json['status'] as String?) ?? 'pending',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}
