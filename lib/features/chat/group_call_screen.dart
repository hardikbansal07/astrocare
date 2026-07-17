import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/webrtc_service.dart';
import '../../data/services/api_service.dart';
import '../../data/models/models.dart';

class GroupCallScreen extends StatefulWidget {
  final String groupId;
  final String groupName;
  final bool isVideo;

  const GroupCallScreen({
    super.key,
    required this.groupId,
    required this.groupName,
    required this.isVideo,
  });

  @override
  State<GroupCallScreen> createState() => _GroupCallScreenState();
}

class _GroupCallScreenState extends State<GroupCallScreen> {
  WebRTCService? _webrtcService;
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final Map<String, RTCVideoRenderer> _remoteRenderers = {};
  VoidCallback? _webrtcListener;
  bool _isInitialized = false;

  final Map<String, String> _userNamesCache = {};

  String _getUserName(String userId) {
    if (userId.toLowerCase() == 'you') return 'You';
    if (_userNamesCache.containsKey(userId)) {
      return _userNamesCache[userId]!;
    }
    // Fetch user name asynchronously
    _userNamesCache[userId] = 'User ${userId.length > 4 ? userId.substring(0, 4) : userId}'; // temp placeholder
    ApiService().fetchUserProfileById(userId).then((profile) {
      if (profile != null && mounted) {
        setState(() {
          _userNamesCache[userId] = profile.name;
        });
      }
    });
    return _userNamesCache[userId]!;
  }

  @override
  void initState() {
    super.initState();
    _initCall();
  }

