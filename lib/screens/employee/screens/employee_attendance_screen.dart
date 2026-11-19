import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:school_nx_pro/components/app_button.dart';
import 'package:school_nx_pro/components/app_dropdown.dart';
import 'package:school_nx_pro/models/course_model.dart';
import 'package:school_nx_pro/models/holiday_model.dart';
import 'package:school_nx_pro/models/medium_model.dart';
import 'package:school_nx_pro/models/section_model.dart';
import 'package:school_nx_pro/models/stream_model.dart';
import 'package:school_nx_pro/models/student_list_for_attendance_model.dart';
import 'package:school_nx_pro/models/sub_stream_model.dart';
import 'package:school_nx_pro/provider/employee_attendance_provider.dart';
import 'package:school_nx_pro/provider/holiday_provider.dart';
import 'package:school_nx_pro/screens/parent/parent_components/parent_appbar.dart';
import 'package:school_nx_pro/theme/app_colors.dart';
import 'package:school_nx_pro/utils/utils.dart';

int? selectedCourseId;
int? selectedSectionId;
int? selectedMediumId;
int? selectedStreamId;
int? selectedSubStreamId;

class EmployeeAttendanceScreen extends StatefulWidget {
  const EmployeeAttendanceScreen({super.key});

  @override
  State<EmployeeAttendanceScreen> createState() =>
      _EmployeeAttendanceScreenState();
}

class _EmployeeAttendanceScreenState extends State<EmployeeAttendanceScreen> {
  DateTime selectedDate = DateTime.now();
  late EmployeeAttendanceProvider provider;
  late HolidayProvider holidayProvider;

  bool loading = true;
  bool loadingHolidays = false;
  bool submitting = false;

  CourseModel? selectedCourseObject;
  SectionModel? selectedSectionObject;
  MediumModel? selectedMediumObject;
  StreamModel? selectedStreamObject;
  SubStreamModel? selectedSubStreamObject;

  // "yyyy-MM-dd" -> {studentId: isPresent}  (sirf memory me)
  Map<String, Map<int, bool>> dateBasedAttendance = {};

  // Server se aaya status: studentId -> true (Present) / false (Absent)
  // Jis student ka status null aaya, wo is map me nahi hoga (Not marked yet)
  Map<int, bool> serverStatus = {};

  List<HolidayModel> currentMonthHolidays = [];
  DateTime currentMonth = DateTime.now();

  @override
  void initState() {
    super.initState();
    selectedDate = DateTime.now();
    currentMonth = DateTime(selectedDate.year, selectedDate.month);

    // Purani selection reset
    selectedCourseId = null;
    selectedSectionId = null;
    selectedMediumId = null;
    selectedStreamId = null;
    selectedSubStreamId = null;

    initPref().then((_) {
      if (mounted) setState(() => loading = false);
    });
  }

  Future<void> initPref() async {
    provider = Provider.of<EmployeeAttendanceProvider>(context, listen: false);
    holidayProvider = Provider.of<HolidayProvider>(context, listen: false);

    provider.studentList = [];

    await provider.getCourse();
    await provider.getSection();
    await provider.getMedium();
    await provider.getStream();
    await provider.getSubStream();
    await _loadHolidays();
  }

  // ---------------- Holidays ----------------

