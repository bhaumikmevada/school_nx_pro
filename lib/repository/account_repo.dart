import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:school_nx_pro/utils/api_urls.dart';
import 'package:school_nx_pro/utils/my_sharepreferences.dart';

class AccountRepository {

  Future<Map<String, dynamic>> switchAccount(String userType) async {
    final token = await MySharedPreferences.instance.getStringValue('token');

    final response = await http
        .post(
          Uri.parse("${ApiUrls.baseUrl}${ApiUrls.switchUrl}"),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'userType': userType}),
        )
        .timeout(const Duration(seconds: 30));

    final body = Map<String, dynamic>.from(jsonDecode(response.body));
      debugPrint("switch response : ${body.toString()}");
    if (response.statusCode != 200) body['success'] = false;
    return body;
  }
}
