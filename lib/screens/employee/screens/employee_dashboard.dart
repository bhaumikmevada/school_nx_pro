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

  bool _isLoaded = false;
  bool _isFetching = false;
  bool _isFirstFocus = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDashboard());
  }

  Future<void> _loadDashboard() async {
    if (!mounted || _isFetching) return;
    _isFetching = true;

    ProfileService.instance.fetch();

    final provider = context.read<EmployeeDashboardProvider>();

    for (int i = 0; i < 5 && mounted; i++) {
      try {
        await provider.getEmployeeDashboard();
        if (!mounted) break;
        setState(() => _isLoaded = true);
        if ((provider.info?.employeeName ?? '').trim().isNotEmpty) break;
      } catch (e) {
        debugPrint("Dashboard error: $e");
      }
      await Future.delayed(const Duration(seconds: 1));
    }
    _isFetching = false;
  }

  String _getName(EmployeeDashboardProvider dash) {
    if (!_isLoaded || dash.isLoading) return '';

    final String name = (dash.info?.employeeName ?? '').trim();
    debugPrint("API employeeName: '$name'");
    return name.toLowerCase() == 'string' ? '' : name;
  }

  @override
  Widget build(BuildContext context) {
    return FocusDetector(
      onFocusGained: () {
        if (_isFirstFocus) {
          _isFirstFocus = false;
          return;
        }
        ProfileService.instance.fetch();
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
        // ProfileService badalte hi (name/image) ye body rebuild hogi
        body: ListenableBuilder(
          listenable: ProfileService.instance,
          builder: (context, _) {
            return Consumer<EmployeeDashboardProvider>(
              builder: (context, dash, _) {
                // Pehle getProfile API ka naam, na ho to saved employeeName
                final String profileName =
                    ProfileService.instance.profile?.displayName ?? '';
                final String employeeName = profileName.isNotEmpty
                    ? profileName
                    : PreferenceUtils.getString("employeeName");
                debugPrint("dashboard employeeName : $employeeName");

                return Stack(
                  children: [
                    // ---------- Main content ----------
                    SingleChildScrollView(
                      child: Container(
                        margin: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            // ---------- Profile row ----------
                            Padding(
                              padding:
                              const EdgeInsets.symmetric(horizontal: 20),
                              child: GestureDetector(
                                onTap: () => _openProfile(employeeName),
                                child: Row(
                                  children: [
                                    // getProfile API ki image (null par default)
                                    const ProfileAvatar(size: 70),
                                    const SizedBox(width: 25),
                                    Expanded(
                                      child: Text(
                                        employeeName,
                                        style:
                                        boldBlack.copyWith(fontSize: 23),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // ---------- Row 1: Homework + Events ----------
                            Row(
                              children: [
                                Expanded(
                                  child: _buildMenuCard(
                                    icon: AppIcons.homeWork,
                                    title: menuHomeWork,
                                    onTap: () => _open(
                                      HomeworkScreen(userType: UserType.parent),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: _buildMenuCard(
                                    icon: AppIcons.schoolCircular,
                                    title: menuEvent,
                                    onTap: () => _open(
                                      EmployeeEventScreen(
                                          userType: UserType.parent),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // ---------- Row 2: Gallery + Holiday ----------
                            Row(
                              children: [
                                Expanded(
                                  child: _buildMenuCard(
                                    icon: AppIcons.gallery,
                                    title: menuGallery,
                                    onTap: () => _open(EmployeeGalleryScreen()),
                                  ),
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: _buildMenuCard(
                                    icon: AppIcons.result,
                                    title: menuHoliday,
                                    onTap: () => _open(
                                      EmployeeHolidayScreen(
                                          userType: UserType.parent),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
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
    if (employeeName.isEmpty) return;
    debugPrint("loginData employee : ${widget.loginData}");
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileScreen(
          userType: UserType.employee,
          name: employeeName,
          firstName: widget.loginData['firstName'] ?? 'N/A',
          lastName: widget.loginData['lastName'] ?? 'N/A',
          mobile: widget.loginData['mobileNo'] ?? "+91",
          type: "Employee",
        ),
      ),
    ).then((_) => _loadDashboard());
  }

  // Navigation helper
  void _open(Widget page) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => page),
    );
  }

  Widget _buildMenuCard({
    required String icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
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
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Image.asset(
              icon,
              height: 30,
              width: 30,
              color: AppColors.blue,
            ),
            const SizedBox(height: 5),
            CustomText.TextMedium(
              title,
              fontSize: 14.0,
              color: AppColors.blackColor,
            ),
          ],
        ),
      ),
    );
  }
}