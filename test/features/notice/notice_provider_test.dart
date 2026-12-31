import 'package:ChillEast/core/state/session_lifecycle_registry.dart';
import 'package:chilleast_core/chilleast_core.dart';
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
  final List<String?> lastValues = [];
  Future<NoticeResult> Function(String? lastValue)? onFetch;

  @override
  Future<NoticeResult> fetchMessageList({String? lastValue}) async {
    fetchCalls++;
    lastValues.add(lastValue);
    if (onFetch != null) {
      return onFetch!(lastValue);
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
    fakeService.onFetch = (_) async {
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

  test('NoticeNotifier.loadMore skips before initial refresh completes',
      () async {
    final fakeService = _FakeNoticeService();
    final container = ProviderContainer(
      overrides: [
        noticeServiceProvider.overrideWithValue(fakeService),
      ],
    );
    addTearDown(container.dispose);

    await container.read(noticeProvider.notifier).loadMore();
    expect(fakeService.fetchCalls, 0);
  });

  test('NoticeNotifier.loadMore deduplicates messages and stops on stuck cursor',
      () async {
    final fakeService = _FakeNoticeService();
    fakeService.onFetch = (lastValue) async {
      if (lastValue == null) {
        return const NoticeResult(
          messages: [
            MessageModel(
              idCode: '1',
              title: '通知1',
              content: '内容1',
              createrName: '教务处',
              sendTime: '2026-12-07 10:00',
              isRead: false,
              hasRedDot: true,
              countAll: 1,
              countRead: 0,
              uuid: 'u-1',
            ),
          ],
          nextLastValue: 'cursor-1',
          hasMore: true,
        );
      }
      if (lastValue == 'cursor-1') {
        return const NoticeResult(
          messages: [
            MessageModel(
              idCode: '1',
              title: '通知1',
              content: '内容1',
              createrName: '教务处',
              sendTime: '2026-12-07 10:00',
              isRead: false,
              hasRedDot: true,
              countAll: 1,
              countRead: 0,
              uuid: 'u-1',
            ),
            MessageModel(
              idCode: '2',
              title: '通知2',
              content: '内容2',
              createrName: '学院',
              sendTime: '2026-12-07 09:00',
              isRead: true,
              hasRedDot: false,
              countAll: 1,
              countRead: 1,
              uuid: 'u-2',
            ),
          ],
          nextLastValue: 'cursor-2',
          hasMore: true,
        );
      }
      return const NoticeResult(
        messages: [
          MessageModel(
            idCode: '2',
            title: '通知2',
            content: '内容2',
            createrName: '学院',
            sendTime: '2026-12-07 09:00',
            isRead: true,
            hasRedDot: false,
            countAll: 1,
            countRead: 1,
            uuid: 'u-2',
          ),
        ],
        nextLastValue: 'cursor-2',
        hasMore: true,
      );
    };

    final container = ProviderContainer(
      overrides: [
        noticeServiceProvider.overrideWithValue(fakeService),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(noticeProvider.notifier);
    await notifier.refresh();
    await notifier.loadMore();

    var state = container.read(noticeProvider);
    expect(state.messages.length, 2);
    expect(state.nextLastValue, 'cursor-2');
    expect(state.hasMore, isTrue);

    await notifier.loadMore();
    state = container.read(noticeProvider);
    expect(state.messages.length, 2);
    expect(state.hasMore, isFalse);
  });

  test('NoticeNotifier.loadMore retries once via silentLogin on SessionExpiredException',
      () async {
    final fakeService = _FakeNoticeService();
    final fakeAuth = _FakeAuthGateway();
    var loadMoreAttempt = 0;
    fakeService.onFetch = (lastValue) async {
      if (lastValue == null) {
        return const NoticeResult(
          messages: [
            MessageModel(
              idCode: '1',
              title: '通知1',
              content: '内容1',
              createrName: '教务处',
              sendTime: '2026-12-07 10:00',
              isRead: false,
              hasRedDot: true,
              countAll: 1,
              countRead: 0,
              uuid: 'u-1',
            ),
          ],
          nextLastValue: 'cursor-1',
          hasMore: true,
        );
      }
      loadMoreAttempt++;
      if (loadMoreAttempt == 1) {
        throw const SessionExpiredException('expired', '401');
      }
      return const NoticeResult(
        messages: [
          MessageModel(
            idCode: '2',
            title: '通知2',
            content: '内容2',
            createrName: '学院',
            sendTime: '2026-12-07 09:00',
            isRead: false,
            hasRedDot: true,
            countAll: 1,
            countRead: 0,
            uuid: 'u-2',
          ),
        ],
        nextLastValue: null,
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

    final notifier = container.read(noticeProvider.notifier);
    await notifier.refresh();
    await notifier.loadMore();

    final state = container.read(noticeProvider);
    expect(fakeAuth.silentLoginCalls, 1);
    expect(state.messages.length, 2);
    expect(state.hasMore, isFalse);
  });
}
