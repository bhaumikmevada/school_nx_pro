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
  final String employeeName;
  final String parentName;

  const UserProfile({
    this.userId = '',
    this.username = '',
    this.firstName = '',
    this.lastName = '',
    this.mobile = '',
    this.userType = '',
    this.image = '',
    this.employeeName = '',
    this.parentName = '',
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
    employeeName: _clean(j['employeeName']),
    parentName: _clean(j['parentName']),

  );

  String get displayName {
    final type = userType.trim().toLowerCase();
    final name = type == 'employee'
        ? employeeName
        : type == 'parent'
        ? parentName
        : '';

    return name.trim().isNotEmpty ? name.trim() : (username ?? '').trim();
  }
}

class ProfileService extends ChangeNotifier {
  ProfileService._();
  static final ProfileService instance = ProfileService._();

  UserProfile? profile;
  String profileRole = '';
  bool isLoading = false;
  int imageVersion = 0;

  int _session = 0;
  Future<UserProfile?>? _running;

  /// Logout / user switch par call karein
  void clear() {
    _session++;
    _running = null;
    profile = null;
    profileRole = '';
    isLoading = false;
    notifyListeners();
  }

  /// Ek time par ek hi request chalegi
  Future<UserProfile?> fetch() {
    if (_running != null) return _running!;
    final future = _load(_session);
    _running = future;
    future.whenComplete(() {
      if (identical(_running, future)) _running = null;
    });
    return future;
  }

  Future<UserProfile?> _load(int session) async {
    isLoading = true;
    notifyListeners();

    UserProfile? result;
    String role = '';

    try {
      final prefs = MySharedPreferences.instance;
      final userId = await prefs.getStringValue('userId') ?? '';
      final token = await prefs.getStringValue('token') ?? '';
      role = (await prefs.getStringValue('userType') ?? '').toLowerCase();
      final studentId = role == 'parent'
          ? (await prefs.getStringValue('studentId') ?? '')
          : '';

      if (userId.isEmpty || role.isEmpty) {
        throw Exception('userId/userType missing');
      }

      // Dusre user ka purana data na dikhe
      if (profile != null &&
          (profile!.userId != userId || profileRole != role)) {
        profile = null;
      }

      final baseUri = Uri.parse('${ApiUrls.baseUrl}${ApiUrls.getProfile}');
      final uri = baseUri.replace(queryParameters: {
        ...baseUri.queryParameters,
        'userId': userId,
        'userType': role,
        if (studentId.isNotEmpty) 'studentId': studentId,
      });

      // Fail hone par total 3 attempts
      for (int i = 0; i < 3 && result == null && session == _session; i++) {
        if (i > 0) await Future.delayed(const Duration(seconds: 1));
        try {
          // Request aapke original code jaisi (body ke saath)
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

          final streamed =
          await req.send().timeout(const Duration(seconds: 20));
          final res = await http.Response.fromStream(streamed);

          debugPrint('getProfile res : ${res.statusCode} ${res.body}');
          debugPrint('getProfile params : userId - $userId, userType - $role');

          if (res.statusCode == 200) {
            final body = jsonDecode(res.body);
            if (body is Map && body['status'] == true && body['data'] is Map) {
              final parsed = UserProfile.fromJson(
                  Map<String, dynamic>.from(body['data']));
              if (parsed.userType.toLowerCase() == role) {
                result = parsed;
              } else {
                log('Role mismatch: expected $role, got ${parsed.userType}',
                    name: 'ProfileService');
              }
            }
          }
        } catch (e) {
          log('getProfile error: $e', name: 'ProfileService');
        }
      }
    } catch (e) {
      log('getProfile error: $e', name: 'ProfileService');
    }

    if (session != _session) return null; // beech me logout hua

    if (result != null) {
      profile = result;
      profileRole = role;
      imageVersion++;
    }
    isLoading = false;
    notifyListeners();
    return result;
  }
}