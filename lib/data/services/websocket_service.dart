import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../../core/constants/api_constants.dart';
import '../models/models.dart';
import 'api_service.dart';

class WebSocketService {
  static final WebSocketService _instance = WebSocketService._internal();
  factory WebSocketService() => _instance;

  WebSocketService._internal();

  WebSocketChannel? _channel;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  static const int _maxReconnectDelay = 40; // seconds
  final StreamController<MessageModel> _messageStreamController =
      StreamController<MessageModel>.broadcast();
  final StreamController<Map<String, dynamic>> _rawStreamController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<MessageModel> get messagesStream => _messageStreamController.stream;
  Stream<Map<String, dynamic>> get rawStream => _rawStreamController.stream;
  bool _isConnected = false;
  bool get isConnected => _isConnected;
  String? activeChatUserId;
  bool get isChatScreenActive => activeChatUserId != null;
  bool _manuallyDisconnected = false;

  // Connect to the WebSocket server
  // SECURITY: The WebSocket server now requires a valid JWT token for authentication.
  // The token is sent as a URL query parameter only for the initial WS handshake
  // (HTTP upgrade request). This is standard practice for WebSocket auth since
  // browsers cannot set custom headers on WebSocket connections.
  // After the handshake, the token is not retransmitted in the message stream.
  void connect(String token) {
    if (_isConnected) return;
    _manuallyDisconnected = false;
    _reconnectAttempts = 0; // Reset backoff counter on fresh connect

    // Token is passed as query param for the WS handshake (not for REST requests)
    final wsUriStr = '${ApiConstants.wsUrl}?token=${Uri.encodeQueryComponent(token)}';
    debugPrint('Connecting to authenticated WebSocket');

    try {
      _channel = WebSocketChannel.connect(Uri.parse(wsUriStr));
      _isConnected = true;
      _startHeartbeat();

      _channel!.stream.listen(
        (data) {
          try {
            final parsedData = jsonDecode(data);
            
            _rawStreamController.add(parsedData);

            if (parsedData['call_event'] != null) {
              return;
            }

            if (parsedData['type'] == 'ping') {
              return;
            }

            final message = MessageModel(
              id: parsedData['id'].toString(),
              senderId: parsedData['sender_id'].toString(),
              receiverId: parsedData['receiver_id']?.toString() ?? '',
              senderName: parsedData['sender_name'] ?? 'User',
              content: parsedData['content'] ?? '',
              type: MessageType.text,
              timestamp: parsedData['timestamp'] != null
                  ? (DateTime.tryParse(parsedData['timestamp'].toString()) ?? DateTime.now())
                  : DateTime.now(),
            );
            
            _messageStreamController.add(message);
          } catch (e) {
            debugPrint('Error parsing websocket data: $e');
          }
        },
        onError: (error) {
          debugPrint('WebSocket error: $error');
          _isConnected = false;
          _reconnect(closeCode: _channel?.closeCode);
        },
        onDone: () {
          final closeCode = _channel?.closeCode;
          final closeReason = _channel?.closeReason;
          debugPrint('WebSocket connection closed. Code: $closeCode, Reason: $closeReason');
          _isConnected = false;
          _reconnect(closeCode: closeCode);
        },
      );
    } catch (e) {
      debugPrint('WebSocket connection failed: $e');
      _isConnected = false;
      _reconnect();
    }
  }

  // Heartbeat to prevent Render from killing connection due to 55s inactivity
  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (timer) {
      if (_isConnected && _channel != null) {
        try {
          debugPrint('WebSocket: Sending heartbeat ping');
          _channel!.sink.add(jsonEncode({'type': 'ping', 'receiver_id': 'ping'}));
        } catch (_) {}
      }
    });
  }

  // Reconnection logic with exponential backoff to prevent battery drain
  // and server hammering when the server is temporarily unavailable.
  void _reconnect({int? closeCode}) {
    _heartbeatTimer?.cancel();
    _reconnectTimer?.cancel();

    if (_manuallyDisconnected) return;

    if (closeCode == 4001) {
      debugPrint('WebSocket unauthorized (4001). Attempting token refresh...');
      ApiService().restoreSession().then((refreshed) {
        if (refreshed) {
          final freshToken = ApiService().token;
          if (freshToken != null) {
            debugPrint('WebSocket: Token refreshed successfully. Reconnecting immediately...');
            _reconnectAttempts = 0;
            connect(freshToken);
          }
        } else {
          debugPrint('WebSocket: Token refresh failed. Stopping reconnection.');
        }
      });
      return;
    }

    _reconnectAttempts++;
    // Exponential backoff: 5s, 10s, 20s, 40s (max)
    final delaySec = min(_maxReconnectDelay, 5 * pow(2, _reconnectAttempts - 1).toInt());
    debugPrint('WebSocket reconnect attempt #$_reconnectAttempts in ${delaySec}s...');

    _reconnectTimer = Timer(Duration(seconds: delaySec), () {
      if (!_isConnected && !_manuallyDisconnected) {
        // Always use the CURRENT token from ApiService — the old token
        // may have expired during the connection lifetime (15 min JWT).
        final freshToken = ApiService().token;
        if (freshToken != null) {
          debugPrint('WebSocket reconnecting with fresh token...');
          connect(freshToken);
        } else {
          debugPrint('WebSocket reconnect skipped: no valid token.');
        }
      }
    });
  }

  // Send a message over WebSocket
  void sendMessage(String receiverId, String content) {
    if (_channel == null || !_isConnected) {
      debugPrint('Cannot send message, WebSocket is not connected');
      return;
    }

    final payload = {
      'receiver_id': receiverId,
      'content': content,
    };
    
    debugPrint('WebSocket Sending: $payload');
    _channel!.sink.add(jsonEncode(payload));
  }

  // Send raw Map payload (e.g. for call signaling)
  void sendRaw(Map<String, dynamic> data) {
    if (_channel == null || !_isConnected) {
      debugPrint('Cannot send raw payload, WebSocket is not connected');
      return;
    }
    debugPrint('WebSocket Sending Raw: $data');
    _channel!.sink.add(jsonEncode(data));
  }

  // Disconnect WebSocket
  void disconnect() {
    _manuallyDisconnected = true;
    _heartbeatTimer?.cancel();
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _isConnected = false;
    _reconnectAttempts = 0;
    debugPrint('WebSocket Disconnected manually');
  }

  void dispose() {
    disconnect();
    _messageStreamController.close();
    _rawStreamController.close();
  }
}
