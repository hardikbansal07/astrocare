import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/api_service.dart';
import '../../data/services/websocket_service.dart';
import '../../data/models/models.dart';
import 'group_call_screen.dart';

class GroupChatScreen extends StatefulWidget {
  final String groupId;
  final String groupName;

  const GroupChatScreen({
    super.key,
    required this.groupId,
    required this.groupName,
  });

  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  final List<MessageModel> _messages = [];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  StreamSubscription? _wsSubscription;
  bool _isLoading = false;
  bool _isSendActive = false;
  List<UserModel> _members = [];

  @override
  void initState() {
    super.initState();
    _loadGroupMessages();
    _loadGroupMembers();
    
    // Set active chat ID so global websocket service is aware
    WebSocketService().activeChatUserId = widget.groupId;

    // Listen for incoming messages from websocket
    _wsSubscription = WebSocketService().messagesStream.listen((msg) {
      if (msg.receiverId == widget.groupId) {
        if (mounted) {
          setState(() {
            _messages.add(msg);
          });
          _scrollToBottom();
        }
      }
    });

    _controller.addListener(() {
      final isNotEmpty = _controller.text.trim().isNotEmpty;
      if (isNotEmpty != _isSendActive) {
        if (mounted) setState(() => _isSendActive = isNotEmpty);
      }
    });
  }

  @override
  void dispose() {
    _wsSubscription?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    WebSocketService().activeChatUserId = null;
    super.dispose();
  }

