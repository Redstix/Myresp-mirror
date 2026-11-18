class XYConstants {
  const XYConstants._();

  static const apiBaseUrl = bool.fromEnvironment('dart.library.js_interop')
      ? String.fromEnvironment(
          'MY_RESP_WEB_API_BASE_URL',
          defaultValue: 'https://YOUR_WEB_PROXY_HOST',
        )
      : 'https://response.yunzuoye.net';
  static const microServerBaseUrl = 'http://ms.yunzuoye.net';
  static const filesBaseUrl = 'https://filesoss.yunzuoye.net';
  static const appId = 'CA107011';
  static const pushServiceCode = 'SB107001';
  static const pushAccessKey = '3f025ad519274a6795aaf5161efd7726';
  static const pushSecurityKey = 'M2YwMjVhZDUxOTI3NGE2Nzk1YWFmNTE2MWVmZDc3MjY=';
  static const pushProviderId = 'TT';
  static const pushHeartbeatInterval = Duration(seconds: 30);
  static const v1Key =
      'eptim]q34imt5b]-q04i5q=fdkfjfsadlkjfasdfrt573df4pltoy]-pn965498d';
  static const requestTimeout = Duration(seconds: 15);
  static const mediaMessageSendTimeout = Duration(minutes: 2);
  static const uploadTimeout = Duration(minutes: 10);
  static const maxChatHistoryPageSize = 900;
}
