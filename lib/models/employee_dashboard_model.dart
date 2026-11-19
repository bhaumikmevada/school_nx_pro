class EmployeeDashboardModel {
  final String employeeName;
  final String institute;
  final int employeeTypeId;
  final int instituteId;
  final String year;
  final String finalYear;

  EmployeeDashboardModel({
    required this.employeeName,
    required this.institute,
    required this.employeeTypeId,
    required this.instituteId,
    required this.year,
    required this.finalYear,
  });

  factory EmployeeDashboardModel.fromJson(Map<String, dynamic> json) {
    return EmployeeDashboardModel(
      employeeName: (json['employeeName'] ?? '').toString(),
      institute: (json['institute'] ?? '').toString(),
      employeeTypeId:
      int.tryParse((json['employeeTypeId'] ?? 0).toString()) ?? 0,
      instituteId: int.tryParse((json['instituteId'] ?? 0).toString()) ?? 0,
      year: (json['Year'] ?? '').toString(),
      finalYear: (json['final_year'] ?? '').toString(),
    );
  }
}