import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../core/constants/api_constants.dart';
import 'api_service.dart';

class WebRTCService extends ChangeNotifier {
  final String channelId;
  final String userId;
  final bool enableVideo;

  WebSocketChannel? _channel;
  MediaStream? _localStream;

  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, MediaStream> _remoteStreams = {};
  final Map<String, List<RTCIceCandidate>> _queuedIceCandidates = {};
  final Map<String, bool> _remoteDescriptionSet = {};
  final Map<String, bool> _remoteScreenSharing = {};

  final List<String> activeUsers = [];
  final Set<String> speakingUsers = {};
  bool isMuted = false;
  bool isCameraEnabled = true;
  bool isScreenSharing = false;
  bool _isLeaving = false;
  final Set<String> _connectedPeers = {};
  MediaStream? _screenStream;

  // Expose ICE state for UI feedback
  String connectionStatus = 'Connecting...';
  Timer? _audioLevelTimer;
  Timer? _heartbeatTimer;
  Timer? _iceHealthTimer;
  bool isSpeakerphoneOn = false;
  String? _wsUrl; // stored for reconnect

  MediaStream? get localStream => _localStream;
  MediaStream? get screenStream => _screenStream;

  bool hasRemoteVideo(String remoteUserId) {
    final stream = _remoteStreams[remoteUserId.toLowerCase()];
    if (stream == null) return false;
    return stream.getVideoTracks().isNotEmpty;
  }

  String? get activeScreenShareUser {
    if (isScreenSharing) return userId;
    for (final uid in activeUsers) {
      if (hasRemoteVideo(uid)) {
        return uid;
      }
    }
    return null;
  }

  MediaStream? get firstRemoteStream =>
      _remoteStreams.isNotEmpty ? _remoteStreams.values.first : null;

  MediaStream? getRemoteStream(String remoteUserId) =>
      _remoteStreams[remoteUserId.toLowerCase()];

  bool isRemoteScreenSharing(String remoteUserId) =>
      _remoteScreenSharing[remoteUserId.toLowerCase()] ?? false;

  Map<String, MediaStream> get remoteStreams => Map.unmodifiable(_remoteStreams);

  WebRTCService({required this.channelId, this.enableVideo = false})
      : userId = (ApiService().currentUser?.id ??
                DateTime.now().millisecondsSinceEpoch.toString())
            .toLowerCase();
  List<dynamic> _customIceServers = [];

  Future<void> connect() async {
    _isLeaving = false;
    connectionStatus = 'Configuring ICE...';
    notifyListeners();

    // Safety delay to allow OS to release mic/camera hardware locks & signaling socket cleanups
    await Future.delayed(const Duration(milliseconds: 600));

    try {
      final response = await ApiService().dio.get('/calls/ice-servers');
      if (response.statusCode == 200 && response.data != null) {
        final rawServers = List<dynamic>.from(response.data);
        final List<Map<String, dynamic>> sanitized = [];
        for (var server in rawServers) {
          if (server is Map) {
            final urls = server['urls'];
            final username = server['username'];
            final credential = server['credential'];
            if (urls is List) {
              for (final u in urls) {
                final urlStr = u.toString();
                if (urlStr.startsWith('stun:')) {
                  sanitized.add({'urls': urlStr});
                } else if (urlStr.startsWith('turn:') || urlStr.startsWith('turns:')) {
                  if (username != null && credential != null) {
                    sanitized.add({
                      'urls': urlStr,
                      'username': username.toString(),
                      'credential': credential.toString(),
                    });
                  } else {
                    sanitized.add({'urls': urlStr});
                  }
                }
              }
            } else if (urls is String) {
              if (urls.startsWith('stun:')) {
                sanitized.add({'urls': urls});
              } else {
                if (username != null && credential != null) {
                  sanitized.add({
                    'urls': urls,
                    'username': username.toString(),
                    'credential': credential.toString(),
                  });
                } else {
                  sanitized.add({'urls': urls});
                }
              }
            }
          }
        }
        _customIceServers = sanitized;
        debugPrint('WebRTC: Loaded and sanitized custom ICE/TURN servers: $_customIceServers');
      }
    } catch (e) {
      debugPrint('WebRTC: Error loading custom ICE/TURN servers: $e');
    }

    if (_customIceServers.isEmpty) {
      _customIceServers = [
        {'urls': 'stun:stun.l.google.com:19302'},
        {'urls': 'stun:stun1.l.google.com:19302'},
        {'urls': 'stun:stun2.l.google.com:19302'},
        {'urls': 'stun:stun3.l.google.com:19302'},
        {'urls': 'stun:stun.cloudflare.com:3478'},
      ];
    }

    connectionStatus = 'Getting microphone...';
    notifyListeners();

    try {
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': enableVideo,
      });
      debugPrint('WebRTC: Got local stream');

