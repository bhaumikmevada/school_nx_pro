import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:school_nx_pro/screens/auth/login_screen.dart';
import 'package:school_nx_pro/screens/parent/screens/parent_attendance_screen.dart';
import 'package:school_nx_pro/screens/parent/screens/parent_gallery_screen.dart';
import 'package:school_nx_pro/screens/common_screens/holidays_screen.dart';
import 'package:school_nx_pro/screens/parent/screens/parent_old_receipts_screen.dart';
import 'package:school_nx_pro/screens/parent/screens/parent_result_screen.dart';
import 'package:school_nx_pro/screens/common_screens/rules_regulation_screen.dart';
import 'package:school_nx_pro/screens/common_screens/school_circular_screen.dart';
import 'package:school_nx_pro/theme/app_assets.dart';
import 'package:school_nx_pro/theme/app_colors.dart';
import 'package:school_nx_pro/theme/font_theme.dart';
import 'package:school_nx_pro/utils/enum.dart';
import 'package:school_nx_pro/utils/safe_logout.dart';
import '../../../repository/role_switch.dart';
import '../../common_screens/profile_service.dart';
import '../screens/parent_homework_screen.dart';

class ParentDrawer extends StatelessWidget {
  final String studentId;
  final List<dynamic> children;

  const ParentDrawer({super.key, required this.studentId, required this.children});

  Map<String, dynamic>? _matchingChild() {
    for (final child in children) {
      if (child is Map && child["studentId"]?.toString() == studentId) {
        return Map<String, dynamic>.from(child);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final child = _matchingChild();
    final studentName = child?["studentName"]?.toString() ?? "N/A";
    final financialYear = child?["yearOfAdmission"]?.toString() ?? "N/A";
    final formattedDate = DateFormat('dd-MMM-yyyy').format(DateTime.now());

    return Drawer(
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          DrawerHeader(
            decoration: const BoxDecoration(color: AppColors.blue),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListenableBuilder(
                    listenable: ProfileService.instance,
                    builder: (context, _) {
                      final api =
                          ProfileService.instance.profile?.displayName ?? '';
                      return Text(
                        "${api.isNotEmpty ? api : studentName} [$financialYear]",
                        style: boldWhite,
                      );
                    },
                  ),
                  const SizedBox(height: 15),
                  Text("Today's Date : $formattedDate", style: normalWhite),
                  const SizedBox(height: 10),
                  Text("Fin. Year : $financialYear", style: normalWhite),
                ],
              ),
            ),
          ),
          _buildListTile(
            context,
            AppIcons.oldReceipt,
            "Old Receipts",
            ParentOldReceiptsScreen(
              studentId: studentId,
              studentName: studentName,
              studentPhone: child?["phone"]?.toString() ?? "N/A",
              studentEmail: child?["email"]?.toString() ?? "N/A",
              financialYear: financialYear,
            ),
          ),
          _buildListTile(
            context,
            AppIcons.attendance,
            "Attendance",
            AttendanceScreen(userType: UserType.parent, studentId: studentId),
          ),
          _buildListTile(
            context,
            AppIcons.schoolCircular,
            "Events",
            const EventScreen(userType: UserType.parent),
          ),
          _buildListTile(
            context,
            AppIcons.holidays,
            "Holidays",
            HolidaysScreen(userType: UserType.parent, studentId: studentId),
          ),
          _buildListTile(
            context,
            AppIcons.gallery,
            "Gallery",
            const ParentGalleryScreen(),
          ),
          _buildListTile(
            context,
            AppIcons.homeWork,
            "Home Work",
            ParentHomeworkScreen(
                userType: UserType.parent, studentId: studentId),
          ),
          _buildListTile(
            context,
            AppIcons.result,
            "Result",
            const ParentResultScreen(),
          ),
          _buildListTile(
            context,
            AppIcons.rules,
            "Rules & Regulations",
            const RulesRegulationScreen(),
          ),
          const SizedBox(height: 25),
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
          const SizedBox(height: 30),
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