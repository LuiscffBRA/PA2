class NotificationModel {
  final String id;
  final String title;
  final String message;
  final String type;
  final String? postId;
  final String? vendorId;
  final DateTime createdAt;
  final bool isRead;

  NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    this.type = 'new_post',
    this.postId,
    this.vendorId,
    DateTime? createdAt,
    this.isRead = false,
  }) : createdAt = createdAt ?? DateTime.now();

  NotificationModel copyWith({
    String? id,
    String? title,
    String? message,
    String? type,
    String? postId,
    String? vendorId,
    DateTime? createdAt,
    bool? isRead,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      postId: postId ?? this.postId,
      vendorId: vendorId ?? this.vendorId,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'type': type,
      'post_id': postId,
      'vendor_id': vendorId,
      'created_at': createdAt.toIso8601String(),
      'is_read': isRead,
    };
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] as String,
      title: json['title'] as String,
      message: json['message'] as String,
      type: (json['type'] as String?) ?? 'new_post',
      postId: (json['post_id'] ?? json['postId']) as String?,
      vendorId: (json['vendor_id'] ?? json['vendorId']) as String?,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
      isRead: (json['is_read'] ?? json['isRead']) as bool? ?? false,
    );
  }
}
