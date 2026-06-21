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
//  CommunityChatScreen
// ══════════════════════════════════════════════════════════════════════════════
class CommunityChatScreen extends StatefulWidget {
  final String channelName;
  const CommunityChatScreen({super.key, required this.channelName});

  @override
  State<CommunityChatScreen> createState() => _CommunityChatScreenState();
}

class _CommunityChatScreenState extends State<CommunityChatScreen> with TickerProviderStateMixin {
  final List<_ChatMessage> _messages = [];
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  UserModel? _otherUser;
  StreamSubscription? _wsSubscription;

  bool _isSendActive = false;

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

    // Add a welcome message
    _messages.add(
      _ChatMessage(
        id: 'system',
        senderId: 'system',
        senderName: 'System',
        content: 'Welcome to the #${widget.channelName} channel!',
        time: '${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    _sendPulse.dispose();
    super.dispose();
  }



  // ── Send ────────────────────────────────────────────────────────────────────
  void _sendMessage() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    HapticFeedback.lightImpact();

    // Pulse the send button
    _sendPulse.reverse().then((_) => _sendPulse.forward());

    setState(() {
      _messages.insert(0, _ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        senderId: 'me',
        senderName: 'Me',
        content: text,
        time: '${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
      ));
      _controller.clear();
    });

    // Mock someone else replying
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _messages.insert(0, _ChatMessage(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            senderId: 'other',
            senderName: 'Community Member',
            content: 'That sounds great!',
            time: '${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
          ));
        });
      }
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
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
      appBar: _buildAppBar(),
      body: Column(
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
        decoration: const BoxDecoration(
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
                const SizedBox(width: 8),

                // Channel Icon
                const Icon(Icons.tag, color: Color(0xFF9CA3AF), size: 28),
                const SizedBox(width: 8),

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
                      const SizedBox(height: 2),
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
                const SizedBox(width: 4),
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
      decoration: const BoxDecoration(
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
          const SizedBox(width: 8),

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

          const SizedBox(width: 8),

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
                      ? const LinearGradient(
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
              gradient: const LinearGradient(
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
          const SizedBox(width: 6),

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
      decoration: const BoxDecoration(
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
