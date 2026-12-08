import 'package:stream_channel/stream_channel.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Opens a text-frame duplex channel. The real implementation is a WebSocket;
/// the mock backend provides an in-memory one with the same protocol.
abstract interface class SocketTransport {
  Future<StreamChannel<String>> connect(Uri url);
}

class WebSocketTransport implements SocketTransport {
  const WebSocketTransport();

  @override
  Future<StreamChannel<String>> connect(Uri url) async {
    final channel = WebSocketChannel.connect(url);
    await channel.ready;
    return channel.cast<String>();
  }
}
