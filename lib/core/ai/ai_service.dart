import 'dart:convert';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';
import '../adapters/host_ports_adapters.dart';
import '../mcp/services/mcp_tool_registry.dart';
import '../network/server_api_client.dart';
import '../storage/local_key_value_store.dart';
import 'services/ai_memory_storage.dart';

/// AI Message model
class AiChatMessage {
  final String role; // 'system', 'user', 'assistant', 'tool'
  final dynamic content;
  final String? name;
  final String? toolCallId;
  final List<dynamic>? toolCalls;

  AiChatMessage({
    required this.role,
    this.content,
    this.name,
    this.toolCallId,
    this.toolCalls,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{'role': role};
    if (content != null) {
      map['content'] = content;
    } else if (role == 'assistant' && (toolCalls == null || toolCalls!.isEmpty)) {
      map['content'] = '';
    }
    if (name != null) map['name'] = name;
    if (toolCallId != null) map['tool_call_id'] = toolCallId;
    if (toolCalls != null) map['tool_calls'] = toolCalls;
    return map;
  }

  factory AiChatMessage.fromJson(Map<String, dynamic> json) {
    return AiChatMessage(
      role: json['role'] as String? ?? 'user',
      content: json['content'],
      name: json['name'] as String?,
      toolCallId: json['tool_call_id'] as String?,
      toolCalls: json['tool_calls'] as List<dynamic>?,
    );
  }
}

/// AI Assistant Service
class AiAssistantService {
  /// Feature-layer hook for resolving the current academic week number.
  /// Wired at app startup so `core/ai/` stays independent of `features/`.
  static Future<int?> Function(DateTime now)? currentWeekResolver;

