import 'package:ChillEast/core/state/session_lifecycle_registry.dart';
import 'package:ChillEast/features/notice/models/message_model.dart';
import 'package:ChillEast/features/notice/providers/notice_provider.dart';
import 'package:ChillEast/features/notice/services/notice_service.dart';
import 'package:ChillEast/features/notice/services/notice_storage.dart';
import 'package:chilleast_core/chilleast_core.dart'
    show SessionExpiredException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNoticeService extends NoticeService {
  int fetchCalls = 0;
  Future<NoticeResult> Function()? onFetch;

  @override
  Future<NoticeResult> fetchMessageList({String? lastValue}) async {
    fetchCalls++;
    if (onFetch != null) {
      return onFetch!();
    }
    return const NoticeResult(messages: [], hasMore: false);
  }
}

class _FakeAuthGateway extends NoopSessionAuthGateway {
  int silentLoginCalls = 0;

  @override
  Future<void> silentLogin({String? username, String? password}) async {
    silentLoginCalls++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('NoticeState.copyWith clears nullable fields when null is passed', () {
    final initial = NoticeState(
      errorMessage: 'old error',
      nextLastValue: 'cursor-1',
    );
    final cleared = initial.copyWith(errorMessage: null, nextLastValue: null);
    expect(cleared.errorMessage, isNull);
    expect(cleared.nextLastValue, isNull);
  });

  test('NoticeNotifier loads cached notices immediately on init', () async {
    final cached = [
      const MessageModel(
        idCode: '1',
        title: '缓存通知',
        content: '内容',
        createrName: '教务处',
        sendTime: '2026-12-07 08:00',
        isRead: false,
        hasRedDot: true,
        countAll: 1,
        countRead: 0,
        uuid: 'u-cache',
      ),
    ];
    await NoticeStorage.saveItems(cached);

    final fakeService = _FakeNoticeService();
    final container = ProviderContainer(
      overrides: [
        noticeServiceProvider.overrideWithValue(fakeService),
      ],
    );
    addTearDown(container.dispose);

    container.read(noticeProvider);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    final state = container.read(noticeProvider);
    expect(state.messages.length, 1);
    expect(state.messages.first.uuid, 'u-cache');
  });

  test('NoticeNotifier retries once via silentLogin on SessionExpiredException',
      () async {
    final fakeService = _FakeNoticeService();
    final fakeAuth = _FakeAuthGateway();
    var attempt = 0;
    fakeService.onFetch = () async {
      attempt++;
      if (attempt == 1) {
        throw const SessionExpiredException('expired', '401');
      }
      return const NoticeResult(
        messages: [
          MessageModel(
            idCode: '2',
            title: '新通知',
            content: '正文',
            createrName: '学院',
            sendTime: '2026-12-07 09:00',
            isRead: false,
            hasRedDot: true,
            countAll: 5,
            countRead: 1,
            uuid: 'u-new',
          ),
        ],
        hasMore: false,
      );
    };

    final container = ProviderContainer(
      overrides: [
        noticeServiceProvider.overrideWithValue(fakeService),
        sessionLifecycleHooksProvider.overrideWithValue(
          SessionLifecycleHooks(authGatewayFactory: (_) => fakeAuth),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(noticeProvider.notifier).refresh();

    final state = container.read(noticeProvider);
    expect(fakeAuth.silentLoginCalls, 1);
    expect(fakeService.fetchCalls, 2);
    expect(state.hasLoaded, isTrue);
    expect(state.errorMessage, isNull);
    expect(state.messages.single.uuid, 'u-new');
  });
}
