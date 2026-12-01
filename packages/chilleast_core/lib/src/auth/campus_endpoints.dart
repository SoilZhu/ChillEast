/// Canonical HUNAU / Chaoxing endpoints and user-agent constants for pure-Dart
/// authentication and campus service clients.
class CampusEndpoints {
  CampusEndpoints._();

  // SSO & Portal
  static const String ssoBaseUrl = 'https://sso.hunau.edu.cn';
  static const String ssoLoginUrl = '$ssoBaseUrl/cas/login';
  static const String ssoMainPage = '$ssoBaseUrl/portal/main.html';
  static const String ssoUserInfoUrl =
      '$ssoBaseUrl/portal/user/fetchCurrentUserInfo';
  static const String ssoPortalCasLoginUrl = '$ssoBaseUrl/portal/auth/casLogin';

  static const String portalBaseUrl = 'https://portal.hunau.edu.cn';
  static const String portalLoginUrl = '$portalBaseUrl/login';
  static const String portalIndexUrl = '$portalBaseUrl/index';
  static const String portalWorkspaceUrl = '$portalBaseUrl/fusion/workspace';

  // Chaoxing Passport
  static const String chaoxingPassportHost = 'passport2.chaoxing.com';
  static const String chaoxingPassportApiHost = 'passport2-api.chaoxing.com';
  static const String chaoxingAuthBaseUrl = 'https://auth.chaoxing.com';

  // Subsystems
  static const String xgxtBaseUrl = 'https://xgxt.hunau.edu.cn';
  static const String xgxtCasUrl = '$xgxtBaseUrl/cas';
  static const String xgxtWapUrl = '$xgxtBaseUrl/wap/main/welcome';

  static const String repairsBaseUrl = 'https://bxpt.hunau.edu.cn';
  static const String repairsCasUrl = '$repairsBaseUrl/relax/sso/cas/login';
  static const String repairsIndexUrl =
      '$repairsBaseUrl/relax/mobile/index.html';

  static const String ydjwxtBaseUrl = 'https://ydjwxt.hunau.edu.cn';
  static const String ydjwxtOAuthUrl =
      'https://auth.chaoxing.com/connect/oauth2/authorize?appid=ccf57937af7e40dcbdef0523e05e5ddd&redirect_uri=https%3A%2F%2Fydjwxt.hunau.edu.cn%2Fnjwhd%2Flogin%2Foauth2%3FappId%3Dccf57937af7e40dcbdef0523e05e5ddd%26appKey%3D1D13d6neUcz6c20f%26uid%3D22073114%26fidEnc%3Da915b52ee0aa18ad%26mappId%3D6127153%26formid%3D&response_type=code&scope=snsapi_base&state=128516';

  static const String finServBaseUrl = 'https://fin-serv.hunau.edu.cn';
  static const String sunBaseUrl = 'https://sun.hunau.edu.cn';
  static const String dormitoryBaseUrl = 'https://gy.hunau.edu.cn';

  // Hosts that may emit http:// Location headers requiring HTTPS upgrade.
  static const List<String> defaultUpgradeInsecureHosts = [
    'portal.hunau.edu.cn',
    chaoxingPassportHost,
    chaoxingPassportApiHost,
    'bxpt.hunau.edu.cn',
    'sun.hunau.edu.cn',
    'fin-serv.hunau.edu.cn',
  ];

  static const String defaultMobileUserAgent =
      'Mozilla/5.0 (Linux; Android 10; Mobile) '
      'AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/147.0.0.0 Mobile Safari/537.36';

  static const String chaoxingUserAgent =
      'Mozilla/5.0 (Linux; Android 16; MEIZU 20 Build/BQ2A.251110.001-BP2A.250605.031.A3; wv) '
      'AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/147.0.7727.55 Mobile Safari/537.36 '
      '(device:MEIZU 20) Language/zh_CN '
      'com.chaoxing.mobile.hunannongyedaxue/ChaoXingStudy_1000257_5.3_android_phone_53_234 (Kalimdor)';
}
