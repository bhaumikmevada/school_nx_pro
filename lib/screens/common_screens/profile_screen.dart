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
  static const String _updateUrl =
      'http://103.97.47.241:8080/school_api/api/updateProfile';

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

  /// User ne jo image pick ki hai (null = koi image select nahi hui,
  /// tab default placeholder dikhega aur API me file nahi jayegi)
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

  Future<Map<String, dynamic>> _readMap(String key) async {
    final raw = await MySharedPreferences.instance.getStringValue(key);
    if (raw == null || raw.isEmpty) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw));
    } catch (_) {
      return {};
    }
  }

  /// Khali ya "null" ho to N/A
  String _orNA(String? v) {
    final s = v?.trim() ?? '';
    return (s.isEmpty || s.toLowerCase() == 'null') ? _na : s;
  }

  /// "N/A" ko save karte time khali string bana do
  String _fromNA(String v) {
    final s = v.trim();
    return s == _na ? '' : s;
  }

  Future<void> _loadProfile() async {
    final prefs = MySharedPreferences.instance;
    final role = (await prefs.getStringValue('userType') ?? '').toLowerCase();

    // Screen open hote hi API call
    final profile = await ProfileService.instance.fetch();
    if (!mounted) return;

    if (profile != null) {
      nameController.text = _orNA(profile.displayName);
      firstController.text = _orNA(profile.firstName);
      lastController.text = _orNA(profile.lastName);
      mobileController.text = _orNA(profile.mobile);
      typeController.text = _orNA(
          profile.userType.isNotEmpty ? profile.userType : _capitalize(role));
    } else {
      // API fail hui to login se aaya data, warna N/A
      nameController.text = _orNA(widget.name);
      firstController.text = _orNA(widget.firstName);
      lastController.text = _orNA(widget.lastName);
      mobileController.text = _orNA(widget.mobile);
      typeController.text =
          _orNA(role.isNotEmpty ? _capitalize(role) : widget.type);
    }

    setState(() {
      _role = role;
      _isLoading = false;
    });
  }

  String _capitalize(String s) =>
      s.isEmpty ? '' : '${s[0].toUpperCase()}${s.substring(1)}';

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------------------------------------------------------------------
  // IMAGE PICK
  // ---------------------------------------------------------------------------

  /// Avatar pe tap karne par ye dialog khulega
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
      if (file == null || !mounted) return; // user ne cancel kar diya

      setState(() => _pickedImage = File(file.path));
    } catch (e) {
      debugPrint('Image pick error: $e');
      _showMessage('Unable to pick image. Please check permissions.');
    }
  }

  // ---------------------------------------------------------------------------
  // UPDATE
  // ---------------------------------------------------------------------------

  /// NOTE: apne login ke hisab se userId ki key check kar lena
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

  /// Multipart request. Jo value khali hai wo bheji hi nahi jayegi.
  /// Success par null, fail hone par error message return hota hai.
  Future<String?> _updateProfile(Map<String, String> fields) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse(_updateUrl));

      request.headers['Accept'] = 'application/json';
      // NOTE: agar API me token lagta hai to key apne hisab se rakhna
      final token = await MySharedPreferences.instance.getStringValue('token');
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      fields.forEach((key, value) {
        if (value.isNotEmpty) request.fields[key] = value;
      });

      // File select hui hai tabhi jayegi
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

      final httpOk =
          response.statusCode >= 200 && response.statusCode < 300;
      // Kuch API 200 ke saath bhi status/success false bhejti hain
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
    if (_isSaving) return; // double tap se bachne ke liye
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
      'userType': updated['type']!,
    });

    if (!mounted) return;

    if (error != null) {
      setState(() => _isSaving = false);
      _showMessage(error);
      return;
    }

    // API success ke baad hi local data update karo
    if (_role.isNotEmpty && updated['name']!.isNotEmpty) {
      // Sirf naam save karo; login ka 'userData' dobara mat likho
      await MySharedPreferences.instance
          .setStringValue('${_role}Name', updated['name']!);
    }

    if (!mounted) return;
    _showMessage('Profile updated successfully');
    Navigator.pop(context, {
      ...updated,
      'imagePath': _pickedImage?.path ?? '',
    });
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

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
              // Circle image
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
                  // Koi image select nahi hui to default placeholder
                      : const ProfileAvatar(size: _avatarSize),
                ),
              ),
              // Chhota camera badge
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
                  // Type API / login role se aata hai, edit nahi hoga
                  ExcludeFocus(
                    child: AbsorbPointer(
                      child: AppTextField(
                          controller: typeController, labelText: "Type"),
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