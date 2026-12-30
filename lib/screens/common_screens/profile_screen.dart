import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:school_nx_pro/components/app_button.dart';
import 'package:school_nx_pro/components/app_textfield.dart';
import 'package:school_nx_pro/screens/common_screens/profile_avatar.dart';
import 'package:school_nx_pro/screens/common_screens/profile_service.dart';
import 'package:school_nx_pro/screens/parent/parent_components/parent_appbar.dart';
import 'package:school_nx_pro/utils/api_urls.dart';
import 'package:school_nx_pro/utils/enum.dart';
import 'package:school_nx_pro/utils/my_sharepreferences.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.userType,
    this.name = '',
    this.firstName = '',
    this.lastName = '',
    this.mobile = '',
    this.type = '',
  });

  final UserType userType;
  final String name;
  final String firstName;
  final String lastName;
  final String mobile;
  final String type;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const String _na = 'N/A';
  static const double _avatarSize = 110;

  final nameController = TextEditingController();
  final firstController = TextEditingController();
  final lastController = TextEditingController();
  final mobileController = TextEditingController();
  final typeController = TextEditingController();
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  final ImagePicker _picker = ImagePicker();

  bool _isLoading = true;
  bool _isSaving = false;
  String _role = '';


  File? _pickedImage;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    nameController.dispose();
    firstController.dispose();
    lastController.dispose();
    mobileController.dispose();
    typeController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> _readMap(String key) async {
    final raw = await MySharedPreferences.instance.getStringValue(key);
    if (raw == null || raw.isEmpty) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw));
    } catch (_) {
      return {};
    }
  }

  String _orNA(String? v) {
    final s = v?.trim() ?? '';
    return (s.isEmpty || s.toLowerCase() == 'null') ? _na : s;
  }

  String _fromNA(String v) {
    final s = v.trim();
    return s == _na ? '' : s;
  }

  String _capitalize(String s) =>
      s.isEmpty ? '' : '${s[0].toUpperCase()}${s.substring(1)}';

  String _pick(String? api, String? local) {
    final a = api?.trim() ?? '';
    return a.isNotEmpty ? a : (local ?? '');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<Map<String, String>> _localProfile(String role) async {
    final prefs = MySharedPreferences.instance;
    final userData = await _readMap('userData');

    if (role == 'parent') {
      var name = (userData['parentName'] ?? '').toString().trim();
      final mobile = (userData['parentMobile'] ?? '').toString();

      if (name.isEmpty) {
        final raw = await prefs.getStringValue('childrenList');
        if (raw != null && raw.isNotEmpty) {
          try {
            final list = List<dynamic>.from(jsonDecode(raw));
            if (list.isNotEmpty) {
              name = (list.first['studentName'] ?? '').toString();
            }
          } catch (_) {}
        }
      }
      return {'name': name, 'mobile': mobile};
    }

    // employee
    return {
      'name': (userData['employeeName'] ?? '').toString(),
      'mobile': (userData['employeeMobile'] ?? '').toString(),
    };
  }

  Future<void> _loadProfile() async {
    final prefs = MySharedPreferences.instance;
    final role = (await prefs.getStringValue('userType') ?? '').toLowerCase();

    final local = await _localProfile(role);

    final profile = await ProfileService.instance.fetch();
    if (!mounted) return;

    final api = (profile != null && profile.userType.toLowerCase() == role)
        ? profile
        : null;

    nameController.text = _orNA(_pick(api?.displayName, local['name']));
    mobileController.text = _orNA(_pick(api?.mobile, local['mobile']));
    firstController.text = _orNA(api?.firstName);
    lastController.text = _orNA(api?.lastName);

    typeController.text = _orNA(_capitalize(role));

    setState(() {
      _role = role;
      _isLoading = false;
    });
  }

  Future<void> _showImageSourceDialog() async {
    if (_isSaving) return;

    final source = await showDialog<ImageSource>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Profile Photo',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('Capture from Camera'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Pick from Gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            if (_pickedImage != null)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Colors.redAccent),
                title: const Text('Remove Photo',
                    style: TextStyle(color: Colors.redAccent)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _pickedImage = null);
                },
              ),
          ],
        ),
      ),
    );

    if (source != null) {
      await _pickImage(source);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (file == null || !mounted) return;

      setState(() => _pickedImage = File(file.path));
    } catch (e) {
      debugPrint('Image pick error: $e');
      _showMessage('Unable to pick image. Please check permissions.');
    }
  }

  // ---------------------------------------------------------------------------
  // UPDATE
  // ---------------------------------------------------------------------------

  Future<String> _getUserId() async {
    final prefs = MySharedPreferences.instance;
    final userData = await _readMap('userData');

    final candidates = [
      await prefs.getStringValue('userId'),
      userData['userId']?.toString(),
      userData['${_role}Id']?.toString(),
    ];

    for (final id in candidates) {
      if (id != null && id.isNotEmpty && id != 'null') return id;
    }
    return '';
  }

  Future<String?> _updateProfile(Map<String, String> fields) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse("${ApiUrls.baseUrl}${ApiUrls.updateProfile}"));

      request.headers['Accept'] = 'application/json';
      final token = await MySharedPreferences.instance.getStringValue('token');
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      fields.forEach((key, value) {
        if (value.isNotEmpty) request.fields[key] = value;
      });

      final image = _pickedImage;
      if (image != null) {
        request.files.add(
          await http.MultipartFile.fromPath('image', image.path),
        );
      }

      debugPrint('UPDATE PROFILE fields: ${request.fields}');
      debugPrint('UPDATE PROFILE file: ${image?.path ?? 'no file'}');

      final streamed =
      await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamed)
          .timeout(const Duration(seconds: 60));

      debugPrint(
          'UPDATE PROFILE response ${response.statusCode}: ${response.body}');

      Map<String, dynamic> body = {};
      try {
        body = Map<String, dynamic>.from(jsonDecode(response.body));
      } catch (_) {}

      final httpOk = response.statusCode >= 200 && response.statusCode < 300;
      final apiFailed = body['status'] == false || body['success'] == false;

      if (httpOk && !apiFailed) return null;

      return body['message']?.toString() ??
          'Update failed (${response.statusCode})';
    } on TimeoutException {
      return 'Request timed out. Please try again.';
    } on SocketException {
      return 'No internet connection.';
    } catch (e) {
      debugPrint('Update profile error: $e');
      return 'Something went wrong. Please try again.';
    }
  }

  Future<void> _saveAndPop() async {
    if (_isSaving) return;
    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);

    final updated = {
      'name': _fromNA(nameController.text),
      'firstName': _fromNA(firstController.text),
      'lastName': _fromNA(lastController.text),
      'mobile': _fromNA(mobileController.text),
      'type': _fromNA(typeController.text),
    };

    final userId = await _getUserId();
    final error = userId.isEmpty
        ? 'User ID not found. Please login again.'
        : await _updateProfile({
      'userId': userId,
      'username': updated['name']!,
      'firstname': updated['firstName']!,
      'lastname': updated['lastName']!,
      'userType': _capitalize(_role),
    });

    if (!mounted) return;

    if (error != null) {
      setState(() => _isSaving = false);
      _showMessage(error);
      return;
    }

    if (_role.isNotEmpty && updated['name']!.isNotEmpty) {
      await MySharedPreferences.instance
          .setStringValue('${_role}Name', updated['name']!);
    }

    ProfileService.instance.clear();

    await ProfileService.instance.fetch();

    if (!mounted) return;
    _showMessage('Profile updated successfully');
    Navigator.pop(context, {
      ...updated,
      'imagePath': _pickedImage?.path ?? '',
    });
  }

  Widget _buildAvatar() {
    final theme = Theme.of(context);

    return Center(
      child: GestureDetector(
        onTap: _showImageSourceDialog,
        child: SizedBox(
          width: _avatarSize + 8,
          height: _avatarSize + 8,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: _avatarSize,
                height: _avatarSize,
                margin: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: theme.colorScheme.primary.withOpacity(0.35),
                    width: 2,
                  ),
                ),
                child: ClipOval(
                  child: _pickedImage != null
                      ? Image.file(
                    _pickedImage!,
                    width: _avatarSize,
                    height: _avatarSize,
                    fit: BoxFit.cover,
                  )
                      : const ProfileAvatar(size: _avatarSize),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const ParentAppbar(title: "My Profile"),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _loadProfile,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Form(
              key: formKey,
              child: Column(
                children: [
                  _buildAvatar(),
                  AppTextField(
                      controller: nameController,
                      labelText: "User Name"),
                  AppTextField(
                      controller: firstController,
                      labelText: "First Name"),
                  AppTextField(
                      controller: lastController,
                      labelText: "Last Name"),
                  AppTextField(
                      controller: mobileController,
                      labelText: "Mobile Number"),
                  ExcludeFocus(
                    child: AbsorbPointer(
                      child: AppTextField(
                          controller: typeController,
                          labelText: "Type"),
                    ),
                  ),
                  _isSaving
                      ? const Center(child: CircularProgressIndicator())
                      : AppButton(
                    buttonText: "Update",
                    padding:
                    const EdgeInsets.symmetric(vertical: 10),
                    onTap: _saveAndPop,
                  ),
                ]
                    .map((e) => Padding(
                    padding: const EdgeInsets.only(top: 25),
                    child: e))
                    .toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}