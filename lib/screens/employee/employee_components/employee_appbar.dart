import 'dart:convert';
import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:school_nx_pro/provider/employee_dashboard_provider.dart';
import 'package:school_nx_pro/theme/app_colors.dart';
import 'package:school_nx_pro/theme/font_theme.dart';
import 'package:school_nx_pro/utils/my_sharepreferences.dart';

class EmployeeAppbar extends StatefulWidget implements PreferredSizeWidget {
  const EmployeeAppbar({
    super.key,
    this.isDash = false,
    this.title = "",
    this.onInstituteChanged,
    this.onMenuTap,
  });

  final bool isDash;
  final String title;
  final Function(String instituteName, String instituteId)? onInstituteChanged;
  final VoidCallback? onMenuTap;

  @override
  State<EmployeeAppbar> createState() => _EmployeeAppbarState();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _EmployeeAppbarState extends State<EmployeeAppbar> {
  static const String _fullListKey = 'institutesFullList';
  static const String _namesListKey = 'institutesList';
  static const String _selectedNameKey = 'selectedInstitute';
  static const String _selectedIdKey = 'instituteId';

  String? selectedInstitute;
  String? selectedInstituteId;
  List<Map<String, dynamic>> instituteList = [];

  @override
  void initState() {
    super.initState();
    _loadInstitutes();
  }

  String _nameOf(Map<String, dynamic> item) =>
      (item['instituteName'] ?? '').toString();

  String _idOf(Map<String, dynamic> item) =>
      (item['instituteId'] ?? item['instituteID'] ?? item['id'] ?? '')
          .toString();

  Future<void> _loadInstitutes() async {
    final prefs = MySharedPreferences.instance;
    final String? fullList = await prefs.getStringValue(_fullListKey);
    final String? namesList = await prefs.getStringValue(_namesListKey);
    final String? savedName = await prefs.getStringValue(_selectedNameKey);
    final String? savedId = await prefs.getStringValue(_selectedIdKey);

    List<Map<String, dynamic>> loaded = [];

    if (fullList != null && fullList.isNotEmpty) {
      try {
        loaded = (json.decode(fullList) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      } catch (e) {
        log("Error parsing institutesFullList: $e");
      }
    }

    if (loaded.isEmpty && namesList != null && namesList.isNotEmpty) {
      try {
        loaded = (json.decode(namesList) as List)
            .map((e) => <String, dynamic>{'instituteName': e.toString()})
            .toList();
      } catch (e) {
        log("Error parsing institutesList: $e");
      }
    }

    final seen = <String>{};
    loaded = loaded
        .where((e) => _nameOf(e).isNotEmpty && seen.add(_nameOf(e)))
        .toList();

    if (loaded.isEmpty || !mounted) return;

    final selected = loaded.firstWhere(
          (e) => savedId != null && savedId.isNotEmpty && _idOf(e) == savedId,
      orElse: () => loaded.firstWhere(
            (e) => _nameOf(e) == savedName,
        orElse: () => loaded.first,
      ),
    );

    setState(() {
      instituteList = loaded;
      selectedInstitute = _nameOf(selected);
      selectedInstituteId = _idOf(selected);
    });

    await _saveSelection();
  }

  Future<void> _saveSelection() async {
    final prefs = MySharedPreferences.instance;
    await prefs.setStringValue(_selectedNameKey, selectedInstitute ?? '');
    await prefs.setStringValue(_selectedIdKey, selectedInstituteId ?? '');
  }

  Future<void> _onInstituteChange(String? value) async {
    if (value == null) return; // same value check hata diya

    final item = instituteList.firstWhere(
          (e) => _nameOf(e) == value,
      orElse: () => instituteList.first,
    );

    setState(() {
      selectedInstitute = value;
      selectedInstituteId = _idOf(item);
    });

    await _saveSelection();

    log("Institute selected: $selectedInstitute (ID: $selectedInstituteId)");

    widget.onInstituteChanged
        ?.call(selectedInstitute!, selectedInstituteId ?? '');

    if (mounted) {
      context
          .read<EmployeeDashboardProvider>()
          .getEmployeeDashboard(instituteId: selectedInstituteId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.bgColor,
      automaticallyImplyLeading: false,
      centerTitle: false,
      titleSpacing: 16,
      title: widget.isDash
          ? (instituteList.isEmpty
          ? const SizedBox.shrink()
          : SizedBox(
        width: MediaQuery.of(context).size.width / 1.6,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: selectedInstitute,
            isExpanded: true,
            items: instituteList.map((item) {
              final name = _nameOf(item);
              return DropdownMenuItem<String>(
                value: name,
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: boldBlack.copyWith(fontSize: 16),
                ),
              );
            }).toList(),
            onChanged: _onInstituteChange,
          ),
        ),
      ))
          : Text(
        widget.title,
        style: boldBlack.copyWith(fontSize: 18),
      ),
      actions: [
        widget.isDash
            ? IconButton(
          onPressed: widget.onMenuTap,
          icon: const Icon(Icons.menu, size: 30),
        )
            : IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Container(
            height: 35,
            width: 35,
            decoration: const BoxDecoration(
              color: AppColors.blue,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.home, color: Colors.white, size: 30),
          ),
        ),
      ],
    );
  }
}