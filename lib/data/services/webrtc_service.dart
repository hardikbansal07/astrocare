import 'dart:async';
import 'dart:convert';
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
  
  // Maps user_id to RTCPeerConnection
  final Map<String, RTCPeerConnection> _peerConnections = {};
  
  // Remote audio tracks/streams
  final Map<String, MediaStream> _remoteStreams = {};

  final List<String> activeUsers = [];
  final Set<String> speakingUsers = {};
  bool isMuted = false;
  Timer? _audioLevelTimer;

  MediaStream? get localStream => _localStream;
  MediaStream? getRemoteStream(String remoteUserId) => _remoteStreams[remoteUserId];

  WebRTCService({required this.channelId, this.enableVideo = false}) 
      : userId = ApiService().currentUser?.id ?? DateTime.now().millisecondsSinceEpoch.toString();

  Future<void> connect() async {
    // 1. Get Local Stream (Microphone + Camera if enabled)
    try {
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': enableVideo ? {
          'facingMode': 'user',
          'width': '640',
          'height': '480',
        } : false,
      });
      
      try {
        await Helper.setSpeakerphoneOn(true);
      } catch (e) {
        debugPrint("Error setting speakerphone: $e");
      }

      notifyListeners();
    } catch (e) {
      debugPrint("Error getting user media: $e");
      return;
    }

    // 2. Connect to WebSocket Signaling
    // ApiConstants.baseUrl is something like "http://127.0.0.1:5000/api/v1"
    // The backend route is @app.websocket("/api/v1/voice/{channel_id}")
    final wsBase = ApiConstants.baseUrl.replaceFirst('http', 'ws');
    final wsUrl = '$wsBase/voice/$channelId?token=$userId';
    _channel = WebSocketChannel.connect(Uri.parse(wsUrl));

    _channel?.stream.listen((message) {
      _handleSignalingMessage(jsonDecode(message));
    }, onDone: () {
      debugPrint("WebSocket closed");
    }, onError: (error) {
      debugPrint("WebSocket error: $error");
    });

    _startAudioLevelPolling();
  }

  void _startAudioLevelPolling() {
    _audioLevelTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) async {
      bool changed = false;
      bool localIsSpeaking = false;
      
      for (final entry in _peerConnections.entries) {
        final remoteUserId = entry.key;
        final pc = entry.value;
        bool isSpeaking = false;
        
        try {
          final stats = await pc.getStats();
          for (final stat in stats) {
            // Check remote user audio level
            if (stat.type == 'inbound-rtp' && stat.values['kind'] == 'audio') {
              final audioLevel = stat.values['audioLevel'];
              if (audioLevel != null && (audioLevel is num) && audioLevel > 0.05) {
                isSpeaking = true;
              }
            }
            // Check local user audio level
            if (stat.type == 'media-source' && stat.values['kind'] == 'audio') {
              final audioLevel = stat.values['audioLevel'];
              if (audioLevel != null && (audioLevel is num) && audioLevel > 0.05 && !isMuted) {
                localIsSpeaking = true;
              }
            }
          }
        } catch (e) {
          // ignore
        }

        if (isSpeaking) {
          if (speakingUsers.add(remoteUserId)) changed = true;
        } else {
          if (speakingUsers.remove(remoteUserId)) changed = true;
        }
      }

      // Add or remove local user
      if (localIsSpeaking) {
        if (speakingUsers.add(userId)) changed = true;
      } else {
        if (speakingUsers.remove(userId)) changed = true;
      }

      if (changed) notifyListeners();
    });
  }

  void _handleSignalingMessage(Map<String, dynamic> data) async {
    final type = data['type'];
    final sender = data['sender'];

    switch (type) {
      case 'room_users':
        // I just joined, server gave me a list of existing users. I need to send offers to all of them.
        final users = List<String>.from(data['users'] ?? []);
        activeUsers.addAll(users);
        notifyListeners();
        for (final u in users) {
          await _createPeerConnection(u, isInitiator: true);
        }
        break;

      case 'user_joined':
        // Someone else joined. They will send me an offer. Just add them to UI.
        final newUser = data['user_id'];
        if (!activeUsers.contains(newUser)) {
          activeUsers.add(newUser);
          notifyListeners();
        }
        break;

      case 'user_left':
        final leftUser = data['user_id'];
        activeUsers.remove(leftUser);
        _peerConnections[leftUser]?.close();
        _peerConnections.remove(leftUser);
        _remoteStreams.remove(leftUser);
        notifyListeners();
        break;

      case 'offer':
        await _createPeerConnection(sender, isInitiator: false);
        final pc = _peerConnections[sender]!;
        await pc.setRemoteDescription(RTCSessionDescription(data['sdp'], type));
        final answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        _sendSignalingMessage({
          'type': 'answer',
          'target': sender,
          'sdp': answer.sdp,
        });
        break;

      case 'answer':
        final pc = _peerConnections[sender];
        if (pc != null) {
          await pc.setRemoteDescription(RTCSessionDescription(data['sdp'], type));
        }
        break;

      case 'ice_candidate':
        final pc = _peerConnections[sender];
        if (pc != null) {
          final candidate = RTCIceCandidate(
            data['candidate'],
            data['sdpMid'],
            data['sdpMLineIndex'],
          );
          await pc.addCandidate(candidate);
        }
        break;
    }
  }

  Future<void> _createPeerConnection(String remoteUserId, {required bool isInitiator}) async {
    final configuration = {
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ]
    };

    final pc = await createPeerConnection(configuration);
    _peerConnections[remoteUserId] = pc;

    // Add local stream to connection
    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        pc.addTrack(track, _localStream!);
      }
    }

    // Listen for remote tracks
    pc.onAddStream = (stream) {
      _remoteStreams[remoteUserId] = stream;
      // In Flutter WebRTC, audio streams play automatically when added.
      notifyListeners();
    };

    // Listen for ICE candidates
    pc.onIceCandidate = (candidate) {
      _sendSignalingMessage({
        'type': 'ice_candidate',
        'target': remoteUserId,
        'candidate': candidate.candidate,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
      });
    };

    if (isInitiator) {
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      _sendSignalingMessage({
        'type': 'offer',
        'target': remoteUserId,
        'sdp': offer.sdp,
      });
    }
  }

  void _sendSignalingMessage(Map<String, dynamic> message) {
    _channel?.sink.add(jsonEncode(message));
  }

  void toggleMute() {
    if (_localStream != null) {
      final audioTracks = _localStream!.getAudioTracks();
      if (audioTracks.isNotEmpty) {
        isMuted = !isMuted;
        audioTracks[0].enabled = !isMuted;
        notifyListeners();
      }
    }
  }

  void leave() {
    _audioLevelTimer?.cancel();
    _localStream?.getTracks().forEach((track) => track.stop());
    _localStream?.dispose();
    for (final pc in _peerConnections.values) {
      pc.close();
    }
    _peerConnections.clear();
    _channel?.sink.close();
  }

  @override
  void dispose() {
    leave();
    super.dispose();
  }
}
