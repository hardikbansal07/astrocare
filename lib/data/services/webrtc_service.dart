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

  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, MediaStream> _remoteStreams = {};
  final Map<String, List<RTCIceCandidate>> _queuedIceCandidates = {};

  final List<String> activeUsers = [];
  final Set<String> speakingUsers = {};
  bool isMuted = false;
  bool isConnected = false;
  Timer? _audioLevelTimer;

  MediaStream? get localStream => _localStream;

  MediaStream? get firstRemoteStream =>
      _remoteStreams.isNotEmpty ? _remoteStreams.values.first : null;

  MediaStream? getRemoteStream(String remoteUserId) =>
      _remoteStreams[remoteUserId.toLowerCase()];

  Map<String, MediaStream> get remoteStreams => Map.unmodifiable(_remoteStreams);

  WebRTCService({required this.channelId, this.enableVideo = false})
      : userId = (ApiService().currentUser?.id ??
                DateTime.now().millisecondsSinceEpoch.toString())
            .toLowerCase();

  // ICE server configuration with multiple reliable TURN providers
  // Using several public TURN servers for maximum reliability
  static List<Map<String, dynamic>> get _iceServers => [
        // Google STUN (for same-network or simple NAT)
        {'urls': 'stun:stun.l.google.com:19302'},
        {'urls': 'stun:stun1.l.google.com:19302'},
        // Cloudflare STUN - very reliable
        {'urls': 'stun:stun.cloudflare.com:3478'},
        // Metered.ca free TURN (verified working as of 2024)
        // These are valid test credentials from metered documentation
        {
          'urls': [
            'turn:a.relay.metered.ca:80',
            'turn:a.relay.metered.ca:80?transport=tcp',
            'turn:a.relay.metered.ca:443',
            'turn:a.relay.metered.ca:443?transport=tcp',
          ],
          'username': 'e5a5cb5c3b5d9e79a5b3eaf8',
          'credential': 'XwYr5VPhLHGjPIgn',
        },
        // Backup: freeturn.net (always-on free TURN)
        {
          'urls': 'turn:freeturn.net:3478',
          'username': 'free',
          'credential': 'free',
        },
        {
          'urls': 'turn:freeturn.net:5349?transport=tcp',
          'username': 'free',
          'credential': 'free',
        },
      ];

  Future<void> connect() async {
    // Get Local Stream (Microphone + Camera if enabled)
    try {
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
          'sampleRate': 48000,
        },
        'video': enableVideo
            ? {
                'facingMode': 'user',
                'width': {'ideal': 640},
                'height': {'ideal': 480},
                'frameRate': {'ideal': 24},
              }
            : false,
      });
      debugPrint('WebRTC: Got local stream - audio tracks: ${_localStream!.getAudioTracks().length}');

      // Route audio to speaker on mobile
      try {
        await Helper.setSpeakerphoneOn(true);
      } catch (e) {
        debugPrint('Error setting speakerphone: $e');
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error getting user media: $e');
      rethrow;
    }

    // Connect to WebSocket Signaling Server
    final wsBase = ApiConstants.baseUrl.startsWith('https')
        ? ApiConstants.baseUrl.replaceFirst('https', 'wss')
        : ApiConstants.baseUrl.replaceFirst('http', 'ws');
    final wsUrl = '$wsBase/voice/$channelId?token=$userId';
    debugPrint('WebRTC: Connecting to signaling: $wsUrl');

    _channel = WebSocketChannel.connect(Uri.parse(wsUrl));

    _channel?.stream.listen((message) {
      try {
        _handleSignalingMessage(jsonDecode(message as String));
      } catch (e) {
        debugPrint('Error handling signaling message: $e');
      }
    }, onDone: () {
      debugPrint('WebRTC: Signaling WebSocket closed');
    }, onError: (error) {
      debugPrint('WebRTC: Signaling WebSocket error: $error');
    });

    _startAudioLevelPolling();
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
              final audioLevel = stat.values['audioLevel'];
              if (audioLevel != null && (audioLevel is num) && audioLevel > 0.05) {
                isSpeaking = true;
              }
            }
            if (stat.type == 'media-source' && stat.values['kind'] == 'audio') {
              final audioLevel = stat.values['audioLevel'];
              if (audioLevel != null && (audioLevel is num) && audioLevel > 0.05 && !isMuted) {
                localIsSpeaking = true;
              }
            }
          }
        } catch (_) {}

        if (isSpeaking) {
          if (speakingUsers.add(remoteUserId)) changed = true;
        } else {
          if (speakingUsers.remove(remoteUserId)) changed = true;
        }
      }

      if (localIsSpeaking) {
        if (speakingUsers.add(userId)) changed = true;
      } else {
        if (speakingUsers.remove(userId)) changed = true;
      }

      if (changed) notifyListeners();
    });
  }

  Future<void> _processQueuedIceCandidates(
      String remoteUserId, RTCPeerConnection pc) async {
    final candidates = _queuedIceCandidates.remove(remoteUserId.toLowerCase());
    if (candidates != null) {
      debugPrint('WebRTC: Processing ${candidates.length} queued ICE candidates for $remoteUserId');
      for (final candidate in candidates) {
        try {
          await pc.addCandidate(candidate);
        } catch (e) {
          debugPrint('Error adding queued ICE candidate: $e');
        }
      }
    }
  }

  void _handleSignalingMessage(Map<String, dynamic> data) async {
    final type = data['type'] as String?;
    final sender = (data['sender'] as String?)?.toLowerCase();

    debugPrint('WebRTC <<< $type from $sender');

    switch (type) {
      case 'room_users':
        // Server sent us the list of users already in the room.
        // We are the initiator for each of them.
        final users = List<String>.from(data['users'] ?? [])
            .map((u) => u.toLowerCase())
            .toList();
        debugPrint('WebRTC: room has ${users.length} existing users: $users');
        for (final u in users) {
          if (!activeUsers.contains(u)) activeUsers.add(u);
        }
        notifyListeners();
        // We send offers to everyone already in the room
        for (final u in users) {
          await _createPeerConnection(u, isInitiator: true);
        }
        break;

      case 'user_joined':
        // Someone joined AFTER us. They will initiate (send offer to us).
        // BUT if both joined simultaneously (race), use lexicographic tiebreaker.
        final newUser = (data['user_id'] as String?)?.toLowerCase();
        if (newUser != null && !activeUsers.contains(newUser)) {
          activeUsers.add(newUser);
          notifyListeners();
          // Tiebreaker: if no PC exists yet and our userId > theirs, WE send the offer.
          // This covers the race where both get room_users:[] simultaneously.
          if (!_peerConnections.containsKey(newUser) && userId.compareTo(newUser) > 0) {
            debugPrint('WebRTC: Tiebreaker - we send offer to $newUser');
            await _createPeerConnection(newUser, isInitiator: true);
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
          notifyListeners();
        }
        break;

      case 'offer':
        if (sender != null) {
          debugPrint('WebRTC: Received offer from $sender - creating answer');
          // Close any existing PC first (re-negotiation)
          if (_peerConnections.containsKey(sender)) {
            await _peerConnections[sender]!.close();
            _peerConnections.remove(sender);
          }
          // Track this user
          if (!activeUsers.contains(sender)) {
            activeUsers.add(sender);
          }
          await _createPeerConnection(sender, isInitiator: false);
          final pc = _peerConnections[sender]!;
          await pc.setRemoteDescription(
              RTCSessionDescription(data['sdp'] as String?, 'offer'));
          await _processQueuedIceCandidates(sender, pc);
          final answer = await pc.createAnswer();
          await pc.setLocalDescription(answer);
          _sendSignalingMessage({
            'type': 'answer',
            'target': sender,
            'sdp': answer.sdp,
          });
          debugPrint('WebRTC: Sent answer to $sender');
        }
        break;

      case 'answer':
        if (sender != null) {
          debugPrint('WebRTC: Received answer from $sender');
          final pc = _peerConnections[sender];
          if (pc != null) {
            await pc.setRemoteDescription(
                RTCSessionDescription(data['sdp'] as String?, 'answer'));
            await _processQueuedIceCandidates(sender, pc);
          }
        }
        break;

      case 'ice_candidate':
        if (sender != null) {
          final candidateStr = data['candidate'] as String?;
          if (candidateStr == null || candidateStr.isEmpty) break;

          final candidate = RTCIceCandidate(
            candidateStr,
            data['sdpMid'] as String?,
            data['sdpMLineIndex'] as int?,
          );
          final pc = _peerConnections[sender];
          if (pc != null) {
            final remoteDesc = await pc.getRemoteDescription();
            if (remoteDesc != null) {
              try {
                await pc.addCandidate(candidate);
              } catch (e) {
                debugPrint('Error adding ICE candidate: $e');
              }
            } else {
              _queuedIceCandidates.putIfAbsent(sender, () => []).add(candidate);
            }
          } else {
            // PC not created yet — queue it
            _queuedIceCandidates.putIfAbsent(sender, () => []).add(candidate);
          }
        }
        break;
    }
  }

  Future<void> _createPeerConnection(String remoteUserId,
      {required bool isInitiator}) async {
    final normalizedId = remoteUserId.toLowerCase();

    final configuration = {
      'sdpSemantics': 'unified-plan',
      'iceServers': _iceServers,
      'iceCandidatePoolSize': 10,
      'bundlePolicy': 'max-bundle',
      'rtcpMuxPolicy': 'require',
    };

    debugPrint('WebRTC: Creating PeerConnection with $normalizedId (initiator=$isInitiator)');
    final pc = await createPeerConnection(configuration);
    _peerConnections[normalizedId] = pc;

    // Add all local tracks
    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        await pc.addTrack(track, _localStream!);
      }
      debugPrint('WebRTC: Added ${_localStream!.getTracks().length} local tracks');
    }

    // Listen for remote tracks (modern API)
    pc.onTrack = (event) {
      debugPrint('WebRTC: onTrack from $normalizedId - kind=${event.track.kind} streams=${event.streams.length}');
      if (event.streams.isNotEmpty) {
        _remoteStreams[normalizedId] = event.streams[0];
        notifyListeners();
      } else {
        _handleOrphanTrack(normalizedId, event.track);
      }
    };

    // Legacy fallback
    pc.onAddStream = (stream) {
      debugPrint('WebRTC: onAddStream from $normalizedId');
      _remoteStreams[normalizedId] = stream;
      notifyListeners();
    };

    // Send ICE candidates to the other peer via signaling
    pc.onIceCandidate = (candidate) {
      if (candidate.candidate == null || candidate.candidate!.isEmpty) return;
      _sendSignalingMessage({
        'type': 'ice_candidate',
        'target': normalizedId,
        'candidate': candidate.candidate,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
      });
    };

    pc.onIceConnectionState = (state) {
      debugPrint('WebRTC: ICE state with $normalizedId -> $state');
      if (state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
          state == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
        isConnected = true;
        // Re-route audio after connection established
        Helper.setSpeakerphoneOn(true).catchError((e) => debugPrint('Speaker error: $e'));
      }
      notifyListeners();
    };

    pc.onConnectionState = (state) {
      debugPrint('WebRTC: PC state with $normalizedId -> $state');
    };

    pc.onIceGatheringState = (state) {
      debugPrint('WebRTC: ICE gathering with $normalizedId -> $state');
    };

    // If we are the initiator, create and send an offer
    if (isInitiator) {
      try {
        final offer = await pc.createOffer({
          'offerToReceiveAudio': true,
          'offerToReceiveVideo': enableVideo,
        });
        await pc.setLocalDescription(offer);
        _sendSignalingMessage({
          'type': 'offer',
          'target': normalizedId,
          'sdp': offer.sdp,
        });
        debugPrint('WebRTC >>> Sent offer to $normalizedId');
      } catch (e) {
        debugPrint('WebRTC: Error creating offer: $e');
      }
    }
  }

  void _handleOrphanTrack(String remoteUserId, MediaStreamTrack track) async {
    try {
      final existingStream = _remoteStreams[remoteUserId];
      if (existingStream != null) {
        await existingStream.addTrack(track);
      } else {
        final stream = await createLocalMediaStream(remoteUserId);
        await stream.addTrack(track);
        _remoteStreams[remoteUserId] = stream;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error handling orphan track: $e');
    }
  }

  void _sendSignalingMessage(Map<String, dynamic> message) {
    debugPrint("WebRTC >>> ${message['type']} to ${message['target']}");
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

  void toggleVideo() {
    if (_localStream != null) {
      final videoTracks = _localStream!.getVideoTracks();
      if (videoTracks.isNotEmpty) {
        videoTracks[0].enabled = !videoTracks[0].enabled;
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
    isConnected = false;
  }

  @override
  void dispose() {
    leave();
    super.dispose();
  }
}
