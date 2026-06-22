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
  
  // Maps user_id to RTCPeerConnection (stored in lowercase)
  final Map<String, RTCPeerConnection> _peerConnections = {};
  
  // Remote audio tracks/streams (stored in lowercase)
  final Map<String, MediaStream> _remoteStreams = {};

  // Maps user_id -> list of queued ICE candidates (stored in lowercase)
  final Map<String, List<RTCIceCandidate>> _queuedIceCandidates = {};

  final List<String> activeUsers = [];
  final Set<String> speakingUsers = {};
  bool isMuted = false;
  Timer? _audioLevelTimer;

  MediaStream? get localStream => _localStream;
  MediaStream? getRemoteStream(String remoteUserId) => _remoteStreams[remoteUserId.toLowerCase()];

  WebRTCService({required this.channelId, this.enableVideo = false}) 
      : userId = (ApiService().currentUser?.id ?? DateTime.now().millisecondsSinceEpoch.toString()).toLowerCase();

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
      rethrow; // Rethrow so caller knows we failed to get mic/camera
    }

    // 2. Connect to WebSocket Signaling
    final wsBase = ApiConstants.baseUrl.startsWith('https')
        ? ApiConstants.baseUrl.replaceFirst('https', 'wss')
        : ApiConstants.baseUrl.replaceFirst('http', 'ws');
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

  Future<void> _processQueuedIceCandidates(String remoteUserId, RTCPeerConnection pc) async {
    final candidates = _queuedIceCandidates.remove(remoteUserId.toLowerCase());
    if (candidates != null) {
      for (final candidate in candidates) {
        try {
          await pc.addCandidate(candidate);
          debugPrint("Processed queued ICE candidate for $remoteUserId");
        } catch (e) {
          debugPrint("Error adding queued ICE candidate: $e");
        }
      }
    }
  }

  void _handleSignalingMessage(Map<String, dynamic> data) async {
    final type = data['type'];
    final sender = (data['sender'] as String?)?.toLowerCase();

    switch (type) {
      case 'room_users':
        // I just joined, server gave me a list of existing users. I need to send offers to all of them.
        final users = List<String>.from(data['users'] ?? []).map((u) => u.toLowerCase()).toList();
        activeUsers.addAll(users);
        notifyListeners();
        for (final u in users) {
          await _createPeerConnection(u, isInitiator: true);
        }
        break;

      case 'user_joined':
        // Someone else joined. They will send me an offer. Just add them to UI.
        final newUser = (data['user_id'] as String?)?.toLowerCase();
        if (newUser != null && !activeUsers.contains(newUser)) {
          activeUsers.add(newUser);
          notifyListeners();
        }
        break;

      case 'user_left':
        final leftUser = (data['user_id'] as String?)?.toLowerCase();
        if (leftUser != null) {
          activeUsers.remove(leftUser);
          _peerConnections[leftUser]?.close();
          _peerConnections.remove(leftUser);
          _remoteStreams.remove(leftUser);
          _queuedIceCandidates.remove(leftUser);
          notifyListeners();
        }
        break;

      case 'offer':
        if (sender != null) {
          await _createPeerConnection(sender, isInitiator: false);
          final pc = _peerConnections[sender]!;
          await pc.setRemoteDescription(RTCSessionDescription(data['sdp'], type));
          await _processQueuedIceCandidates(sender, pc);
          final answer = await pc.createAnswer();
          await pc.setLocalDescription(answer);
          _sendSignalingMessage({
            'type': 'answer',
            'target': sender,
            'sdp': answer.sdp,
          });
        }
        break;

      case 'answer':
        if (sender != null) {
          final pc = _peerConnections[sender];
          if (pc != null) {
            await pc.setRemoteDescription(RTCSessionDescription(data['sdp'], type));
            await _processQueuedIceCandidates(sender, pc);
          }
        }
        break;

      case 'ice_candidate':
        if (sender != null) {
          final pc = _peerConnections[sender];
          final candidate = RTCIceCandidate(
            data['candidate'],
            data['sdpMid'],
            data['sdpMLineIndex'],
          );
          if (pc != null) {
            final remoteDesc = await pc.getRemoteDescription();
            if (remoteDesc != null) {
              try {
                await pc.addCandidate(candidate);
              } catch (e) {
                debugPrint("Error adding ICE candidate: $e");
              }
            } else {
              _queuedIceCandidates.putIfAbsent(sender, () => []).add(candidate);
            }
          } else {
            _queuedIceCandidates.putIfAbsent(sender, () => []).add(candidate);
          }
        }
        break;
    }
  }

  Future<void> _createPeerConnection(String remoteUserId, {required bool isInitiator}) async {
    final normalizedId = remoteUserId.toLowerCase();
    final configuration = {
      'sdpSemantics': 'unified-plan',
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ]
    };

    final pc = await createPeerConnection(configuration);
    _peerConnections[normalizedId] = pc;

    // Add local stream to connection
    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        pc.addTrack(track, _localStream!);
      }
    }

    // Listen for remote tracks (both legacy onAddStream and modern onTrack)
    pc.onAddStream = (stream) {
      _remoteStreams[normalizedId] = stream;
      notifyListeners();
    };

    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        _remoteStreams[normalizedId] = event.streams[0];
        notifyListeners();
      }
    };

    // Listen for ICE candidates
    pc.onIceCandidate = (candidate) {
      final dynamic candidateDyn = candidate;
      if (candidateDyn == null || candidateDyn.candidate == null) return;
      _sendSignalingMessage({
        'type': 'ice_candidate',
        'target': normalizedId,
        'candidate': candidateDyn.candidate,
        'sdpMid': candidateDyn.sdpMid,
        'sdpMLineIndex': candidateDyn.sdpMLineIndex,
      });
    };

    if (isInitiator) {
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      _sendSignalingMessage({
        'type': 'offer',
        'target': normalizedId,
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
    _remoteStreams.clear();
    _queuedIceCandidates.clear();
    _channel?.sink.close();
  }

  @override
  void dispose() {
    leave();
    super.dispose();
  }
}
