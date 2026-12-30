class ApiUrls {
  // Staging Base URL
  // static String baseUrl = "https://api.schoolnxpro.com/api/";
  static String baseUrl = "http://103.97.47.241:8080/school_api/api/";
  static String payuUrl = "http://103.97.47.241:8080/";
  static String payuLocalUrl = "http://192.168.205.215:8000/";
  static String payuLiveUrl = "https://pay.schoolnxpro.com:8443/";
  // auth
  // static const login = "Registration/login";
  static const login = "login";
  // static const refreshToken = "user/refresh_token";
  static const refreshToken = "token/refresh";

  // static const schoolcircular = 'EventwithImage';
  static const schoolcircular = 'events/with-images';
  static const holiday = 'holiday';
  static const homework = 'Homework';
  static const subject = 'Subject';
  static const addHomework = 'HomeworkUpload1/add';
  static const studentAttendanceUrl = "attendance/student";
  static const myHomework = "homework/my";
  static const dashboard = "dashboard/my";
  static const classesList = "classes";
  static const deleteHomework = "homework-upload1/delete";
  // static final payUGenerateHash = "${baseUrl}payu/generate-hash";
  // static final payUGenerateHash = "${baseUrl}payu/generate-hash-prod";
  // static final payUGenerateHash = "${payuUrl}payu/payu_php_demo/payu_hash.php";
  static const getProfile = "getProfile";
  static const updateProfile = "updateProfile";
  static const switchUrl = "account/switch";
  static const createHoliday = "holiday/create-holiday";
  static const updateHoliday = "holiday/update-holiday";


  // Results
  static const termname = 'termname';
  static const examname = 'examname';
  static const result = 'marksheet/marks/';

  static const oldreciept = 'oldreciept';
  static const schoolDetails = 'SchoolDetails/1';

  // Payment
  static const getPaymentDetails = 'SchoolFees1/StudentFeeDetails';
  static const addPayment = 'SchoolFess5/ProcessPayment';

  // Attendance
  static const course = 'course';
  static const section = 'section';
  static const medium = 'medium';
  static const stream = 'stream';
  static const substream = 'substream';
  // static const studentInCSMSS = 'studentInCSMSS/Students';
  static const studentInCSMSS = 'student-in-csmss/students';
  // static const submitAttandancewithCSMSS = 'submitAttandancewithCSMSS';
  // static const submitAttandancewithCSMSS = 'SubmitAttendance';
  static const submitAttandancewithCSMSS = 'submit-attendance';
}