  Future<void> _initCall() async {
    await _localRenderer.initialize();

    _webrtcService = WebRTCService(
      channelId: widget.groupId,
      enableVideo: widget.isVideo,
    );

    _webrtcListener = () {
      if (!mounted) return;
      _updateLocalRenderer();
      _updateRemoteRenderers();
      setState(() {});
    };

    _webrtcService!.addListener(_webrtcListener!);

    try {
      await _webrtcService!.connect();
      setState(() => _isInitialized = true);
    } catch (e) {
      debugPrint('Failed to connect group call WebRTC: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to access media devices: $e')),
        );
        _hangup();
      }
    }
  }

  void _updateLocalRenderer() {
    final currentLocalSource = _webrtcService?.isScreenSharing == true
        ? _webrtcService?.screenStream
        : _webrtcService?.localStream;
    if (_localRenderer.srcObject != currentLocalSource) {
      _localRenderer.srcObject = currentLocalSource;
    }
  }

  void _updateRemoteRenderers() async {
    final streams = _webrtcService?.remoteStreams ?? {};

    // Initialize/update new remote streams
    for (final entry in streams.entries) {
      final uid = entry.key;
      final stream = entry.value;

      if (!_remoteRenderers.containsKey(uid)) {
        final r = RTCVideoRenderer();
        await r.initialize();
        r.srcObject = stream;
        _remoteRenderers[uid] = r;
        if (mounted) setState(() {});
      } else if (_remoteRenderers[uid]?.srcObject != stream) {
        _remoteRenderers[uid]?.srcObject = stream;
      }
    }

    // Clean up closed remote streams
    final toRemove = <String>[];
    for (final uid in _remoteRenderers.keys) {
      if (!streams.containsKey(uid)) {
        toRemove.add(uid);
      }
    }

    for (final uid in toRemove) {
      final r = _remoteRenderers.remove(uid);
      r?.srcObject = null;
      r?.dispose();
    }

    if (toRemove.isNotEmpty && mounted) {
      setState(() {});
    }
  }

  void _hangup() {
    _webrtcService?.leave();
    if (_webrtcListener != null && _webrtcService != null) {
      _webrtcService!.removeListener(_webrtcListener!);
    }
    _webrtcService?.dispose();
    _webrtcService = null;

    _localRenderer.srcObject = null;
    _localRenderer.dispose();

    for (final r in _remoteRenderers.values) {
      r.srcObject = null;
      r.dispose();
    }
    _remoteRenderers.clear();

    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    // Safety fallback
    _webrtcService?.leave();
    super.dispose();
  }

  TextStyle _outfit(double size, FontWeight weight, Color color) =>
      GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);

  @override
  Widget build(BuildContext context) {
    if (_webrtcService == null) {
      return Scaffold(
        drawerEnableOpenDragGesture: false,
        endDrawerEnableOpenDragGesture: false,
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(Colors.purple)),
        ),
      );
    }

    final int remoteCount = _remoteRenderers.length;
    final int totalViews = 1 + remoteCount; // 1 local + remotes

    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.groupName,
                          style: _outfit(20, FontWeight.w800, Colors.white),
                        ),
                        SizedBox(height: 3),
                        Text(
                          _webrtcService!.connectionStatus,
                          style: _outfit(13, FontWeight.w500, AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (widget.isVideo)
                    IconButton(
                      icon: Icon(
                        _webrtcService!.isScreenSharing ? Icons.stop_screen_share_rounded : Icons.screen_share_rounded,
                        color: Colors.white,
                      ),
                      onPressed: () async {
                        try {
                          await _webrtcService!.toggleScreenShare();
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Screen sharing not supported on this device')),
                          );
                        }
                      },
                    ),
                ],
              ),
            ),

            // Video Grid / Avatars View
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: _buildMediaLayout(totalViews),
              ),
            ),

            // Call Controls Action Bar
            _buildControlsBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaLayout(int totalViews) {
    if (totalViews == 1) {
      // Just local user
      return _buildLocalViewTile(isFullScreen: true);
    } else if (totalViews == 2) {
      // Split view (2 users)
      return Column(
        children: [
          Expanded(child: _buildLocalViewTile()),
          SizedBox(height: 10),
          Expanded(child: _buildRemoteViewTile(_remoteRenderers.keys.first, _remoteRenderers.values.first)),
        ],
      );
    } else {
      // Grid view (3+ users)
      final allKeys = [
        'local',
        ..._remoteRenderers.keys,
      ];

      return GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 0.8,
        ),
        itemCount: allKeys.length,
        itemBuilder: (context, index) {
          final key = allKeys[index];
          if (key == 'local') {
            return _buildLocalViewTile();
          } else {
            return _buildRemoteViewTile(key, _remoteRenderers[key]!);
          }
        },
      );
    }
  }

  Widget _buildLocalViewTile({bool isFullScreen = false}) {
    final showVideo = widget.isVideo && _webrtcService!.isCameraEnabled;
    final isSpeaking = _webrtcService!.speakingUsers.contains(_webrtcService!.userId);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSpeaking ? AppColors.onlineGreen : AppColors.border,
          width: isSpeaking ? 3.0 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (showVideo && _localRenderer.srcObject != null)
            RTCVideoView(
              _localRenderer,
              objectFit: _webrtcService!.isScreenSharing
                  ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
                  : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            )
          else
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: AppColors.border,
                    child: Text(
                      ApiService().currentUser?.name.isNotEmpty == true
                          ? ApiService().currentUser!.name[0].toUpperCase()
                          : 'U',
                      style: _outfit(28, FontWeight.w700, Colors.white),
                    ),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'You',
                    style: _outfit(14, FontWeight.w600, Colors.white),
                  ),
                ],
              ),
            ),
          Positioned(
            bottom: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'You',
                    style: _outfit(11, FontWeight.w600, Colors.white),
                  ),
                  if (_webrtcService!.isMuted) ...[
                    SizedBox(width: 4),
                    Icon(Icons.mic_off_rounded, color: Colors.redAccent, size: 12),
                  ]
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemoteViewTile(String uid, RTCVideoRenderer renderer) {
    final hasVideo = widget.isVideo && _webrtcService!.hasRemoteVideo(uid);
    final isSpeaking = _webrtcService!.speakingUsers.contains(uid);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSpeaking ? AppColors.onlineGreen : AppColors.border,
          width: isSpeaking ? 3.0 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (hasVideo && renderer.srcObject != null)
            RTCVideoView(
              renderer,
              objectFit: _webrtcService!.isRemoteScreenSharing(uid)
                  ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
                  : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            )
          else
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: AppColors.border,
                    child: Text(
                      _getUserName(uid).isNotEmpty ? _getUserName(uid)[0].toUpperCase() : '?',
                      style: _outfit(28, FontWeight.w700, Colors.white),
                    ),
                  ),
                  SizedBox(height: 12),
                  Text(
                    _getUserName(uid),
                    style: _outfit(14, FontWeight.w600, Colors.white),
                  ),
                ],
              ),
            ),
          Positioned(
            bottom: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _getUserName(uid),
                style: _outfit(11, FontWeight.w600, Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsBar() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: BoxDecoration(
        color: Color(0xFF0F0F14),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(30),
          topRight: Radius.circular(30),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Mute Mic Button
          _buildControlButton(
            icon: _webrtcService!.isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
            color: _webrtcService!.isMuted ? Colors.redAccent : Colors.white24,
            iconColor: Colors.white,
            onPressed: () {
              setState(() {
                _webrtcService!.toggleMute();
              });
            },
          ),

          // Toggle Video Button (Only if video call)
          if (widget.isVideo)
            _buildControlButton(
              icon: _webrtcService!.isCameraEnabled ? Icons.videocam_rounded : Icons.videocam_off_rounded,
              color: _webrtcService!.isCameraEnabled ? Colors.white24 : Colors.redAccent,
              iconColor: Colors.white,
              onPressed: () {
                setState(() {
                  _webrtcService!.toggleVideo();
                });
              },
            ),

          // Toggle Speakerphone
          _buildControlButton(
            icon: _webrtcService!.isSpeakerphoneOn ? Icons.volume_up_rounded : Icons.volume_down_rounded,
            color: _webrtcService!.isSpeakerphoneOn ? AppColors.accentPurple : Colors.white24,
            iconColor: Colors.white,
            onPressed: () {
              setState(() {
                _webrtcService!.toggleSpeakerphone();
              });
            },
          ),

          // Hang up Button
          _buildControlButton(
            icon: Icons.call_end_rounded,
            color: Colors.red,
            iconColor: Colors.white,
            onPressed: _hangup,
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required Color color,
    required Color iconColor,
    required VoidCallback onPressed,
  }) {
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, color: iconColor, size: 24),
        onPressed: onPressed,
      ),
    );
  }
}
