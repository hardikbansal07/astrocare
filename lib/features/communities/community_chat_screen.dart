import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/api_service.dart';
import '../../data/services/websocket_service.dart';
import '../../data/models/models.dart';

// ─── Inline chat message model ────────────────────────────────────────────────
class _ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String content;
  final String time;

  const _ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.content,
    required this.time,
  });

  bool get isMe => senderId == (ApiService().currentUser?.id ?? '__me__');

  static _ChatMessage fromModel(MessageModel m) {
    final h = m.timestamp.hour.toString().padLeft(2, '0');
    final min = m.timestamp.minute.toString().padLeft(2, '0');
    return _ChatMessage(
      id: m.id,
      senderId: m.senderId,
      senderName: m.senderName,
      content: m.content,
      time: '$h:$min',
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  CommunityChatScreen
// ══════════════════════════════════════════════════════════════════════════════
class CommunityChatScreen extends StatefulWidget {
  final String channelId;
  final String channelName;
  final String communityId;

  const CommunityChatScreen({
    super.key,
    required this.channelId,
    required this.channelName,
    required this.communityId,
  });

  @override
  State<CommunityChatScreen> createState() => _CommunityChatScreenState();
}

class _CommunityChatScreenState extends State<CommunityChatScreen>
    with TickerProviderStateMixin {
  // messages are in chronological order (oldest first)
  final List<_ChatMessage> _messages = [];
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  StreamSubscription? _wsSubscription;

  bool _isSendActive = false;
  bool _isLoading = true;
  bool _isSending = false;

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
    _controller.addListener(() {
      final hasText = _controller.text.trim().isNotEmpty;
      if (hasText != _isSendActive) {
        setState(() => _isSendActive = hasText);
      }
    });

    _loadMessages();
    _subscribeWS();
  }

  // ── Load history from server ────────────────────────────────────────────────
  Future<void> _loadMessages() async {
    setState(() => _isLoading = true);
    try {
      final msgs = await ApiService().fetchCommunityMessages(widget.channelId);
      if (mounted) {
        setState(() {
          _messages.clear();
          _messages.addAll(msgs.map(_ChatMessage.fromModel));
          _isLoading = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── WebSocket subscription for real-time incoming msgs ────────────────────
  void _subscribeWS() {
    _wsSubscription = WebSocketService().rawStream.listen((parsed) {
      if (!mounted) return;

      final event = parsed['community_msg_event'] ?? parsed['type']?.toString();
      if (event == 'received' || event == 'community_message' || parsed['channel_id'] != null) {
        final msgData = (parsed['message'] is Map)
            ? parsed['message'] as Map<String, dynamic>
            : parsed;

        // Only handle messages for this channel
        final incomingChannelId = msgData['channel_id']?.toString() ?? '';
        if (incomingChannelId != widget.channelId) return;

        final myId = ApiService().currentUser?.id ?? '';
        final senderId = msgData['sender_id']?.toString() ?? msgData['senderId']?.toString() ?? '';

        // Skip if it's from me (already added optimistically)
        if (senderId == myId) return;

        final createdAt = DateTime.tryParse(
                msgData['created_at']?.toString() ?? msgData['timestamp']?.toString() ?? '') ??
            DateTime.now();
        final h = createdAt.hour.toString().padLeft(2, '0');
        final min = createdAt.minute.toString().padLeft(2, '0');

        final newMsg = _ChatMessage(
          id: msgData['id']?.toString() ?? DateTime.now().toIso8601String(),
          senderId: senderId,
          senderName: msgData['sender_name']?.toString() ?? msgData['senderName']?.toString() ?? 'Member',
          content: msgData['content']?.toString() ?? '',
          time: '$h:$min',
        );

        HapticFeedback.lightImpact();
        setState(() => _messages.add(newMsg));
        _scrollToBottom();
      }
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _wsSubscription?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    _sendPulse.dispose();
    super.dispose();
  }

  // ── Send ────────────────────────────────────────────────────────────────────
  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;

    HapticFeedback.lightImpact();
    _sendPulse.reverse().then((_) => _sendPulse.forward());

    setState(() => _isSending = true);

    // Optimistic local append
    final myUser = ApiService().currentUser;
    final now = DateTime.now();
    final h = now.hour.toString().padLeft(2, '0');
    final min = now.minute.toString().padLeft(2, '0');
    final tempMsg = _ChatMessage(
      id: 'temp_${now.millisecondsSinceEpoch}',
      senderId: myUser?.id ?? 'me',
      senderName: myUser?.name ?? 'Me',
      content: text,
      time: '$h:$min',
    );
    _controller.clear();
    setState(() => _messages.add(tempMsg));
    _scrollToBottom();

    // Send to server
    final saved = await ApiService().sendCommunityMessage(widget.channelId, text);
    if (mounted) {
      setState(() {
        _isSending = false;
        if (saved != null) {
          // Replace temp with real id
          final idx = _messages.indexWhere((m) => m.id == tempMsg.id);
          if (idx >= 0) {
            _messages[idx] = _ChatMessage.fromModel(saved);
          }
        }
      });
    }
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

  // ── Sender grouping helpers ─────────────────────────────────────────────────
  // ListView is NOT reversed: index 0 = oldest (top), last index = newest (bottom)

  bool _isFirstInGroup(int index) {
    if (index == 0) return true;
    return _messages[index].senderId != _messages[index - 1].senderId;
  }

  bool _isLastInGroup(int index) {
    if (index == _messages.length - 1) return true;
    return _messages[index].senderId != _messages[index + 1].senderId;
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
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      color: AppColors.accentPurple,
                      strokeWidth: 2,
                    ),
                  )
                : _messages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.chat_bubble_outline,
                                size: 48,
                                color: AppColors.textMuted.withOpacity(0.4)),
                            SizedBox(height: 12),
                            Text(
                              'No messages yet.\nBe the first to say hi! 👋',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.only(
                          left: 16,
                          right: 16,
                          top: 12,
                          bottom: 8,
                        ),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final msg = _messages[index];
                          final firstInGroup = _isFirstInGroup(index);
                          final lastInGroup = _isLastInGroup(index);
                          final topPad = firstInGroup ? 12.0 : 2.0;

                          return Padding(
                            padding: EdgeInsets.only(top: topPad),
                            child: msg.isMe
                                ? _MyBubble(msg: msg, isLastInGroup: lastInGroup)
                                : _TheirBubble(
                                    msg: msg,
                                    isFirstInGroup: firstInGroup,
                                    isLastInGroup: lastInGroup,
                                  ),
                          );
                        },
                      ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  // ── Custom AppBar ──────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar() {
    return PreferredSize(
      preferredSize: const Size.fromHeight(64),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.background,
          border: Border(
            bottom: BorderSide(color: AppColors.divider, width: 0.8),
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                // Back
                _IconBtn(
                  icon: Icons.arrow_back_ios_new_rounded,
                  size: 20,
                  onTap: () => Navigator.maybePop(context),
                ),
                SizedBox(width: 8),

                // Channel Icon
                Icon(Icons.tag, color: AppColors.textSecondary, size: 28),
                SizedBox(width: 8),

                // Name
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.channelName,
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                          letterSpacing: 0.1,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Community text channel',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 4),

                // Refresh button
                _IconBtn(
                  icon: Icons.refresh_rounded,
                  size: 22,
                  onTap: _loadMessages,
                ),
              ],
            ),
          ),
        ),
      ),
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
            onTap: () => _showSnack('Attachment coming soon 📎'),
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
              onTap: (_isSendActive && !_isSending) ? _sendMessage : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: (_isSendActive && !_isSending)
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
                  boxShadow: (_isSendActive && !_isSending)
                      ? [
                          BoxShadow(
                            color: AppColors.accentPurple.withOpacity(0.45),
                            blurRadius: 14,
                            spreadRadius: 1,
                          ),
                        ]
                      : [],
                ),
                child: _isSending
                    ? Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(
                          color: AppColors.textPrimary,
                          strokeWidth: 2,
                        ),
                      )
                    : Icon(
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
  const _MyBubble({required this.msg, required this.isLastInGroup});

  final _ChatMessage msg;
  final bool isLastInGroup;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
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
            child: Text(
              msg.content,
              style: GoogleFonts.outfit(
                fontSize: 14.5,
                color: AppColors.textPrimary,
                height: 1.42,
              ),
            ),
          ),
          if (isLastInGroup)
            Padding(
              padding: const EdgeInsets.only(top: 3, right: 2),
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
  });

  final _ChatMessage msg;
  final bool isFirstInGroup;
  final bool isLastInGroup;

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

              Container(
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
                child: Text(
                  msg.content,
                  style: GoogleFonts.outfit(
                    fontSize: 14.5,
                    color: AppColors.textPrimary,
                    height: 1.42,
                  ),
                ),
              ),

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
