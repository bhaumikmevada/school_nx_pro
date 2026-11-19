import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:school_nx_pro/provider/auth_provider.dart';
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

import '../../../components/scaffold_message.dart';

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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
      ),
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          SizedBox(
            height: MediaQuery.of(context).size.height / 4.2,
            child: DrawerHeader(
              decoration: const BoxDecoration(color: AppColors.blue),
              child: Consumer<EmployeeDashboardProvider>(
                builder: (context, dash, _) {
                  final info = dash.info;

                  return SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    child: dash.isLoading && info == null
                        ? const SizedBox(
                      height: 100,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Colors.white,
                        ),
                      ),
                    )
                        : Column(
                      children: [
                        // School Name
                        CustomText.TextSemiBold(
                          info?.institute ?? '',
                          color: AppColors.whiteColor,
                          fontSize: 16.0,
                        ),
                        const SizedBox(height: 4),
                        // Academic Year
                        CustomText.TextMedium(
                          info != null ? '[${info.year}]' : '',
                          color: AppColors.whiteColor,
                        ),
                        const SizedBox(height: 15),
                        // Today's Date
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              "Today’s Date : ",
                              style: normalWhite.copyWith(
                                  fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: CustomText.TextMedium(
                                formattedDate,
                                color: AppColors.whiteColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        // Fin. Year
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            CustomText.TextMedium(
                              "Fin. Year : ",
                              color: Colors.white,
                              fontSize: 14.0,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: CustomText.TextMedium(
                                info?.finalYear ?? '',
                                color: Colors.white,
                                fontSize: 12.0,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          SizedBox(
            height: MediaQuery.of(context).size.height / 1.4,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _buildListTile(
                    context,
                    icon: AppIcons.attendance,
                    title: "Attendance",
                    page: const EmployeeAttendanceScreen(),
                  ),
                  _buildListTile(
                    context,
                    icon: AppIcons.homeWork,
                    title: "Home Work",
                    page: HomeworkScreen(userType: UserType.employee),
                  ),
                  _buildListTile(
                    context,
                    icon: AppIcons.schoolCircular,
                    title: "Events",
                    page: const EmployeeEventScreen(userType: UserType.employee),
                  ),
                  _buildListTile(
                    context,
                    icon: AppIcons.holidays,
                    title: "Holidays",
                    page:
                    const EmployeeHolidayScreen(userType: UserType.employee),
                  ),
                  _buildListTile(
                    context,
                    icon: AppIcons.gallery,
                    title: "Gallery",
                    page: const EmployeeGalleryScreen(),
                  ),
                  _buildListTile(
                    context,
                    icon: AppIcons.rules,
                    title: "Rules & Regulations",
                    page: const RulesRegulationScreen(),
                  ),
                  Column(
                    children: [
                      GestureDetector(
                        onTap: () {
                          SafeLogout.logout().then((value) {
                            Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const LoginScreen(),
                              ),
                                  (route) => false,
                            );
                          });
                        },
                        child: ListTile(
                          leading: SizedBox(
                            height: 30,
                            width: 30,
                            child: Image.asset(AppIcons.logout),
                          ),
                          title: Text(
                            "Log Out",
                            style: boldBlack.copyWith(fontSize: 18),
                          ),
                        ),
                      ),
                      Consumer<AuthProvider>(
                        builder: (context, authProvider, child) {
                          if (!authProvider.hasParentRole ||
                              !authProvider.hasEmployeeRole) {
                            return const SizedBox.shrink();
                          }

                          final isParent =
                              authProvider.userType.toLowerCase() == 'parent';

                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 15),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("Employee",
                                    style: boldBlack.copyWith(fontSize: 18)),
                                Switch(
                                  activeColor: AppColors.blue,
                                  value: isParent,
                                  onChanged: (value) async {
                                    final targetRole =
                                    value ? 'parent' : 'employee';
                                    final success = await authProvider
                                        .switchRole(context, targetRole);
                                    if (!success && context.mounted) {
                                      scaffoldMessage(
                                          message: "Unable to switch role");
                                    }
                                  },
                                ),
                                Text("Parent",
                                    style: boldBlack.copyWith(fontSize: 18)),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListTile(
      BuildContext context, {
        required String icon,
        required String title,
        required Widget page,
      }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 6),
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.blue),
        ),
        child: ListTile(
          leading: SizedBox(
            height: 30,
            width: 30,
            child: Image.asset(icon, cacheWidth: 30, cacheHeight: 30),
          ),
          title: Text(title, style: boldBlack.copyWith(fontSize: 18)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 15),
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => page),
            );
          },
        ),
      ),
    );
  }
}