/// App 全局常量定义
class AppConstants {
  // SSO统一认证中心
  static const String ssoBaseUrl = 'https://sso.hunau.edu.cn';
  static const String ssoLoginUrl = '$ssoBaseUrl/cas/login';
  static const String ssoMainPage = '$ssoBaseUrl/portal/main.html';

  // 融合门户
  static const String portalBaseUrl = 'https://portal.hunau.edu.cn';
  static const String portalIndexUrl = '$portalBaseUrl/index';
  static const String portalWorkspaceUrl = '$portalBaseUrl/fusion/workspace';
  static const String portalAppsUrl =
      '$portalBaseUrl/ydd/microService/v2/toApps2';
  static const String infoPortalUrl = portalAppsUrl;
  static const String infoPortalUA = campusCardUA;

  // WebVPN
  static const String webvpnBaseUrl = 'https://webvpn.hunau.edu.cn';
  static const String webvpnLoginUrl = '$webvpnBaseUrl/login?cas_login=true';
  // 别名,保持向后兼容
  static String get fusionWorkspaceUrl => portalWorkspaceUrl;

  // 通知公告 (TODO: 需要确认实际URL)
  static String noticeDetailUrl(String id) =>
      '$portalBaseUrl/fusion/notice/detail/$id';

  // 学工系统
  static const String xgxtBaseUrl = 'https://xgxt.hunau.edu.cn';
  static const String xgxtCasUrl = '$xgxtBaseUrl/cas';
  static const String xgxtWapUrl = '$xgxtBaseUrl/wap/main/welcome';
  // 学工问卷 (来自问卷 HAR: xs_wjdc 列表 / ks_sj 详情与提交)
  static const String xgxtQuestionnaireListUrl =
      '$xgxtBaseUrl/content/tabledata/fwk/wjdc/stu/xs_wjdc';
  static const String xgxtQuestionnaireDetailUrl =
      '$xgxtBaseUrl/content/json/fwk/wjdc/stu/ks_sj/sjvo';
  static const String xgxtQuestionnaireSubmitUrl =
      '$xgxtBaseUrl/content/fwk/wjdc/stu/ks_sj/submit';
  // 请假申请 (来自请假 HAR: apply_stu 提交/列表/删除, selects 字典, calculate 算时长)
  static const String leaveApplyUrl =
      '$xgxtBaseUrl/content/student/leave/apply_stu';
  static const String leaveListUrl =
      '$xgxtBaseUrl/content/tabledata/student/leave/apply_stu';
  static const String leaveDeleteUrl =
      '$xgxtBaseUrl/content/student/leave/apply_stu/del';
  static const String leaveDictUrl = '$xgxtBaseUrl/content/json/selects';
  static const String leaveRegionUrl =
      '$xgxtBaseUrl/content/json/selects/wap/ssx';
  static const String leaveCalculateUrl =
      '$xgxtBaseUrl/content/student/leave/calculate';

  // 教务系统 (TODO: 暂时保留，等待后续重构)
  static const String jwxtBaseUrl = 'http://jwxt.hunau.edu.cn';
  static const String jwxtSsoUrl = '$jwxtBaseUrl/sso.jsp';
  static const String jwxtCookieSyncUrl = '$jwxtBaseUrl/cookieSync';
  static const String jwxtTimetableUrl = '$jwxtBaseUrl/jsxsd/xskb/xskb_list.do';

  // CAS配置 (用于教务系统登录)
  static const String casLoginUrl = 'https://cas.hunau.edu.cn/cas/login';
  static const String casServiceForJwxt = '$jwxtSsoUrl';

  // API接口
  static const String fusionUserInfoUrl =
      '$portalBaseUrl/fusion/personal/getUserInfo';
  static String fusionAvatarUrl(String uid) =>
      'https://photo.chaoxing.com/p/${uid}_480';
  static const String fusionMessageListUrl =
      '$portalBaseUrl/fusion/message/getMessageListByWfw';
  static const String fusionMessageCookieSyncUrl =
      '$portalBaseUrl/fusion/page/toMessage';

  // 超星通知系统 (新API)
  static const String chaoxingNoticeBaseUrl = 'https://notice.chaoxing.com';
  static const String chaoxingNoticeListUrl =
      '$chaoxingNoticeBaseUrl/pc/notice/getNoticeList';
  // 超星通知详情页 (使用 uuid 解析)
  static String chaoxingNoticeDetailUrl(String uuid) =>
      '$chaoxingNoticeBaseUrl/pc/notice/$uuid/detail?sendTag=0';

  // 其他功能URL
  // 教学评价 (超星授权，跳转到 jxpj.hunau.edu.cn)
  static const String teachingEvalUrl =
      'https://auth.chaoxing.com/connect/oauth2/authorize?appid=856e61b871b4445fb53ec959cd3db659&redirect_uri=https%3A%2F%2Fjxpj.hunau.edu.cn%2Fwx%2F%3Funiversitycode%3D10537%26appId%3D856e61b871b4445fb53ec959cd3db659%26appKey%3DqpeW5i35D6y673fs%26uid%3D67661390%26fidEnc%3Da915b52ee0aa18ad%26formid%3Dnull%26mappId%3D8056745&response_type=code&scope=snsapi_base&state=128516';
  // 超星场馆预约系统
  static const String gymReservationUrl =
      'https://reserve.chaoxing.com/front/web/apps/reservepc/index?reserveId=14191&fidEnc=a915b52ee0aa18ad';
  // 体质测试预约系统
  static const String physicalTestReservationUrl =
      'http://ndtzcs.hunau.edu.cn/wxlogin?method=login';
  static const String physicalTestUrl = physicalTestReservationUrl;

