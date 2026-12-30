import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:school_nx_pro/provider/employee_dashboard_provider.dart';
import 'package:school_nx_pro/screens/auth/login_screen.dart';
import 'package:school_nx_pro/screens/common_screens/homework_screen.dart';
import 'package:school_nx_pro/screens/common_screens/rules_regulation_screen.dart';
import 'package:school_nx_pro/screens/employee/screens/employee_attendance_screen.dart';
import 'package:school_nx_pro/screens/employee/screens/employee_event_screen.dart';
import 'package:school_nx_pro/screens/employee/screens/employee_gallery_screen.dart';
import 'package:school_nx_pro/screens/employee/screens/employee_holiday_screen.dart';
import 'package:school_nx_pro/theme/app_assets.dart';
import 'package:school_nx_pro/theme/app_colors.dart';
import 'package:school_nx_pro/theme/font_theme.dart';
import 'package:school_nx_pro/utils/CustomText.dart';
import 'package:school_nx_pro/utils/enum.dart';
import 'package:school_nx_pro/utils/safe_logout.dart';

import '../../../repository/role_switch.dart';
import '../../common_screens/profile_service.dart';

class EmployeeDrawer extends StatelessWidget {
  final List<dynamic> children;
  final List<String> institutes;

  const EmployeeDrawer({
    super.key,
    required this.institutes,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormat('dd-MMM-yyyy').format(DateTime.now());

    return Drawer(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          SizedBox(
            height: MediaQuery.of(context).size.height / 3.8,
            child: DrawerHeader(
              decoration: const BoxDecoration(color: AppColors.blue),
              child: Consumer<EmployeeDashboardProvider>(
                builder: (context, dash, _) {
                  final info = dash.info;
                  if (dash.isLoading && info == null) {
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    );
                  }

                  return SingleChildScrollView(
                    child: Column(
                      children: [
                        // Profile API ka naam, update hote hi badlega
                        ListenableBuilder(
                          listenable: ProfileService.instance,
                          builder: (context, _) {
                            final api = ProfileService.instance.profile?.displayName ??
                                '';
                            return CustomText.TextSemiBold(
                              api.isNotEmpty ? api : info?.employeeName ?? '',
                              color: AppColors.whiteColor,
                              fontSize: 16.0,
                            );
                          },
                        ),
                        const SizedBox(height: 4),
                        CustomText.TextMedium(
                          info?.institute ?? '',
                          color: AppColors.whiteColor,
                        ),
                        CustomText.TextMedium(
                          info != null ? '[${info.year}]' : '',
                          color: AppColors.whiteColor,
                        ),
                        const SizedBox(height: 10),
                        Text("Today’s Date : $formattedDate",
                            style: normalWhite),
                        const SizedBox(height: 5),
                        Text("Fin. Year : ${info?.finalYear ?? ''}",
                            style: normalWhite),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          _buildListTile(context, AppIcons.attendance, "Attendance",
              const EmployeeAttendanceScreen()),
          _buildListTile(context, AppIcons.homeWork, "Home Work",
              HomeworkScreen(userType: UserType.employee)),
          _buildListTile(context, AppIcons.schoolCircular, "Events",
              const EmployeeEventScreen(userType: UserType.employee)),
          _buildListTile(context, AppIcons.holidays, "Holidays",
              const EmployeeHolidayScreen(userType: UserType.employee)),
          _buildListTile(context, AppIcons.gallery, "Gallery",
              const EmployeeGalleryScreen()),
          _buildListTile(context, AppIcons.rules, "Rules & Regulations",
              const RulesRegulationScreen()),
          ListTile(
            leading: Image.asset(AppIcons.logout, height: 30, width: 30),
            title: Text("Log Out", style: boldBlack.copyWith(fontSize: 18)),
            onTap: () {
              SafeLogout.logout().then((value) {
                ProfileService.instance.clear();
                if (!context.mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                      (route) => false,
                );
              });
            },
          ),
          const RoleSwitch(),
        ],
      ),
    );
  }

  Widget _buildListTile(
      BuildContext context, String icon, String title, Widget page) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.blue),
      ),
      child: ListTile(
        leading: Image.asset(icon, height: 30, width: 30),
        title: Text(title, style: boldBlack.copyWith(fontSize: 18)),
        onTap: () {
          Navigator.pop(context);
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => page),
          );
        },
      ),
    );
  }
}