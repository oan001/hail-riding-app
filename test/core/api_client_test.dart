import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hail_riding/core/errors/app_exception.dart';
import 'package:hail_riding/core/network/api_client.dart';
import 'package:hail_riding/core/network/interceptors/auth_interceptor.dart';
import 'package:hail_riding/core/network/interceptors/retry_interceptor.dart';
import 'package:hail_riding/features/ride/data/datasources/ride_remote_data_source.dart';

typedef Responder = ResponseBody Function(RequestOptions options);

class ScriptedAdapter implements HttpClientAdapter {
  ScriptedAdapter(this.script);

  final List<Responder> script;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final index = requests.length - 1;
    return script[index < script.length ? index : script.length - 1](options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody json(int status, Object body) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

Responder respond(int status, Object body) => (_) => json(status, body);

Responder offline() => (o) => throw DioException.connectionError(
      requestOptions: o,
      reason: 'offline',
      error: const SocketException('offline'),
    );

void main() {
  late ScriptedAdapter adapter;
  late ApiClient api;
  var token = 'token-1';
  var refreshCalls = 0;

  void setUpClient(List<Responder> script) {
    adapter = ScriptedAdapter(script);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    dio.interceptors.addAll([
      AuthInterceptor(
        dio: dio,
        readToken: () async => token,
        refreshToken: () async {
          refreshCalls++;
          return token = 'token-2';
        },
      ),
      RetryInterceptor(dio: dio, maxRetries: 3, delay: (_) async {}),
    ]);
    api = ApiClient(dio);
  }

  setUp(() {
    token = 'token-1';
    refreshCalls = 0;
  });

  test('retries a GET on 503 and returns the eventual response', () async {
    setUpClient([
      respond(503, {}),
      respond(503, {}),
      respond(200, {'ok': true}),
    ]);

    final body = await api.get('/api/rides/1');

    expect(body, {'ok': true});
    expect(adapter.requests, hasLength(3));
  });

  test('does not retry a POST without an idempotency key', () async {
    setUpClient([respond(503, {}), respond(200, {'ok': true})]);

    await expectLater(api.post('/api/rides/estimate'), throwsA(isA<ServerException>()));
    expect(adapter.requests, hasLength(1));
  });

  test('retries a POST with an idempotency key, reusing the same key', () async {
    setUpClient([respond(503, {}), respond(201, {'ok': true})]);

    await api.post('/api/rides', data: {}, idempotencyKey: 'key-1');

    expect(adapter.requests, hasLength(2));
    for (final r in adapter.requests) {
      expect(r.headers[ApiHeaders.idempotencyKey], 'key-1');
    }
  });

  test('maps a lost connection to NetworkException after retries run out', () async {
    setUpClient([offline()]);

    await expectLater(api.get('/api/rides/1'), throwsA(isA<NetworkException>()));
    expect(adapter.requests, hasLength(4));
  });

  test('maps timeouts to RequestTimeoutException', () async {
    setUpClient([
      (o) => throw DioException.receiveTimeout(
            timeout: const Duration(seconds: 1),
            requestOptions: o,
          ),
    ]);

    await expectLater(api.get('/x'), throwsA(isA<RequestTimeoutException>()));
  });

  test('turns a 409 error envelope into a ConflictException', () async {
    setUpClient([
      respond(409, {
        'error': {
          'code': 'ride_already_completed',
          'message': 'Already completed',
          'details': {'rideId': 'r1'},
        },
      }),
    ]);

    await expectLater(
      api.post('/api/rides/r1/cancel', idempotencyKey: 'k'),
      throwsA(isA<ConflictException>()
          .having((e) => e.code, 'code', 'ride_already_completed')
          .having((e) => e.details['rideId'], 'rideId', 'r1')),
    );
    expect(adapter.requests, hasLength(1));
  });

  test('maps 404 to NotFoundException', () async {
    setUpClient([respond(404, {})]);
    await expectLater(api.get('/x'), throwsA(isA<NotFoundException>()));
  });

  test('refreshes the token once on 401 and replays the request', () async {
    setUpClient([
      (o) => o.headers['Authorization'] == 'Bearer token-2'
          ? json(200, {'ok': true})
          : json(401, {}),
    ]);

    final body = await api.get('/x');

    expect(body, {'ok': true});
    expect(refreshCalls, 1);
    expect(adapter.requests.last.headers['Authorization'], 'Bearer token-2');
  });

  test('rejects a non-object JSON body', () async {
    setUpClient([respond(200, [1, 2, 3])]);
    await expectLater(api.get('/x'), throwsA(isA<UnexpectedResponseException>()));
  });

  test('reports a wrongly shaped payload as UnexpectedResponseException', () async {
    setUpClient([respond(200, {'status': 'ok', 'data': null})]);

    await expectLater(
      RideRemoteDataSource(api).getRide('r1'),
      throwsA(isA<UnexpectedResponseException>()),
    );
  });
}
