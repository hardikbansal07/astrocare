import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../data/services/webrtc_service.dart';
import '../../data/services/api_service.dart';

class VoiceRoomScreen extends StatefulWidget {
  final String roomName;

  const VoiceRoomScreen({super.key, required this.roomName});

  @override
  State<VoiceRoomScreen> createState() => _VoiceRoomScreenState();
}

class _VoiceRoomScreenState extends State<VoiceRoomScreen> {
  WebRTCService? _webRTC;
  bool _isLoading = true;
  bool _isDeafened = false;
  VoidCallback? _webrtcListener;
  final Map<String, RTCVideoRenderer> _remoteRenderers = {};
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();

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

  TextStyle _outfit(double size, FontWeight weight, Color color) =>
      GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);

  @override
  void initState() {
    super.initState();
    _initWebRTC();
  }

  Future<void> _initWebRTC() async {
    // Request microphone permission first
    final status = await Permission.microphone.request();
    if (status != PermissionStatus.granted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Microphone permission is required for voice rooms.'),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
        Navigator.maybePop(context);
      }
      return;
    }

    await _localRenderer.initialize();
    _webRTC = WebRTCService(channelId: widget.roomName);
    
    _webrtcListener = () {
      if (mounted) {
        // Update local screen sharing stream
        if (_webRTC!.isScreenSharing) {
          if (_webRTC!.screenStream != null && _localRenderer.srcObject != _webRTC!.screenStream) {
            _localRenderer.srcObject = _webRTC!.screenStream;
          }
        } else {
          _localRenderer.srcObject = null;
        }

        _syncRemoteRenderers();
        setState(() {});
      }
    };
    _webRTC!.addListener(_webrtcListener!);
    
    try {
      await _webRTC!.connect();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to connect to voice room: $e'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
        Navigator.maybePop(context);
      }
      return;
    }
    
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _syncRemoteRenderers() async {
    if (_webRTC == null) return;
    
    final active = _webRTC!.activeUsers;
    
    // 1. Remove users who left
    final leftUsers = _remoteRenderers.keys.where((uid) => !active.contains(uid)).toList();
    for (final uid in leftUsers) {
      final renderer = _remoteRenderers.remove(uid);
      if (renderer != null) {
        renderer.srcObject = null;
        try {
          await renderer.dispose();
        } catch (e) {
          debugPrint("Error disposing renderer for $uid: $e");
        }
      }
    }
    
    // 2. Add new users
    for (final uid in active) {
      if (!_remoteRenderers.containsKey(uid)) {
        final stream = _webRTC!.getRemoteStream(uid);
        if (stream != null) {
          final renderer = RTCVideoRenderer();
          await renderer.initialize();
          renderer.srcObject = stream;
          _remoteRenderers[uid] = renderer;
          if (mounted) setState(() {});
        }
      } else {
        // If stream was null before but is now available, set it
        final renderer = _remoteRenderers[uid]!;
        if (renderer.srcObject == null) {
          final stream = _webRTC!.getRemoteStream(uid);
          if (stream != null) {
            renderer.srcObject = stream;
            if (mounted) setState(() {});
          }
        }
      }
    }
  }

  @override
  void dispose() {
    if (_webRTC != null && _webrtcListener != null) {
      _webRTC!.removeListener(_webrtcListener!);
      _webrtcListener = null;
    }
    _webRTC?.dispose();
    
    _localRenderer.srcObject = null;
    try {
      _localRenderer.dispose();
    } catch (_) {}

    for (final renderer in _remoteRenderers.values) {
      renderer.srcObject = null;
      try {
        renderer.dispose();
      } catch (_) {}
    }
    _remoteRenderers.clear();
    
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.roomName, style: _outfit(20, FontWeight.w800, AppColors.textPrimary)),
            Text('${_webRTC?.activeUsers.length ?? 0} listening', style: _outfit(13, FontWeight.w400, const Color(0xFF10B981))),
          ],
        ),
        leading: IconButton(
          icon: Icon(Icons.keyboard_arrow_down, color: AppColors.textPrimary, size: 32),
          onPressed: () => Navigator.maybePop(context),
        ),
        actions: [
          IconButton(icon: Icon(Icons.more_vert, color: AppColors.textPrimary), onPressed: () {}),
        ],
      ),
      body: _isLoading 
        ? Center(child: CircularProgressIndicator()) 
        : Stack(
            children: [
              // RTCVideoViews to play remote streams (audio, and video if they share screen)
              ..._remoteRenderers.entries.map((entry) {
                final isSharing = _webRTC?.activeScreenShareUser == entry.key;
                return SizedBox(
                  width: isSharing ? 0.01 : 1,
                  height: isSharing ? 0.01 : 1,
                  child: Opacity(
                    opacity: 0.01,
                    child: RTCVideoView(entry.value),
                  ),
                );
              }),
              Column(
                children: [
                  SizedBox(height: 20),
                  if (_webRTC?.activeScreenShareUser != null) ...[
                    _buildScreenShareViewport(_webRTC!.activeScreenShareUser!),
                  ],
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: _webRTC?.activeScreenShareUser != null ? 4 : 3,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: _webRTC?.activeScreenShareUser != null ? 0.95 : 0.8,
                      ),
                      itemCount: (_webRTC?.activeUsers.length ?? 0) + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          final localIsSpeaking = _webRTC?.speakingUsers.contains(_webRTC!.userId) ?? false;
                          return _buildParticipantAvatar(
                            name: "You",
                            isMuted: _webRTC?.isMuted ?? false,
                            isSpeaking: localIsSpeaking,
                          );
                        }
                        final remoteUserId = _webRTC!.activeUsers[index - 1];
                        final isSpeaking = _webRTC!.speakingUsers.contains(remoteUserId);
                        return _buildParticipantAvatar(
                          name: _getUserName(remoteUserId),
                          isMuted: false,
                          isSpeaking: isSpeaking,
                        );
                      },
                    ),
                  ),
                  
                  // Bottom Controls
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 30),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.only(topLeft: Radius.circular(30), topRight: Radius.circular(30)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildControlButton(
                          icon: (_webRTC?.isMuted ?? false) ? Icons.mic_off : Icons.mic,
                          label: (_webRTC?.isMuted ?? false) ? 'Muted' : 'Mic On',
                          isActive: !(_webRTC?.isMuted ?? false),
                          onTap: () => _webRTC?.toggleMute(),
                        ),
                        _buildControlButton(
                          icon: (_webRTC?.isScreenSharing ?? false) ? Icons.screen_share : Icons.stop_screen_share_outlined,
                          label: (_webRTC?.isScreenSharing ?? false) ? 'Sharing' : 'Share Screen',
                          isActive: (_webRTC?.isScreenSharing ?? false),
                          onTap: () async {
                            if (_webRTC != null) {
                              try {
                                await _webRTC!.toggleScreenShare();
                                setState(() {});
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Failed to share screen: ${e.toString().replaceAll('Exception: ', '')}'),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                              }
                            }
                          },
                        ),
                        _buildControlButton(
                          icon: _isDeafened ? Icons.headset_off : Icons.headset,
                          label: _isDeafened ? 'Deafened' : 'Audio On',
                          isActive: !_isDeafened,
                          onTap: () => setState(() => _isDeafened = !_isDeafened),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.maybePop(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDC2626),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.pan_tool, color: AppColors.textPrimary, size: 20),
                                SizedBox(width: 8),
                                Text('Leave', style: _outfit(16, FontWeight.w700, AppColors.textPrimary)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
    );
  }

  Widget _buildScreenShareViewport(String screenShareUser) {
    final isLocal = screenShareUser == _webRTC!.userId;
    final renderer = isLocal ? _localRenderer : _remoteRenderers[screenShareUser];
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      height: MediaQuery.of(context).size.height * 0.45,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF7C3AED).withOpacity(0.3), width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (renderer != null && renderer.srcObject != null)
            Positioned.fill(
              child: RTCVideoView(
                renderer,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitContain,
              ),
            )
          else
            Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
              ),
            ),
          Positioned(
            bottom: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.screen_share, color: Color(0xFF10B981), size: 16),
                  SizedBox(width: 6),
                  Text(
                    isLocal ? "You are sharing your screen" : "User ${screenShareUser.length > 4 ? screenShareUser.substring(0, 4) : screenShareUser} is sharing screen",
                    style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton({required IconData icon, required String label, required bool isActive, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: isActive ? AppColors.divider : const Color(0xFF374151).withOpacity(0.5),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: isActive ? AppColors.textPrimary : AppColors.textSecondary, size: 26),
          ),
          SizedBox(height: 8),
          Text(label, style: _outfit(12, FontWeight.w500, isActive ? AppColors.textPrimary : AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildParticipantAvatar({required String name, required bool isMuted, required bool isSpeaking}) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: isSpeaking
                    ? Border.all(color: const Color(0xFF10B981), width: 3)
                    : null,
              ),
              child: CircleAvatar(
                radius: 36,
                backgroundColor: AppColors.surfaceLight,
                child: Icon(Icons.person, color: AppColors.textMuted, size: 36),
              ),
            ),
            if (isMuted)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.cardBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.mic_off, size: 14, color: Colors.red),
              ),
          ],
        ),
        SizedBox(height: 8),
        Text(
          name,
          style: _outfit(14, FontWeight.w600, AppColors.textPrimary),
        ),
      ],
    );
  }
}
