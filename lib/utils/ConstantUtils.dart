import 'package:school_nx_pro/utils/api_urls.dart';

const String PREF_DRAWER_INDEX = "PREF_DRAWER_INDEX";

// const String payUMerchantKey = 'RjOj6j'; //testing
const String payUMerchantKey = 'a8Jqpe'; //production
//
// "1" = Test/Staging, "0" = Production
const String payUEnvironment = "0";
// final String payUHashGenerationApiUrl = ApiUrls.payUGenerateHash;
final String payUCreateOrderApiUrl = "${ApiUrls.payuLiveUrl}api/create_order.php";
final String payUConfirmApiUrl = "${ApiUrls.payuLiveUrl}api/confirm.php";
final String payUHashGenerationApiUrl = "${ApiUrls.payuLiveUrl}api/payu_hash.php";

//Local
// final String payUAndroidSurl = "${ApiUrls.payuLocalUrl}success.php";
// final String payUAndroidFurl = "${ApiUrls.payuLocalUrl}failure.php";
// final String payUIosSurl = "${ApiUrls.payuLocalUrl}success.php";
// final String payUIosFurl = "${ApiUrls.payuLocalUrl}failure.php";
// final String payUHashGenerationApiUrl = "${ApiUrls.payuLocalUrl}api/payu_hash.php";
// final String payUCreateOrderApiUrl = "${ApiUrls.payuLocalUrl}api/create_order.php";
// final String payUConfirmApiUrl = "${ApiUrls.payuLocalUrl}api/confirm.php";