  DateTime? _parseHolidayDate(String value) {
    try {
      return DateTime.parse(value);
    } catch (_) {}
    final parts = value.split('-');
    if (parts.length == 3 && parts[0].length <= 2) {
      try {
        return DateTime(
            int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
      } catch (_) {}
    }
    return null;
  }

  Future<void> _loadHolidays() async {
    if (mounted) setState(() => loadingHolidays = true);
    await holidayProvider.getHoliday();

    final year = currentMonth.year;
    final month = currentMonth.month;

    currentMonthHolidays = holidayProvider.getHolidayList.where((holiday) {
      final d = _parseHolidayDate(holiday.holidayOn);
      return d != null && d.year == year && d.month == month;
    }).toList();

    if (mounted) setState(() => loadingHolidays = false);
  }

  bool _isHoliday(DateTime day) {
    return currentMonthHolidays.any((holiday) {
      final d = _parseHolidayDate(holiday.holidayOn);
      return d != null &&
          d.year == day.year &&
          d.month == day.month &&
          d.day == day.day;
    });
  }

  // ---------------- Helpers ----------------

  String _formatDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
  String _formatDisplayDate(DateTime date) =>
      DateFormat('dd/MM/yyyy').format(date);

  bool _getStudentAttendanceStatus(int studentId) {
    return dateBasedAttendance[_formatDate(selectedDate)]?[studentId] ?? true;
  }

  void _setStudentAttendanceStatus(int studentId, bool isPresent) {
    final dateKey = _formatDate(selectedDate);
    dateBasedAttendance.putIfAbsent(dateKey, () => {});
    dateBasedAttendance[dateKey]![studentId] = isPresent;
  }

  // ---------------- Server status (source of truth) ----------------

  /// API ka `status` -> true / false / null
  /// "Present" -> true, "Absent" -> false, null / khali / kuch aur -> null
  bool? _parseStatus(String? raw) {
    final s = (raw ?? '').trim().toLowerCase();
    if (s == 'present') return true;
    if (s == 'absent') return false;
    return null;
  }

  /// getAttendanceApi se har student ke saath aaya `status` aaj ki date par
  /// apply hota hai. Null status wale student ko default Present hi rehta hai.
  void _applyServerStatus() {
    final todayKey = _formatDate(DateTime.now());
    serverStatus = {};

    for (final student in provider.studentList) {
      final parsed = _parseStatus(student.status);

      if (parsed == null) {
        // Pehli baar: attendance abhi mark nahi hui
        continue;
      }

      serverStatus[student.admissionId] = parsed;
      dateBasedAttendance
          .putIfAbsent(todayKey, () => {})[student.admissionId] = parsed;
    }
  }

  Future<void> _fetchStudents() async {
    await provider.getStudentListForAttendance(
      selectedCourseId ?? 0,
      selectedSectionId ?? 0,
      selectedMediumId ?? 0,
      selectedStreamId ?? 0,
      selectedSubStreamId ?? 0,
    );
    _applyServerStatus();
  }

  // ---------------- Stats ----------------

  Map<String, int> _calculateAttendanceStats(int studentId) {
    int presentDays = 0;
    int absentDays = 0;
    int sundays = 0;
    int holidays = 0;

    final year = currentMonth.year;
    final month = currentMonth.month;
    final totalDaysInMonth = DateTime(year, month + 1, 0).day;

    for (int i = 1; i <= totalDaysInMonth; i++) {
      final day = DateTime(year, month, i);

      if (day.weekday == DateTime.sunday) {
        sundays++;
        continue;
      }
      if (_isHoliday(day)) {
        holidays++;
        continue;
      }

      final isPresent =
          dateBasedAttendance[_formatDate(day)]?[studentId] ?? true;
      if (isPresent) {
        presentDays++;
      } else {
        absentDays++;
      }
    }

    return {
      'present': presentDays,
      'absent': absentDays,
      'total': totalDaysInMonth - sundays - holidays,
      'holidays': holidays,
    };
  }

  List<DateTime> _getAbsentDates(int studentId) {
    final List<DateTime> absentDates = [];
    final totalDaysInMonth =
        DateTime(currentMonth.year, currentMonth.month + 1, 0).day;

    for (int i = 1; i <= totalDaysInMonth; i++) {
      final day = DateTime(currentMonth.year, currentMonth.month, i);
      if (dateBasedAttendance[_formatDate(day)]?[studentId] == false) {
        absentDates.add(day);
      }
    }
    return absentDates;
  }

  // ---------------- Show ----------------

  Future<void> _onShowPressed() async {
    if (selectedCourseObject == null) {
      Utils.toastMessage("Please select Course");
    } else if (selectedSectionObject == null) {
      Utils.toastMessage("Please select Section");
    } else if (selectedMediumObject == null) {
      Utils.toastMessage("Please select Medium");
    } else if (selectedStreamObject == null) {
      Utils.toastMessage("Please select Stream");
    } else if (selectedSubStreamObject == null) {
      Utils.toastMessage("Please select Sub Stream");
    } else {
      setState(() => loading = true);
      try {
        // class badli to purana data hatao
        dateBasedAttendance = {};
        serverStatus = {};
        await _fetchStudents();
      } catch (e) {
        Utils.toastMessage("Something went wrong: $e");
      }
      if (mounted) setState(() => loading = false);
    }
  }

  // ---------------- Submit ----------------

  Future<void> _submitAttendance() async {
    if (submitting) return;

    if (provider.studentList.isEmpty) {
      Utils.toastMessage("Please load students first");
      return;
    }

    final dateKey = _formatDate(selectedDate);
    final isoDate = "${_formatDate(selectedDate)}T00:00:00.000Z";

    final List<Map<String, dynamic>> attendanceData =
    provider.studentList.map((student) {
      final isPresent =
          dateBasedAttendance[dateKey]?[student.admissionId] ?? true;
      return {
        "studentId": student.admissionId,
        "status": isPresent ? "Present" : "Absent",
        "dates": [isoDate],
      };
    }).toList();

    setState(() => submitting = true);

    final dynamic result = await provider.addStudentAttendance(
      studentId: attendanceData.map<int>((e) => e["studentId"] as int).toList(),
      studentAttendanceList: attendanceData,
      courseID: selectedCourseId ?? 0,
      sectionID: selectedSectionId ?? 0,
      mediumID: selectedMediumId ?? 0,
      streamID: selectedStreamId ?? 0,
      subStreamID: selectedSubStreamId ?? 0,
    );

    if (!mounted) return;

    if (result is Map) {
      final bool success = result['success'] == true;
      final String message = (result['message'] ?? '').toString();
      Utils.toastMessage(message.isNotEmpty
          ? message
          : (success
          ? "Attendance submitted successfully!"
          : "Failed to submit attendance"));
      // Success ke baad server se wapas sync (null -> Present/Absent ho jayega)
      if (success) await _fetchStudents();
    } else {
      await _fetchStudents();
    }

    if (mounted) setState(() => submitting = false);
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgColor,
      appBar: const ParentAppbar(title: "Attendance"),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Column(
            children: [
              _buildDateSection(),
              AppDropDown(
                labelText: "Select Course",
                value: selectedCourseObject != null
                    ? '${selectedCourseObject!.courseName} (${selectedCourseObject!.courseId})'
                    : null,
                items: provider.courseList
                    .map((c) => '${c.courseName} (${c.courseId})')
                    .toList(),
                onChanged: (String? newValue) {
                  if (newValue != null) {
                    setState(() {
                      selectedCourseObject =
                          provider.courseList.firstWhere(
                                (c) =>
                            '${c.courseName} (${c.courseId})' == newValue,
                            orElse: () => CourseModel(
                                courseId: -1, courseName: 'Unknown'),
                          );
                      selectedCourseId = selectedCourseObject?.courseId;
                    });
                  }
                },
              ),
              Row(
                children: [
                  Expanded(
                    child: AppDropDown(
                      labelText: "Select Section",
                      value: selectedSectionObject != null
                          ? '${selectedSectionObject!.sectionName} (${selectedSectionObject!.sectionId})'
                          : null,
                      items: provider.sectionList
                          .map((s) => '${s.sectionName} (${s.sectionId})')
                          .toList(),
                      onChanged: (String? newValue) {
                        if (newValue != null) {
                          setState(() {
                            selectedSectionObject =
                                provider.sectionList.firstWhere(
                                      (s) =>
                                  '${s.sectionName} (${s.sectionId})' ==
                                      newValue,
                                  orElse: () => SectionModel(
                                      sectionId: -1, sectionName: 'Unknown'),
                                );
                            selectedSectionId =
                                selectedSectionObject?.sectionId;
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: AppDropDown(
                      labelText: "Select Medium",
                      value: selectedMediumObject != null
                          ? '${selectedMediumObject!.mediumName} (${selectedMediumObject!.mediumId})'
                          : null,
                      items: provider.mediumList
                          .map((m) => '${m.mediumName} (${m.mediumId})')
                          .toList(),
                      onChanged: (String? newValue) {
                        if (newValue != null) {
                          setState(() {
                            selectedMediumObject =
                                provider.mediumList.firstWhere(
                                      (m) =>
                                  '${m.mediumName} (${m.mediumId})' ==
                                      newValue,
                                  orElse: () => MediumModel(
                                      mediumId: -1, mediumName: 'Unknown'),
                                );
                            selectedMediumId =
                                selectedMediumObject?.mediumId;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: AppDropDown(
                      labelText: "Select Stream",
                      value: selectedStreamObject != null
                          ? '${selectedStreamObject!.streamName} (${selectedStreamObject!.streamId})'
                          : null,
                      items: provider.streamList
                          .map((s) => '${s.streamName} (${s.streamId})')
                          .toList(),
                      onChanged: (String? newValue) {
                        if (newValue != null) {
                          setState(() {
                            selectedStreamObject =
                                provider.streamList.firstWhere(
                                      (s) =>
                                  '${s.streamName} (${s.streamId})' ==
                                      newValue,
                                  orElse: () => StreamModel(
                                      streamId: -1, streamName: 'Unknown'),
                                );
                            selectedStreamId =
                                selectedStreamObject?.streamId;
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: AppDropDown(
                      labelText: "Sub Stream",
                      value: selectedSubStreamObject != null
                          ? '${selectedSubStreamObject!.subStreamName} (${selectedSubStreamObject!.subStreamId})'
                          : null,
                      items: provider.subStreamList
                          .map((s) =>
                      '${s.subStreamName} (${s.subStreamId})')
                          .toList(),
                      onChanged: (String? newValue) {
                        if (newValue != null) {
                          setState(() {
                            selectedSubStreamObject =
                                provider.subStreamList.firstWhere(
                                      (s) =>
                                  '${s.subStreamName} (${s.subStreamId})' ==
                                      newValue,
                                  orElse: () => SubStreamModel(
                                      subStreamId: -1,
                                      subStreamName: 'Unknown'),
                                );
                            selectedSubStreamId =
                                selectedSubStreamObject?.subStreamId;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      buttonText: "Show",
                      style: TextStyle(
                          fontSize: 20.0, color: AppColors.whiteColor),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      onTap: _onShowPressed,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      buttonText: submitting ? "Submitting..." : "Submit",
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      style: TextStyle(
                          fontSize: 20.0, color: AppColors.whiteColor),
                      onTap: () async {
                        await _submitAttendance();
                      },
                    ),
                  ),
                ],
              ),
              _buildStudentList(),
            ]
                .map((e) => Padding(
              padding: const EdgeInsets.only(bottom: 15, top: 5),
              child: e,
            ))
                .toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildDateSection() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Select Date",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
              );
              if (picked == null) return;

              final monthChanged = picked.year != currentMonth.year ||
                  picked.month != currentMonth.month;

              setState(() {
                selectedDate = picked;
                currentMonth = DateTime(picked.year, picked.month);
              });

              if (monthChanged) await _loadHolidays();
            },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDisplayDate(selectedDate),
                    style: const TextStyle(fontSize: 16),
                  ),
                  const Icon(Icons.calendar_today),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildDateInfo("Date", _formatDisplayDate(selectedDate)),
              _buildDateInfo(
                  "Month", DateFormat('MMMM yyyy').format(currentMonth)),
              _buildDateInfo("Year", selectedDate.year.toString()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStudentList() {
    return Selector<EmployeeAttendanceProvider,
        List<StudentListForAttendanceModel>>(
      selector: (p0, p1) => p1.studentList,
      builder: (context, studentList, child) {
        if (studentList.isEmpty) {
          return const Center(child: Text("No Data!"));
        }
        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: studentList.length,
          separatorBuilder: (_, __) => const SizedBox(height: 5),
          itemBuilder: (context, index) {
            final student = studentList[index];
            final attendanceStatus =
            _getStudentAttendanceStatus(student.admissionId);
            final stats = _calculateAttendanceStats(student.admissionId);
            final absentDates = _getAbsentDates(student.admissionId);

            // Server status label
            final bool? saved = serverStatus[student.admissionId];
            final String savedText = saved == null
                ? "Not marked yet"
                : (saved ? "Saved: Present" : "Saved: Absent");
            final Color savedColor = saved == null
                ? Colors.grey
                : (saved ? Colors.green : Colors.red);

            return Card(
              margin: const EdgeInsets.symmetric(vertical: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => setState(() =>
                              _setStudentAttendanceStatus(
                                  student.admissionId, true)),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: attendanceStatus
                                  ? Colors.green
                                  : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.black),
                            ),
                            child: attendanceStatus
                                ? const Icon(Icons.check,
                                color: Colors.white, size: 20)
                                : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: () => setState(() =>
                              _setStudentAttendanceStatus(
                                  student.admissionId, false)),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: !attendanceStatus
                                  ? Colors.red
                                  : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.black),
                            ),
                            child: !attendanceStatus
                                ? const Icon(Icons.close,
                                color: Colors.white, size: 20)
                                : null,
                          ),
                        ),
                        const SizedBox(width: 15),
                        Text(
                          student.admissionId.toString(),
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                student.firstName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              Text(
                                student.fathersname,
                                style: TextStyle(color: Colors.grey[600]),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      savedText,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: savedColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatCard("Present", stats['present'].toString(),
                            Colors.green),
                        _buildStatCard(
                            "Absent", stats['absent'].toString(), Colors.red),
                        _buildStatCard(
                            "Total", stats['total'].toString(), Colors.blue),
                        _buildStatCard("Holidays", stats['holidays'].toString(),
                            Colors.orange),
                      ],
                    ),
                    if (absentDates.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Text(
                        "Absent Dates:",
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: absentDates.map((date) {
                          return Chip(
                            label: Text(
                              _formatDisplayDate(date),
                              style: const TextStyle(fontSize: 10),
                            ),
                            backgroundColor: Colors.red.shade100,
                            padding: EdgeInsets.zero,
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: attendanceStatus
                            ? Colors.green.shade50
                            : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            attendanceStatus
                                ? Icons.check_circle
                                : Icons.cancel,
                            color:
                            attendanceStatus ? Colors.green : Colors.red,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "Selected (${_formatDisplayDate(selectedDate)}): ${attendanceStatus ? "Present" : "Absent"}",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: attendanceStatus
                                  ? Colors.green.shade700
                                  : Colors.red.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDateInfo(String label, String value) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: TextStyle(fontSize: 10, color: Colors.grey[700])),
        ],
      ),
    );
  }
}