      isSpeakerphoneOn = enableVideo;
      try {
        await Helper.setSpeakerphoneOn(isSpeakerphoneOn);
      } catch (e) {
        debugPrint('Speaker error: $e');
      }

      connectionStatus = 'Connecting to server...';
      notifyListeners();
    } catch (e) {
      connectionStatus = 'Mic/Camera error';
      notifyListeners();
      debugPrint('Error getting user media: $e');
      rethrow;
    }

    final wsBase = ApiConstants.baseUrl.startsWith('https')
        ? ApiConstants.baseUrl.replaceFirst('https', 'wss')
        : ApiConstants.baseUrl.replaceFirst('http', 'ws');
    _wsUrl = '$wsBase/voice/$channelId?token=$userId';
    _connectWebSocket(_wsUrl!);

    _startAudioLevelPolling();
    _startIceHealthMonitor();
  }

  void _connectWebSocket(String wsUrl) {
    if (_isLeaving) return;
    debugPrint('WebRTC: Connecting to $wsUrl');
    _channel = WebSocketChannel.connect(Uri.parse(wsUrl));
    _startHeartbeat(wsUrl);

    _channel?.stream.listen((message) {
      try {
        final data = jsonDecode(message as String);
        // Ignore heartbeat ping/pong messages
        if (data['type'] == 'ping' || data['type'] == 'pong') return;
        _handleSignalingMessage(data);
      } catch (e) {
        debugPrint('Signaling error: $e');
      }
    }, onDone: () {
      debugPrint('WebRTC: WebSocket closed');
      _heartbeatTimer?.cancel();
      if (!_isLeaving) {
        connectionStatus = 'Reconnecting...';
        notifyListeners();
        _reconnectSocket(wsUrl);
      } else {
        connectionStatus = 'Disconnected';
        notifyListeners();
      }
    }, onError: (error) {
      debugPrint('WebRTC: WebSocket error: $error');
      _heartbeatTimer?.cancel();
      if (!_isLeaving) {
        connectionStatus = 'Reconnecting...';
        notifyListeners();
        _reconnectSocket(wsUrl);
      } else {
        connectionStatus = 'Server error';
        notifyListeners();
      }
    });
  }

  void _startHeartbeat(String wsUrl) {
    _heartbeatTimer?.cancel();
    // Send ping every 10 seconds to keep WebSocket and NAT bindings alive
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (!_isLeaving && _channel != null) {
        try {
          _channel!.sink.add(jsonEncode({'type': 'ping'}));
        } catch (_) {
          // Socket closed; reconnect will handle it
        }
      }
    });
  }

  /// Periodically checks ICE connection health and restarts any dead connections.
  /// This ensures calls never drop as long as the user is in the call.
  void _startIceHealthMonitor() {
    _iceHealthTimer?.cancel();
    _iceHealthTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (_isLeaving) return;
      for (final entry in Map.of(_peerConnections).entries) {
        final nId = entry.key;
        final pc = entry.value;
        try {
          final connState = pc.connectionState;
          final iceConnState = pc.iceConnectionState;
          debugPrint('WebRTC: Health check $nId | ice=$iceConnState | conn=$connState');
          if (connState == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
              connState == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
              iceConnState == RTCIceConnectionState.RTCIceConnectionStateFailed ||
              iceConnState == RTCIceConnectionState.RTCIceConnectionStateDisconnected) {
            debugPrint('WebRTC: Health monitor restarting ICE for $nId');
            await restartIce(nId);
          }
        } catch (e) {
          debugPrint('WebRTC: Health check error for $nId: $e');
        }
      }
      // Also check if WebSocket is still alive
      if (_channel == null && _wsUrl != null) {
        debugPrint('WebRTC: Health monitor - WebSocket gone, reconnecting...');
        _connectWebSocket(_wsUrl!);
      }
    });
  }

  /// Close all peer connections without changing _isLeaving flag.
  /// Used before WebSocket reconnect so fresh room_users rebuilds them.
  Future<void> _closeAllPeerConnections() async {
    for (final entry in _peerConnections.entries) {
      try {
        await entry.value.close();
        await entry.value.dispose();
      } catch (_) {}
    }
    _peerConnections.clear();
    _remoteStreams.clear();
    _remoteDescriptionSet.clear();
    _queuedIceCandidates.clear();
    activeUsers.clear();
  }

  void _reconnectSocket(String wsUrl) {
    _heartbeatTimer?.cancel();
    // Retry after 2 seconds — aggressive reconnect for minimal downtime
    Future.delayed(const Duration(seconds: 2), () async {
      if (!_isLeaving && (_channel == null || connectionStatus == 'Reconnecting...')) {
        debugPrint('WebRTC: Attempting socket reconnect...');
        // Clean up all peer connections so fresh ones are created on room_users
        await _closeAllPeerConnections();
        notifyListeners();
        _connectWebSocket(wsUrl);
      }
    });
  }

  void _startAudioLevelPolling() {
    _audioLevelTimer =
        Timer.periodic(const Duration(milliseconds: 500), (timer) async {
      bool changed = false;
      bool localIsSpeaking = false;

      for (final entry in _peerConnections.entries) {
        final remoteUserId = entry.key;
        final pc = entry.value;
        bool isSpeaking = false;
        try {
          final stats = await pc.getStats();
          for (final stat in stats) {
            if (stat.type == 'inbound-rtp' && stat.values['kind'] == 'audio') {
              final lvl = stat.values['audioLevel'];
              if (lvl != null && (lvl is num) && lvl > 0.05) isSpeaking = true;
            }
            if (stat.type == 'media-source' && stat.values['kind'] == 'audio') {
              final lvl = stat.values['audioLevel'];
              if (lvl != null && (lvl is num) && lvl > 0.05 && !isMuted) localIsSpeaking = true;
            }
          }
        } catch (_) {}

        if (isSpeaking) { if (speakingUsers.add(remoteUserId)) changed = true; }
        else { if (speakingUsers.remove(remoteUserId)) changed = true; }
      }

      if (localIsSpeaking) { if (speakingUsers.add(userId)) changed = true; }
      else { if (speakingUsers.remove(userId)) changed = true; }

      if (changed) notifyListeners();
    });
  }

  Future<void> _processQueuedCandidates(String uid, RTCPeerConnection pc) async {
    final list = _queuedIceCandidates.remove(uid);
    if (list != null) {
      for (final c in list) {
        try { await pc.addCandidate(c); } catch (e) { debugPrint('Queue ICE error: $e'); }
      }
    }
  }

  void _handleSignalingMessage(Map<String, dynamic> data) async {
    try {
      final type = data['type'] as String?;
      final sender = (data['sender'] as String?)?.toLowerCase();
      debugPrint('WebRTC <<< $type from $sender');

      switch (type) {
        case 'room_users':
          final users = List<String>.from(data['users'] ?? []).map((u) => u.toLowerCase()).toList();
          debugPrint('WebRTC: Existing users in room: $users');
          for (final u in users) { if (!activeUsers.contains(u)) activeUsers.add(u); }
          notifyListeners();
          for (final u in users) {
            final isInitiator = userId.compareTo(u) > 0;
            debugPrint('WebRTC: room_users - setting up peer connection with $u (isInitiator: $isInitiator)');
            await _createPeerConnection(u, isInitiator: isInitiator);
          }
          break;

        case 'user_joined':
          final newUser = (data['user_id'] as String?)?.toLowerCase();
          if (newUser != null && !activeUsers.contains(newUser)) {
            activeUsers.add(newUser);
            notifyListeners();
            if (!_peerConnections.containsKey(newUser)) {
              final isInitiator = userId.compareTo(newUser) > 0;
              debugPrint('WebRTC: user_joined - setting up peer connection with $newUser (isInitiator: $isInitiator)');
              await _createPeerConnection(newUser, isInitiator: isInitiator);
            }
          }
          break;

        case 'user_left':
          final leftUser = (data['user_id'] as String?)?.toLowerCase();
          if (leftUser != null) {
            activeUsers.remove(leftUser);
            await _peerConnections[leftUser]?.close();
            _peerConnections.remove(leftUser);
            _remoteStreams.remove(leftUser);
            _queuedIceCandidates.remove(leftUser);
            _remoteDescriptionSet.remove(leftUser);
            connectionStatus = 'Other user left';
            notifyListeners();
          }
          break;

        case 'offer':
          if (sender != null) {
            debugPrint('WebRTC: Got offer from $sender');
            if (_peerConnections.containsKey(sender)) {
              await _peerConnections[sender]!.close();
              _peerConnections.remove(sender);
              _remoteDescriptionSet.remove(sender);
            }
            if (!activeUsers.contains(sender)) activeUsers.add(sender);
            await _createPeerConnection(sender, isInitiator: false);
            final pc = _peerConnections[sender]!;
            await pc.setRemoteDescription(RTCSessionDescription(data['sdp'] as String?, 'offer'));
            _remoteDescriptionSet[sender] = true;
            await _processQueuedCandidates(sender, pc);
            final answer = await pc.createAnswer();
            await pc.setLocalDescription(answer);
            _sendSignal({'type': 'answer', 'target': sender, 'sdp': answer.sdp});
            debugPrint('WebRTC: Sent answer to $sender');
          }
          break;

        case 'answer':
          if (sender != null) {
            debugPrint('WebRTC: Got answer from $sender');
            final pc = _peerConnections[sender];
            if (pc != null) {
              await pc.setRemoteDescription(RTCSessionDescription(data['sdp'] as String?, 'answer'));
              _remoteDescriptionSet[sender] = true;
              await _processQueuedCandidates(sender, pc);
            }
          }
          break;

        case 'ice_candidate':
          if (sender != null) {
            final cStr = data['candidate'] as String?;
            if (cStr == null || cStr.isEmpty) break;
            final candidate = RTCIceCandidate(cStr, data['sdpMid'] as String?, data['sdpMLineIndex'] as int?);
            final pc = _peerConnections[sender];
            if (pc != null && _remoteDescriptionSet[sender] == true) {
              try {
                await pc.addCandidate(candidate);
                debugPrint('WebRTC: Added ICE candidate from $sender successfully');
              } catch (e) {
                debugPrint('ICE add error from $sender: $e');
              }
            } else {
              debugPrint('WebRTC: Queueing ICE candidate from $sender (remote desc not set yet)');
              _queuedIceCandidates.putIfAbsent(sender, () => []).add(candidate);
            }
          }
          break;

        case 'renegotiate_request':
          if (sender != null) {
            debugPrint('WebRTC: Got renegotiate_request from $sender');
            final isInitiator = userId.compareTo(sender) > 0;
            if (isInitiator) {
              final pc = _peerConnections[sender];
              if (pc != null) {
                final offer = await pc.createOffer({
                  'offerToReceiveAudio': true,
                  'offerToReceiveVideo': true,
                });
                await pc.setLocalDescription(offer);
                _sendSignal({'type': 'offer', 'target': sender, 'sdp': offer.sdp});
              }
            }
          }
          break;
        case 'screen_share':
          if (sender != null) {
            final sharing = data['sharing'] as bool? ?? false;
            _remoteScreenSharing[sender] = sharing;
            notifyListeners();
          }
          break;
      }
    } catch (e, stackTrace) {
      debugPrint('WebRTC: Error handling signaling message: $e\n$stackTrace');
    }
  }

  Future<void> _createPeerConnection(String remoteUserId, {required bool isInitiator}) async {
    final nId = remoteUserId.toLowerCase();
    
    // Clean up any existing peer connection for this user first
    if (_peerConnections.containsKey(nId)) {
      debugPrint('WebRTC: Cleaning up existing PC for $nId before creating new one');
      try {
        await _peerConnections[nId]!.close();
        await _peerConnections[nId]!.dispose();
      } catch (e) {
        debugPrint('Error cleaning up existing PC: $e');
      }
      _peerConnections.remove(nId);
      _remoteStreams.remove(nId);
      _remoteDescriptionSet.remove(nId);
      _queuedIceCandidates.remove(nId);
    }

    final config = {
      'sdpSemantics': 'unified-plan',
      'iceServers': _customIceServers,
      'iceCandidatePoolSize': 10,
      // Support all connection paths (host, STUN, TURN fallback)
      'iceTransportPolicy': 'all',
    };

    final constraints = {
      'mandatory': {},
      'optional': [
        {'DtlsSrtpKeyAgreement': true},
      ],
    };

    debugPrint('WebRTC: Creating PC with $nId (initiator=$isInitiator)');
    final pc = await createPeerConnection(config, constraints);
    _peerConnections[nId] = pc;

    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        await pc.addTrack(track, _localStream!);
      }
    }

    pc.onTrack = (event) {
      debugPrint('WebRTC: onTrack from $nId kind=${event.track.kind}');
      if (event.streams.isNotEmpty) {
        _remoteStreams[nId] = event.streams[0];
      } else {
        _addOrphanTrack(nId, event.track);
        return;
      }
      notifyListeners();
    };

    pc.onAddStream = (stream) {
      debugPrint('WebRTC: onAddStream from $nId');
      _remoteStreams[nId] = stream;
      notifyListeners();
    };

    pc.onIceCandidate = (c) {
      if (c.candidate == null || c.candidate!.isEmpty) return;
      _sendSignal({
        'type': 'ice_candidate',
        'target': nId,
        'candidate': c.candidate!,
        'sdpMid': c.sdpMid,
        'sdpMLineIndex': c.sdpMLineIndex,
      });
    };

    pc.onIceConnectionState = (state) {
      debugPrint('WebRTC: ICE state $nId -> $state');
      switch (state) {
        case RTCIceConnectionState.RTCIceConnectionStateChecking:
          connectionStatus = 'Connecting...';
          break;
        case RTCIceConnectionState.RTCIceConnectionStateConnected:
        case RTCIceConnectionState.RTCIceConnectionStateCompleted:
          _connectedPeers.add(nId);
          connectionStatus = 'Connected ✓';
          Helper.setSpeakerphoneOn(isSpeakerphoneOn).catchError((_) {});
          break;
        case RTCIceConnectionState.RTCIceConnectionStateDisconnected:
          connectionStatus = 'Reconnecting...';
          if (_connectedPeers.contains(nId)) {
            debugPrint('WebRTC: Active peer $nId disconnected. Restarting ICE instantly!');
            restartIce(nId);
          } else {
            // Auto-restart ICE after 5 seconds if still disconnected (initial setup)
            Future.delayed(const Duration(seconds: 5), () {
              if (!_isLeaving && _peerConnections.containsKey(nId)) {
                final pcState = _peerConnections[nId]?.iceConnectionState;
                if (pcState == RTCIceConnectionState.RTCIceConnectionStateDisconnected ||
                    pcState == RTCIceConnectionState.RTCIceConnectionStateFailed) {
                  debugPrint('WebRTC: ICE still disconnected after 5s, restarting for $nId');
                  restartIce(nId);
                }
              }
            });
          }
          break;
        case RTCIceConnectionState.RTCIceConnectionStateFailed:
          connectionStatus = 'Reconnecting...';
          if (_connectedPeers.contains(nId)) {
            debugPrint('WebRTC: Active peer $nId failed. Restarting ICE instantly!');
            restartIce(nId);
          } else {
            Future.delayed(const Duration(seconds: 5), () {
              if (!_isLeaving && _peerConnections.containsKey(nId)) {
                final pcState = _peerConnections[nId]?.iceConnectionState;
                if (pcState == RTCIceConnectionState.RTCIceConnectionStateFailed ||
                    pcState == RTCIceConnectionState.RTCIceConnectionStateDisconnected) {
                  debugPrint('WebRTC: ICE failed, restarting for $nId');
                  restartIce(nId);
                }
              }
            });
          }
          break;
        default:
          break;
      }
      notifyListeners();
    };

    pc.onConnectionState = (state) {
      debugPrint('WebRTC: PC state $nId -> $state');
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _connectedPeers.add(nId);
      }
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
        connectionStatus = 'Reconnecting...';
        notifyListeners();
        if (_connectedPeers.contains(nId)) {
          debugPrint('WebRTC: Active connection $nId failed/disconnected. Reconnecting instantly!');
          restartIce(nId);
        }
      }
    };

    if (isInitiator) {
      try {
        final offer = await pc.createOffer({'offerToReceiveAudio': true, 'offerToReceiveVideo': enableVideo});
        await pc.setLocalDescription(offer);
        _sendSignal({'type': 'offer', 'target': nId, 'sdp': offer.sdp});
        debugPrint('WebRTC: Sent offer to $nId');
      } catch (e) {
        debugPrint('WebRTC: Offer error: $e');
      }
    }
  }

  void _addOrphanTrack(String uid, MediaStreamTrack track) async {
    try {
      final existing = _remoteStreams[uid];
      if (existing != null) {
        await existing.addTrack(track);
      } else {
        final s = await createLocalMediaStream(uid);
        await s.addTrack(track);
        _remoteStreams[uid] = s;
      }
      notifyListeners();
    } catch (e) { debugPrint('Orphan track error: $e'); }
  }

  void _sendSignal(Map<String, dynamic> msg) {
    debugPrint("WebRTC >>> ${msg['type']} to ${msg['target']}");
    _channel?.sink.add(jsonEncode(msg));
  }

  Future<void> restartIce(String remoteUserId) async {
    final nId = remoteUserId.toLowerCase();
    final pc = _peerConnections[nId];
    if (pc == null) return;
    try {
      debugPrint('WebRTC: Restarting ICE for $nId');
      final isInitiator = userId.compareTo(nId) > 0;
      if (isInitiator) {
        final offer = await pc.createOffer({
          'offerToReceiveAudio': true,
          'offerToReceiveVideo': true,
          'iceRestart': true,
        });
        await pc.setLocalDescription(offer);
        _sendSignal({'type': 'offer', 'target': nId, 'sdp': offer.sdp});
      } else {
        _sendSignal({'type': 'renegotiate_request', 'target': nId});
      }
    } catch (e) {
      debugPrint('WebRTC: ICE restart error for $nId: $e');
    }
  }

  Future<void> toggleScreenShare() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      throw Exception('Screen sharing is only supported on Desktop Web or Android.');
    }
    if (isScreenSharing) {
      await _stopScreenShare();
    } else {
      await _startScreenShare();
    }
  }

  Future<void> _startScreenShare() async {
    try {
      debugPrint('WebRTC: Accessing screen capture...');

      _screenStream = await navigator.mediaDevices.getDisplayMedia({
        'video': true,
        'audio': false,
      });

      if (_screenStream == null || _screenStream!.getVideoTracks().isEmpty) {
        return;
      }

      final screenTrack = _screenStream!.getVideoTracks().first;

      screenTrack.onEnded = () {
        _stopScreenShare();
      };

      for (final entry in _peerConnections.entries) {
        final nId = entry.key;
        final pc = entry.value;

        final senders = await pc.getSenders();
        RTCRtpSender? videoSender;
        for (final sender in senders) {
          if (sender.track?.kind == 'video') {
            videoSender = sender;
            break;
          }
        }

        if (videoSender != null) {
          await videoSender.replaceTrack(screenTrack);
          await _renegotiate(nId, pc);
        } else {
          await pc.addTrack(screenTrack, _screenStream!);
          await _renegotiate(nId, pc);
        }
      }

      _sendSignal({'type': 'screen_share', 'sharing': true});
      isScreenSharing = true;
      notifyListeners();
    } catch (e) {
      debugPrint('WebRTC: Error starting screen share: $e');
      _stopScreenShare();
    }
  }

  Future<void> _stopScreenShare() async {
    if (_screenStream != null) {
      for (final track in _screenStream!.getTracks()) {
        track.stop();
      }
      _screenStream = null;
    }

    final cameraTrack = (_localStream != null && _localStream!.getVideoTracks().isNotEmpty)
        ? _localStream!.getVideoTracks().first
        : null;

    for (final entry in _peerConnections.entries) {
      final nId = entry.key;
      final pc = entry.value;

      final senders = await pc.getSenders();
      RTCRtpSender? videoSender;
      for (final sender in senders) {
        if (sender.track?.kind == 'video') {
          videoSender = sender;
          break;
        }
      }

      if (videoSender != null) {
        if (cameraTrack != null) {
          cameraTrack.enabled = isCameraEnabled;
          await videoSender.replaceTrack(cameraTrack);
          await _renegotiate(nId, pc);
        } else {
          await pc.removeTrack(videoSender);
          await _renegotiate(nId, pc);
        }
      }
    }

    _sendSignal({'type': 'screen_share', 'sharing': false});
    isScreenSharing = false;
    notifyListeners();
  }

  Future<void> _renegotiate(String remoteUserId, RTCPeerConnection pc) async {
    try {
      final isInitiator = userId.compareTo(remoteUserId) > 0;
      if (isInitiator) {
        final offer = await pc.createOffer({
          'offerToReceiveAudio': true,
          'offerToReceiveVideo': true,
        });
        await pc.setLocalDescription(offer);
        _sendSignal({'type': 'offer', 'target': remoteUserId, 'sdp': offer.sdp});
      } else {
        _sendSignal({'type': 'renegotiate_request', 'target': remoteUserId});
      }
    } catch (e) {
      debugPrint('WebRTC: Renegotiation error with $remoteUserId: $e');
    }
  }

  void toggleMute() {
    if (_localStream != null) {
      final tracks = _localStream!.getAudioTracks();
      if (tracks.isNotEmpty) {
        isMuted = !isMuted;
        tracks[0].enabled = !isMuted;
        notifyListeners();
      }
    }
  }

  void toggleSpeakerphone() async {
    try {
      isSpeakerphoneOn = !isSpeakerphoneOn;
      await Helper.setSpeakerphoneOn(isSpeakerphoneOn);
      notifyListeners();
    } catch (e) {
      debugPrint('Error toggling speakerphone: $e');
    }
  }

  void toggleVideo() {
    if (_localStream != null) {
      final tracks = _localStream!.getVideoTracks();
      if (tracks.isNotEmpty) {
        isCameraEnabled = !isCameraEnabled;
        tracks[0].enabled = isCameraEnabled;
        notifyListeners();
      }
    }
  }

  void leave() {
    _isLeaving = true;
    _connectedPeers.clear();
    _audioLevelTimer?.cancel();
    _iceHealthTimer?.cancel();
    _heartbeatTimer?.cancel();

    _screenStream?.getTracks().forEach((t) => t.stop());
    _screenStream?.dispose();
    _screenStream = null;

    _localStream?.getTracks().forEach((t) => t.stop());
    _localStream?.dispose();
    _localStream = null;

    for (final pc in _peerConnections.values) {
      pc.close();
    }
    _peerConnections.clear();
    _remoteStreams.clear();
    _queuedIceCandidates.clear();
    _remoteDescriptionSet.clear();

    try {
      _sendSignal({'type': 'leave'});
    } catch (_) {}

    _channel?.sink.close();
    _channel = null;
  }

  @override
  void dispose() {
    leave();
    super.dispose();
  }
}
