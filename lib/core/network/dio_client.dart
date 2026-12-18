import 'package:chilleast_core/chilleast_core.dart' as core;
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../adapters/host_ports_adapters.dart';
import '../constants/app_constants.dart';
import '../exceptions/app_exceptions.dart';
import 'cookie_manager.dart';
import '../utils/app_logger.dart';
import 'package:logger/logger.dart';

final dioClientProvider = Provider<DioClient>((ref) {
  return DioClient(
    cookieManager: ref.watch(appCookieManagerProvider),
    sessionDio: ref.watch(sessionDioProvider),
  );
});

/// Dio 网络请求封装
class DioClient {
  DioClient({
    AppCookieManager? cookieManager,
    Logger? logger,
    core.SessionDio? sessionDio,
  })  : _cookieManager = cookieManager ?? AppCookieManager(),
        _logger = logger ?? AppLogger.instance,
        _sessionDio = sessionDio;

  DioClient.withDeps({
    AppCookieManager? cookieManager,
    Logger? logger,
    core.SessionDio? sessionDio,
  }) : this(
          cookieManager: cookieManager,
          logger: logger,
          sessionDio: sessionDio,
        );

  final AppCookieManager _cookieManager;
  final core.SessionDio? _sessionDio;
  late Dio _dio;
  final Logger _logger;
  bool _initialized = false;
  Future<void>? _initFuture;
  
  /// 初始化 Dio
  Future<void> initialize() async {
    if (_initialized) return;
    _initFuture ??= _doInitialize();
    try {
      await _initFuture!;
    } catch (e) {
      _initFuture = null;
      rethrow;
    }
  }

  Future<void> _doInitialize() async {
    try {
      // 初始化 CookieManager（用于 WebView 同步）
      await _cookieManager.initialize();

      final sharedSessionDio = _sessionDio;
      if (sharedSessionDio != null) {
        // 复用 chilleast_core 的 SessionDio，彻底消灭双 Cookie 体系
        _dio = sharedSessionDio.dio;
        if (!_dio.interceptors.any((i) => i is LogInterceptor)) {
          _dio.interceptors.add(LogInterceptor(
            request: true,
            requestHeader: false,
            requestBody: false,
            responseHeader: false,
            responseBody: false,
            error: true,
            logPrint: (obj) => _logger.d(obj.toString()),
          ));
        }
      } else {
        // 兼容未注入 SessionDio 的独立单元测试
        _dio = Dio(BaseOptions(
          baseUrl: AppConstants.portalBaseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          headers: {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/147.0.0.0 Safari/537.36 Edg/147.0.0.0',
            'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8',
            'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
          },
          followRedirects: true, // 启用自动重定向，CAS 登录需要跟随 302
          maxRedirects: 10, // 最大重定向次数
          validateStatus: (status) => status != null && status < 500, // 接受所有非 5xx 状态码
        ));

        // 添加 Cookie 管理器拦截器（仅 IO 端）
        final cookieInterceptor = _cookieManager.createDioCookieInterceptor();
        if (cookieInterceptor != null) {
          _dio.interceptors.add(cookieInterceptor);
        }

        // 添加日志拦截器 (精简版：仅记录请求行和错误，并强制使用 UTF-8 输出)
        _dio.interceptors.add(LogInterceptor(
          request: true,
          requestHeader: false,
          requestBody: false,
          responseHeader: false,
          responseBody: false,
          error: true,
          logPrint: (obj) => _logger.d(obj.toString()),
        ));
      }

      _initialized = true;
      _logger.i(
        sharedSessionDio != null
            ? 'DioClient initialized with shared SessionDio'
            : 'DioClient initialized successfully',
      );
    } catch (e) {
      _logger.e('Failed to initialize DioClient: $e');
      throw NetworkException('DioClient 初始化失败: $e');
    }
  }
  
  /// 获取 Dio 实例
  Dio get dio {
    if (!_initialized) {
      throw const NetworkException('DioClient 未初始化,请先调用 initialize()');
    }
    return _dio;
  }

  /// Wraps the underlying [Dio] instance in a [core.CampusHttpClient] so
  /// pure-Dart `chilleast_core` gateways share the same transport/adapter.
  core.CampusHttpClient asCampusHttpClient({core.CampusCookieJar? cookieJar}) {
    return core.CampusHttpClient(
      dio: dio,
      cookieJar: cookieJar,
      proxyController: _sessionDio?.proxyController,
      onEnsureWebVpnTicket: _sessionDio?.onEnsureWebVpnTicket,
    );
  }
  
  /// GET 请求
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onReceiveProgress,
  }) async {
    if (!_initialized) await initialize();
    try {
      return await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
        onReceiveProgress: onReceiveProgress,
      );
    } on DioException catch (e) {
      _logger.e('GET request failed: $e');
      throw NetworkException('网络请求失败: ${e.message}', code: e.response?.statusCode.toString());
    } catch (e) {
      _logger.e('Unexpected error in GET request: $e');
      throw NetworkException('未知错误: $e');
    }
  }
  
  /// POST 请求
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    if (!_initialized) await initialize();
    try {
      return await _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
        onReceiveProgress: onReceiveProgress,
      );
    } on DioException catch (e) {
      _logger.e('POST request failed: $e');
      throw NetworkException('网络请求失败: ${e.message}', code: e.response?.statusCode.toString());
    } catch (e) {
      _logger.e('Unexpected error in POST request: $e');
      throw NetworkException('未知错误: $e');
    }
  }
  
  /// 静态辅助方法：获取标准请求配置
  static Options getOptions({String? referer, bool isXmlHttpRequest = false}) {
    final headers = <String, dynamic>{};
    if (referer != null) {
      headers['Referer'] = referer;
    }
    if (isXmlHttpRequest) {
      headers['X-Requested-With'] = 'XMLHttpRequest';
    }
    return Options(headers: headers);
  }

  /// 销毁 DioClient
  Future<void> dispose() async {
    try {
      _dio.close(force: true);
      await _cookieManager.dispose();
      _initialized = false;
      _initFuture = null;
      _logger.i('DioClient disposed');
    } catch (e) {
      _logger.e('Failed to dispose DioClient: $e');
    }
  }
}
