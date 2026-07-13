import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../../core/constants/api_constants.dart';
import '../models/models.dart';

class WebSocketService {
  static final WebSocketService _instance = WebSocketService._internal();
  factory WebSocketService() => _instance;

  WebSocketService._internal();

  WebSocketChannel? _channel;
  Timer? _heartbeatTimer;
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
  void connect(String userId) {
    if (_isConnected) return;
    _manuallyDisconnected = false;

    final wsUriStr = '${ApiConstants.wsUrl}/$userId';
    debugPrint('Connecting to WebSocket: $wsUriStr');

    try {
      _channel = WebSocketChannel.connect(Uri.parse(wsUriStr));
      _isConnected = true;
      _startHeartbeat();

      _channel!.stream.listen(
        (data) {
          try {
            debugPrint('WebSocket Received: $data');
            final parsedData = jsonDecode(data);
            
            _rawStreamController.add(parsedData);

            if (parsedData['call_event'] != null) {
              return; // Bypass MessageModel mapping for call signaling
            }

            if (parsedData['type'] == 'ping') {
              return; // Ignore ping messages
            }

            final message = MessageModel(
              id: parsedData['id'].toString(),
              senderId: parsedData['sender_id'].toString(),
              receiverId: parsedData['receiver_id']?.toString() ?? '',
              senderName: parsedData['sender_name'] ?? (parsedData['sender_id'].toString() == userId ? 'Me' : 'User'),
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
          debugPrint('WebSocket Error: $error');
          _isConnected = false;
          _reconnect(userId);
        },
        onDone: () {
          debugPrint('WebSocket Connection Closed');
          _isConnected = false;
          _reconnect(userId);
        },
      );
    } catch (e) {
      debugPrint('WebSocket Connection failed: $e');
      _isConnected = false;
      _reconnect(userId);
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

  // Reconnection logic
  void _reconnect(String userId) {
    _heartbeatTimer?.cancel();
    Future.delayed(const Duration(seconds: 5), () {
      if (!_isConnected && !_manuallyDisconnected) {
        debugPrint('Attempting to reconnect WebSocket...');
        connect(userId);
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
    _channel?.sink.close();
    _channel = null;
    _isConnected = false;
    debugPrint('WebSocket Disconnected manually');
  }

  void dispose() {
    disconnect();
    _messageStreamController.close();
  }
}
