import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'mock_ride_server.dart';

/// Plugs the mock server into Dio's transport slot, so interceptors, timeouts,
/// retries and error mapping run exactly as they would against a real API.
class MockHttpClientAdapter implements HttpClientAdapter {
  MockHttpClientAdapter(this.server);

  final MockRideServer server;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final settings = server.settings;
    final timeout = options.receiveTimeout ?? const Duration(seconds: 15);

    if (settings.latency > timeout) {
      await Future<void>.delayed(timeout);
      throw DioException.receiveTimeout(
        timeout: timeout,
        requestOptions: options,
      );
    }
    await Future<void>.delayed(settings.latency);

    if (settings.offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Simulated: no internet connection',
        error: const SocketException('Network is unreachable'),
      );
    }

    Object? body;
    if (requestStream != null) {
      final bytes = await requestStream.fold<List<int>>(
        <int>[],
        (all, chunk) => all..addAll(chunk),
      );
      if (bytes.isNotEmpty) body = jsonDecode(utf8.decode(bytes));
    }

    final response = server.handle(MockHttpRequest(
      method: options.method,
      path: options.uri.path,
      query: options.uri.queryParameters,
      headers: options.headers,
      body: body,
    ));

    return ResponseBody.fromString(
      jsonEncode(response.body),
      response.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
