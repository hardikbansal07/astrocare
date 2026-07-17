import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/api_service.dart';
import '../../data/services/websocket_service.dart';
import '../../data/services/webrtc_service.dart';
import '../../data/models/models.dart';

// ─── Inline chat message model ────────────────────────────────────────────────
class _ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String content;
  final String time;
  final bool isRead;
  final String reactions;

  const _ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.content,
    required this.time,
    this.isRead = false,
    this.reactions = '[]',
  });

  bool get isMe => senderId == 'me';
}

// ─── Seed data ─────────────────────────────────────────────────────────────────
final List<_ChatMessage> _seedMessages = [
  const _ChatMessage(
    id: '1',
    senderId: '00000000-0000-0000-0000-000000000001',
    senderName: 'Priya',
    content: 'Hey! I saw we matched at 94.5% 🔥',
    time: '3:00 pm',
  ),
  const _ChatMessage(
    id: '2',
    senderId: 'me',
    senderName: 'Me',
    content: 'Yes! I was surprised too. We have so much in common!',
    time: '3:02 pm',
  ),
  const _ChatMessage(
    id: '3',
    senderId: '00000000-0000-0000-0000-000000000001',
    senderName: 'Priya',
    content: 'I checked your portfolio, your design work is incredible! ✨',
    time: '3:05 pm',
  ),
  const _ChatMessage(
    id: '4',
    senderId: 'me',
    senderName: 'Me',
    content: 'Thank you so much! I love your photography too',
    time: '3:08 pm',
  ),
  const _ChatMessage(
    id: '5',
    senderId: '00000000-0000-0000-0000-000000000001',
    senderName: 'Priya',
    content: 'Would love to collaborate sometime! Maybe a design + photo project?',
    time: '3:10 pm',
  ),
  const _ChatMessage(
    id: '6',
    senderId: 'me',
    senderName: 'Me',
    content: "That sounds amazing! I'm in 🎨",
    time: '3:11 pm',
  ),
  const _ChatMessage(
    id: '7',
    senderId: '00000000-0000-0000-0000-000000000001',
    senderName: 'Priya',
    content: 'Perfect! Are you free this weekend?',
    time: '3:12 pm',
  ),
];

// ─── Common interests for the banner ──────────────────────────────────────────
const List<String> _commonInterests = ['Design', 'Photography', 'Travel'];

