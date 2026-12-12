import 'dart:convert';
import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:payu_checkoutpro_flutter/PayUConstantKeys.dart';
import 'package:payu_checkoutpro_flutter/payu_checkoutpro_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:school_nx_pro/utils/ConstantUtils.dart';
import '../../../utils/api_urls.dart';
import '../../../utils/my_sharepreferences.dart';

class ParentOldReceiptsScreen extends StatefulWidget {
  final String studentId;
  final String studentName;
  final String studentPhone;
  final String studentEmail;
  final String financialYear;

  const ParentOldReceiptsScreen({
    super.key,
    required this.studentId,
    required this.studentName,
    required this.studentPhone,
    required this.studentEmail,
    required this.financialYear,
  });

  @override
  State<ParentOldReceiptsScreen> createState() =>
      _ParentOldReceiptsScreenState();
}

class _ParentOldReceiptsScreenState extends State<ParentOldReceiptsScreen>
    implements PayUCheckoutProProtocol {
  bool loading = true;
  Map<String, dynamic>? data;
  final TextEditingController payAmountController = TextEditingController();
  late final String _sessionYear;
  List<Map<String, dynamic>> receipts = [];

  // PayU CheckoutPro SDK instance
  late PayUCheckoutProFlutter _payUCheckoutPro;

  // Current payment tracking (same as dashboard)
  double _paymentAmount = 0;
  String _paymentTxnId = '';
  bool _isStartingPayment = false;
  bool _isConfirming = false;

  @override
  void initState() {
    super.initState();
    _sessionYear = _deriveSessionYear();
    _payUCheckoutPro = PayUCheckoutProFlutter(this);
    fetchFeeData();
  }

  @override
  void dispose() {
    payAmountController.dispose();
    super.dispose();
  }

  String _deriveSessionYear() {
    final now = DateTime.now();
    final startYear = now.month >= 4 ? now.year : now.year - 1;
    final endYear = startYear + 1;
    return "$startYear-$endYear";
  }

  Future<void> fetchFeeData() async {
    if (mounted) {
      setState(() => loading = true);
    }

    const probeAmount = "1";

    final uri = Uri.parse(
      "${ApiUrls.baseUrl}fees/my?studentId=${widget.studentId}&"
          "sessionYear=${widget.financialYear}&paymentAmount=$probeAmount&subAmount=$probeAmount",
    );

    debugPrint("fees/my url : $uri");

    try {
      final token =
          await MySharedPreferences.instance.getStringValue("token") ?? "";

      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );

      debugPrint("fees/my response : ${response.body}");

      if (!mounted) return;

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body) as Map<String, dynamic>;

        // Handle both nested {"success":true,"data":{...}} and flat responses
        final Map<String, dynamic>? payload;
        if (decoded['data'] is Map<String, dynamic>) {
          payload = Map<String, dynamic>.from(decoded['data'] as Map);
        } else if (decoded.containsKey('feeDetails') ||
            decoded.containsKey('totalDue')) {
          payload = decoded;
        } else {
          payload = null;
        }

        setState(() {
          data = payload;
          loading = false;
        });
        payAmountController.clear();
      } else {
        setState(() {
          loading = false;
          data = null;
        });
        final responseBody = response.body.trim();
        final fallbackMessage = "Failed to load data: ${response.statusCode}";
        _showSnack(responseBody.isEmpty ? fallbackMessage : responseBody);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        data = null;
      });
      _showSnack("Error: $e");
    }
  }

  void _showSnack(String message, {Color? color}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // -----------------------------------------------------------------
  // Backend helpers (same as dashboard)
  // -----------------------------------------------------------------
  Future<Map<String, String>> _authHeaders() async {
    final token =
        await MySharedPreferences.instance.getStringValue("token") ?? "";
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
      'X-Student-Id': widget.studentId,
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
          'studentId': widget.studentId,
          'studentName': studentName,
          'email': email,
          'phone': phone,
        }),
      )
          .timeout(const Duration(seconds: 20));

      debugPrint("create_order res : ${res.statusCode} - ${res.body}");
      final d = _decodeJson(res.body);

      if ((res.statusCode == 200 || res.statusCode == 201) &&
          d != null &&
          d['success'] == true &&
          d['sdk'] is Map &&
          (d['txnId']?.toString().isNotEmpty ?? false)) {
        return {
          'ok': true,
          'txnId': d['txnId'].toString(),
          'sdk': Map<String, dynamic>.from(d['sdk'] as Map),
        };
      }
      return {'ok': false, 'message': d?['message']?.toString() ?? fallback};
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

      final d = _decodeJson(res.body);
      if (d == null || d['success'] != true) return null;
      return {
        'status': d['status']?.toString() ?? 'unknown',
        'feeRecorded': d['feeRecorded'] == true,
        'verified': d['verified'] == true,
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
        _showSnack("✅ Payment Successful", color: Colors.green);
        if (mounted) {
          setState(() {
            receipts.insert(0, {
              "studentName": widget.studentName,
              "amount": _paymentAmount,
              "txnId": txnId,
              "paymentMode": "PayU",
              "date": DateTime.now().toString(),
            });
          });
        }
      } else if (status == 'failed') {
        _showSnack("❌ Payment Failed", color: Colors.red);
      } else if (status == 'flagged') {
        _showSnack(
          "Payment received but under review. Please contact the school office.",
          color: Colors.orange,
        );
      } else {
        _showSnack(fallbackMessage, color: Colors.orange);
      }

      await fetchFeeData();
    } catch (e, stackTrace) {
      log("confirmAndRefresh error: $e", name: '_confirmAndRefresh');
      log(stackTrace.toString(), name: '_confirmAndRefresh stack');
    } finally {
      _isConfirming = false;
      _paymentTxnId = '';
    }
  }

  // -----------------------------------------------------------------
  // Start payment
  // -----------------------------------------------------------------
  Future<void> _initiatePayment() async {
    if (_isStartingPayment) return;

    final enteredAmount = payAmountController.text.trim();
    if (enteredAmount.isEmpty || enteredAmount == "0") {
      _showSnack("Please enter an amount");
      return;
    }

    final amount = double.tryParse(enteredAmount);
    if (amount == null || amount <= 0) {
      _showSnack("Please enter a valid amount");
      return;
    }

    final totalDue = (data?['totalDue'] as num?)?.toDouble();
    if (totalDue != null && totalDue > 0 && amount > totalDue) {
      _showSnack(
        "Amount cannot exceed total due (₹${totalDue.toStringAsFixed(2)})",
      );
      return;
    }

    _isStartingPayment = true;

    try {
      final order = await _createOrder(
        amount,
        studentName: widget.studentName.trim() == "N/A"
            ? ''
            : widget.studentName.trim(),
        email: widget.studentEmail.trim() == "N/A"
            ? ''
            : widget.studentEmail.trim(),
        phone: widget.studentPhone.trim() == "N/A"
            ? ''
            : widget.studentPhone.trim(),
      );

      if (order['ok'] != true) {
        _showSnack(order['message'].toString(), color: Colors.red);
        return;
      }

      final Map<String, dynamic> sdk = order['sdk'] as Map<String, dynamic>;
      _paymentAmount = amount;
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
        "${sdk['key']}:${widget.studentId.isNotEmpty ? widget.studentId : 'guest'}",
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
      log("PayU checkout open failed: $e", name: '_initiatePayment');
      log(stackTrace.toString(), name: '_initiatePayment stack');
      _showSnack("Unable to start payment. Please try again.",
          color: Colors.red);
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
        final d = _decodeJson(res.body);
        generatedHash = d?['hash']?.toString() ?? '';
      } else {
        log("Hash API failed: ${res.statusCode} ${res.body}",
            name: 'generateHash');
      }

      if (generatedHash.isEmpty) {
        log("Empty hash for $hashName", name: 'generateHash');
        if (hashName == 'payment') {
          _showSnack("Payment could not be initiated. Please try again.",
              color: Colors.red);
        }
        return;
      }

      final Map<String, String> hashResponse = {hashName: generatedHash};
      _payUCheckoutPro.hashGenerated(hash: hashResponse);
    } catch (e, stackTrace) {
      log("generateHash error: $e", name: 'generateHash');
      log(stackTrace.toString(), name: 'generateHash stack');
      if (hashName == 'payment') {
        _showSnack("Payment could not be initiated. Please try again.",
            color: Colors.red);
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
      retry: false,
      fallbackMessage: "Something went wrong. Please try again.",
    );
  }

  @override
  void onApiError(Map? response) {
    log("PayU API Error: $response", name: 'onApiError');
    _showSnack("Payment API error. Please try again.", color: Colors.red);
  }

  @override
  void onCheckoutProInitializeFailure(Map? response) {
    log("PayU init failure: $response", name: 'onCheckoutProInitializeFailure');
    _showSnack("Unable to start payment. Please try again.", color: Colors.red);
  }

  // ✅ PDF Receipt Generator
  Future<void> generateReceipt({
    required String studentName,
    required double amount,
    required String transactionId,
    required String paymentMode,
    required DateTime date,
  }) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        build: (pw.Context context) {
          return pw.Padding(
            padding: const pw.EdgeInsets.all(20),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Text(
                    "ABC School - Fees Receipt",
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 20),
                pw.Text("Student Name: $studentName"),
                pw.Text("Payment Mode: $paymentMode"),
                pw.Text("Transaction ID: $transactionId"),
                pw.Text("Date: ${date.toLocal()}"),
                pw.SizedBox(height: 10),
                pw.Divider(),
                pw.Text(
                  "Amount Paid: ₹$amount",
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 20),
                pw.Center(
                  child: pw.Text(
                    "Payment Successful",
                    style: pw.TextStyle(
                      fontSize: 16,
                      color: PdfColors.green,
                    ),
                  ),
                ),
                pw.SizedBox(height: 40),
                pw.Align(
                  alignment: pw.Alignment.centerRight,
                  child: pw.Text("Authorized Signatory"),
                ),
              ],
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Fee Details")),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : data == null
          ? const Center(child: Text("No Data Found"))
          : Column(
        children: [
          Expanded(child: buildFeeTable()),
          buildBottomSection(),
          if (receipts.isNotEmpty) buildReceiptList(),
        ],
      ),
    );
  }

  Widget buildFeeTable() {
    // Safe extraction of feeDetails
    final feeDetailsRaw = data?['feeDetails'];
    final List<Map<String, dynamic>> feeDetails = [];

    if (feeDetailsRaw is List) {
      for (final item in feeDetailsRaw) {
        if (item is Map) {
          feeDetails.add(Map<String, dynamic>.from(item));
        }
      }
    }

    final totalDue = data?['totalDue'] ?? 0;
    final totalInvoice = data?['totalInvoice'] ?? 0;
    final totalReceipt = data?['totalReceipt'] ?? 0;

    if (feeDetails.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            "No fee details available",
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: DataTable(
          border: TableBorder.all(color: Colors.black26),
          headingRowColor: MaterialStateColor.resolveWith(
                (states) => Colors.green.shade100,
          ),
          columns: const [
            DataColumn(label: Text("Fee Type")),
            DataColumn(label: Text("Net Due")),
            DataColumn(label: Text("Total Invoice")),
            DataColumn(label: Text("Receipt")),
            DataColumn(label: Text("Session Year")),
          ],
          rows: [
            ...feeDetails.map(
                  (item) => DataRow(
                cells: [
                  DataCell(Text(item['feeType']?.toString() ?? "-")),
                  DataCell(Text(item['netDue']?.toString() ?? "0")),
                  DataCell(Text(item['totalInvoice']?.toString() ?? "0")),
                  DataCell(Text(item['receipt']?.toString() ?? "0")),
                  DataCell(Text(item['sessionYear']?.toString() ?? "-")),
                ],
              ),
            ),
            DataRow(
              color: MaterialStateColor.resolveWith(
                    (states) => Colors.grey.shade200,
              ),
              cells: [
                const DataCell(
                  Text(
                    "Total",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataCell(
                  Text(
                    totalDue.toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataCell(
                  Text(
                    totalDue.toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataCell(
                  Text(
                    totalReceipt.toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const DataCell(Text("")),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget buildBottomSection() {
    final totalDue = data?['totalDue'] ?? 0;

    return Container(
      width: double.infinity,
      color: const Color(0xFFAEEBC2),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 15),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Online Pay Amount",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: TextField(
                        controller: payAmountController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Total Due",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      height: 38,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: Colors.green.shade100,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        totalDue.toString(),
                        style: const TextStyle(
                          color: Colors.black54,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              onPressed: _initiatePayment,
              child: const Text(
                "Pay Now",
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget buildReceiptList() {
    return Expanded(
      child: ListView.builder(
        itemCount: receipts.length,
        itemBuilder: (context, index) {
          final r = receipts[index];
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            color: Colors.green.shade50,
            child: ListTile(
              title: Text("${r['studentName']} - ₹${r['amount']}"),
              subtitle: Text(
                "Txn: ${r['txnId']}\n${r['paymentMode']} | ${r['date'].toString().split('.')[0]}",
              ),
              leading: const Icon(Icons.receipt_long, color: Colors.green),
            ),
          );
        },
      ),
    );
  }
}