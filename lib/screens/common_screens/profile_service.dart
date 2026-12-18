import 'dart:convert';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:school_nx_pro/utils/api_urls.dart';
import 'package:school_nx_pro/utils/my_sharepreferences.dart';

class UserProfile {
  final String userId;
  final String username;
  final String firstName;
  final String lastName;
  final String mobile;
  final String userType;
  final String image;

  const UserProfile({
    this.userId = '',
    this.username = '',
    this.firstName = '',
    this.lastName = '',
    this.mobile = '',
    this.userType = '',
    this.image = '',
  });

  static String _clean(dynamic v) {
    final s = v?.toString().trim() ?? '';
    return s.toLowerCase() == 'null' ? '' : s;
  }

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    userId: _clean(j['userId']),
    username: _clean(j['username']),
    firstName: _clean(j['firstname']),
    lastName: _clean(j['lastname']),
    mobile: _clean(j['mobileno']),
    userType: _clean(j['userType']),
    image: _clean(j['image']),
  );

  String get displayName {
    if (username.isNotEmpty) return username;
    return '$firstName $lastName'.trim();
  }
}

class ProfileService extends ChangeNotifier {
  ProfileService._();
  static final ProfileService instance = ProfileService._();

  UserProfile? profile;

  String profileRole = '';

  bool isLoading = false;
  int _requestId = 0;

  void clear() {
    _requestId++;
    profile = null;
    profileRole = '';
    isLoading = false;
    notifyListeners();
  }

  Future<UserProfile?> fetch() async {
    final myRequest = ++_requestId;
    isLoading = true;
    notifyListeners();

    UserProfile? result;
    String role = '';

    try {
      final prefs = MySharedPreferences.instance;
      final userId = await prefs.getStringValue('userId') ?? '';
      final token = await prefs.getStringValue('token') ?? '';
      role = (await prefs.getStringValue('userType') ?? '').toLowerCase();
      final isParent = role == 'parent';

      debugPrint("getProfile token : $token");
      final studentId =
      isParent ? (await prefs.getStringValue('studentId') ?? '') : '';

      if (userId.isEmpty) throw Exception('userId missing');
      if (role.isEmpty) throw Exception('userType missing');

      final baseUri = Uri.parse('${ApiUrls.baseUrl}${ApiUrls.getProfile}');
      final uri = baseUri.replace(queryParameters: {
        ...baseUri.queryParameters,
        'userId': userId,
        'userType': role,
        if (studentId.isNotEmpty) 'studentId': studentId,
      });

      final req = http.Request('GET', uri)
        ..headers.addAll({
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
          if (studentId.isNotEmpty) 'X-Student-Id': studentId,
        })
        ..body = jsonEncode({
          'userId': userId,
          'userType': role,
          if (studentId.isNotEmpty) 'studentId': studentId,
        });

      final streamed = await req.send().timeout(const Duration(seconds: 20));
      final res = await http.Response.fromStream(streamed);
      debugPrint('getProfile res : ${res.statusCode} ${res.body}');
      debugPrint('getProfile params : userId - $userId, userType - $role');

      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        if (body is Map && body['status'] == true && body['data'] is Map) {
          final parsed =
          UserProfile.fromJson(Map<String, dynamic>.from(body['data']));

          if (parsed.userType.toLowerCase() == role) {
            result = parsed;
          } else {
            log('Role mismatch: expected $role, got ${parsed.userType}',
                name: 'ProfileService');
          }
        }
      }
    } catch (e, st) {
      log('getProfile error: $e', name: 'ProfileService');
      log(st.toString(), name: 'ProfileService stack');
    }

    if (myRequest != _requestId) return null;

    if (result != null) {
      profile = result;
      profileRole = role;
    } else {
      profile = null;
      profileRole = '';
    }
    isLoading = false;
    notifyListeners();
    return result;
  }
}