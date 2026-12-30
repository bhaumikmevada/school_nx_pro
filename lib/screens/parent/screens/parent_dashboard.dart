import 'dart:convert';
import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:focus_detector/focus_detector.dart';
import 'package:http/http.dart' as http;
import 'package:payu_checkoutpro_flutter/PayUConstantKeys.dart';
import 'package:payu_checkoutpro_flutter/payu_checkoutpro_flutter.dart';
import 'package:provider/provider.dart';
import 'package:school_nx_pro/screens/parent/screens/parent_homework_screen.dart';
import 'package:school_nx_pro/screens/parent/screens/parent_old_receipts_screen.dart';
import 'package:school_nx_pro/screens/parent/screens/parent_result_screen.dart';
import 'package:school_nx_pro/utils/StringUtils.dart';
import 'package:school_nx_pro/utils/utils.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:school_nx_pro/components/app_button.dart';
import 'package:school_nx_pro/components/app_card.dart';
import 'package:school_nx_pro/components/app_textfield.dart';
import 'package:school_nx_pro/components/scaffold_message.dart';
import 'package:school_nx_pro/provider/parent_dashboard_provider.dart';
import 'package:school_nx_pro/provider/parent_homework_provider.dart';
import 'package:school_nx_pro/provider/school_circular_provider.dart';
import 'package:school_nx_pro/screens/parent/parent_components/parent_appbar.dart';
import 'package:school_nx_pro/screens/parent/parent_components/parent_drawer.dart';
import 'package:school_nx_pro/screens/parent/screens/parent_attendance_screen.dart';
import 'package:school_nx_pro/screens/common_screens/holidays_screen.dart';
import 'package:school_nx_pro/screens/common_screens/profile_screen.dart';
import 'package:school_nx_pro/screens/parent/screens/parent_gallery_screen.dart';
import 'package:school_nx_pro/theme/app_assets.dart';
import 'package:school_nx_pro/theme/app_colors.dart';
import 'package:school_nx_pro/theme/font_theme.dart';
import 'package:intl/intl.dart';
import 'package:school_nx_pro/utils/enum.dart';
import 'package:school_nx_pro/utils/extension.dart';
import 'package:school_nx_pro/utils/fee_receipt_generator.dart';
import 'package:school_nx_pro/utils/my_sharepreferences.dart';

import '../../../provider/auth_provider.dart';
import '../../../utils/ConstantUtils.dart';
import '../../../utils/CustomText.dart';
import '../../../utils/PreferenceUtils.dart';
import '../../../utils/safe_logout.dart';
import '../../auth/login_screen.dart';
import '../../auth/select_institute_screen.dart';
import '../../auth/select_student_screen.dart';
import '../../common_screens/profile_avatar.dart';
import '../../common_screens/profile_service.dart';
import '../../common_screens/rules_regulation_screen.dart';
import '../../common_screens/school_circular_screen.dart';

enum PaymentMethodOption { upi, card, netBanking }

extension PaymentMethodOptionX on PaymentMethodOption {
  String get displayName {
    switch (this) {
      case PaymentMethodOption.upi:
        return "UPI";
      case PaymentMethodOption.card:
        return "Credit/Debit Card";
      case PaymentMethodOption.netBanking:
        return "Net Banking";
    }
  }

  String get apiValue {
    switch (this) {
      case PaymentMethodOption.upi:
        return "UPI";
      case PaymentMethodOption.card:
        return "CARD";
      case PaymentMethodOption.netBanking:
        return "NET_BANKING";
    }
  }

  IconData get icon {
    switch (this) {
      case PaymentMethodOption.upi:
        return Icons.qr_code;
      case PaymentMethodOption.card:
        return Icons.credit_card;
      case PaymentMethodOption.netBanking:
        return Icons.account_balance;
    }
  }
}

class ParentDashboard extends StatefulWidget {
  final List<dynamic> children;
  final Map<String, dynamic> loginData;

  const ParentDashboard({super.key, required this.children, required this.loginData});

  @override
  State<ParentDashboard> createState() => _ParentDashboardState();
}