  Future<void> _loadGroupMessages() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final history = await ApiService().fetchGroupMessages(widget.groupId);
      if (mounted) {
        setState(() {
          _messages.clear();
          _messages.addAll(history);
          _isLoading = false;
        });
        _scrollToBottom();
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadGroupMembers() async {
    try {
      final membersList = await ApiService().fetchGroupMembers(widget.groupId);
      if (mounted) {
        setState(() {
          _members = membersList;
        });
      }
    } catch (_) {}
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  TextStyle _outfit(double size, FontWeight weight, Color color) =>
      GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);

  void _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    HapticFeedback.lightImpact();
    _controller.clear();

    if (!WebSocketService().isConnected) {
      // Reconnect if socket closed using JWT token for authentication
      final jwtToken = ApiService().token;
      if (jwtToken != null) WebSocketService().connect(jwtToken);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reconnecting to server... Please try sending again.', style: _outfit(14, FontWeight.w500, Colors.white)),
          backgroundColor: AppColors.surfaceLight,
        ),
      );
      return;
    }

    // Send via WebSocket so it broadcasts to everyone in group
    WebSocketService().sendMessage(widget.groupId, text);

    // Optimistically add to UI
    final myMessage = MessageModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      senderId: ApiService().currentUser?.id ?? 'me',
      receiverId: widget.groupId,
      senderName: ApiService().currentUser?.name ?? 'Me',
      content: text,
      type: MessageType.text,
      timestamp: DateTime.now(),
    );

    if (mounted) {
      setState(() {
        _messages.add(myMessage);
      });
      _scrollToBottom();
    }
  }

  void _showMembersDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text('Group Members', style: _outfit(18, FontWeight.w700, AppColors.textPrimary)),
          content: SizedBox(
            width: double.maxFinite,
            child: _members.isEmpty
                ? Text('Loading members...', style: _outfit(14, FontWeight.w400, AppColors.textSecondary))
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: _members.length,
                    itemBuilder: (context, index) {
                      final member = _members[index];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.border,
                          child: Text(
                            member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                            style: _outfit(14, FontWeight.w600, AppColors.textPrimary),
                          ),
                        ),
                        title: Text(member.name, style: _outfit(14, FontWeight.w600, AppColors.textPrimary)),
                        subtitle: Text(member.handle, style: _outfit(12, FontWeight.w400, AppColors.textSecondary)),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Close', style: _outfit(14, FontWeight.w600, AppColors.accentPurple)),
            )
          ],
        );
      },
    );
  }

  void _handleLeaveGroup() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Leave Group', style: _outfit(18, FontWeight.w700, AppColors.textPrimary)),
        content: Text('Are you sure you want to leave this group?', style: _outfit(14, FontWeight.w400, AppColors.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: _outfit(14, FontWeight.w600, AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Leave', style: _outfit(14, FontWeight.w600, AppColors.accentRed)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final success = await ApiService().leaveGroup(widget.groupId);
      if (success) {
        if (mounted) {
          Navigator.pop(context);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        title: GestureDetector(
          onTap: _showMembersDialog,
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.surface,
                child: Icon(Icons.groups_rounded, color: AppColors.accentPurple, size: 20),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.groupName,
                      style: _outfit(16, FontWeight.w700, AppColors.textPrimary),
                    ),
                    SizedBox(height: 2),
                    Text(
                      '${_members.length} members • Tap to view',
                      style: _outfit(11, FontWeight.w400, AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          // Voice Call Button
          IconButton(
            icon: Icon(Icons.phone_rounded, color: AppColors.textPrimary),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GroupCallScreen(
                    groupId: widget.groupId,
                    groupName: widget.groupName,
                    isVideo: false,
                  ),
                ),
              );
            },
          ),
          // Video Call Button
          IconButton(
            icon: Icon(Icons.videocam_rounded, color: AppColors.textPrimary),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GroupCallScreen(
                    groupId: widget.groupId,
                    groupName: widget.groupName,
                    isVideo: true,
                  ),
                ),
              );
            },
          ),
          // More Menu
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: AppColors.textPrimary),
            color: AppColors.surface,
            onSelected: (val) {
              if (val == 'leave') _handleLeaveGroup();
              if (val == 'members') _showMembersDialog();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'members',
                child: Text('View Members', style: _outfit(14, FontWeight.w500, AppColors.textPrimary)),
              ),
              PopupMenuItem(
                value: 'leave',
                child: Text('Leave Group', style: _outfit(14, FontWeight.w500, AppColors.accentRed)),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.accentPurple),
                    ),
                  )
                : _messages.isEmpty
                    ? Center(
                        child: Text(
                          'No messages yet. Say hello!',
                          style: _outfit(14, FontWeight.w400, AppColors.textSecondary),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        reverse: true,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final msg = _messages[_messages.length - 1 - index];
                          final isMe = msg.senderId == ApiService().currentUser?.id;
                          final formattedTime = '${msg.timestamp.hour > 12 ? msg.timestamp.hour - 12 : (msg.timestamp.hour == 0 ? 12 : msg.timestamp.hour)}:${msg.timestamp.minute.toString().padLeft(2, '0')} ${msg.timestamp.hour >= 12 ? 'pm' : 'am'}';
                          
                          return Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: isMe
                                ? _buildMyBubble(msg, formattedTime)
                                : _buildTheirBubble(msg, formattedTime),
                          );
                        },
                      ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildMyBubble(MessageModel msg, String time) {
    return Align(
      alignment: Alignment.centerRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.accentPurple, AppColors.accentRed],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(4),
              ),
            ),
            child: Text(
              msg.content,
              style: _outfit(14.5, FontWeight.w500, Colors.white),
            ),
          ),
          SizedBox(height: 2),
          Text(
            time,
            style: _outfit(10, FontWeight.w400, AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildTheirBubble(MessageModel msg, String time) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.surface,
            child: Text(
              msg.senderName.isNotEmpty ? msg.senderName[0].toUpperCase() : '?',
              style: _outfit(11, FontWeight.w600, AppColors.textPrimary),
            ),
          ),
          SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                msg.senderName,
                style: _outfit(11.5, FontWeight.w600, AppColors.accentAmber),
              ),
              SizedBox(height: 3),
              Container(
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.65),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(4),
                    bottomRight: Radius.circular(18),
                  ),
                ),
                child: Text(
                  msg.content,
                  style: _outfit(14.5, FontWeight.w500, AppColors.textPrimary),
                ),
              ),
              SizedBox(height: 2),
              Text(
                time,
                style: _outfit(10, FontWeight.w400, AppColors.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 10,
        bottom: MediaQuery.of(context).padding.bottom + 10,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                style: _outfit(15, FontWeight.w500, AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Message group...',
                  hintStyle: _outfit(14, FontWeight.w400, AppColors.textMuted),
                  border: InputBorder.none,
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          SizedBox(width: 8),
          GestureDetector(
            onTap: _sendMessage,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: _isSendActive
                      ? [AppColors.accentPurple, AppColors.accentRed]
                      : [AppColors.surface, AppColors.surface],
                ),
              ),
              child: Icon(
                Icons.send_rounded,
                color: _isSendActive ? Colors.white : AppColors.textMuted,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
