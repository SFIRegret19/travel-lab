import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/time/today_provider.dart';
import '../core/variant.dart';
import 'mock/mock_server.dart';
import 'mock/mock_settings.dart';
import 'travel_api.dart';

/// Вместо сети передаёт запрос заглушке сервера. Чтобы перейти на настоящий
/// сервер, достаточно убрать этот адаптер из [dioProvider].
class MockAdapter implements HttpClientAdapter {
  MockAdapter(this.server);

  final MockServer server;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => server.handle(options);

  @override
  void close({bool force = false}) {}
}

/// Riverpod по умолчанию сам повторяет упавшие запросы. Нам это мешает:
/// ошибку нужно показать пользователю и дать кнопку «Повторить».
Duration? noRetry(int retryCount, Object error) => null;

/// Проверка настоящего соединения перед каждым запросом (только v2): включили
/// авиарежим на телефоне — любой запрос получит ошибку сети, как у настоящего
/// сервера. В v1 сеть не проверяется, там остаётся ручной переключатель «Нет
/// сети» на демо-панели. В `flutter test` (там задана переменная FLUTTER_TEST)
/// сеть считается доступной, чтобы тесты не ходили в интернет. Хотя бы один из
/// адресов отвечает, значит сеть есть: так один заблокированный порт в
/// аудитории не превращает приложение в «офлайн».
final networkProbeProvider = Provider<Future<bool> Function()>(
  (ref) =>
      ref.read(appVariantProvider).isV2 &&
          !Platform.environment.containsKey('FLUTTER_TEST')
      ? _probeInternetCached
      : () async => true,
);

Future<bool>? _probeInFlight;
DateTime? _lastOnline;

/// Выдача шлёт несколько запросов подряд: общий ответ на всех и память на
/// пять секунд, чтобы не открывать сокеты на каждый запрос.
Future<bool> _probeInternetCached() {
  final seen = _lastOnline;
  if (seen != null &&
      DateTime.now().difference(seen) < const Duration(seconds: 5)) {
    return Future.value(true);
  }
  return _probeInFlight ??= _probeInternet().then((ok) {
    _probeInFlight = null;
    if (ok) _lastOnline = DateTime.now();
    return ok;
  });
}

const _probeHosts = [('1.1.1.1', 443), ('8.8.8.8', 53), ('77.88.8.8', 53)];

Future<bool> _probeInternet() async {
  Future<bool> reach((String, int) host) async {
    try {
      final socket = await Socket.connect(
        host.$1,
        host.$2,
        timeout: const Duration(seconds: 2),
      );
      socket.destroy();
      return true;
    } on Object {
      return false;
    }
  }

  // Сеть есть, как только ответил первый адрес; «нет», когда не ответил ни один.
  // Ждать все адреса нельзя: молчащий порт добавлял бы к оплате 2 секунды.
  final answer = Completer<bool>();
  var pending = _probeHosts.length;
  for (final host in _probeHosts) {
    reach(host).then((ok) {
      if (ok && !answer.isCompleted) answer.complete(true);
      if (--pending == 0 && !answer.isCompleted) answer.complete(false);
    });
  }
  return answer.future;
}

final mockServerProvider = Provider<MockServer>(
  (ref) => MockServer(
    settings: () => ref.read(mockSettingsProvider),
    today: () => ref.read(todayProvider),
    reachable: ref.read(networkProbeProvider),
  ),
);

final dioProvider = Provider<Dio>((ref) {
  return Dio(
      BaseOptions(
        baseUrl: apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
      ),
    )
    ..httpClientAdapter = MockAdapter(ref.watch(mockServerProvider))
    ..transformer = SyncTransformer();
});

final travelApiProvider = Provider<TravelApi>(
  (ref) => TravelApi(ref.watch(dioProvider)),
);