// ══════════════════════════════════════════════════════════════════════════════
//  ChatScreen
// ══════════════════════════════════════════════════════════════════════════════
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with TickerProviderStateMixin {
  final List<_ChatMessage> _messages = [];
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  UserModel? _otherUser;
  StreamSubscription? _wsSubscription;
  StreamSubscription? _rawSubscription;

  // --- WebRTC Call States ---
  String _callState = 'idle'; // 'idle', 'ringing_out', 'ringing_in', 'connected'
  String _callType = 'voice'; // 'voice', 'video'
  String _callChannelId = '';
  WebRTCService? _webrtcService;
  Timer? _callTimeoutTimer;
  
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  VoidCallback? _webrtcListener;
  bool _lastRemoteScreenSharing = false;
  String? _lastRemoteVideoTrackId;
  String? _lastLocalVideoTrackId;

  bool _isSendActive = false;
  bool _otherIsTyping = false;
  Timer? _typingTimer;
  Timer? _stopTypingTimer;

  // Send-button pulse animation
  late final AnimationController _sendPulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
    lowerBound: 0.9,
    upperBound: 1.0,
    value: 1.0,
  );

  @override
  void initState() {
    super.initState();
    _localRenderer.initialize();
    _remoteRenderer.initialize();
    _controller.addListener(() {
      final hasText = _controller.text.trim().isNotEmpty;
      if (hasText != _isSendActive) {
        setState(() => _isSendActive = hasText);
      }
      // Send typing indicator
      if (hasText && _otherUser != null) {
        _typingTimer?.cancel();
        _typingTimer = Timer(const Duration(milliseconds: 300), () {
          WebSocketService().sendRaw({
            'typing_event': true,
            'receiver_id': _otherUser!.id,
          });
        });
        // Stop typing after 3 seconds of no input
        _stopTypingTimer?.cancel();
        _stopTypingTimer = Timer(const Duration(seconds: 3), () {
          WebSocketService().sendRaw({
            'typing_event': false,
            'receiver_id': _otherUser!.id,
          });
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_otherUser == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      String? startCall;
      String? joinCall;
      if (args is UserModel) {
        _otherUser = args;
      } else if (args is Map<String, dynamic>) {
        _otherUser = args['user'] as UserModel;
        startCall = args['startCall'] as String?;
        joinCall = args['joinCall'] as String?;
      } else {
        // Fallback user: Priya Sharma
        _otherUser = const UserModel(
          id: '00000000-0000-0000-0000-000000000001',
          name: 'Priya Sharma',
          handle: '@priyasharma',
          bio: 'Designer → Product Thinker. I love clean lines and clear ideas.',
          quote: 'I create. I think. I develop.',
          location: 'Mumbai',
          interests: ['Design', 'Photography', 'Travel'],
          tags: ['Design', 'Photography', 'Travel'],
          followers: 12400,
          following: 287,
          posts: 47,
        );
      }
      WebSocketService().activeChatUserId = _otherUser?.id;
      _loadChatHistory();
      _setupWebSocket();
      if (startCall != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _initiateCall(startCall!);
        });
      } else if (joinCall != null) {
        final currentUserId = ApiService().currentUser?.id ?? '0';
        final otherId = _otherUser?.id ?? '';
        final idList = [currentUserId, otherId]..sort();
        _callChannelId = 'call_${idList[0]}_${idList[1]}';
        _callType = joinCall;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _joinWebRTCSession();
        });
      }
    }
  }

  Future<void> _loadChatHistory() async {
    final otherId = _otherUser?.id ?? '';
    if (otherId.isEmpty) return;
    final history = await ApiService().fetchChatHistory(otherId);
    
    if (mounted) {
      setState(() {
        _messages.clear();
        _messages.addAll(history.map((m) => _mapToChatMessage(m)));
      });
      // Mark messages from other user as read
      final otherId = _otherUser?.id ?? '';
      if (otherId.isNotEmpty) {
        ApiService().markMessagesRead(otherId);
        // Notify sender via WS that we read their messages
        WebSocketService().sendRaw({
          'read_event': true,
          'receiver_id': otherId,
        });
      }
    }
  }

  void _setupWebSocket() {
    final currentUserId = ApiService().currentUser?.id ?? '0';
    final jwtToken = ApiService().token;
    if (jwtToken != null) {
      WebSocketService().connect(jwtToken);
    }
    
    _wsSubscription?.cancel();
    _wsSubscription = WebSocketService().messagesStream.listen((msg) {
      final otherIdStr = _otherUser?.id ?? '1';
      final isBetweenUs = msg.senderId.toLowerCase().trim() == currentUserId.toLowerCase().trim() ||
                          msg.senderId.toLowerCase().trim() == otherIdStr.toLowerCase().trim();
      if (isBetweenUs) {
        if (mounted) {
          setState(() {
            _messages.add(_mapToChatMessage(msg));
          });
          
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _scrollController.animateTo(
                0,
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
              );
            }
          });
        }
      }
    });

    _rawSubscription?.cancel();
    _rawSubscription = WebSocketService().rawStream.listen((parsed) {
      _handleRawWebSocketEvent(parsed);
    });
  }

  void _handleRawWebSocketEvent(Map<String, dynamic> data) {
    if (data['presence_event'] != null) {
      final presenceUserId = data['user_id']?.toString();
      final isOnline = data['presence_event'] == 'online';
      if (presenceUserId != null && presenceUserId == _otherUser?.id) {
        setState(() {
          _otherUser = UserModel(
            id: _otherUser!.id,
            name: _otherUser!.name,
            handle: _otherUser!.handle,
            avatarUrl: _otherUser!.avatarUrl,
            bio: _otherUser!.bio,
            quote: _otherUser!.quote,
            location: _otherUser!.location,
            interests: _otherUser!.interests,
            tags: _otherUser!.tags,
            followers: _otherUser!.followers,
            following: _otherUser!.following,
            posts: _otherUser!.posts,
            gender: _otherUser!.gender,
            nakshatra: _otherUser!.nakshatra,
            pada: _otherUser!.pada,
            isOnline: isOnline,
          );
        });
      }
      return;
    }

    // Typing indicator event
    if (data['typing_event'] != null) {
      final senderId = data['sender_id']?.toString();
      if (senderId == _otherUser?.id && mounted) {
        setState(() => _otherIsTyping = data['typing_event'] == true);
      }
      return;
    }

    // Read receipt event
    if (data['read_event'] != null) {
      final senderId = data['sender_id']?.toString();
      if (senderId == _otherUser?.id && mounted) {
        setState(() {
          for (int i = 0; i < _messages.length; i++) {
            if (_messages[i].isMe) {
              _messages[i] = _ChatMessage(
                id: _messages[i].id,
                senderId: _messages[i].senderId,
                senderName: _messages[i].senderName,
                content: _messages[i].content,
                time: _messages[i].time,
                isRead: true,
                reactions: _messages[i].reactions,
              );
            }
          }
        });
      }
      return;
    }

    // Reaction event
    if (data['reaction_event'] != null) {
      final messageId = data['message_id']?.toString();
      final reactionsStr = data['reactions']?.toString() ?? '[]';
      if (messageId != null && mounted) {
        setState(() {
          for (int i = 0; i < _messages.length; i++) {
            if (_messages[i].id == messageId) {
              _messages[i] = _ChatMessage(
                id: _messages[i].id,
                senderId: _messages[i].senderId,
                senderName: _messages[i].senderName,
                content: _messages[i].content,
                time: _messages[i].time,
                isRead: _messages[i].isRead,
                reactions: reactionsStr,
              );
              break;
            }
          }
        });
      }
      return;
    }

    final callEvent = data['call_event'];
    if (callEvent == null) return;

    final senderId = data['sender_id']?.toString();
    final receiverId = data['receiver_id']?.toString();
    final currentUserId = ApiService().currentUser?.id ?? '0';
    
    final otherIdStr = _otherUser?.id ?? '1';
    final isBetweenUs = (senderId == currentUserId && receiverId == otherIdStr) || 
                        (senderId == otherIdStr && receiverId == currentUserId);
                        
    if (!isBetweenUs) return;

    switch (callEvent) {
      case 'invite':
        if (senderId == otherIdStr && _callState == 'idle') {
          setState(() {
            _callState = 'ringing_in';
            _callType = data['call_type'] ?? 'voice';
            _callChannelId = data['channel_id'] ?? '';
          });
        }
        break;
      case 'accept':
        if (senderId == otherIdStr && _callState == 'ringing_out') {
          _joinWebRTCSession();
        }
        break;
      case 'decline':
        if (senderId == otherIdStr && (_callState == 'ringing_out' || _callState == 'ringing_in')) {
          _cleanupCallState();
          _showSnack('Call declined.');
        }
        break;
      case 'hangup':
        if (_callState != 'idle') {
          _cleanupCallState();
          _showSnack('Call ended.');
        }
        break;
    }
  }

  void _initiateCall(String callType) {
    if (_callState != 'idle') return;
    
    final currentUserId = ApiService().currentUser?.id ?? '0';
    final otherId = _otherUser?.id ?? '';
    if (otherId.isEmpty) return;

    final idList = [currentUserId, otherId]..sort();
    final channelId = 'call_${idList[0]}_${idList[1]}';

    setState(() {
      _callState = 'ringing_out';
      _callType = callType;
      _callChannelId = channelId;
    });

    final payload = {
      'receiver_id': otherId,
      'call_event': 'invite',
      'call_type': callType,
      'channel_id': channelId,
      'sender_name': ApiService().currentUser?.name ?? 'Someone',
    };
    
    WebSocketService().sendRaw(payload);

    // 30 seconds timeout
    _callTimeoutTimer?.cancel();
    _callTimeoutTimer = Timer(const Duration(seconds: 30), () {
      if (_callState == 'ringing_out') {
        _hangupCall();
        _showSnack('No answer.');
      }
    });
  }

  void _acceptCall() {
    if (_callState != 'ringing_in' || _callChannelId.isEmpty) return;
    
    final otherId = _otherUser?.id ?? '';
    if (otherId.isEmpty) return;

    final payload = {
      'receiver_id': otherId,
      'call_event': 'accept',
      'channel_id': _callChannelId,
    };
    WebSocketService().sendRaw(payload);
    
    _joinWebRTCSession();
  }

  void _declineCall() {
    if (_callState != 'ringing_in' || _callChannelId.isEmpty) return;
    
    final otherId = _otherUser?.id ?? '';
    if (otherId.isEmpty) return;

    final payload = {
      'receiver_id': otherId,
      'call_event': 'decline',
      'channel_id': _callChannelId,
    };
    WebSocketService().sendRaw(payload);
    
    _cleanupCallState();
  }

  void _hangupCall() {
    if (_callState == 'idle') return;
    
    final otherId = _otherUser?.id ?? '';
    if (otherId.isEmpty) return;

    final payload = {
      'receiver_id': otherId,
      'call_event': 'hangup',
      'channel_id': _callChannelId,
    };
    WebSocketService().sendRaw(payload);
    
    _cleanupCallState();
  }

  void _joinWebRTCSession() async {
    if (_callChannelId.isEmpty) return;
    
    setState(() {
      _callState = 'connected';
    });

    // Request permissions for microphone/camera based on call type
    if (_callType == 'video') {
      await [Permission.microphone, Permission.camera].request();
    } else {
      await Permission.microphone.request();
    }

    _webrtcService = WebRTCService(
      channelId: _callChannelId, 
      enableVideo: _callType == 'video'
    );

    _webrtcListener = () {
      if (!mounted) return;
      setState(() {});
        
      // Force-reset local stream renderer to prevent native texture freezing
      final currentLocalSource = _webrtcService!.isScreenSharing ? _webrtcService!.screenStream : _webrtcService!.localStream;
      final localVideoTrack = (currentLocalSource != null && currentLocalSource.getVideoTracks().isNotEmpty) 
          ? currentLocalSource.getVideoTracks().first 
          : null;
      final localVideoTrackId = localVideoTrack?.id;
      
      if (_localRenderer.srcObject != currentLocalSource || _lastLocalVideoTrackId != localVideoTrackId) {
        _lastLocalVideoTrackId = localVideoTrackId;
        _localRenderer.srcObject = null;
        _localRenderer.srcObject = currentLocalSource;
      }
      
      // Force-reset remote stream renderer to prevent native texture freezing
      final otherId = _otherUser?.id ?? '';
      final remoteStream = otherId.isNotEmpty
          ? (_webrtcService!.getRemoteStream(otherId) ?? _webrtcService!.firstRemoteStream)
          : _webrtcService!.firstRemoteStream;
          
      final remoteVideoTrack = (remoteStream != null && remoteStream.getVideoTracks().isNotEmpty)
          ? remoteStream.getVideoTracks().first
          : null;
      final remoteVideoTrackId = remoteVideoTrack?.id;
      final isRemoteSharing = otherId.isNotEmpty && _webrtcService!.isRemoteScreenSharing(otherId);
      
      if (_remoteRenderer.srcObject != remoteStream || 
          _lastRemoteVideoTrackId != remoteVideoTrackId || 
          _lastRemoteScreenSharing != isRemoteSharing) {
        _lastRemoteVideoTrackId = remoteVideoTrackId;
        _lastRemoteScreenSharing = isRemoteSharing;
        _remoteRenderer.srcObject = null;
        _remoteRenderer.srcObject = remoteStream;
      }
    };
    
    _webrtcService!.addListener(_webrtcListener!);

    try {
      await _webrtcService!.connect();
    } catch (e) {
      _showSnack('Failed to access camera/microphone: $e');
      _hangupCall();
    }
  }

  void _cleanupCallState() {
    _callTimeoutTimer?.cancel();
    
    if (_webrtcService != null && _webrtcListener != null) {
      _webrtcService!.removeListener(_webrtcListener!);
      _webrtcListener = null;
    }
    _webrtcService?.dispose();
    _webrtcService = null;

    _localRenderer.srcObject = null;
    _remoteRenderer.srcObject = null;

    setState(() {
      _callState = 'idle';
      _callChannelId = '';
    });
  }

  _ChatMessage _mapToChatMessage(MessageModel m) {
    final isMe = m.senderId == (ApiService().currentUser?.id ?? '0');
    final formattedTime = '${m.timestamp.hour > 12 ? m.timestamp.hour - 12 : (m.timestamp.hour == 0 ? 12 : m.timestamp.hour)}:${m.timestamp.minute.toString().padLeft(2, '0')} ${m.timestamp.hour >= 12 ? 'pm' : 'am'}';
    return _ChatMessage(
      id: m.id,
      senderId: isMe ? 'me' : m.senderId,
      senderName: isMe ? 'Me' : (_otherUser?.name ?? m.senderName),
      content: m.content,
      time: formattedTime,
      reactions: m.reactions,
    );
  }

  @override
  void dispose() {
    _callTimeoutTimer?.cancel();
    _wsSubscription?.cancel();
    _rawSubscription?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    _sendPulse.dispose();
    if (_webrtcService != null && _webrtcListener != null) {
      _webrtcService!.removeListener(_webrtcListener!);
      _webrtcListener = null;
    }
    _webrtcService?.dispose();
    WebSocketService().activeChatUserId = null;
    try {
      _localRenderer.dispose();
      _remoteRenderer.dispose();
    } catch (_) {}
    super.dispose();
  }

  // ── Send ────────────────────────────────────────────────────────────────────
  void _sendMessage([String? content]) {
    final text = content ?? _controller.text.trim();
    if (text.isEmpty || _otherUser == null) return;

    HapticFeedback.lightImpact();

    // Pulse the send button
    _sendPulse.reverse().then((_) => _sendPulse.forward());

    final otherId = _otherUser!.id;
    
    if (!WebSocketService().isConnected) {
      _showSnack('Not connected. Reconnecting to chat server... Please try again.');
      final jwtToken = ApiService().token;
      if (jwtToken != null) WebSocketService().connect(jwtToken);
      return;
    }

    WebSocketService().sendMessage(otherId, text);
    
    setState(() {
      _controller.clear();
    });
  }

  // ── SnackBar ────────────────────────────────────────────────────────────────
  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.outfit(color: AppColors.textPrimary),
        ),
        backgroundColor: AppColors.surfaceLight,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showReactionDialog(_ChatMessage msg) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.4),
      builder: (context) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF1F1F24),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: const Color(0xFF2D2D34), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.4),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: ['❤️', '👍', '😂', '😮', '😢', '🙏'].map((emoji) {
                      return GestureDetector(
                        onTap: () async {
                          Navigator.pop(context);
                          final reactionsStr = await ApiService().reactToMessage(msg.id, emoji);
                          if (reactionsStr != null && mounted) {
                            setState(() {
                              final idx = _messages.indexWhere((m) => m.id == msg.id);
                              if (idx != -1) {
                                _messages[idx] = _ChatMessage(
                                  id: _messages[idx].id,
                                  senderId: _messages[idx].senderId,
                                  senderName: _messages[idx].senderName,
                                  content: _messages[idx].content,
                                  time: _messages[idx].time,
                                  isRead: _messages[idx].isRead,
                                  reactions: reactionsStr,
                                );
                              }
                            });
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            emoji,
                            style: TextStyle(fontSize: 26),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  if (msg.senderId == ApiService().currentUser?.id) ...[
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(color: Color(0xFF2D2D34), height: 1),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(context);
                        // Make fake API call to delete
                        setState(() {
                          _messages.removeWhere((m) => m.id == msg.id);
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Message deleted', style: GoogleFonts.outfit()),
                            backgroundColor: AppColors.surface,
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                            SizedBox(width: 8),
                            Text('Delete', style: GoogleFonts.outfit(color: Colors.redAccent, fontSize: 16, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Sender grouping helpers ─────────────────────────────────────────────────
  // The ListView is reversed: index 0 = last message (bottom visual).
  // realIndex = _messages.length - 1 - reversedIndex

  bool _isFirstInGroup(int reversedIndex) {
    final count = _messages.length;
    final realIndex = count - 1 - reversedIndex;
    if (realIndex == count - 1) return true;
    return _messages[realIndex].senderId != _messages[realIndex + 1].senderId;
  }

  bool _isLastInGroup(int reversedIndex) {
    final count = _messages.length;
    final realIndex = count - 1 - reversedIndex;
    if (realIndex == 0) return true;
    return _messages[realIndex].senderId != _messages[realIndex - 1].senderId;
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  BUILD
  // ══════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
      appBar: _buildAppBar(),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  reverse: true,
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 12,
                    bottom: 8,
                  ),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[_messages.length - 1 - index];
                    final firstInGroup = _isFirstInGroup(index);
                    final lastInGroup = _isLastInGroup(index);
                    final topPad = firstInGroup ? 12.0 : 2.0;

                    return Padding(
                      padding: EdgeInsets.only(top: topPad),
                      child: msg.isMe
                          ? _MyBubble(
                              msg: msg,
                              isLastInGroup: lastInGroup,
                              onLongPress: () => _showReactionDialog(msg),
                            )
                          : _TheirBubble(
                              msg: msg,
                              isFirstInGroup: firstInGroup,
                              isLastInGroup: lastInGroup,
                              onLongPress: () => _showReactionDialog(msg),
                            ),
                    );
                  },
                ),
              ),
              _buildInputBar(),
            ],
          ),
          _buildCallingOverlay(),
        ],
      ),
    );
  }

  Widget _buildCallingOverlay() {
    if (_callState == 'idle') return const SizedBox.shrink();

    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.92),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_callState == 'connected' && (_callType == 'video' || _webrtcService?.isScreenSharing == true || _webrtcService?.activeScreenShareUser != null)) ...[
                // Video Call / Screen Share Screen
                Expanded(
                  child: Stack(
                    children: [
                      // Remote Stream (Full Screen / Contain if screen sharing)
                      Positioned.fill(
                        child: _remoteRenderer.srcObject != null
                            ? RTCVideoView(
                                _remoteRenderer,
                                objectFit: (_webrtcService?.isScreenSharing == true || _webrtcService?.activeScreenShareUser != null)
                                    ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
                                    : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                              )
                            : Container(
                                color: AppColors.surface,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
                                  ),
                                ),
                              ),
                      ),
                      // Local Stream (Floating PIP)
                      Positioned(
                        top: 20,
                        right: 20,
                        width: 120,
                        height: 160,
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.border, width: 1.5),
                            borderRadius: BorderRadius.circular(16),
                            color: Colors.black54,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: _localRenderer.srcObject != null
                              ? RTCVideoView(_localRenderer, mirror: true, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
                              : Center(
                                  child: Icon(Icons.videocam_off, color: AppColors.textMuted, size: 24),
                                ),
                        ),
                      ),
                      // Video Controls Overlay (at the bottom of the video stack)
                      Positioned(
                        bottom: 30,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Mute button
                            _callRoundButton(
                              icon: _webrtcService?.isMuted == true ? Icons.mic_off : Icons.mic,
                              color: _webrtcService?.isMuted == true ? Colors.grey[800]! : AppColors.border,
                              iconColor: AppColors.textPrimary,
                              onPressed: () {
                                if (_webrtcService != null) {
                                  _webrtcService!.toggleMute();
                                  setState(() {});
                                }
                              },
                            ),
                            SizedBox(width: 32),
                            // Screen share button
                            _callRoundButton(
                              icon: _webrtcService?.isScreenSharing == true ? Icons.screen_share : Icons.stop_screen_share_outlined,
                              color: _webrtcService?.isScreenSharing == true ? const Color(0xFF7C3AED) : AppColors.border,
                              iconColor: AppColors.textPrimary,
                              onPressed: () async {
                                if (_webrtcService != null) {
                                  await _webrtcService!.toggleScreenShare();
                                  setState(() {});
                                }
                              },
                            ),
                            SizedBox(width: 32),
                            // Red Hangup button
                            _callRoundButton(
                              icon: Icons.call_end,
                              color: const Color(0xFFEF4444),
                              iconColor: AppColors.textPrimary,
                              onPressed: _hangupCall,
                              size: 64,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Voice Call (ringing out, ringing in, or connected) or Ringing out/in Video Call
                const Spacer(),
                // User Avatar
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF7C3AED).withOpacity(0.4),
                        blurRadius: 24,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      _otherUser?.name.isNotEmpty == true ? _otherUser!.name[0].toUpperCase() : 'U',
                      style: GoogleFonts.outfit(
                        fontSize: 48,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                if (_callState == 'connected' && _callType == 'voice')
                  SizedBox(
                    width: 1,
                    height: 1,
                    child: Opacity(
                      opacity: 0.01,
                      child: RTCVideoView(_remoteRenderer),
                    ),
                  ),
                SizedBox(height: 32),
                // Name
                Text(
                  _otherUser?.name ?? 'User',
                  style: GoogleFonts.outfit(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 12),
                // Call Status/Label
                Text(
                  _callState == 'ringing_out'
                      ? 'Calling...'
                      : _callState == 'ringing_in'
                          ? 'Incoming ${_callType} call...'
                          : _webrtcService?.connectionStatus ?? 'Connected',
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: _webrtcService?.connectionStatus == 'Connected ✓'
                        ? const Color(0xFF10B981)
                        : _webrtcService?.connectionStatus == 'Connection failed'
                            ? Colors.redAccent
                            : AppColors.textMuted,
                  ),
                ),
                const Spacer(),
                // Call Action Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_callState == 'ringing_in') ...[
                      // Decline button
                      _callRoundButton(
                        icon: Icons.call_end,
                        color: const Color(0xFFEF4444),
                        iconColor: AppColors.textPrimary,
                        onPressed: _declineCall,
                        size: 64,
                      ),
                      SizedBox(width: 48),
                      // Accept button
                      _callRoundButton(
                        icon: _callType == 'video' ? Icons.videocam : Icons.call,
                        color: const Color(0xFF22C55E),
                        iconColor: AppColors.textPrimary,
                        onPressed: _acceptCall,
                        size: 64,
                      ),
                    ] else ...[
                      if (_callState == 'connected') ...[
                        // Mute button
                        _callRoundButton(
                          icon: _webrtcService?.isMuted == true ? Icons.mic_off : Icons.mic,
                          color: _webrtcService?.isMuted == true ? Colors.grey[800]! : AppColors.border,
                          iconColor: AppColors.textPrimary,
                          onPressed: () {
                            if (_webrtcService != null) {
                              _webrtcService!.toggleMute();
                              setState(() {});
                            }
                          },
                        ),
                        SizedBox(width: 32),
                        // Speaker toggle button
                        _callRoundButton(
                          icon: _webrtcService?.isSpeakerphoneOn == true ? Icons.volume_up : Icons.volume_down,
                          color: _webrtcService?.isSpeakerphoneOn == true ? const Color(0xFFF59E0B) : AppColors.border,
                          iconColor: AppColors.textPrimary,
                          onPressed: () {
                            if (_webrtcService != null) {
                              _webrtcService!.toggleSpeakerphone();
                              setState(() {});
                            }
                          },
                        ),
                        SizedBox(width: 32),
                        // Screen share button
                        _callRoundButton(
                          icon: _webrtcService?.isScreenSharing == true ? Icons.screen_share : Icons.stop_screen_share_outlined,
                          color: _webrtcService?.isScreenSharing == true ? const Color(0xFF7C3AED) : AppColors.border,
                          iconColor: AppColors.textPrimary,
                          onPressed: () async {
                            if (_webrtcService != null) {
                              try {
                                await _webrtcService!.toggleScreenShare();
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
                        SizedBox(width: 32),
                      ],
                      // Hangup button
                      _callRoundButton(
                        icon: Icons.call_end,
                        color: const Color(0xFFEF4444),
                        iconColor: AppColors.textPrimary,
                        onPressed: _hangupCall,
                        size: 64,
                      ),
                    ],
                  ],
                ),
                SizedBox(height: 60),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _callRoundButton({
    required IconData icon,
    required Color color,
    required Color iconColor,
    required VoidCallback onPressed,
    double size = 56,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, color: iconColor, size: size * 0.48),
        onPressed: onPressed,
      ),
    );
  }

  // ── Custom AppBar ──────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.background,
      elevation: 0,
      titleSpacing: 0,
      leadingWidth: 46,
      leading: _IconBtn(
        icon: Icons.arrow_back_ios_new_rounded,
        size: 20,
        onTap: () => Navigator.maybePop(context),
      ),
      shape: Border(
        bottom: BorderSide(color: AppColors.divider, width: 0.8),
      ),
      title: Row(
        children: [
          _GradientAvatar(
            initial: _otherUser?.name.isNotEmpty == true ? _otherUser!.name[0] : 'U',
            size: 40,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _otherUser?.name ?? 'User',
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    letterSpacing: 0.1,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 2),
                if (_otherIsTyping)
                  Row(
                    children: [
                      Text(
                        'typing',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: AppColors.accentPurple,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      SizedBox(width: 4),
                      const _TypingDots(),
                    ],
                  )
                else
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: (_otherUser?.isOnline ?? false)
                              ? AppColors.onlineGreen
                              : Colors.grey,
                          shape: BoxShape.circle,
                          boxShadow: (_otherUser?.isOnline ?? false)
                              ? [
                                  BoxShadow(
                                    color: AppColors.onlineGreen.withOpacity(0.55),
                                    blurRadius: 6,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                      SizedBox(width: 5),
                      Text(
                        (_otherUser?.isOnline ?? false) ? 'online' : 'offline',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: (_otherUser?.isOnline ?? false)
                              ? AppColors.onlineGreen
                              : Colors.grey,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        _IconBtn(
          icon: Icons.call_outlined,
          size: 22,
          onTap: () => _initiateCall('voice'),
        ),
        _IconBtn(
          icon: Icons.videocam_outlined,
          size: 24,
          onTap: () => _initiateCall('video'),
        ),
        SizedBox(width: 8),
      ],
    );
  }

  // ── Input bar ──────────────────────────────────────────────────────────────
  Widget _buildInputBar() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider, width: 0.8)),
      ),
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 10,
        bottom: MediaQuery.of(context).padding.bottom + 10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Attachment
          _IconBtn(
            icon: Icons.attach_file_rounded,
            size: 22,
            onTap: () async {
              final picker = ImagePicker();
              final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 70, maxWidth: 600);
              if (file != null) {
                final uploadedUrl = await ApiService().uploadFile(File(file.path));
                if (uploadedUrl != null) {
                  _sendMessage('[IMAGE] $uploadedUrl');
                } else {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Failed to upload image. Please try again.')),
                    );
                  }
                }
              }
            },
          ),
          SizedBox(width: 8),

          // Text field
          Expanded(
            child: Container(
              constraints: const BoxConstraints(maxHeight: 120),
              decoration: BoxDecoration(
                color: AppColors.inputBg,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                maxLines: null,
                textInputAction: TextInputAction.newline,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
                cursorColor: AppColors.accentPurple,
                decoration: InputDecoration(
                  hintText: 'Send a message...',
                  hintStyle: GoogleFonts.outfit(
                    fontSize: 14,
                    color: AppColors.textHint,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
          ),

          SizedBox(width: 8),

          // Send button
          ScaleTransition(
            scale: _sendPulse,
            child: GestureDetector(
              onTap: _isSendActive ? _sendMessage : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: _isSendActive
                      ? LinearGradient(
                          colors: [
                            AppColors.accentPurple,
                            AppColors.accentAmber,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : LinearGradient(
                          colors: [
                            AppColors.accentPurple.withOpacity(0.3),
                            AppColors.accentAmber.withOpacity(0.3),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                  shape: BoxShape.circle,
                  boxShadow: _isSendActive
                      ? [
                          BoxShadow(
                            color: AppColors.accentPurple.withOpacity(0.45),
                            blurRadius: 14,
                            spreadRadius: 1,
                          ),
                        ]
                      : [],
                ),
                child: Icon(
                  Icons.arrow_upward_rounded,
                  color: _isSendActive
                      ? AppColors.textPrimary
                      : AppColors.textMuted,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  MY bubble  (right-aligned, gradient purple→red)
// ══════════════════════════════════════════════════════════════════════════════
class _MyBubble extends StatelessWidget {
  const _MyBubble({
    required this.msg,
    required this.isLastInGroup,
    required this.onLongPress,
  });

  final _ChatMessage msg;
  final bool isLastInGroup;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          GestureDetector(
            onLongPress: onLongPress,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.72,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.accentPurple, AppColors.accentRed],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: const Radius.circular(18),
                  bottomRight: Radius.circular(isLastInGroup ? 4 : 18),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accentPurple.withOpacity(0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: msg.content.startsWith('[IMAGE] ')
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: msg.content.contains('base64,')
                          ? Image.memory(
                              base64Decode(msg.content.split('base64,')[1]),
                              fit: BoxFit.cover,
                            )
                          : Image.network(
                              msg.content.substring(8),
                              fit: BoxFit.cover,
                            ),
                    )
                  : Text(
                      msg.content,
                      style: GoogleFonts.outfit(
                        fontSize: 14.5,
                        color: AppColors.textPrimary,
                        height: 1.42,
                      ),
                    ),
            ),
          ),
          _MessageReactionsView(reactionsJson: msg.reactions),
          if (isLastInGroup)
            Padding(
              padding: const EdgeInsets.only(top: 3, right: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    msg.time,
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    msg.isRead ? Icons.done_all_rounded : Icons.done_rounded,
                    size: 14,
                    color: msg.isRead ? const Color(0xFF60A5FA) : AppColors.textMuted,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}


// ══════════════════════════════════════════════════════════════════════════════
//  THEIR bubble  (left-aligned, surfaceLight bg)
// ══════════════════════════════════════════════════════════════════════════════
class _TheirBubble extends StatelessWidget {
  const _TheirBubble({
    required this.msg,
    required this.isFirstInGroup,
    required this.isLastInGroup,
    required this.onLongPress,
  });

  final _ChatMessage msg;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Avatar: only at the bottom of a group
          SizedBox(
            width: 32,
            child: isLastInGroup
                ? _GradientAvatar(initial: msg.senderName[0], size: 30)
                : null,
          ),
          SizedBox(width: 6),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sender name: only at the top of a group
              if (isFirstInGroup)
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 3),
                  child: Text(
                    msg.senderName,
                    style: GoogleFonts.outfit(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.accentAmber,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),

              GestureDetector(
                onLongPress: onLongPress,
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.65,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(isLastInGroup ? 4 : 18),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.28),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: msg.content.startsWith('[IMAGE] ')
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: msg.content.contains('base64,')
                              ? Image.memory(
                                  base64Decode(msg.content.split('base64,')[1]),
                                  fit: BoxFit.cover,
                                )
                              : Image.network(
                                  msg.content.substring(8),
                                  fit: BoxFit.cover,
                                ),
                        )
                      : Text(
                          msg.content,
                          style: GoogleFonts.outfit(
                            fontSize: 14.5,
                            color: AppColors.textPrimary,
                            height: 1.42,
                          ),
                        ),
                ),
              ),
              _MessageReactionsView(reactionsJson: msg.reactions),

              if (isLastInGroup)
                Padding(
                  padding: const EdgeInsets.only(top: 3, left: 4),
                  child: Text(
                    msg.time,
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}



// ── Interest chip ──────────────────────────────────────────────────────────────
class _InterestChip extends StatelessWidget {
  const _InterestChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.accentPurple.withOpacity(0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.accentPurple.withOpacity(0.38),
          width: 0.8,
        ),
      ),
      child: Text(
        label,
        style: GoogleFonts.outfit(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: AppColors.accentPurpleLight,
        ),
      ),
    );
  }
}

// ── Gradient avatar circle ─────────────────────────────────────────────────────
class _GradientAvatar extends StatelessWidget {
  const _GradientAvatar({required this.initial, required this.size});
  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppColors.profileGradient,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initial.toUpperCase(),
        style: GoogleFonts.outfit(
          fontSize: size * 0.38,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

// ── Icon button helper ─────────────────────────────────────────────────────────
class _IconBtn extends StatelessWidget {
  const _IconBtn({
    required this.icon,
    required this.onTap,
    this.size = 20,
  });
  final IconData icon;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(icon, color: AppColors.textSecondary, size: size),
      ),
    );
  }
}

// ── Typing dots animated widget ────────────────────────────────────────────────
class _TypingDots extends StatefulWidget {
  const _TypingDots();
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _anims;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(3, (i) => AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    ));
    _anims = _controllers.map((c) => Tween<double>(begin: 0, end: -5).animate(
      CurvedAnimation(parent: c, curve: Curves.easeInOut),
    )).toList();
    for (int i = 0; i < 3; i++) {
      Future.delayed(Duration(milliseconds: i * 150), () {
        if (mounted) _controllers[i].repeat(reverse: true);
      });
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) { c.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(3, (i) => AnimatedBuilder(
        animation: _anims[i],
        builder: (_, __) => Transform.translate(
          offset: Offset(0, _anims[i].value),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            width: 4,
            height: 4,
            decoration: BoxDecoration(
              color: Color(0xFF7C3AED),
              shape: BoxShape.circle,
            ),
          ),
        ),
      )),
    );
  }
}

// ── Message reactions display widget ───────────────────────────────────────────
class _MessageReactionsView extends StatelessWidget {
  final String reactionsJson;
  const _MessageReactionsView({required this.reactionsJson});

  @override
  Widget build(BuildContext context) {
    if (reactionsJson.isEmpty || reactionsJson == '[]') return const SizedBox.shrink();
    try {
      final List<dynamic> parsed = jsonDecode(reactionsJson);
      if (parsed.isEmpty) return const SizedBox.shrink();
      
      // Group reactions by emoji
      final Map<String, int> counts = {};
      for (var r in parsed) {
        if (r is Map && r['emoji'] != null) {
          final emoji = r['emoji'] as String;
          counts[emoji] = (counts[emoji] ?? 0) + 1;
        }
      }
      
      if (counts.isEmpty) return const SizedBox.shrink();

      return Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 2, left: 4, right: 4),
        child: Wrap(
          spacing: 4,
          runSpacing: 4,
          children: counts.entries.map((entry) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E24),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF2E2E36), width: 0.8),
              ),
              child: Text(
                '${entry.key}${entry.value > 1 ? ' ${entry.value}' : ''}',
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  color: AppColors.textPrimary.withOpacity(0.9),
                  fontWeight: FontWeight.w500,
                ),
              ),
            );
          }).toList(),
        ),
      );
    } catch (e) {
      return const SizedBox.shrink();
    }
  }
}

