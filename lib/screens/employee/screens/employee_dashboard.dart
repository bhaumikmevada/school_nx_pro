import 'package:flutter/material.dart';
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
import 'package:school_nx_pro/utils/StringUtils.dart';
import 'package:school_nx_pro/utils/enum.dart';
import '../../../utils/CustomText.dart';

class EmployeeDashboard extends StatefulWidget {
  final List<dynamic> children;
  final List<String> institutes;
  final Map<String, dynamic> loginData;

  const EmployeeDashboard({
    super.key,
    required this.institutes,
    required this.children,
    required this.loginData,
  });

  @override
  State<EmployeeDashboard> createState() => _EmployeeDashboardState();
}

class _EmployeeDashboardState extends State<EmployeeDashboard> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String? _editedName;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<EmployeeDashboardProvider>().getEmployeeDashboard();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
      body: Consumer<EmployeeDashboardProvider>(
        builder: (context, dash, _) {
          final String employeeName = _editedName ??
              ((dash.info?.employeeName.isNotEmpty ?? false)
                  ? dash.info!.employeeName
                  : (widget.loginData['userName'] ??
                  widget.loginData['employeeName'] ??
                  'N/A')
                  .toString());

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
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ProfileScreen(
                                  userType: UserType.employee,
                                  name: employeeName,
                                  firstName:
                                  widget.loginData['firstName'] ?? 'N/A',
                                  lastName: widget.loginData['lastName'] ?? 'N/A',
                                  mobile: widget.loginData['mobileNo'] ?? "+91",
                                  type: "Employee",
                                ),
                              ),
                            ).then((result) {
                              if (result != null &&
                                  result is Map<String, dynamic> &&
                                  mounted) {
                                setState(() {
                                  _editedName = result['name']?.toString();
                                });
                              }
                            });
                          },
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(100),
                                child: Image.asset(
                                  AppImages.example,
                                  height: 70,
                                  width: 70,
                                  fit: BoxFit.cover,
                                ),
                              ),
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
                                EmployeeEventScreen(userType: UserType.parent),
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
                                EmployeeHolidayScreen(userType: UserType.parent),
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
                Positioned.fill(
                  child: Container(
                    child: const Center(
                      child: CircularProgressIndicator(),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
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