  // 长沙公交查询
  static const String changshaBusUrl = 'https://xlcxweb.busrise.cn/h5/mycs/#/';
  static const String schoolBusUrl = 'https://bus.jingzhixx.com/h5/';
  static const String lecturesUrl =
      'https://hd.chaoxing.com/hd/?marketId=18614&fidEnc=a915b52ee0aa18ad';

  // 办事大厅 (超星授权)
  static const String ehallUrl =
      'https://auth.chaoxing.com/connect/oauth2/authorize?appid=b90d1387d9ea42e7bba56450e6eb7087&redirect_uri=https%3A%2F%2Fehall.hunau.edu.cn%2Fmobile%2Findex.html%3Fuseragent%3Dchaoxing%26appId%3Db90d1387d9ea42e7bba56450e6eb7087%26appKey%3DI7JYq0kU87gKgF2b%26uid%3D22073114%26fidEnc%3Da915b52ee0aa18ad%26mappId%3D4311705%26formid%3D&response_type=code&scope=snsapi_base&state=128516';
  static const String ehallUA = campusCardUA;
  // 图书馆预约 (超星座位系统)
  static const String libraryUrl =
      'https://office.chaoxing.com/front/third/apps/seat/index?fidEnc=4dc85b11270eab26';
  // 借阅记录 (移动图书馆 H5 入口)
  static const String borrowingRecordsUrl =
      'https://v25.chaoxing.com/mobilelib/commonWebApp/opacinfo';
  static const String borrowingRecordsUA = campusCardUA;
  // 校园卡 (超星授权)
  static const String campusCardUrl =
      'https://auth.chaoxing.com/connect/oauth2/authorize?appid=5f1cdbd2506748a8a1d7cbe737e40d32&redirect_uri=http%3A%2F%2Ffin-serv.hunau.edu.cn%2Fhomecx%2FopenCXOAuthPage%3Furltype%3D1%26appId%3D5f1cdbd2506748a8a1d7cbe737e40d32%26appKey%3D8VT2Ov83Vv12M8ZC%26uid%3D22073114%26fidEnc%3Da915b52ee0aa18ad%26mappId%3D4556968%26formid%3Dnull&response_type=code&scope=snsapi_base&state=128516';
  static const String paymentCodeUrl = campusCardUrl; // 起始地址相同
  static const String campusCardUA =
      'Mozilla/5.0 (Linux; Android 16; MEIZU 20 Build/BQ2A.251110.001-BP2A.250605.031.A3; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/147.0.7727.55 Mobile Safari/537.36 (device:MEIZU 20) Language/zh_CN com.chaoxing.mobile.hunannongyedaxue/ChaoXingStudy_1000257_5.3_android_phone_53_234 (Kalimdor)';

  // 移动教务系统 (YDJWXT)
  static const String ydjwxtOAuthUrl =
      'https://auth.chaoxing.com/connect/oauth2/authorize?appid=ccf57937af7e40dcbdef0523e05e5ddd&redirect_uri=https%3A%2F%2Fydjwxt.hunau.edu.cn%2Fnjwhd%2Flogin%2Foauth2%3FappId%3Dccf57937af7e40dcbdef0523e05e5ddd%26appKey%3D1D13d6neUcz6c20f%26uid%3D22073114%26fidEnc%3Da915b52ee0aa18ad%26mappId%3D6127153%26formid%3D&response_type=code&scope=snsapi_base&state=128516';
  static const String ydjwxtApiUrl =
      'https://ydjwxt.hunau.edu.cn/njwhd/student/curriculum';
  static const String ydjwxtSemesterListUrl =
      'https://ydjwxt.hunau.edu.cn/njwhd/semesterList';
  static const String ydjwxtScoreUrl =
      'https://ydjwxt.hunau.edu.cn/njwhd/student/termGPA';
  static const String ydjwxtUA = campusCardUA;

  // 报修平台
  static const String repairsBaseUrl = 'https://bxpt.hunau.edu.cn';
  static const String repairsIndexUrl =
      '$repairsBaseUrl/relax/mobile/index.html';
  static const String repairsSsoUrl =
      '$ssoLoginUrl?service=http%3A%2F%2Fbxpt.hunau.edu.cn%2Frelax%2Fsso%2Fcas%2Flogin';

  // 学生公寓服务平台 (我的宿舍)
  static const String dormitoryOAuthUrl =
      'https://auth.chaoxing.com/connect/oauth2/authorize?appid=38dd1e4799a442628765c36f825e9a31&redirect_uri=https%3A%2F%2Fgy.hunau.edu.cn%2Fapp%2Fcontent%2Fmain%2Fsitemap%3FappId%3D38dd1e4799a442628765c36f825e9a31%26appKey%3DYnh108tM4EO5412U%26uid%3D22073114%26fidEnc%3Da915b52ee0aa18ad%26mappId%3D7710759%26formid%3D&response_type=code&scope=snsapi_base&state=128516';
  static const String dormitoryBaseUrl = 'https://gy.hunau.edu.cn';
  static const String dormitoryBedUrl =
      '$dormitoryBaseUrl/wap/menu/gygl/ssap/client/stu/wyDorm';
  static const String dormitoryWelcomeUrl =
      '$dormitoryBaseUrl/wap/main/welcome';
  static const String dormitoryUA = campusCardUA;

  // 存储键名
  static const String storageUsernameKey = 'username';
  static const String storagePasswordKey = 'password';
  static const String storageTokenKey = 'token';
  static const String storageAuthStateKey = 'auth_state';

  // 学期默认值
  static const String defaultSemester = '2025-2026-2';

  // 主题色 - 湖南农业大学绿 (更新为 09C489)
  static const int primaryColorValue = 0xFF09C489;
}
