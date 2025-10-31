import 'package:fuetime_app/models/profile.dart';
import 'package:fuetime_app/services/api_service.dart';

class UserService {
  final ApiService _apiService = ApiService();

  Future<List<Profile>> searchUsers(String query) async {
    return await _apiService.searchUsers(query);
  }
}
