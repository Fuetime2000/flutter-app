enum JobRequestStatus {
  pending,
  accepted,
  rejected,
  cancelled,
}

class JobRequest {
  final String id;
  final String jobId;
  final String? jobTitle; // Added job title for display purposes
  final String workerId;
  final String clientId;
  final JobRequestStatus status;
  final String? message;
  final String? recipientName;
  final DateTime createdAt;
  final DateTime updatedAt;

  JobRequest({
    required this.id,
    required this.jobId,
    this.jobTitle,
    required this.workerId,
    required this.clientId,
    required this.status,
    this.message,
    this.recipientName,
    required this.createdAt,
    required this.updatedAt,
  });

  factory JobRequest.fromJson(Map<String, dynamic> json) {
    // Helper to safely parse date fields
    DateTime _parseDate(dynamic dateValue) {
      if (dateValue == null) return DateTime.now();
      if (dateValue is DateTime) return dateValue;
      if (dateValue is String) return DateTime.tryParse(dateValue) ?? DateTime.now();
      if (dateValue is int) return DateTime.fromMillisecondsSinceEpoch(dateValue);
      return DateTime.now();
    }

    // Extract job title from nested job object if available
    String? jobTitle;
    if (json['job'] is Map) {
      jobTitle = json['job']['title'] as String?;
    }
    // Fallback to direct property if not in nested object
    jobTitle ??= json['jobTitle'] as String?;

    // Extract recipient name from nested client data if available
    String? recipientName;
    if (json['job'] is Map) {
      // Try to get client name from nested job object
      recipientName = json['job']['client_name'] as String?;
    }
    // Also check for client object directly
    if (recipientName == null && json['client'] is Map) {
      recipientName = json['client']['name'] as String?;
    }
    // Fallback to direct property if not in nested object
    recipientName ??= json['recipientName'] as String?;
    recipientName ??= json['clientName'] as String?;

    return JobRequest(
      id: json['id']?.toString() ?? '',
      jobId: json['jobId']?.toString() ?? json['job_id']?.toString() ?? '',
      jobTitle: jobTitle,
      workerId: json['workerId']?.toString() ?? json['worker_id']?.toString() ?? '',
      clientId: json['clientId']?.toString() ?? json['client_id']?.toString() ?? '',
      status: _statusFromString(json['status'] as String? ?? 'pending'),
      message: json['message'] as String?,
      recipientName: recipientName,
      createdAt: _parseDate(json['createdAt'] ?? json['created_at']),
      updatedAt: _parseDate(json['updatedAt'] ?? json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'jobId': jobId,
      'jobTitle': jobTitle,
      'workerId': workerId,
      'clientId': clientId,
      'status': status.toString().split('.').last,
      'message': message,
      'recipientName': recipientName,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static JobRequestStatus _statusFromString(String status) {
    return JobRequestStatus.values.firstWhere(
      (e) => e.toString() == 'JobRequestStatus.$status',
      orElse: () => JobRequestStatus.pending,
    );
  }

  JobRequest copyWith({
    String? id,
    String? jobId,
    String? jobTitle,
    String? workerId,
    String? clientId,
    JobRequestStatus? status,
    String? message,
    String? recipientName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return JobRequest(
      id: id ?? this.id,
      jobId: jobId ?? this.jobId,
      jobTitle: jobTitle ?? this.jobTitle,
      workerId: workerId ?? this.workerId,
      clientId: clientId ?? this.clientId,
      status: status ?? this.status,
      message: message ?? this.message,
      recipientName: recipientName ?? this.recipientName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
