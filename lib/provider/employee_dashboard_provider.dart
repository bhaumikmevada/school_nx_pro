
import 'dart:math';
import 'package:flutter/cupertino.dart';
import '../models/employee_dashboard_model.dart';
import '../utils/my_sharepreferences.dart';
import 'dart:convert';
import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:school_nx_pro/models/employee_dashboard_model.dart';
import 'package:school_nx_pro/utils/api_urls.dart';
import 'package:school_nx_pro/utils/http_client_manager.dart';
import 'package:school_nx_pro/utils/my_sharepreferences.dart';

class EmployeeDashboardProvider extends ChangeNotifier{

  EmployeeDashboardModel? info;
  bool isLoading = false;
  String? error;

  void clearDashboardData() {
    info = null;
    isLoading = false;
    notifyListeners();
  }

  Future<void> getEmployeeDashboard({String? instituteId}) async{

    isLoading = true;
    error = null;
    notifyListeners();

    try{

      final prefs = MySharedPreferences.instance;
      final id = (instituteId != null && instituteId.isNotEmpty)
          ? instituteId
          : (await prefs.getStringValue('instituteId')) ?? '';

      final token = (await prefs.getStringValue('token')) ?? '';

      if (id.isEmpty) {
        error = 'Institute ID not found';
        isLoading = false;
        notifyListeners();
        return;
      }

      final url = Uri.parse("${ApiUrls.baseUrl}dashboard/my?instituteId=$id");
      debugPrint("Dashboard API: $url");

      final http.Response response =
      await HttpClientManager.instance.getClient().get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      debugPrint("Dashboard response: ${response.statusCode} ${response.body}");

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);

        if (body['success'] == true) {
          final instituteJson =
          Map<String, dynamic>.from(body['data']['institute']);
          info = EmployeeDashboardModel.fromJson(instituteJson);

          await prefs.setStringValue('instituteId', info!.instituteId.toString());
          await prefs.setStringValue('selectedInstitute', info!.institute);
          await prefs.setStringValue('employeeName', info!.employeeName);
          await prefs.setStringValue('academicYear', info!.year);
          await prefs.setStringValue('financialYear', info!.finalYear);
          await prefs.setStringValue(
              'employeeTypeId', info!.employeeTypeId.toString());
          debugPrint("Dashboard Provider employeeName : ${info!.employeeName}");
        } else {
          error = body['message']?.toString() ?? 'Something went wrong';
        }
      } else {
        error = 'Server error: ${response.statusCode}';
      }

    }catch(e){
      debugPrint("Dashboard API error: $e");
      error = e.toString();
    }
    isLoading = false;
    notifyListeners();
  }

}