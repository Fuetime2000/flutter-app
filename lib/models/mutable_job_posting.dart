import 'package:flutter/foundation.dart';
import 'job_request.dart';

class MutableJobPosting with ChangeNotifier {
  String id;
  String title;
  String description;
  String category;
  double budget;
  String budgetType;
  String location;
  String? address;
  double? latitude;
  double? longitude;
  String? duration;
  List<String> skillsRequired;
  String? contactPhone;
  String? contactEmail;
  String clientId;
  String status;
  JobRequest? currentRequest;
  DateTime createdAt;
  DateTime updatedAt;
  List<String>? images;

  MutableJobPosting({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.budget,
    required this.budgetType,
    required this.location,
    this.address,
    this.latitude,
    this.longitude,
    this.duration,
    required this.skillsRequired,
    this.contactPhone,
    this.contactEmail,
    required this.clientId,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.images,
    this.currentRequest,
  });

  factory MutableJobPosting.fromJobPosting(dynamic job) {
    return MutableJobPosting(
      id: job.id,
      title: job.title,
      description: job.description,
      category: job.category,
      budget: job.budget,
      budgetType: job.budgetType,
      location: job.location,
      address: job.address,
      latitude: job.latitude,
      longitude: job.longitude,
      duration: job.duration,
      skillsRequired: List<String>.from(job.skillsRequired),
      contactPhone: job.contactPhone,
      contactEmail: job.contactEmail,
      clientId: job.clientId,
      status: job.status,
      createdAt: job.createdAt,
      updatedAt: job.updatedAt,
      images: job.images != null ? List<String>.from(job.images!) : null,
      currentRequest: job.currentRequest,
    );
  }

  void updateRequest(JobRequest? request) {
    currentRequest = request;
    notifyListeners();
  }

  void updateStatus(String newStatus) {
    status = newStatus;
    updatedAt = DateTime.now();
    notifyListeners();
  }
}
