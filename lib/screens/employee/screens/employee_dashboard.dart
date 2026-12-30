import 'package:flutter/material.dart';
import 'package:focus_detector/focus_detector.dart';
import 'package:provider/provider.dart';
import 'package:school_nx_pro/provider/employee_dashboard_provider.dart';
import 'package:school_nx_pro/screens/common_screens/homework_screen.dart';
import 'package:school_nx_pro/screens/common_screens/profile_screen.dart';
import 'package:school_nx_pro/screens/employee/employee_components/employee_appbar.dart';
import 'package:school_nx_pro/screens/employee/employee_components/employee_drawer.dart';
import 'package:school_nx_pro/screens/employee/screens/employee_event_screen.dart';
import 'package:school_nx_pro/screens/employee/screens/employee_gallery_screen.dart';
import 'package:school_nx_pro/screens/employee/screens/employee_holiday_screen.dart';
import 'package:school_nx_pro/theme/app_assets.dart';
import 'package:school_nx_pro/theme/app_colors.dart';
import 'package:school_nx_pro/theme/font_theme.dart';
import 'package:school_nx_pro/utils/PreferenceUtils.dart';
import 'package:school_nx_pro/utils/StringUtils.dart';
import 'package:school_nx_pro/utils/enum.dart';
import '../../../utils/CustomText.dart';
import '../../common_screens/profile_avatar.dart';
import '../../common_screens/profile_service.dart';

class EmployeeDashboard extends StatefulWidget {
  final String selectedInstitute;
  final List<dynamic> children;
  final List<String> institutes;
  final Map<String, dynamic> loginData;

  const EmployeeDashboard({
    super.key,
    required this.selectedInstitute,
    required this.institutes,
    required this.children,
    required this.loginData,
  });

  @override
  State<EmployeeDashboard> createState() => _EmployeeDashboardState();
}

class _EmployeeDashboardState extends State<EmployeeDashboard> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool _isFetching = false;
  bool _isFirstFocus = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDashboard());
  }

  Future<void> _loadDashboard() async {
    if (!mounted) return;

    // Har baar latest profile (duplicate call service khud rokti hai)
    ProfileService.instance.fetch();

    if (_isFetching) return;
    _isFetching = true;

    final provider = context.read<EmployeeDashboardProvider>();

    for (int i = 0; i < 5 && mounted; i++) {
      try {
        await provider.getEmployeeDashboard();
        if (!mounted) break;
        if ((provider.info?.employeeName ?? '').trim().isNotEmpty) break;
      } catch (e) {
        debugPrint("Dashboard error: $e");
      }
      await Future.delayed(const Duration(seconds: 1));
    }
    _isFetching = false;
  }

  /// Profile API ki value, na mile to fallback
  String _pick(String? api, dynamic fallback) {
    if (api != null && api.trim().isNotEmpty) return api.trim();
    return fallback?.toString() ?? 'N/A';
  }

  @override
  Widget build(BuildContext context) {
    return FocusDetector(
      onFocusGained: () {
        if (_isFirstFocus) {
          _isFirstFocus = false;
          return;
        }
        _loadDashboard();
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: AppColors.bgColor,
        appBar: EmployeeAppbar(
          isDash: true,
          onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        drawerEnableOpenDragGesture: false,
        drawer: EmployeeDrawer(
          children: widget.children,
          institutes: widget.institutes,
        ),
        body: ListenableBuilder(
          listenable: ProfileService.instance,
          builder: (context, _) {
            return Consumer<EmployeeDashboardProvider>(
              builder: (context, dash, _) {
                final employeeName = _pick(
                  ProfileService.instance.profile?.displayName,
                  PreferenceUtils.getString("employeeName"),
                );

                return Stack(
                  children: [
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: GestureDetector(
                              onTap: () => _openProfile(employeeName),
                              child: Row(
                                children: [
                                  const ProfileAvatar(size: 70),
                                  const SizedBox(width: 25),
                                  Expanded(
                                    child: Text(
                                      employeeName,
                                      style: boldBlack.copyWith(fontSize: 23),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              _buildMenuCard(
                                AppIcons.homeWork,
                                menuHomeWork,
                                HomeworkScreen(userType: UserType.parent),
                              ),
                              const SizedBox(width: 20),
                              _buildMenuCard(
                                AppIcons.schoolCircular,
                                menuEvent,
                                EmployeeEventScreen(userType: UserType.parent),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              _buildMenuCard(
                                AppIcons.gallery,
                                menuGallery,
                                EmployeeGalleryScreen(),
                              ),
                              const SizedBox(width: 20),
                              _buildMenuCard(
                                AppIcons.result,
                                menuHoliday,
                                EmployeeHolidayScreen(userType: UserType.parent),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (dash.isLoading)
                      const Positioned.fill(
                        child: Center(child: CircularProgressIndicator()),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  void _openProfile(String employeeName) {
    final profile = ProfileService.instance.profile;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileScreen(
          userType: UserType.employee,
          name: employeeName,
          firstName: _pick(profile?.firstName, widget.loginData['firstName']),
          lastName: _pick(profile?.lastName, widget.loginData['lastName']),
          mobile: _pick(profile?.mobile, widget.loginData['mobileNo']),
          type: "Employee",
        ),
      ),
    );
    // Back aane par FocusDetector reload karta hai
  }

  Widget _buildMenuCard(String icon, String title, Widget page) {
    return Expanded(
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => page),
        ),
        child: Container(
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: Colors.white,
            border: Border.all(color: AppColors.colorDADADA, width: 1),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 4,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              Image.asset(icon, height: 30, width: 30, color: AppColors.blue),
              const SizedBox(height: 5),
              CustomText.TextMedium(
                title,
                fontSize: 14.0,
                color: AppColors.blackColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}