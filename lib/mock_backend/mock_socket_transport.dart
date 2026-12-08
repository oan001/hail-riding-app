import 'package:stream_channel/stream_channel.dart';

import '../core/realtime/socket_transport.dart';
import 'mock_ride_server.dart';

class MockSocketTransport implements SocketTransport {
  const MockSocketTransport(
    this.server, {
    this.handshakeDelay = const Duration(milliseconds: 150),
  });

  final MockRideServer server;
  final Duration handshakeDelay;

  @override
  Future<StreamChannel<String>> connect(Uri url) async {
    await Future<void>.delayed(handshakeDelay);
    return server.openSocket();
  }
}