class _ParentDashboardState extends State<ParentDashboard>
    implements PayUCheckoutProProtocol {
  String studentId = '';

  ParentDashboardProvider parentDashboardProvider = ParentDashboardProvider();
  late HolidayProviders holidayProvider;
  late HomeworkProviders homeworkProvider;
  late SchoolCircularProvider schoolCircularProvider;

  bool loading = true;

  late PayUCheckoutProFlutter _payUCheckoutPro;

  String _paymentTxnId = '';
  bool _isStartingPayment = false;
  bool _isConfirming = false;

  int selectedIndex = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    parentDashboardProvider =
        Provider.of<ParentDashboardProvider>(context, listen: false);
    holidayProvider = Provider.of<HolidayProviders>(context, listen: false);
    homeworkProvider = Provider.of<HomeworkProviders>(context, listen: false);
    schoolCircularProvider =
        Provider.of<SchoolCircularProvider>(context, listen: false);

    _payUCheckoutPro = PayUCheckoutProFlutter(this);

    _initializeData();
  }

  // ---------------------------------------------------------------
  // DATA LOADING
  // ---------------------------------------------------------------

  Future<void> _initializeData() async {
    final id = await MySharedPreferences.instance.getStringValue('studentId') ??
        '';
    if (!mounted) return;
    studentId = id;

    ProfileService.instance.fetch();

    await _loadAll(id);
  }

  Future<void> _onStudentChanged(String newStudentId) async {
    if (!mounted) return;
    studentId = newStudentId;
    await _loadAll(newStudentId);
  }

  Future<void> _loadAll(String id) async {
    if (!mounted) return;
    setState(() => loading = true);

    try {
      holidayProvider.getHoliday(id);
      await Future.wait([
        parentDashboardProvider.getStudentDetails(),
        homeworkProvider.fetchHomework(id),
      ]);
    } catch (e, st) {
      log("Dashboard load error: $e", name: '_loadAll');
      log(st.toString(), name: '_loadAll stack');
      scaffoldMessage(message: "Unable to load data. Please try again.");
    }


    if (!mounted || id != studentId) return;
    setState(() => loading = false);
  }

  Future<void> refreshDashboard() => _loadAll(studentId);

  Map<String, dynamic>? _getMatchingChild() {
    for (final child in widget.children) {
      if (child is Map &&
          child["studentId"]?.toString() == studentId.toString()) {
        return Map<String, dynamic>.from(child);
      }
    }
    return null;
  }

  String formatDate(String dateStr) {
    final date = DateTime.tryParse(dateStr);
    if (date == null) return dateStr;
    return DateFormat('dd/MM/yyyy').format(date);
  }

  // ---------------------------------------------------------------
  // HELPERS (UI)
  // ---------------------------------------------------------------

  String _pick(String? api, dynamic fallback) {
    if (api != null && api.trim().isNotEmpty) return api.trim();
    return fallback?.toString() ?? 'N/A';
  }

  void _openProfile({bool closeDrawer = false}) {
    if (closeDrawer) Navigator.pop(context);
    final profile = ProfileService.instance.profile;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileScreen(
          userType: UserType.parent,
          name: _pick(profile?.displayName, widget.loginData['userName']),
          firstName: _pick(profile?.firstName, widget.loginData['firstName']),
          lastName: _pick(profile?.lastName, widget.loginData['lastName']),
          mobile: _pick(profile?.mobile, widget.loginData['mobileNo']),
          type: 'Parent',
        ),
      ),
    ).then((result) {
      ProfileService.instance.fetch();
      if (result != null && result is Map<String, dynamic>) {
        refreshDashboard();
      }
    });
  }

  String _studentName([ParentDashboardProvider? p]) {
    return _getMatchingChild()?["studentName"]?.toString() ?? "N/A";
  }

  // String _studentName(ParentDashboardProvider p) {
  //   final apiName = p.studentDetails?.profileData.name?.toString().trim();
  //   if (apiName != null && apiName.isNotEmpty) return apiName;
  //   return _getMatchingChild()?["studentName"]?.toString() ?? "N/A";
  // }

  String _financialYear() =>
      _getMatchingChild()?["yearOfAdmission"]?.toString() ?? "N/A";

  Widget _profileAvatar({double size = 60, VoidCallback? onTap}) {
    return Container(
      margin: const EdgeInsets.only(left: 20),
      height: size,
      width: size,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(100),
        // getProfile API ki image (null/error par default image)
        child: ProfileAvatar(size: size),
      ),
    );
  }

  Widget _studentInfo(ParentDashboardProvider p, Color color) {
    final formattedDate = DateFormat('dd-MMM-yyyy').format(DateTime.now());
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ListenableBuilder(
            listenable: ProfileService.instance,
            builder: (context, _) => CustomText.TextRegular(
              _pick(ProfileService.instance.profile?.displayName,
                  _studentName(p)),
              fontSize: 14.0,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              CustomText.TextMedium("Fin. Year : ", fontSize: 14.0, color: color),
              const SizedBox(width: 7),
              CustomText.TextMedium(_financialYear(), fontSize: 14.0, color: color),
            ],
          ),
          const SizedBox(height: 5),
          CustomText.TextMedium(
            "Date : $formattedDate",
            fontSize: 12.0,
            color: color,
          ),
        ],
      ),
    );
  }

  Widget _createDrawerItem({
    required String image,
    required String text,
    GestureTapCallback? onTap,
    required bool isSelected,
  }) {
    final selectedBgColor = isSelected ? AppColors.blue : Colors.transparent;
    final textColor = isSelected ? AppColors.whiteColor : AppColors.blackColor;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(color: selectedBgColor),
        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 8.0),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 13),
              child: Image.asset(
                image,
                height: 30,
                width: 30,
                color: isSelected ? AppColors.whiteColor : AppColors.blue,
              ),
            ),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(left: 20),
                child: CustomText.TextMedium(
                  text,
                  fontSize: 14.0,
                  color: textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerNavItem({
    required int index,
    required String image,
    required String text,
    required Widget Function() page,
  }) {
    return _createDrawerItem(
      image: image,
      text: text,
      isSelected: selectedIndex == index,
      onTap: () {
        setState(() {
          selectedIndex = index;
          PreferenceUtils.saveInt(PREF_DRAWER_INDEX, selectedIndex);
        });
        Navigator.pop(context);
        Navigator.push(context, MaterialPageRoute(builder: (_) => page()));
      },
    );
  }

  Widget _statCard({
    required String title,
    required Widget icon,
    required String value,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AttendanceScreen(
                userType: UserType.parent,
                studentId: studentId,
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: Colors.white,
            border: Border.all(color: AppColors.blue, width: 1),
            boxShadow: const [
              BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 3)),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Center(
                child: CustomText.TextMedium(title, textAlign: TextAlign.center),
              ),
              Divider(color: AppColors.colorDADADA),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  icon,
                  const SizedBox(width: 10.0),
                  CustomText.TextMedium(value, fontSize: 18.0),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuCard({
    required String image,
    required String label,
    required Widget Function() page,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => page()));
        },
        child: Container(
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: Colors.white,
            border: Border.all(color: AppColors.colorDADADA, width: 1),
            boxShadow: const [
              BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 3)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Image.asset(image, height: 30, width: 30, color: AppColors.blue),
              const SizedBox(height: 5),
              CustomText.TextMedium(
                label,
                fontSize: 14.0,
                color: AppColors.blackColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<List<dynamic>> _getChildren(AuthProvider authProvider) async {
    List<dynamic> children =
    authProvider.children.isNotEmpty ? authProvider.children : [];
    if (children.isEmpty) {
      final childrenString =
      await MySharedPreferences.instance.getStringValue('childrenList');
      if (childrenString != null) {
        try {
          children = json.decode(childrenString);
        } catch (e) {
          children = [];
        }
      }
    }
    return children;
  }

  Widget _roleSwitch() {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        if (!authProvider.hasParentRole || !authProvider.hasEmployeeRole) {
          return const SizedBox.shrink();
        }

        final isParent = authProvider.userType.toLowerCase() == 'parent';

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CustomText.TextMedium(
                employee,
                fontSize: 14.0,
                color: AppColors.blackColor,
              ),
              Switch(
                activeColor: AppColors.blue,
                value: isParent,
                onChanged: (value) async {
                  final success = await authProvider.switchRole(
                    context,
                    value ? 'parent' : 'employee',
                  );
                  if (!success || !context.mounted) return;

                  // Role badla: purana profile hatao, naye role ka profile lao
                  ProfileService.instance.clear();
                  ProfileService.instance.fetch();

                  final loginDataString = await MySharedPreferences.instance
                      .getStringValue('loginRequestData');
                  if (loginDataString == null) return;

                  try {
                    final loginData =
                    json.decode(loginDataString) as Map<String, dynamic>;
                    final children = await _getChildren(authProvider);
                    if (!context.mounted) return;

                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(
                        builder: (context) => value
                            ? SelectStudentScreen(
                          children: children,
                          loginData: loginData,
                        ) as Widget
                            : SelectInstituteScreen(
                          institutes: authProvider.instituteNames,
                          children: children,
                          loginData: loginData,
                        ),
                      ),
                          (route) => false,
                    );
                  } catch (e) {
                    log("Role switch error: $e", name: '_roleSwitch');
                  }
                },
              ),
              CustomText.TextMedium(
                parent,
                fontSize: 14.0,
                color: AppColors.blackColor,
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------
  // DRAWER
  // ---------------------------------------------------------------

  Widget _buildDrawer() {
    return Padding(
      key: _scaffoldKey,
      padding: EdgeInsets.zero,
      child: Drawer(
        backgroundColor: AppColors.whiteColor,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // Header - API se aaya selected student ka data
            Consumer<ParentDashboardProvider>(
              builder: (context, p, child) {
                return Container(
                  height: 180,
                  padding: const EdgeInsets.only(top: 20),
                  decoration: const BoxDecoration(
                    color: AppColors.blue,
                    borderRadius: BorderRadius.zero,
                  ),
                  child: Row(
                    children: [
                      _profileAvatar(
                        onTap: () => _openProfile(closeDrawer: true),
                      ),
                      const SizedBox(width: 16),
                      _studentInfo(p, Colors.white),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 10),

            _createDrawerItem(
              image: AppIcons.dashboard,
              text: menuDashboard,
              isSelected: selectedIndex == 0,
              onTap: () {
                setState(() {
                  selectedIndex = 0;
                  PreferenceUtils.saveInt(PREF_DRAWER_INDEX, selectedIndex);
                });
                Navigator.pop(context);
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ParentDashboard(
                      loginData: widget.loginData,
                      children: widget.children,
                    ),
                  ),
                      (route) => false,
                );
              },
            ),

            _drawerNavItem(
              index: 1,
              image: AppIcons.oldReceipt,
              text: menuOldReceipt,
              page: () {
                final child = _getMatchingChild();
                return ParentOldReceiptsScreen(
                  studentId: studentId,
                  studentName: _studentName(parentDashboardProvider),
                  studentPhone: child?["phone"]?.toString() ?? "N/A",
                  studentEmail: child?["email"]?.toString() ?? "N/A",
                  financialYear: _financialYear(),
                );
              },
            ),
            _drawerNavItem(
              index: 2,
              image: AppIcons.attendance,
              text: menuAttendance,
              page: () => AttendanceScreen(
                userType: UserType.parent,
                studentId: studentId,
              ),
            ),
            _drawerNavItem(
              index: 3,
              image: AppIcons.schoolCircular,
              text: menuEvent,
              page: () => EventScreen(userType: UserType.parent),
            ),
            _drawerNavItem(
              index: 4,
              image: AppIcons.holidays,
              text: menuHoliday,
              page: () => HolidaysScreen(
                userType: UserType.parent,
                studentId: studentId,
              ),
            ),
            _drawerNavItem(
              index: 5,
              image: AppIcons.gallery,
              text: menuGallery,
              page: () => ParentGalleryScreen(),
            ),
            _drawerNavItem(
              index: 6,
              image: AppIcons.homeWork,
              text: menuHomeWork,
              page: () => ParentHomeworkScreen(
                userType: UserType.parent,
                studentId: studentId,
              ),
            ),
            _drawerNavItem(
              index: 7,
              image: AppIcons.result,
              text: menuResult,
              page: () => ParentResultScreen(),
            ),
            _drawerNavItem(
              index: 8,
              image: AppIcons.rules,
              text: menuRules,
              page: () => RulesRegulationScreen(),
            ),

            _createDrawerItem(
              image: AppIcons.logout,
              text: menuLogout,
              isSelected: selectedIndex == 9,
              onTap: () {
                setState(() {
                  selectedIndex = 9;
                  PreferenceUtils.saveInt(PREF_DRAWER_INDEX, selectedIndex);
                });
                Navigator.pop(context);
                SafeLogout.logout().then((value) {
                  // Logout par purana profile data hatao
                  ProfileService.instance.clear();
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (context) => const LoginScreen()),
                        (route) => false,
                  );
                });
              },
            ),

            _roleSwitch(),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (PreferenceUtils.getInt(PREF_DRAWER_INDEX) == -1) {
      selectedIndex = 0;
    } else {
      selectedIndex = PreferenceUtils.getInt(PREF_DRAWER_INDEX);
    }

    return FocusDetector(
      onFocusGained: (){
        ProfileService.instance.fetch();
      },
      child: Scaffold(
        backgroundColor: AppColors.whiteColor,
        appBar: ParentAppbar(
          isDash: true,
          onStudentChanged: (String newStudentId) {
            log("onStudentChanged: $newStudentId");
            _onStudentChanged(newStudentId);
          },
        ),
        drawerEnableOpenDragGesture: false,
        drawer: _buildDrawer(),
        body: loading
            ? const Center(
          child: CircularProgressIndicator(color: AppColors.blue),
        )
            : SingleChildScrollView(
          child: Column(
            children: [
              // Student header
              Consumer<ParentDashboardProvider>(
                builder: (context, p, child) {
                  return Row(
                    children: [
                      _profileAvatar(onTap: _openProfile),
                      const SizedBox(width: 16),
                      _studentInfo(p, Colors.black),
                    ],
                  );
                },
              ),
              const SizedBox(height: 30),

              // Present / Absent (API: attendanceData.monthlySummary)
              Consumer<ParentDashboardProvider>(
                builder: (context, p, child) {
                  final summary = p.studentDetails?.attendanceData?.monthlySummary;
                  final present = summary?.present?.toString() ?? "0";
                  final absent = summary?.absent?.toString() ?? "0";

                  return Container(
                    height: MediaQuery.of(context).size.height / 5.3,
                    width: double.maxFinite,
                    margin: const EdgeInsets.only(left: 20, right: 20),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 25),
                      child: Row(
                        children: [
                          _statCard(
                            title: "Present Days\n(This Month)",
                            icon: const Icon(
                              Icons.check_circle,
                              color: Colors.green,
                            ),
                            value: present,
                          ),
                          const SizedBox(width: 10.0),
                          _statCard(
                            title: "Absent Days\n(This Month)",
                            icon: Container(
                              height: 20,
                              width: 20,
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.close_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                            value: absent,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              Container(
                transform: Matrix4.translationValues(0.0, -25.0, 0.0),
                width: double.maxFinite,
                decoration: const BoxDecoration(
                  color: AppColors.whiteColor,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(0),
                    topRight: Radius.circular(20),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: CustomText.TextMedium("Fee Details", fontSize: 18.0),
                      ),
                      const SizedBox(height: 10),
                      dueFeesCard(context, parentDashboardProvider),
                      const SizedBox(height: 20),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          "Home Work",
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildHomeworkCard(),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          _menuCard(
                            image: AppIcons.holidays,
                            label: menuHoliday,
                            page: () => HolidaysScreen(
                              userType: UserType.parent,
                              studentId: studentId,
                            ),
                          ),
                          const SizedBox(width: 20),
                          _menuCard(
                            image: AppIcons.schoolCircular,
                            label: menuEvent,
                            page: () => EventScreen(userType: UserType.parent),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          _menuCard(
                            image: AppIcons.gallery,
                            label: menuGallery,
                            page: () => ParentGalleryScreen(),
                          ),
                          const SizedBox(width: 20),
                          _menuCard(
                            image: AppIcons.result,
                            label: menuResult,
                            page: () => ParentResultScreen(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeworkCard() {
    return Consumer<HomeworkProviders>(
      builder: (context, homeworkProviders, child) {
        final hw = homeworkProviders.homework;
        if (hw == null) {
          if (homeworkProviders.isLoading &&
              homeworkProviders.homeworkList.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          return const Center(child: Text("No homework found"));
        }

        return Container(
          height: 120,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: Colors.white,
            boxShadow: const [
              BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 3)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                decoration: const BoxDecoration(
                  color: AppColors.blue,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(7),
                    topRight: Radius.circular(7),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CustomText.TextSemiBold(
                      hw.subjectName,
                      fontSize: 14.0,
                      color: AppColors.whiteColor,
                    ),
                    CustomText.TextSemiBold(
                      formatDate(hw.homeWorkDate),
                      fontSize: 14.0,
                      color: AppColors.whiteColor,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: _rowItem("Title", hw.homeWorkName),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: _rowItem("Due On", formatDate(hw.homeWorkDueOnDate)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _rowItem(String title, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Expanded(flex: 2, child: CustomText.TextSemiBold("$title :")),
          Expanded(flex: 4, child: CustomText.TextRegular(value ?? "-")),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // FEES CARD + PAYMENT POPUP
  // ---------------------------------------------------------------

  Card dueFeesCard(BuildContext context, ParentDashboardProvider provider) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.blue),
      ),
      child: Consumer<ParentDashboardProvider>(
        builder: (context, student, child) {
          final remaining = student.studentDetails?.feeData.remainingAmount;
          final remainingText = remaining?.toString() ?? "0";

          return Container(
            height: MediaQuery.of(context).size.height / 9.5,
            width: double.maxFinite,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.all(Radius.circular(10)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Text(_pick(ProfileService.instance.profile?.displayName,
                        _studentName(student)), style: boldBlack,),
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CustomText.TextMedium("Net Due"),
                      CustomText.TextMedium("₹ $remainingText"),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    showFeesPaymentPopup(context, provider, remainingText);
                  },
                  child: Container(
                    height: 50,
                    margin: const EdgeInsets.only(right: 10),
                    width: MediaQuery.of(context).size.width / 4.3,
                    decoration: const BoxDecoration(
                      color: AppColors.textHintColor,
                      borderRadius: BorderRadius.all(Radius.circular(25)),
                    ),
                    child: Center(
                      child: CustomText.TextMedium(
                        "Pay",
                        fontSize: 15.0,
                        color: AppColors.whiteColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void showFeesPaymentPopup(
      BuildContext context,
      ParentDashboardProvider provider,
      String totalDue,
      ) {
    final rootContext = context;
    DateTime? selectedDate = DateTime.now();
    final TextEditingController dateController = TextEditingController();
    final TextEditingController amountController = TextEditingController();

    dateController.text = selectedDate.toDDMMYYYY();

    showDialog(
      context: rootContext,
      builder: (BuildContext dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          child: StatefulBuilder(
            builder: (context, setState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(15, 10, 5, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Fees Payment', style: boldBlack),
                        IconButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const Icon(
                            Icons.close,
                            color: Colors.black54,
                            size: 30,
                          ),
                        ),
                      ],
                    ),
                  ),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: "Total Due : ",
                          style: boldBlack.copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        TextSpan(
                          text: totalDue,
                          style: normalBlack.copyWith(fontSize: 18),
                        ),
                      ],
                    ),
                  ),
                  AppTextField(
                    labelText: 'Online Pay Amount',
                    controller: amountController,
                    keyBoardType: TextInputType.number,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          buttonText: "Cancel",
                          backgroundColor: Colors.black54,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          onTap: () => Navigator.pop(dialogContext),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: AppButton(
                          buttonText: "Pay",
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          onTap: () {
                            final enteredAmount = amountController.text.trim();
                            final parsedAmount = double.tryParse(enteredAmount);

                            if (enteredAmount.isEmpty) {
                              scaffoldMessage(message: "Please enter amount");
                              return;
                            }

                            if (parsedAmount == null || parsedAmount <= 0) {
                              scaffoldMessage(
                                message: "Please enter a valid amount",
                              );
                              return;
                            }

                            Navigator.of(dialogContext).pop();

                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              _processPayment(
                                rootContext,
                                provider,
                                enteredAmount,
                              );
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ]
                    .map(
                      (e) => Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 25),
                    child: e,
                  ),
                )
                    .toList(),
              );
            },
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------
  // PAYMENT (PayU)
  // ---------------------------------------------------------------

  Future<Map<String, String>> _authHeaders() async {
    final token =
        await MySharedPreferences.instance.getStringValue("token") ?? "";
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
      'X-Student-Id': studentId,
    };
  }

  Map<String, dynamic>? _decodeJson(String body) {
    try {
      final start = body.indexOf('{');
      final d = jsonDecode(start >= 0 ? body.substring(start) : body);
      return d is Map<String, dynamic> ? d : null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _createOrder(
      double amount, {
        String studentName = '',
        String email = '',
        String phone = '',
      }) async {
    const fallback = 'Unable to start payment. Please try again.';
    try {
      final res = await http
          .post(
        Uri.parse(payUCreateOrderApiUrl),
        headers: await _authHeaders(),
        body: jsonEncode({
          'amount': amount.toStringAsFixed(2),
          'studentId': studentId,
          'studentName': studentName,
          'email': email,
          'phone': phone,
        }),
      )
          .timeout(const Duration(seconds: 20));

      debugPrint("create_order res : ${res.statusCode} - ${res.body}");
      final data = _decodeJson(res.body);

      if ((res.statusCode == 200 || res.statusCode == 201) &&
          data != null &&
          data['success'] == true &&
          data['sdk'] is Map &&
          (data['txnId']?.toString().isNotEmpty ?? false)) {
        return {
          'ok': true,
          'txnId': data['txnId'].toString(),
          'sdk': Map<String, dynamic>.from(data['sdk'] as Map),
        };
      }
      return {'ok': false, 'message': data?['message']?.toString() ?? fallback};
    } catch (e, stackTrace) {
      log("createOrder error: $e", name: '_createOrder');
      log(stackTrace.toString(), name: '_createOrder stack');
      return {'ok': false, 'message': fallback};
    }
  }

  Future<Map<String, dynamic>?> _confirmPayment(String txnId) async {
    try {
      final res = await http
          .post(
        Uri.parse(payUConfirmApiUrl),
        headers: await _authHeaders(),
        body: jsonEncode({'txnId': txnId}),
      )
          .timeout(const Duration(seconds: 30));

      debugPrint("confirm res : ${res.statusCode} ${res.body}");
      if (res.statusCode != 200) return null;

      final data = _decodeJson(res.body);
      if (data == null || data['success'] != true) return null;
      return {
        'status': data['status']?.toString() ?? 'unknown',
        'feeRecorded': data['feeRecorded'] == true,
        'verified': data['verified'] == true,
      };
    } catch (e, stackTrace) {
      log("confirmPayment error: $e", name: '_confirmPayment');
      log(stackTrace.toString(), name: '_confirmPayment stack');
      return null;
    }
  }

  Future<void> _confirmAndRefresh({
    bool retry = true,
    String fallbackMessage = "Payment status is being verified.",
  }) async {
    final txnId = _paymentTxnId;
    if (txnId.isEmpty || _isConfirming) return;
    _isConfirming = true;

    try {
      Map<String, dynamic>? result;
      final attempts = retry ? 4 : 1;
      for (var i = 0; i < attempts; i++) {
        result = await _confirmPayment(txnId);
        final st = result?['status'];
        final done = result != null &&
            result['verified'] == true &&
            (st == 'success' || st == 'failed' || st == 'flagged');
        if (done) break;
        if (i < attempts - 1) await Future.delayed(const Duration(seconds: 4));
      }

      final status = result?['status'];
      if (status == 'success') {
        scaffoldMessage(message: "Payment Successful");
      } else if (status == 'failed') {
        scaffoldMessage(message: "Payment Failed");
      } else if (status == 'flagged') {
        scaffoldMessage(
          message:
          "Payment received but under review. Please contact the school office.",
        );
      } else {
        scaffoldMessage(message: fallbackMessage);
      }

      await parentDashboardProvider.getStudentDetails();
      if (mounted) setState(() {});
    } catch (e, stackTrace) {
      log("confirmAndRefresh error: $e", name: '_confirmAndRefresh');
      log(stackTrace.toString(), name: '_confirmAndRefresh stack');
    } finally {
      _isConfirming = false;
      _paymentTxnId = '';
    }
  }

  Future<void> _processPayment(
      BuildContext context,
      ParentDashboardProvider provider,
      String amount,
      ) async {
    if (_isStartingPayment) return;

    final parsedAmount = double.tryParse(amount) ?? 0;
    if (parsedAmount <= 0) {
      scaffoldMessage(message: "Please enter a valid amount");
      return;
    }

    _isStartingPayment = true;

    try {
      final child = _getMatchingChild();
      final order = await _createOrder(
        parsedAmount,
        studentName: _studentName(provider) == "N/A"
            ? ''
            : _studentName(provider),
        email: child?["email"]?.toString() ?? '',
        phone: child?["phone"]?.toString() ?? '',
      );
      if (order['ok'] != true) {
        scaffoldMessage(message: order['message'].toString());
        return;
      }

      final Map<String, dynamic> sdk = order['sdk'] as Map<String, dynamic>;
      _paymentTxnId = order['txnId'].toString();
      _isConfirming = false;

      final Map<String, dynamic> payUPaymentParams = {
        PayUPaymentParamKey.key: sdk['key'],
        PayUPaymentParamKey.amount: sdk['amount'],
        PayUPaymentParamKey.productInfo: sdk['productinfo'],
        PayUPaymentParamKey.firstName: sdk['firstname'],
        PayUPaymentParamKey.email: sdk['email'],
        PayUPaymentParamKey.phone: sdk['phone'],
        PayUPaymentParamKey.transactionId: sdk['txnid'],
        PayUPaymentParamKey.environment: sdk['environment'], // "1" = test, "0" = live
        PayUPaymentParamKey.android_surl: sdk['surl'],
        PayUPaymentParamKey.android_furl: sdk['furl'],
        PayUPaymentParamKey.ios_surl: sdk['surl'],
        PayUPaymentParamKey.ios_furl: sdk['furl'],
        PayUPaymentParamKey.userCredential:
        "${sdk['key']}:${studentId.isNotEmpty ? studentId : 'guest'}",
      };

      final Map<String, dynamic> payUCheckoutProConfig = {
        PayUCheckoutProConfigKeys.merchantName: "School Fees",
        PayUCheckoutProConfigKeys.merchantLogo: "",
        PayUCheckoutProConfigKeys.primaryColor: "#512DA8",
        PayUCheckoutProConfigKeys.showExitConfirmationOnCheckoutScreen: true,
        PayUCheckoutProConfigKeys.showExitConfirmationOnPaymentScreen: true,
      };

      _payUCheckoutPro.openCheckoutScreen(
        payUPaymentParams: payUPaymentParams,
        payUCheckoutProConfig: payUCheckoutProConfig,
      );
    } catch (e, stackTrace) {
      log("PayU checkout open failed: $e", name: '_processPayment');
      log(stackTrace.toString(), name: '_processPayment stack');
      scaffoldMessage(message: "Unable to start payment. Please try again.");
    } finally {
      _isStartingPayment = false;
    }
  }

  // -----------------------------------------------------------------
  // PayUCheckoutProProtocol callbacks
  // -----------------------------------------------------------------
  @override
  void generateHash(Map response) async {
    final hashName = response['hashName'];
    try {
      final res = await http
          .post(
        Uri.parse(payUHashGenerationApiUrl),
        headers: await _authHeaders(),
        body: jsonEncode({
          'hashName': hashName,
          'hashString': response['hashString'],
          'hashType': response['hashType'],
          'postSalt': response['postSalt'],
        }),
      )
          .timeout(const Duration(seconds: 20));

      debugPrint("hash res : ${res.statusCode} ($hashName)");

      String generatedHash = '';
      if (res.statusCode == 200) {
        final data = _decodeJson(res.body);
        generatedHash = data?['hash']?.toString() ?? '';
      } else {
        log("Hash API failed: ${res.statusCode} ${res.body}",
            name: 'generateHash');
      }

      if (generatedHash.isEmpty) {
        log("Empty hash for $hashName", name: 'generateHash');
        if (hashName == 'payment') {
          scaffoldMessage(
              message: "Payment could not be initiated. Please try again.");
        }
        return;
      }

      final Map<String, String> hashResponse = {hashName: generatedHash};
      _payUCheckoutPro.hashGenerated(hash: hashResponse);
    } catch (e, stackTrace) {
      log("generateHash error: $e", name: 'generateHash');
      log(stackTrace.toString(), name: 'generateHash stack');
      if (hashName == 'payment') {
        scaffoldMessage(
            message: "Payment could not be initiated. Please try again.");
      }
    }
  }

  @override
  void onPaymentSuccess(dynamic response) {
    debugPrint("onPaymentSuccess");
    _confirmAndRefresh(
      retry: true,
      fallbackMessage: "Payment is being verified. Fees will update shortly.",
    );
  }

  @override
  void onPaymentFailure(dynamic response) {
    log("PayU Failure: $response", name: 'onPaymentFailure');
    _confirmAndRefresh(retry: false, fallbackMessage: "Payment Failed");
  }

  @override
  void onPaymentCancel(Map? response) {
    log("PayU Cancelled: $response", name: 'onPaymentCancel');
    _confirmAndRefresh(retry: false, fallbackMessage: "Payment cancelled");
  }

  @override
  void onError(Map? response) {
    log("PayU Error: $response", name: 'onError');
    _confirmAndRefresh(
        retry: false, fallbackMessage: "Something went wrong. Please try again.");
  }

  @override
  void onApiError(Map? response) {
    log("PayU API Error: $response", name: 'onApiError');
    scaffoldMessage(message: "Payment API error. Please try again.");
  }

  @override
  void onCheckoutProInitializeFailure(Map? response) {
    log("PayU init failure: $response", name: 'onCheckoutProInitializeFailure');
    scaffoldMessage(message: "Unable to start payment. Please try again.");
  }
}