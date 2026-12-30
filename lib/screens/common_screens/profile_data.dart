import 'profile_service.dart';

class ProfileData {
  static String _pick(String? api, dynamic login, [String def = 'N/A']) {
    if (api != null && api.trim().isNotEmpty) return api.trim();
    final old = login?.toString().trim() ?? '';
    return old.isNotEmpty ? old : def;
  }

  static String display(Map<String, dynamic> login, [String def = 'N/A']) =>
      _pick(ProfileService.instance.profile?.username, login['userName'], def);

  static String first(Map<String, dynamic> login) =>
      _pick(ProfileService.instance.profile?.firstName, login['firstName']);

  static String last(Map<String, dynamic> login) =>
      _pick(ProfileService.instance.profile?.lastName, login['lastName']);

  static String mobile(Map<String, dynamic> login) =>
      _pick(ProfileService.instance.profile?.mobile, login['mobileNo'], '+91');
}