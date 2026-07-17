import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/services/api_service.dart';

// ══════════════════════════════════════════════════════════════════════════════
// Notifications Screen
// ══════════════════════════════════════════════════════════════════════════════

class _NotificationItem {
  final String id;
  final String type;
  final String senderId;
  final String senderName;
  final String? senderAvatar;
  final String referenceId;
  final bool isRead;
  final DateTime createdAt;

  _NotificationItem({
    required this.id,
    required this.type,
    required this.senderId,
    required this.senderName,
    this.senderAvatar,
    required this.referenceId,
    required this.isRead,
    required this.createdAt,
  });

  factory _NotificationItem.fromJson(Map<String, dynamic> j) =>
      _NotificationItem(
        id: j['id']?.toString() ?? '',
        type: j['type']?.toString() ?? '',
        senderId: j['sender_id']?.toString() ?? '',
        senderName: j['sender_name']?.toString() ?? 'User',
        senderAvatar: j['sender_avatar']?.toString(),
        referenceId: j['reference_id']?.toString() ?? '',
        isRead: j['is_read'] == true,
        createdAt: DateTime.tryParse(j['created_at']?.toString() ?? '') ?? DateTime.now(),
      );
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<_NotificationItem> _notifications = [];
  bool _isLoading = true;

  TextStyle _outfit(double size, FontWeight weight, Color color) =>
      GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() => _isLoading = true);
    try {
      final raw = await ApiService().fetchNotifications();
      if (mounted) {
        setState(() {
          _notifications = raw.map((j) => _NotificationItem.fromJson(j)).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markAllRead() async {
    await ApiService().markAllNotificationsRead();
    if (mounted) {
      setState(() {
        _notifications = _notifications.map((n) => _NotificationItem(
          id: n.id, type: n.type, senderId: n.senderId, senderName: n.senderName,
          senderAvatar: n.senderAvatar, referenceId: n.referenceId,
          isRead: true, createdAt: n.createdAt,
        )).toList();
      });
    }
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }

  String _notifText(_NotificationItem n) {
    switch (n.type) {
      case 'follow': return 'started following you';
      case 'match': return 'You matched! 🎉 Start chatting';
      case 'message': return 'sent you a message';
      case 'story_reply': return 'replied to your story ❤️';
      case 'community_invite': return 'invited you to a community';
      case 'post_like': return 'liked your post';
      case 'comment': return 'commented on your post';
      default: return 'sent you a notification';
    }
  }

  IconData _notifIcon(_NotificationItem n) {
    switch (n.type) {
      case 'follow': return Icons.person_add_rounded;
      case 'match': return Icons.favorite_rounded;
      case 'message': return Icons.chat_bubble_rounded;
      case 'story_reply': return Icons.auto_stories_rounded;
      case 'community_invite': return Icons.groups_rounded;
      case 'post_like': return Icons.thumb_up_rounded;
      case 'comment': return Icons.comment_rounded;
      default: return Icons.notifications_rounded;
    }
  }

  Color _notifColor(_NotificationItem n) {
    switch (n.type) {
      case 'follow': return const Color(0xFF7C3AED);
      case 'match': return const Color(0xFFEF4444);
      case 'message': return const Color(0xFF0EA5E9);
      case 'story_reply': return const Color(0xFFF59E0B);
      case 'community_invite': return const Color(0xFF10B981);
      case 'post_like': return const Color(0xFFEF4444);
      case 'comment': return const Color(0xFF8B5CF6);
      default: return AppColors.textMuted;
    }
  }

  // Group notifications
  Map<String, List<_NotificationItem>> _groupNotifications() {
    final now = DateTime.now();
    final today = <_NotificationItem>[];
    final thisWeek = <_NotificationItem>[];
    final earlier = <_NotificationItem>[];

    for (final n in _notifications) {
      final diff = now.difference(n.createdAt);
      if (diff.inHours < 24) {
        today.add(n);
      } else if (diff.inDays < 7) {
        thisWeek.add(n);
      } else {
        earlier.add(n);
      }
    }
    return {
      if (today.isNotEmpty) 'Today': today,
      if (thisWeek.isNotEmpty) 'This Week': thisWeek,
      if (earlier.isNotEmpty) 'Earlier': earlier,
    };
  }

  @override
  Widget build(BuildContext context) {
    final grouped = _groupNotifications();
    final unreadCount = _notifications.where((n) => !n.isRead).length;

    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Notifications', style: _outfit(22, FontWeight.w800, AppColors.textPrimary)),
            if (unreadCount > 0)
              Text('$unreadCount unread', style: _outfit(12, FontWeight.w400, const Color(0xFF7C3AED))),
          ],
        ),
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: _markAllRead,
              child: Text('Mark all read', style: _outfit(13, FontWeight.w600, const Color(0xFF7C3AED))),
            ),
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
            onPressed: _loadNotifications,
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: Color(0xFF7C3AED)))
          : _notifications.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: _loadNotifications,
                  color: const Color(0xFF7C3AED),
                  backgroundColor: AppColors.surface,
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    children: [
                      for (final entry in grouped.entries) ...[
                        _buildSectionHeader(entry.key),
                        ...entry.value.map((n) => _buildNotifItem(n)),
                      ],
                      SizedBox(height: 40),
                    ],
                  ),
                ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)],
              ),
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: const Color(0xFF7C3AED).withValues(alpha: 0.3), blurRadius: 30, spreadRadius: 5)],
            ),
            child: Icon(Icons.notifications_none_rounded, color: AppColors.textPrimary, size: 48),
          ),
          SizedBox(height: 24),
          Text('No Notifications Yet', style: _outfit(22, FontWeight.w700, AppColors.textPrimary)),
          SizedBox(height: 10),
          Text(
            'When someone follows you, likes\nyour post or sends a message,\nyou\'ll see it here',
            textAlign: TextAlign.center,
            style: _outfit(15, FontWeight.w400, AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Text(title, style: _outfit(13, FontWeight.w700, AppColors.textMuted)),
    );
  }

  Widget _buildNotifItem(_NotificationItem n) {
    final initial = n.senderName.isNotEmpty ? n.senderName[0].toUpperCase() : '?';
    final color = _notifColor(n);
    final icon = _notifIcon(n);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      decoration: BoxDecoration(
        color: n.isRead ? const Color(0xFF0D0D0D) : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: n.isRead ? Colors.transparent : color.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(
              radius: 26,
              backgroundImage: n.senderAvatar != null && n.senderAvatar!.length > 1
                  ? NetworkImage(n.senderAvatar!)
                  : null,
              backgroundColor: AppColors.surfaceLight,
              child: n.senderAvatar == null || n.senderAvatar!.length <= 1
                  ? Text(initial, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18))
                  : null,
            ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF0D0D0D), width: 2),
                ),
                child: Icon(icon, size: 12, color: AppColors.textPrimary),
              ),
            ),
          ],
        ),
        title: RichText(
          text: TextSpan(
            style: GoogleFonts.outfit(fontSize: 14, color: AppColors.textSecondary),
            children: [
              TextSpan(
                text: n.senderName,
                style: GoogleFonts.outfit(fontWeight: FontWeight.w700, color: AppColors.textPrimary, fontSize: 14),
              ),
              TextSpan(text: ' ${_notifText(n)}'),
            ],
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(_timeAgo(n.createdAt), style: _outfit(11, FontWeight.w500, AppColors.textMuted)),
            SizedBox(height: 4),
            if (!n.isRead)
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
          ],
        ),
        onTap: () {
          // Navigate based on type
          switch (n.type) {
            case 'message':
              Navigator.pushNamed(context, '/chat');
              break;
            case 'follow':
            case 'match':
              Navigator.pushNamed(context, '/profile');
              break;
            default:
              break;
          }
        },
      ),
    );
  }
}
