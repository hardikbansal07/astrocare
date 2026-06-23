import 'dart:async';
import 'package:flutter/material.dart';
import 'package:videosdk/videosdk.dart';
import 'api_service.dart';

class VideoSDKService extends ChangeNotifier {
  Room? _room;
  String connectionStatus = 'Connecting...';
  
  // Track streams
  Stream? localVideoStream;
  final Map<String, Stream> _remoteVideoStreams = {};
  final Map<String, Stream> _remoteAudioStreams = {};

  bool isMuted = false;
  bool isCameraOn = false;

  Room? get room => _room;
  
  // Expose active user list (similar to WebRTCService activeUsers)
  List<String> get activeUsers {
    if (_room == null) return [];
    // Convert participant displayNames or IDs to a list of lowercased identifiers
    final list = <String>[];
    for (final p in _room!.participants.values) {
      list.add(p.displayName.toLowerCase());
    }
    return list;
  }

  // Set of speaking users
  final Set<String> speakingUsers = {};

  String get userId => (ApiService().currentUser?.name ?? 'User').toLowerCase();
  
  Map<String, Stream> get remoteVideoStreams => Map.unmodifiable(_remoteVideoStreams);

  Stream? get firstRemoteVideoStream =>
      _remoteVideoStreams.isNotEmpty ? _remoteVideoStreams.values.first : null;

  Stream? getRemoteVideoStream(String remoteUserId) {
    if (_room == null) return null;
    
    // Find the participant whose displayName matches remoteUserId
    for (final p in _room!.participants.values) {
      if (p.displayName.toLowerCase() == remoteUserId.toLowerCase()) {
        return _remoteVideoStreams[p.id];
      }
    }
    
    // Fallback: search by participant ID matching remoteUserId
    if (_remoteVideoStreams.containsKey(remoteUserId)) {
      return _remoteVideoStreams[remoteUserId];
    }
    
    return null;
  }

  Future<void> connect({
    required String roomId,
    required bool enableVideo,
  }) async {
    connectionStatus = 'Initializing...';
    notifyListeners();

    try {
      // 1. Fetch token from backend
      final api = ApiService();
      final tokenResponse = await api.dio.get('/calls/token');
      final token = tokenResponse.data['token'] as String;

      connectionStatus = 'Connecting to room...';
      notifyListeners();

      // 2. Create VideoSDK Room
      final userName = api.currentUser?.name ?? 'User';
      _room = VideoSDK.createRoom(
        roomId: roomId,
        token: token,
        displayName: userName,
        micEnabled: true,
        camEnabled: enableVideo,
      );

      isMuted = false;
      isCameraOn = enableVideo;

      // 3. Setup event listeners
      _setupRoomListeners();

      // 4. Join the room
      _room!.join();
    } catch (e) {
      connectionStatus = 'Failed to connect';
      notifyListeners();
      debugPrint('VideoSDK connect error: $e');
      rethrow;
    }
  }

  void _setupRoomListeners() {
    if (_room == null) return;

    // Room joined
    _room!.on(Events.roomJoined, () {
      connectionStatus = 'Connected ✓';
      debugPrint('VideoSDK: Room joined successfully');
      
      // Setup local streams
      _setupParticipantStreamListeners(_room!.localParticipant);
      notifyListeners();
    });

    // Room left
    _room!.on(Events.roomLeft, () {
      connectionStatus = 'Disconnected';
      _cleanup();
      notifyListeners();
    });

    // Participant joined
    _room!.on(Events.participantJoined, (Participant participant) {
      debugPrint('VideoSDK: Participant joined: ${participant.displayName}');
      _setupParticipantStreamListeners(participant);
      notifyListeners();
    });

    // Participant left
    _room!.on(Events.participantLeft, (String participantId) {
      debugPrint('VideoSDK: Participant left: $participantId');
      _remoteVideoStreams.remove(participantId);
      _remoteAudioStreams.remove(participantId);
      notifyListeners();
    });

    // Speaker changed
    _room!.on(Events.speakerChanged, (List<String> speakerIds) {
      speakingUsers.clear();
      for (final id in speakerIds) {
        final participant = _room!.participants[id];
        if (participant != null) {
          speakingUsers.add(participant.displayName.toLowerCase());
        } else if (_room!.localParticipant.id == id) {
          speakingUsers.add(_room!.localParticipant.displayName.toLowerCase());
        }
      }
      notifyListeners();
    });

    // Error event
    _room!.on(Events.error, (error) {
      connectionStatus = 'Connection failed';
      debugPrint('VideoSDK Error: ${error["message"]}');
      notifyListeners();
    });
  }

  void _setupParticipantStreamListeners(Participant participant) {
    // Scan existing streams
    participant.streams.forEach((key, Stream stream) {
      _addStream(participant, stream);
    });

    // Stream enabled listener
    participant.on(Events.streamEnabled, (Stream stream) {
      _addStream(participant, stream);
    });

    // Stream disabled listener
    participant.on(Events.streamDisabled, (Stream stream) {
      _removeStream(participant, stream);
    });
  }

  void _addStream(Participant participant, Stream stream) {
    if (stream.kind == 'video') {
      if (participant.isLocal) {
        localVideoStream = stream;
      } else {
        _remoteVideoStreams[participant.id] = stream;
      }
    } else if (stream.kind == 'audio') {
      if (!participant.isLocal) {
        _remoteAudioStreams[participant.id] = stream;
      }
    }
    notifyListeners();
  }

  void _removeStream(Participant participant, Stream stream) {
    if (stream.kind == 'video') {
      if (participant.isLocal) {
        localVideoStream = null;
      } else {
        _remoteVideoStreams.remove(participant.id);
      }
    } else if (stream.kind == 'audio') {
      if (!participant.isLocal) {
        _remoteAudioStreams.remove(participant.id);
      }
    }
    notifyListeners();
  }

  void toggleMute() {
    if (_room == null) return;
    if (isMuted) {
      _room!.unmuteMic();
      isMuted = false;
    } else {
      _room!.muteMic();
      isMuted = true;
    }
    notifyListeners();
  }

  void toggleVideo() {
    if (_room == null) return;
    if (isCameraOn) {
      _room!.disableCam();
      isCameraOn = false;
    } else {
      _room!.enableCam();
      isCameraOn = true;
    }
    notifyListeners();
  }

  void _cleanup() {
    localVideoStream = null;
    _remoteVideoStreams.clear();
    _remoteAudioStreams.clear();
    speakingUsers.clear();
    _room = null;
  }

  void leave() {
    if (_room != null) {
      _room!.leave();
      _cleanup();
    }
  }

  @override
  void dispose() {
    leave();
    super.dispose();
  }
}