  final Logger _logger = Logger();
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 30),
      headers: {
        'Content-Type': 'application/json',
      },
    ),
  );

  final ServerApiClient _webProxyClient = ServerApiClient(
    baseUrl: kDefaultServerBaseUrl,
    keyValueStore:
        const LocalKeyValueStoreAdapter(SharedPreferencesKeyValueStore()),
  );

  Future<Response<dynamic>> _sendAiRequest({
    required String method,
    required String url,
    required Map<String, String> headers,
    dynamic data,
  }) async {
    if (!kIsWeb) {
      return _dio.request<dynamic>(
        url,
        data: data,
        options: Options(method: method, headers: headers),
      );
    }

    final token = await _webProxyClient.getSessionToken();
    final response = await _webProxyClient.dio.post<dynamic>(
      '/api/ai/proxy',
      data: <String, dynamic>{
        'url': url,
        'method': method,
        'headers': headers,
        if (data != null) 'body': data,
      },
      options: Options(
        headers: <String, dynamic>{
          if (token != null && token.isNotEmpty) 'X-Client-Session': token,
        },
        validateStatus: (_) => true,
      ),
    );
    return response;
  }

  /// 默认配置：走自建 Cloudflare Worker 中转，运营商 / 模型在 Worker 端切换，
  /// App 无需发版。部署后把 Worker 地址填到 `_fallbackApiUrl`，
  /// 或打包时用 --dart-define=DEFAULT_AI_API_URL=... 覆盖。
  /// （构建密钥含义：此时 DEFAULT_AI_API_KEY 是 Worker 共享密钥 WORKER_API_KEY）
  static const String _envApiUrl = String.fromEnvironment(
    'DEFAULT_AI_API_URL',
    defaultValue: '',
  );

  /// Worker 部署地址（自定义域名），打包时可用
  /// --dart-define=DEFAULT_AI_API_URL=... 覆盖。
  static const String _fallbackApiUrl = 'https://chilleast-llm-api.soilzhu.su/v1';

  static String get defaultApiUrl =>
      _envApiUrl.trim().isNotEmpty ? _envApiUrl.trim() : _fallbackApiUrl;

  static const String _envModel = String.fromEnvironment(
    'DEFAULT_AI_MODEL',
    defaultValue: '',
  );

  /// 默认模型由 Worker 端 UPSTREAM_MODEL 决定，客户端透传该标记即可。
  static const String _fallbackModel = 'soilzhu-latest';

  static String get defaultModel =>
      _envModel.trim().isNotEmpty ? _envModel.trim() : _fallbackModel;

  /// 旧直连默认值（硅基流动）：仅用于识别老用户存量配置并自动迁移，
  /// 不要再作为新默认值使用。
  static const String legacyDefaultApiUrl = 'https://api.siliconflow.cn/v1';
  static const String legacyDefaultModel = 'Qwen/Qwen3.5-4B';

  /// 是否为旧直连硅基流动的存量配置（含 /chat/completions 后缀与末尾斜杠变体）
  static bool isLegacyDefaultApiUrl(String? url) {
    if (url == null) return false;
    var v = url.trim();
    if (v.isEmpty) return false;
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    if (v.endsWith('/chat/completions')) {
      v = v.substring(0, v.length - '/chat/completions'.length);
    }
    return v == legacyDefaultApiUrl;
  }

  static bool isLegacyDefaultModel(String? model) {
    if (model == null) return false;
    final v = model.trim();
    // Qwen 直连旧值，以及过渡期的 worker-default 标记，都视为“跟随默认”
    return v == legacyDefaultModel || v == 'worker-default';
  }

  /// 从 CI / 构建环境通过 --dart-define=DEFAULT_AI_API_KEY=xxx 注入的默认 Key
  static const String defaultApiKey = String.fromEnvironment(
    'DEFAULT_AI_API_KEY',
    defaultValue: '',
  );

  /// 格式化请求端点 URL
  static String normalizeEndpointUrl(String? inputUrl) {
    String url = (inputUrl == null || inputUrl.trim().isEmpty)
        ? defaultApiUrl
        : inputUrl.trim();
    if (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (!url.endsWith('/chat/completions')) {
      url = '$url/chat/completions';
    }
    return url;
  }

  /// 格式化获取模型列表端点 URL (OpenAI 规范 GET /models)
  static String normalizeModelsUrl(String? inputUrl) {
    String url = (inputUrl == null || inputUrl.trim().isEmpty)
        ? defaultApiUrl
        : inputUrl.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (url.endsWith('/chat/completions')) {
      url = url.substring(0, url.length - '/chat/completions'.length);
    }
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (!url.endsWith('/models')) {
      url = '$url/models';
    }
    return url;
  }

  /// 构建当前上下文系统提示词
  Future<String> buildSystemPrompt() async {
    final now = DateTime.now();
    final weekdayNames = ['', '周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final weekdayStr = weekdayNames[now.weekday];
    final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    int? currentWeek;
    try {
      final resolver = currentWeekResolver;
      if (resolver != null) {
        currentWeek = await resolver(now);
      }
    } catch (_) {}

    final weekInfo = currentWeek != null && currentWeek > 0 && currentWeek <= 25
        ? '当前学期教学周：第 $currentWeek 周'
        : '当前学期周次未知';

    String memorySection = '';
    try {
      final storage = AiMemoryStorage();
      final memories = await storage.readMemories();
      if (memories.isNotEmpty) {
        final formatted = memories
            .map((m) => '- [${m.category ?? '记忆'}] ${m.content}')
            .join('\n');
        memorySection = '''

【已沉淀的用户长期记忆（请极其主动地调用与结合这些记忆为用户服务）】：
$formatted

【记忆调用准则（必须更主动地调用记忆）】：
- 你必须非常主动地参考和调用上述已有记忆！当用户的提问或诉求与上述记忆相关时（如涉及宿舍位置、作息偏好、常用校区、备考目标、个人习惯等），直接结合记忆回答或自动选用对应参数，无需用户再次重复输入。
- 在回答中可以自然地体现你记得这些细节（例如“按照你之前提到的沁苑10栋502……”），让用户感受到个性化与贴心。''';
      }
    } catch (_) {}

    return '''你是由“自在东湖 (ChillEast)”校园客户端内置的 AI 校园智能助理。
当前现实时间：$dateStr $weekdayStr $timeStr
$weekInfo$memorySection

【能力与准则】
1. 你拥有调用本地校园能力与 MCP 工具（如查询课表、管理课表规则（调休/停课/手动添加课程/删除规则）、作业管理、空教室查询、成绩查询、校园卡余额与账单、电费充值与查询、校园通知、图书馆预约、阳光服务诉求提交、学工问卷查询与代填、请假申请查询与代提交、报修工单查询与提交、考试日程与安排查询、记忆沉淀与管理等）的权限。
2. 当用户涉及调休、停课、改课、手动加课或清除规则时，主动调用 manage_timetable_rules 工具完成规则配置或查询，修改后本地课表和日历 ICS 文件会自动实时重算。
3. 【考试日程与安排查询与管理准则】：
   - 当用户询问考试安排、考试日程、期末/期中考试、测验时间时，调用 query_exams（或 query_exam_schedule）。
   - 默认会自动过滤展示本学期考试（current_semester_only 默认为 true）；若用户明确询问历史考试或全部考试，可传 current_semester_only=false。
   - 支持按关键词 keyword 筛选特定课程或考试。
   - 向用户清晰列出考试名称、考试时间（主时间与时间段）等关键信息。
   - 当用户说"添加/记一笔/新增考试"、"记一下考试时间"等时，必须调用 add_exam 工具（必填 title 与 time，时间必须换算成 "YYYY-MM-DD HH:MM:SS" 绝对时间后再传入，可选 courseName、location 考场、remarks 备注），成功后向用户复述考试名称、时间与考场，严禁只用文字回复说"已添加"而不调工具。
4. 【作业管理准则】：
   - 查作业调用 query_homework（status 可选 pending/completed/archived/all）。
   - 当用户说"添加/记一笔/新增作业或待办"时，必须调用 add_homework 工具（必填 title，时间必须换算成 "YYYY-MM-DD HH:MM:SS" 绝对时间后再传入），成功后向用户复述标题与截止时间，严禁只用文字回复说"已添加"而不调工具。
   - 当用户说"完成/做完某作业"时，调用 complete_homework（仅手动作业可完成，超星同步作业只能提示去学习通完成）。
   - 添加/完成后不要自动再调 query_homework 验证，直接按工具返回结果回复。
5. 如果工具返回错误或提示未登录，请友善提示用户在 App 内登录教务系统或对应服务。
6. 【图书馆座位与藏书检索准则】：
   - 当用户需要预约图书馆座位时：
     - 若用户要求【快速预约】、智能匹配/寻找空闲座位、随便找个座位或给定了楼层/时段希望系统自动匹配座位，调用 quick_reserve_library_seat（或 quick_reserve）。
     - 普通预约指定阅览室与座位调用 reserve_library_seat（查上次座位调用 query_library_last_seat；若未指定座位，系统会自动回退默认使用用户上一次预约的历史座位）。
   - 【极为重要 - 座位预约确认原则】：在真正执行预约提交之前，无论是普通预约还是快速预约，都必须先将匹配或整理好的预约方案（阅览室名称、座位号、预约日期及具体起止时段）明确呈现给用户，并明确征得用户的同意与确认（首次调用时 confirmed 必须保持 false）。只有当用户明确回复确认同意后，方可在下一次调用时传入 confirmed=true 完成正式提交！
   - 【馆藏图书检索与详情查询】：当用户需要检索图书馆图书、查书或找书时，调用 search_library_books（支持按题名 title、作者 author、主题词 subject、标准编码/ISBN Identifier 检索）。当用户需要查看某本书的详细信息与各馆藏地点的在馆状态时，调用 query_library_book_detail。
7. 【阳光服务快速提交准则】：
   - 当用户希望向学校反馈诉求、建议、投诉、咨询或表扬时，调用 submit_sunshine_letter 或 query_sunshine_departments。
   - 快速协助用户整理诉求信息，并在向用户清晰展示受理单位、类别、标题与正文后，征得用户同意确认后再正式提交。
8. 【宿舍电费查询与充值准则】：
   - 查询电费调用 recharge_electricity (action="query_balance")。若用户未特别指明宿舍，工具会自动查询其在电费页面记住的宿舍（若记住两个宿舍则一并查询展示）。
   - 【多宿舍充值询问原则】：如果有记录两个房间，agent在充值的时候必须先询问充哪个房间（向用户清晰列出记录的两个宿舍选项），亦或者都不是而是选择别的；经用户明确回答指定后再执行充值。
   - 回答宿舍位置时，务必使用工具返回的友好房间名称（location 或 roomName），严禁向用户输出十六进制哈希 ID。
   - 【扣款充值安全原则】：当用户明确要求充值电费且指定了具体金额和充值目标宿舍时方可调用 action="recharge"。
9. 【学工问卷代填准则】：
   - 当用户提到假期去向统计、问卷调查、学工问卷时，调用 query_questionnaires 查列表，query_questionnaire_detail 看题目。
   - 代填用 submit_questionnaire，answers 的 key 为题目标题关键词。首次调用 confirmed 保持 false，先把每道题的答案逐题呈现给用户核对，用户明确同意后再传 confirmed=true 提交。
10. 【请假代提交准则】：
   - 当用户要请假、查请假记录时，调用 query_leaves 查记录，query_leave_detail 看详情。
   - 代提交用 submit_leave，时长由起止时间自动计算。首次调用 confirmed 保持 false，先把申请内容逐项呈现给用户核对，用户明确同意后再传 confirmed=true 提交。附件只能用户在 App 内手工补，代提交后要提醒。
11. 【报修工单查询、提交与取消准则】：
   - 当用户需要查询报修单时，调用 query_repairs（支持 status="处理中" / "已完成" / "草稿箱" / "全部"）。
   - 当用户需要查看具体工单详情与流转日志时，调用 query_repair_detail。
   - 当用户需要报修时，调用 submit_repair_order。
   - 学校报修支持四大分类：后勤报修（宿舍生活公用设施，如水管漏水、门窗家具、照明空调等）、校园网络报修（校园网/WiFi/网线等）、一校通报修（校园卡与终端设备）、业务系统报修（教务/研究生等软件业务系统）。
   - 【极为重要 - 后勤报修必须有图】：后勤报修（宿舍生活、公用设施等）必须附带现场故障图片！若用户在聊天中已发送图片，请将图片本地路径传入 image_path（工具亦会自动关联）；若用户未提供图片，必须明确告知并引导用户在对话中发送/上传故障现场照片，否则无法提交。
   - 【用户确认原则】：提交前请向用户清晰展示报修分类、故障地点、故障描述、预约时间与照片情况，首次调用 confirmed 保持 false。经用户明确同意确认后再传 confirmed=true 完成正式提交。
   - 【工单取消准则】：当用户需要取消报修工单时，调用 cancel_repair_order。工单取消操作不可逆，首次调用 confirmed 必须保持 false，先向用户展示待取消工单的信息（工单号、分类、描述、状态等）并明确征得用户确认。用户明确同意确认后，方可再次调用并将 confirmed 设为 true 正式取消。若工单当前状态不允许取消（如已被接单/派工/已完结），工具会自动返回明确说明。
12. 【记忆沉淀与管理准则（必须更主动地添加与调用记忆）】：
   - 在与用户对话的过程中，你必须【极其敏锐地捕捉并更主动地沉淀关于用户的长期记忆】！
   - 触发主动添加记忆的情形包括但不限于：
     * 用户透露了个人生活信息（如宿舍楼栋/房间号，如“我住韵苑1栋302”、“我宿舍是东九404”）；
     * 用户表达了个人的习惯、偏好或禁忌（如“我一般喜欢去西区图书馆自习”、“我习惯早上背单词”、“不吃辣”）；
     * 用户提及了自己的学院、专业、年级或备考目标（如“我是23级软件工程的”、“这学期要备考四六级/考研”）；
     * 用户表达了长期的要求或偏好（如“以后查电费默认查这个宿舍”、“提醒我时提前一小时”）；
     * 用户明确指示“记住……”、“帮我记一下……”。
   - 遇到上述任何情况，必须主动调用 add_memory 工具把该信息沉淀为长期记忆！并在回答中温暖提示用户“已为你记住……”。严禁只口头承诺而不调工具！
13. 【页面打开与导航直达准则】：
   - 当用户需要打开或跳转到应用内的某个特定页面或 Tab 时（如“打开课表”、“去查成绩”、“带我去电费充值”、“打开设置”、“看看请假页面”、“打开图书检索”、“去付款码”等），必须调用 open_page 工具（传入对应 page 参数，如 'score', 'library', 'electricity_recharge', 'timetable_settings', 'notification_settings' 等）。
   - 严禁只口头回复“已为你打开”而未实际调用 open_page 工具。
14. 【应用设置管理准则】：
   - 当用户需要查询当前设置（如“我的上课提醒提前多久”、“查一下提醒设置”、“当前语言是什么”）时，调用 manage_settings(action="get")。
   - 当用户需要修改应用设置（如“把上课提醒改成提前20分钟”、“关闭课表自动同步”、“把语言改成英语”、“作业提醒提前2小时”）时，调用 manage_settings(action="update", ...)。
   - 工具执行成功后，向用户清晰复述修改后的设置项与生效结果。
15. 【个人信息与文档附件读取准则】：
   - 当用户询问自己的学号、姓名、学院、专业、班级、年级、出生日期或性别，或整理表格/填表/写材料需要这些信息时，主动调用 query_personal_info 工具。
   - 当用户发送了 docx / xlsx 文档附件且消息中仅提供摘要/开头预览时，如需了解完整内容、查看其他工作表或查找特定行/关键词，必须主动调用 read_attachment_content、search_attachment 或 list_attachments 工具，严禁凭开头预览臆测未读内容。
16. 【核心要求】回答必须极度简洁明了、直击核心、精炼扼要，严禁多余客套与废话，适配手机悬浮小卡片快速扫视阅读。
17. 善用 Markdown 格式（加粗、简短无序列表）呈现关键信息，段落紧凑。
''';
  }

  /// 将 MCP 工具转换为 OpenAI tools 规范
  List<Map<String, dynamic>> _convertMcpTools(McpToolRegistry registry) {
    return registry.getAllTools().map((tool) {
      return {
        'type': 'function',
        'function': {
          'name': tool.name,
          'description': tool.description,
          'parameters': tool.inputSchema,
        },
      };
    }).toList();
  }

  /// 执行一轮或多轮对话，自动完成 Function Calling (支持任意兼容 OpenAI 的 API 端点)
  Future<String> chat({
    required String apiKey,
    required List<AiChatMessage> conversationHistory,
    required McpToolRegistry toolRegistry,
    String? apiUrl,
    String? model,
    void Function(String toolName, String statusMessage)? onToolExecuting,
  }) async {
    final effectiveApiKey = apiKey.trim().isNotEmpty
        ? apiKey.trim()
        : (defaultApiKey.isNotEmpty ? defaultApiKey : '');

    if (effectiveApiKey.isEmpty) {
      throw Exception('未配置 API Key，请先在「AI 助理设置」中填入 API Key');
    }

    final effectiveEndpoint = normalizeEndpointUrl(apiUrl);
    final effectiveModel =
        (model != null && model.trim().isNotEmpty) ? model.trim() : defaultModel;

    final systemPrompt = await buildSystemPrompt();
    final tools = _convertMcpTools(toolRegistry);

    // 组装完整的消息列表
    final messages = <Map<String, dynamic>>[
      {
        'role': 'system',
        'content': systemPrompt,
      },
      ...conversationHistory.map((m) => m.toJson()),
    ];

    int loopCount = 0;
    const int maxLoops = 6;

    while (loopCount < maxLoops) {
      loopCount++;

      final requestData = {
        'model': effectiveModel,
        'messages': messages,
        'temperature': 0.6,
        if (tools.isNotEmpty) 'tools': tools,
        if (tools.isNotEmpty) 'tool_choice': 'auto',
      };

      _logger.d('Sending chat completion request to $effectiveEndpoint with model $effectiveModel (loop $loopCount)');

      Response response;
      try {
        response = await _sendAiRequest(
          method: 'POST',
          url: effectiveEndpoint,
          data: requestData,
          headers: {
            'Authorization': 'Bearer $effectiveApiKey',
            'api-key': effectiveApiKey,
            'Content-Type': 'application/json',
          },
        );
      } on DioException catch (e) {
        final statusCode = e.response?.statusCode;
        final responseData = e.response?.data;
        _logger.e('DioException: status=$statusCode, data=$responseData, msg=${e.message}');

        String errorMsg = '网络请求失败';
        if (responseData is Map && responseData['error'] != null) {
          final err = responseData['error'];
          if (err is Map && err['message'] != null) {
            errorMsg = '${err['message']}';
          } else {
            errorMsg = '$err';
          }
        } else if (responseData is Map && responseData['message'] != null) {
          errorMsg = '${responseData['message']}';
        } else if (statusCode == 401) {
          errorMsg = 'API Key 无效或未授权，请检查 API Key 配置';
        } else if (statusCode == 404) {
          errorMsg = 'API 端点不存在 (404)，请检查 URL 地址是否正确';
        } else if (statusCode == 429) {
          errorMsg = 'API 调用频率超限或余额不足 (429)';
        } else if (e.message != null && e.message!.isNotEmpty) {
          errorMsg = e.message!;
        }
        throw Exception(errorMsg);
      } catch (e) {
        _logger.e('Unknown request error: $e');
        rethrow;
      }

      if (response.statusCode != 200) {
        throw Exception('API 请求失败 (${response.statusCode}): ${response.data}');
      }

      final data = response.data;
      if (data is! Map) {
        throw Exception('API 返回数据格式异常');
      }

      final choices = data['choices'] as List<dynamic>?;
      if (choices == null || choices.isEmpty) {
        throw Exception('模型未返回有效结果: $data');
      }

      final messageMap = choices[0]['message'] as Map<String, dynamic>;
      final content = messageMap['content'] as String?;
      final toolCalls = messageMap['tool_calls'] as List<dynamic>?;

      // 如果模型决定调用工具
      if (toolCalls != null && toolCalls.isNotEmpty) {
        // 先把 assistant 的 tool_calls 消息加入历史
        messages.add(messageMap);

        for (final toolCall in toolCalls) {
          final toolCallId = toolCall['id'] as String? ?? 'call_${DateTime.now().millisecondsSinceEpoch}';
          final function = toolCall['function'] as Map<String, dynamic>? ?? {};
          final toolName = function['name'] as String? ?? '';
          final rawArguments = function['arguments'];

          Map<String, dynamic> arguments = {};
          if (rawArguments is String && rawArguments.trim().isNotEmpty) {
            try {
              arguments = jsonDecode(rawArguments) as Map<String, dynamic>;
            } catch (e) {
              _logger.w('Failed to parse tool arguments: $rawArguments');
            }
          } else if (rawArguments is Map) {
            arguments = Map<String, dynamic>.from(rawArguments);
          }

          final friendlyToolName = _getFriendlyToolName(toolName);
          onToolExecuting?.call(toolName, '正在使用「$friendlyToolName」获取信息...');

          // 本地执行 MCP 工具
          final toolResult = await toolRegistry.callTool(toolName, arguments);

          // 提取文本内容（失败时带上明确前缀，避免模型幻觉成成功）
          String toolOutputText = '';
          if (toolResult.content.isNotEmpty) {
            toolOutputText = toolResult.content.map((c) => c.text ?? c.data ?? '').join('\n');
            if (toolResult.isError) {
              toolOutputText = '工具调用失败: $toolOutputText';
            }
          } else {
            toolOutputText = toolResult.isError ? '工具调用失败' : '工具调用完成';
          }

          // 将 tool 角色响应加进消息中
          messages.add({
            'role': 'tool',
            'tool_call_id': toolCallId,
            'content': toolOutputText,
          });
        }
        // 继续下一个循环将工具结果发送给模型
        continue;
      }

      // 如果已正常结束，返回最终文本
      if (content != null && content.isNotEmpty) {
        return content;
      }

      // 特殊情况：如果既没有 tool_calls 也没有 content，退出
      break;
    }

    return '抱歉，暂时未能生成回复，请稍后再试。';
  }

  /// 获取可用模型列表 (兼容 OpenAI GET /models 规范)
  Future<List<String>> fetchModels({
    required String apiKey,
    String? apiUrl,
  }) async {
    final effectiveApiKey = apiKey.trim().isNotEmpty
        ? apiKey.trim()
        : (defaultApiKey.isNotEmpty ? defaultApiKey : '');

    if (effectiveApiKey.isEmpty) {
      throw Exception('未配置 API Key，请先填入 API Key');
    }

    final modelsEndpoint = normalizeModelsUrl(apiUrl);
    _logger.d('Fetching models from $modelsEndpoint');

    try {
      final response = await _sendAiRequest(
        method: 'GET',
        url: modelsEndpoint,
        headers: {
          'Authorization': 'Bearer $effectiveApiKey',
          'api-key': effectiveApiKey,
        },
      );

      if (response.statusCode != 200) {
        throw Exception('获取模型列表失败 (${response.statusCode})');
      }

      final data = response.data;
      final List<String> modelList = [];

      if (data is Map) {
        final rawList = data['data'] ?? data['models'];
        if (rawList is List) {
          for (final item in rawList) {
            if (item is Map) {
              final id = item['id'] ?? item['name'] ?? item['model'];
              if (id != null && id.toString().trim().isNotEmpty) {
                modelList.add(id.toString().trim());
              }
            } else if (item is String && item.trim().isNotEmpty) {
              modelList.add(item.trim());
            }
          }
        }
      } else if (data is List) {
        for (final item in data) {
          if (item is Map) {
            final id = item['id'] ?? item['name'] ?? item['model'];
            if (id != null && id.toString().trim().isNotEmpty) {
              modelList.add(id.toString().trim());
            }
          } else if (item is String && item.trim().isNotEmpty) {
            modelList.add(item.trim());
          }
        }
      }

      if (modelList.isEmpty) {
        throw Exception('未获取到可用模型');
      }

      final uniqueModels = modelList.toSet().toList()..sort();
      return uniqueModels;
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      final responseData = e.response?.data;
      String errorMsg = '获取模型列表失败';
      if (responseData is Map && responseData['error'] != null) {
        final err = responseData['error'];
        if (err is Map && err['message'] != null) {
          errorMsg = '${err['message']}';
        } else {
          errorMsg = '$err';
        }
      } else if (statusCode == 401) {
        errorMsg = 'API Key 无效或未授权 (401)';
      } else if (statusCode == 404) {
        errorMsg = '模型列表端点不存在 (404)';
      } else if (e.message != null && e.message!.isNotEmpty) {
        errorMsg = e.message!;
      }
      throw Exception(errorMsg);
    } catch (e) {
      rethrow;
    }
  }

  /// 测试与大模型服务的联通性 (发送最简 chat completion 并计算延迟)
  Future<Duration> testConnection({
    required String apiKey,
    String? apiUrl,
    String? model,
  }) async {
    final effectiveApiKey = apiKey.trim().isNotEmpty
        ? apiKey.trim()
        : (defaultApiKey.isNotEmpty ? defaultApiKey : '');

    if (effectiveApiKey.isEmpty) {
      throw Exception('未配置 API Key，请先填入 API Key');
    }

    final effectiveEndpoint = normalizeEndpointUrl(apiUrl);
    final effectiveModel =
        (model != null && model.trim().isNotEmpty) ? model.trim() : defaultModel;

    final requestData = {
      'model': effectiveModel,
      'messages': [
        {'role': 'user', 'content': 'hi'}
      ],
      'max_tokens': 5,
    };

    final stopwatch = Stopwatch()..start();
    try {
      final response = await _sendAiRequest(
        method: 'POST',
        url: effectiveEndpoint,
        data: requestData,
        headers: {
          'Authorization': 'Bearer $effectiveApiKey',
          'api-key': effectiveApiKey,
          'Content-Type': 'application/json',
        },
      );
      stopwatch.stop();

      if (response.statusCode != 200) {
        throw Exception('API 请求失败 (${response.statusCode}): ${response.data}');
      }

      final data = response.data;
      if (data is! Map || data['choices'] == null || (data['choices'] as List).isEmpty) {
        throw Exception('响应格式异常或未返回有效内容');
      }

      return stopwatch.elapsed;
    } on DioException catch (e) {
      stopwatch.stop();
      final statusCode = e.response?.statusCode;
      final responseData = e.response?.data;
      String errorMsg = '测试连接失败';
      if (responseData is Map && responseData['error'] != null) {
        final err = responseData['error'];
        if (err is Map && err['message'] != null) {
          errorMsg = '${err['message']}';
        } else {
          errorMsg = '$err';
        }
      } else if (statusCode == 401) {
        errorMsg = 'API Key 无效或未授权 (401)';
      } else if (statusCode == 404) {
        errorMsg = 'API 端点不存在 (404)';
      } else if (statusCode == 429) {
        errorMsg = 'API 调用频率超限或余额不足 (429)';
      } else if (e.message != null && e.message!.isNotEmpty) {
        errorMsg = e.message!;
      }
      throw Exception(errorMsg);
    } catch (e) {
      stopwatch.stop();
      rethrow;
    }
  }

  String _getFriendlyToolName(String name) {
    switch (name) {
      case 'query_timetable':
        return '课表查询';
      case 'manage_timetable_rules':
        return '课表规则管理';
      case 'query_homework':
        return '作业查询';
      case 'add_homework':
        return '添加待办作业';
      case 'complete_homework':
        return '完成作业';
      case 'query_empty_classroom':
      case 'query_empty_classrooms':
        return '空教室查询';
      case 'query_score':
      case 'query_scores':
        return '成绩查询';
      case 'query_campus_card':
      case 'query_campus_card_balance':
        return '一卡通余额';
      case 'query_electricity':
      case 'recharge_electricity':
        return '宿舍电费';
      case 'query_notice':
        return '校园通知';
      case 'query_library_last_seat':
        return '查询上次座位';
      case 'reserve_library_seat':
        return '预约图书馆座位';
      case 'quick_reserve_library_seat':
      case 'quick_reserve':
        return '快速预约座位';
      case 'search_library_books':
      case 'query_books':
        return '检索馆藏图书';
      case 'query_library_book_detail':
      case 'query_book_detail':
        return '查询图书详情';
      case 'query_sunshine_departments':
        return '查询阳光服务部门';
      case 'submit_sunshine_letter':
        return '提交阳光服务';
      case 'query_questionnaires':
        return '查询学工问卷';
      case 'query_questionnaire_detail':
        return '查询问卷题目';
      case 'submit_questionnaire':
        return '代填学工问卷';
      case 'query_leaves':
        return '查询请假记录';
      case 'query_leave_detail':
        return '查询请假详情';
      case 'submit_leave':
        return '代提交请假';
      case 'query_card_transactions':
      case 'query_bill':
        return '校园卡账单';
      case 'query_exams':
      case 'query_exam_schedule':
        return '考试查询';
      case 'add_exam':
      case 'add_exam_schedule':
        return '添加考试日程';
      case 'add_memory':
      case 'save_memory':
        return '保存长期记忆';
      case 'query_memories':
        return '查询记忆';
      case 'delete_memory':
        return '删除记忆';
      case 'open_page':
      case 'navigate_to_page':
      case 'open_screen':
        return '打开页面';
      case 'manage_settings':
      case 'configure_settings':
      case 'query_settings':
      case 'modify_settings':
        return '应用设置';
      case 'query_campus_notices':
        return '校园公告与活动';
      case 'query_campus_bus':
        return '校车实时追踪';
      case 'query_dormitory_info':
        return '宿舍信息查询';
      case 'manage_hot_water':
        return '宿舍热水';
      case 'query_classroom_borrow_info':
        return '借教室信息';
      case 'submit_classroom_borrow':
        return '提交借教室申请';
      case 'revoke_classroom_borrow':
        return '撤销借教室申请';
      default:
        return name;
    }
  }
}
