import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/models/models.dart';
import '../../data/services/api_service.dart';
import '../../data/services/websocket_service.dart';
import '../communities/community_detail_screen.dart';
import 'reels_viewer_screen.dart';
import 'story_viewer_screen.dart';
import 'notifications_screen.dart';
import '../../main.dart';
import '../chat/create_group_screen.dart';
import '../chat/group_chat_screen.dart';
import '../discover/discover_screen.dart';
import '../profile/profile_screen.dart';

// ──────────────────────────────────────────────────────────────────────────────
// LOCAL DATA MODELS
// ──────────────────────────────────────────────────────────────────────────────

class _StoryUser {
  final String name;
  final Color ringColor;
  final int unread;
  final String avatarUrl;
  const _StoryUser({
    required this.name,
    required this.ringColor,
    required this.unread,
    required this.avatarUrl,
  });
}

class _PeopleCard {
  final String name;
  final String imageUrl;
  bool followed;
  _PeopleCard({
    required this.name,
    required this.imageUrl,
    this.followed = false,
  });
}

class _ChatItem {
  final String name;
  final String lastMessage;
  final String time;
  final int unread;
  final bool online;
  final Color avatarColor;
  const _ChatItem({
    required this.name,
    required this.lastMessage,
    required this.time,
    required this.unread,
    required this.online,
    required this.avatarColor,
  });
}

class _Community {
  final String id;
  final String name;
  final IconData icon;
  final List<String> images;
  final String ownerId;

  const _Community({
    required this.id,
    required this.name,
    required this.icon,
    required this.images,
    required this.ownerId,
  });
}

// ──────────────────────────────────────────────────────────────────────────────
// HOME SCREEN
// ──────────────────────────────────────────────────────────────────────────────

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  // ── State ──────────────────────────────────────────────────────────────────
  int _selectedTabIndex = 0;
  int _selectedNavIndex = 0;

  final List<String> _filterTabs = ['All', 'Personal', 'Groups', 'Unanswered'];

  static const List<_StoryUser> _stories = [];

  late final List<_PeopleCard> _people = [
    _PeopleCard(name: 'Priya',  imageUrl: 'https://picsum.photos/seed/priya/300/400'),
    _PeopleCard(name: 'Zara',   imageUrl: 'https://picsum.photos/seed/zara/300/400'),
    _PeopleCard(name: 'Rohan',  imageUrl: 'https://picsum.photos/seed/rohan/300/400'),
    _PeopleCard(name: 'Ananya', imageUrl: 'https://picsum.photos/seed/ananya/300/400'),
  ];

  static const List<_ChatItem> _chats = [
    _ChatItem(
      name: 'Priya Sharma',
      lastMessage: 'Hey! Are you free tonight? 🌟',
      time: '2m',
      unread: 3,
      online: true,
      avatarColor: Color(0xFFB91C1C),
    ),
    _ChatItem(
      name: 'Arjun Kapoor',
      lastMessage: 'Check out this new spot!',
      time: '15m',
      unread: 0,
      online: true,
      avatarColor: Color(0xFF7C3AED),
    ),
    _ChatItem(
      name: 'Zara Khan',
      lastMessage: 'Loved the photos you shared 😍',
      time: '1h',
      unread: 1,
      online: false,
      avatarColor: Color(0xFFF59E0B),
    ),
    _ChatItem(
      name: 'Rohan Mehta',
      lastMessage: 'See you at the game!',
      time: '3h',
      unread: 0,
      online: true,
      avatarColor: Color(0xFF2563EB),
    ),
    _ChatItem(
      name: 'Ananya Singh',
      lastMessage: 'That was so much fun 🎉',
      time: 'Yesterday',
      unread: 0,
      online: false,
      avatarColor: Color(0xFF059669),
    ),
  ];
  List<_Community> _communities = [];
  List<ChatRoom> _chatRooms = [];
  List<MatchResult> _suggestedMatches = [];
  bool _isLoadingChats = false;
  List<ReelModel> _reels = [];
  bool _isLoadingReels = false;
  List<StoryModel> _activeStories = [];
  bool _isLoadingStories = false;
  int _unreadNotifCount = 0;
  List<String> _seenStoryIds = [];
  List<PostModel> _feedPosts = [];
  bool _loadingFeed = false;
  final Map<String, bool> _likedPostIds = {};
  final Map<String, int> _postLikesCount = {};

  StreamSubscription? _globalCallSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadCommunities();
    _loadChatRooms();
    _loadReels();
    _loadStories();
    _loadUnreadNotifCount();
    _loadAllFeedPosts();

    // Connect WebSocket using the JWT access token for authentication
    final jwtToken = ApiService().token;
    if (jwtToken != null) {
      WebSocketService().connect(jwtToken);
    }

    // Listen to call invites globally and auto-open ChatScreen if not already in it
    _globalCallSubscription = WebSocketService().rawStream.listen((parsed) {
      if (parsed['presence_event'] != null) {
        final presenceUserId = parsed['user_id']?.toString();
        final isOnline = parsed['presence_event'] == 'online';
        if (presenceUserId != null) {
          setState(() {
            for (var i = 0; i < _chatRooms.length; i++) {
              final otherUser = _chatRooms[i].participants.isNotEmpty ? _chatRooms[i].participants.first : null;
              if (otherUser != null && otherUser.id == presenceUserId) {
                _chatRooms[i] = ChatRoom(
                  id: _chatRooms[i].id,
                  name: _chatRooms[i].name,
                  avatarUrl: _chatRooms[i].avatarUrl,
                  lastMessage: _chatRooms[i].lastMessage,
                  unreadCount: _chatRooms[i].unreadCount,
                  isGroup: _chatRooms[i].isGroup,
                  isOnline: isOnline,
                  participants: _chatRooms[i].participants,
                );
              }
            }
          });
        }
        return;
      }

      if (parsed['community_event'] == 'created') {
        final newCommData = parsed['community'];
        if (newCommData != null) {
          final isPrivate = newCommData['is_private'] ?? false;
          if (!isPrivate) {
            final newComm = _Community(
              id: newCommData['id'],
              name: newCommData['name'],
              icon: Icons.groups,
              images: [
                'https://picsum.photos/seed/${newCommData['name']}1/100',
                'https://picsum.photos/seed/${newCommData['name']}2/100',
                'https://picsum.photos/seed/${newCommData['name']}3/100',
              ],
              ownerId: newCommData['owner_id'] ?? '',
            );
            
            if (!_communities.any((c) => c.id == newComm.id)) {
              setState(() {
                _communities.add(newComm);
              });
            }
          }
        }
        return;
      }

      final callEvent = parsed['call_event'];
      final senderId = parsed['sender_id']?.toString();
      final senderName = parsed['sender_name']?.toString() ?? 'Someone';

      if (callEvent == 'invite') {
        if (WebSocketService().activeChatUserId != senderId) {
          if (senderId != null) {
            final callerModel = UserModel(
              id: senderId,
              name: senderName,
              handle: '@' + senderName.toLowerCase().replaceAll(' ', ''),
              bio: 'Cerebr00 User',
              quote: '',
              location: '',
              interests: [],
              tags: [],
              followers: 0,
              following: 0,
              posts: 0,
            );
            
            AstroCareApp.navigatorKey.currentState?.pushNamed(
              '/incoming-call',
              arguments: {
                'caller': callerModel,
                'callType': parsed['call_type'] ?? 'voice',
              },
            );
          }
        }
      } else if (parsed['call_event'] == null && parsed['content'] != null) {
        // This is a regular chat message event!
        final content = parsed['content']?.toString() ?? '';

        // 1. If currently in the Chat list tab, reload conversations
        if (_selectedNavIndex == 2) {
          _loadChatRooms(silent: true);
        }

        // 2. Only show SnackBar notification if the message was NOT sent by me
        // AND the chat screen for this user is not open
        final currentUserId = ApiService().currentUser?.id;
        if (senderId != null && senderId != currentUserId && WebSocketService().activeChatUserId != senderId) {
          HapticFeedback.vibrate();
          AstroCareApp.messengerKey.currentState?.hideCurrentSnackBar();
          AstroCareApp.messengerKey.currentState?.showSnackBar(
            SnackBar(
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('New Message from $senderName', style: GoogleFonts.outfit(fontWeight: FontWeight.w700, color: AppColors.textPrimary, fontSize: 13)),
                  Text(content, style: GoogleFonts.outfit(color: AppColors.textSecondary, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
              backgroundColor: AppColors.surface,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: AppColors.divider, width: 1),
              ),
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              action: SnackBarAction(
                label: 'Reply',
                textColor: const Color(0xFFC084FC),
                onPressed: () {
                  if (senderId != null) {
                    final callerModel = UserModel(
                      id: senderId,
                      name: senderName,
                      handle: '@' + senderName.toLowerCase().replaceAll(' ', ''),
                      bio: 'Cerebr00 User',
                      quote: '',
                      location: '',
                      interests: [],
                      tags: [],
                      followers: 0,
                      following: 0,
                      posts: 0,
                    );
                    AstroCareApp.navigatorKey.currentState?.pushNamed('/chat', arguments: callerModel);
                  }
                },
              ),
            ),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _globalCallSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final jwtToken = ApiService().token;
      if (jwtToken != null) {
        WebSocketService().connect(jwtToken);
      }
      _loadChatRooms(silent: true);
      _loadStories();
    }
  }

  Future<void> _loadChatRooms({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) {
      setState(() => _isLoadingChats = true);
    }
    try {
      final rooms = await ApiService().fetchChatRooms();
      final groups = await ApiService().fetchGroups();
      
      final List<ChatRoom> groupRooms = groups.map((g) {
        MessageModel? lastMsg;
        if (g.lastMessage != null) {
          lastMsg = MessageModel(
            id: '',
            senderId: '',
            senderName: '',
            content: g.lastMessage!,
            type: MessageType.text,
            timestamp: g.lastMessageTime ?? DateTime.now(),
          );
        }
        return ChatRoom(
          id: g.id,
          name: g.name,
          avatarUrl: g.avatarUrl,
          lastMessage: lastMsg,
          unreadCount: g.unreadCount,
          isGroup: true,
          isOnline: false,
          participants: [],
        );
      }).toList();

      final allRooms = [...rooms, ...groupRooms];
      allRooms.sort((a, b) {
        final timeA = a.lastMessage?.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        final timeB = b.lastMessage?.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
        return timeB.compareTo(timeA);
      });

      final matches = await ApiService().fetchMatches();
      if (mounted) {
        setState(() {
          _chatRooms = allRooms;
          _suggestedMatches = matches;
          _isLoadingChats = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingChats = false);
      }
    }
  }

  Color _getAvatarColor(String name) {
    final int hash = name.hashCode;
    final List<Color> colors = [
      const Color(0xFFB91C1C), // Red
      const Color(0xFF7C3AED), // Purple
      const Color(0xFFF59E0B), // Amber
      const Color(0xFF2563EB), // Blue
      const Color(0xFF059669), // Green
      const Color(0xFFD97706), // Orange
    ];
    return colors[hash.abs() % colors.length];
  }

  Future<void> _loadCommunities() async {
    final backendCommunities = await ApiService().fetchCommunities();
    if (mounted) {
      setState(() {
        _communities = backendCommunities.map((c) => _Community(
          id: c.id,
          name: c.name,
          icon: Icons.groups, // Default icon
          images: [
            'https://picsum.photos/seed/${c.name}1/100',
            'https://picsum.photos/seed/${c.name}2/100',
            'https://picsum.photos/seed/${c.name}3/100',
          ],
          ownerId: c.ownerId,
        )).toList();
      });
    }
  }

  Future<void> _loadReels() async {
    if (!mounted) return;
    setState(() {
      _isLoadingReels = true;
    });
    try {
      final reels = await ApiService().fetchReels();
      if (mounted) {
        setState(() {
          _reels = reels.where((r) => !r.id.startsWith('r') && !r.videoUrl.contains('mixkit.co')).toList();
        });
      }
    } catch (e) {
      debugPrint('Error loading reels: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingReels = false;
        });
      }
    }
  }

  Future<void> _loadAllFeedPosts() async {
    if (!mounted) return;
    setState(() {
      _loadingFeed = true;
    });
    try {
      final posts = await ApiService().fetchAllPosts();
      if (mounted) {
        setState(() {
          _feedPosts = posts;
          for (final p in posts) {
            _likedPostIds[p.id] = p.isLiked;
            _postLikesCount[p.id] = p.likesCount;
          }
        });
      }
    } catch (e) {
      debugPrint('Error loading feed posts: $e');
    } finally {
      if (mounted) {
        setState(() {
          _loadingFeed = false;
        });
      }
    }
  }

  Future<void> _loadStories() async {
    if (!mounted) return;
    setState(() { _isLoadingStories = true; });
    try {
      final stories = await ApiService().fetchActiveStories();
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getStringList('seen_stories') ?? [];
      if (mounted) {
        setState(() {
          _activeStories = stories;
          _seenStoryIds = seen;
        });
      }
    } catch (e) {
      debugPrint('Error loading stories: $e');
    } finally {
      if (mounted) setState(() { _isLoadingStories = false; });
    }
  }

  Future<void> _loadUnreadNotifCount() async {
    try {
      final count = await ApiService().getUnreadNotificationCount();
      if (mounted) setState(() => _unreadNotifCount = count);
    } catch (_) {}
  }

  // ── Typography helper ──────────────────────────────────────────────────────
  TextStyle _outfit(double size, FontWeight weight, Color color) =>
      GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);

  // ══════════════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════════════

  Widget _buildBody() {
    switch (_selectedNavIndex) {
      case 1:
        return const DiscoverScreen();
      case 3:
        return const ProfileScreen(isTab: true);
      case 2:
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 10),
              _buildFilterTabs(),
              SizedBox(height: 26),
              _buildChatListSection(),
              SizedBox(height: 110),
            ],
          ),
        );
      case 0:
      default:
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 10),
              _buildStoriesSection(),
              SizedBox(height: 30),
              _buildPeopleSection(),
              SizedBox(height: 30),
              _buildCommunitiesSection(),
              SizedBox(height: 30),
              _buildPostFeedSection(),
              SizedBox(height: 110),
            ],
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      appBar: (_selectedNavIndex == 1 || _selectedNavIndex == 3) ? null : _buildAppBar(),
      body: _buildBody(),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // APP BAR
  // ──────────────────────────────────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar() {
    String title = 'Home';
    if (_selectedNavIndex == 2) title = 'Messages';
    
    return AppBar(
      backgroundColor: AppColors.background,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 22,
      title: Text(
        title,
        style: _outfit(28, FontWeight.w800, AppColors.textPrimary),
      ),
      actions: [
        if (_selectedNavIndex == 0)
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: IconButton(
              icon: Icon(Icons.add_box_rounded, color: AppColors.textPrimary, size: 22),
              onPressed: () {
                Navigator.pushNamed(context, '/create-post').then((shared) {
                  if (shared == true) {
                    _loadAllFeedPosts();
                  }
                });
              },
              splashRadius: 22,
            ),
          ),
        if (_selectedNavIndex == 2)
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: IconButton(
              icon: Icon(Icons.group_add_rounded, color: AppColors.textPrimary, size: 22),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CreateGroupScreen()),
                ).then((_) => _loadChatRooms(silent: true));
              },
              splashRadius: 22,
            ),
          ),
        // Bell icon with unread badge
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: AppColors.border, width: 1),
              ),
              child: IconButton(
                icon: Icon(Icons.notifications_rounded, color: AppColors.textPrimary, size: 22),
                onPressed: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
                  _loadUnreadNotifCount();
                },
                splashRadius: 22,
              ),
            ),
            if (_unreadNotifCount > 0)
              Positioned(
                right: 6,
                top: 4,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle),
                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                  child: Text(
                    _unreadNotifCount > 9 ? '9+' : '$_unreadNotifCount',
                    style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 8, fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
        Container(
          margin: const EdgeInsets.only(right: 18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppColors.border, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: IconButton(
            icon: Icon(Icons.search_rounded, color: AppColors.textPrimary, size: 22),
            onPressed: () => Navigator.pushNamed(context, '/search'),
            splashRadius: 22,
          ),
        ),
      ],
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // SECTION 1 – FILTER TABS
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildFilterTabs() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: List.generate(_filterTabs.length, (i) {
          final selected = _selectedTabIndex == i;
          return GestureDetector(
            onTap: () => setState(() => _selectedTabIndex = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.only(right: 26),
              padding: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: selected ? const Color(0xFFB91C1C) : Colors.transparent,
                    width: 2.5,
                  ),
                ),
              ),
              child: Text(
                _filterTabs[i],
                style: _outfit(
                  15,
                  selected ? FontWeight.w700 : FontWeight.w400,
                  selected ? AppColors.textPrimary : AppColors.textMuted,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // SECTION 2 – ACTIVE STORIES
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildStoriesSection() {
    final currentUser = ApiService().currentUser;
    final myStories = _activeStories.where((s) => s.userId == currentUser?.id).toList();
    final followedStories = _activeStories.where((s) => s.userId != currentUser?.id).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Active Now', style: _outfit(17, FontWeight.w700, AppColors.textPrimary)),
              GestureDetector(
                onTap: _loadStories,
                child: Text('Refresh', style: _outfit(13, FontWeight.w500, const Color(0xFFB91C1C))),
              ),
            ],
          ),
        ),
        SizedBox(height: 14),
        SizedBox(
          height: 108,
          child: _isLoadingStories
              ? Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFB91C1C)),
                    ),
                  ),
                )
              : ListView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: followedStories.length + (myStories.isNotEmpty ? 1 : 1),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      if (myStories.isNotEmpty) {
                        return _buildStoryItem(myStories.first, isOwn: true);
                      } else {
                        return _buildAddStoryItem();
                      }
                    }
                    final storyIndex = index - 1;
                    return _buildStoryItem(followedStories[storyIndex]);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAddStoryItem() {
    final currentUser = ApiService().currentUser;
    final avatar = currentUser?.avatarUrl;
    final name = currentUser?.name ?? 'Me';
    
    return GestureDetector(
      onTap: _showAddStoryDialog,
      child: SizedBox(
        width: 76,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border, width: 1.5),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: CircleAvatar(
                    backgroundImage: avatar != null && avatar.length > 1 ? NetworkImage(avatar) : null,
                    backgroundColor: AppColors.surfaceLight,
                    child: avatar == null || avatar.length <= 1
                        ? Text(
                            name.isNotEmpty ? name[0].toUpperCase() : '?',
                            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 18),
                          )
                        : null,
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFF7C3AED), Color(0xFFEF4444)],
                      ),
                    ),
                    child: Icon(Icons.add, color: AppColors.textPrimary, size: 14),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8),
            Text(
              'Add Story',
              style: _outfit(11, FontWeight.w500, AppColors.textSecondary),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoryItem(StoryModel story, {bool isOwn = false}) {
    final creator = story.creator;
    final creatorStories = _activeStories.where((s) => s.userId == creator.id).toList();
    final hasUnread = !isOwn && creatorStories.any((s) => !_seenStoryIds.contains(s.id));
    final ringColor = isOwn ? AppColors.textHint : (hasUnread ? const Color(0xFF7C3AED) : AppColors.textHint);
    
    return GestureDetector(
      onTap: () => _showStoryViewer(story),
      child: SizedBox(
        width: 76,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        ringColor,
                        ringColor.withOpacity(0.35),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: hasUnread
                        ? [
                            BoxShadow(
                              color: ringColor.withOpacity(0.45),
                              blurRadius: 10,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  padding: const EdgeInsets.all(2.8),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.background,
                    ),
                    padding: const EdgeInsets.all(2),
                    child: CircleAvatar(
                      backgroundImage: creator.avatarUrl != null && creator.avatarUrl!.length > 1
                          ? NetworkImage(creator.avatarUrl!)
                          : null,
                      backgroundColor: AppColors.surfaceLight,
                      child: creator.avatarUrl == null || creator.avatarUrl!.length <= 1
                          ? Text(
                              creator.name.isNotEmpty ? creator.name[0].toUpperCase() : '?',
                              style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                            )
                          : null,
                    ),
                  ),
                ),
                if (creator.isOnline)
                  Positioned(
                    bottom: 2,
                    right: 2,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.background, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 8),
            Text(
              isOwn ? 'My Story' : creator.name.split(' ')[0],
              style: _outfit(11, FontWeight.w500, AppColors.textSecondary),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showStoryViewer(StoryModel story) {
    // Group all stories by user
    final Map<String, List<StoryModel>> byUser = {};
    for (final s in _activeStories) {
      byUser.putIfAbsent(s.userId, () => []).add(s);
    }
    final userGroups = byUser.values.toList();
    // Find which user index this story belongs to
    int userIndex = 0;
    for (int i = 0; i < userGroups.length; i++) {
      if (userGroups[i].any((s) => s.id == story.id)) {
        userIndex = i;
        break;
      }
    }
    if (userGroups.isEmpty) return;
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => StoryViewerScreen(
          userStories: userGroups,
          initialUserIndex: userIndex,
        ),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 200),
      ),
    ).then((_) => _loadStories());
  }

  void _showPostOptions(PostModel post) {
    final isMine = post.userId == ApiService().currentUser?.id;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isMine)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: Text('Delete Post', style: GoogleFonts.outfit(color: Colors.red, fontWeight: FontWeight.w600)),
                  onTap: () async {
                    Navigator.pop(context);
                    final confirm = await showDialog<bool>(
                      context: this.context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: AppColors.surfaceLight,
                        title: Text('Delete Post?', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
                        content: Text('Are you sure you want to delete this post?', style: GoogleFonts.outfit(color: Colors.white70)),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel', style: const TextStyle(color: Colors.white54))),
                          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Delete', style: const TextStyle(color: Colors.red))),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      final success = await ApiService().deletePost(post.id);
                      if (success) {
                        setState(() {
                          _feedPosts.removeWhere((p) => p.id == post.id);
                        });
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text('Post deleted successfully', style: GoogleFonts.outfit()),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    }
                  },
                ),
              ListTile(
                leading: Icon(Icons.copy, color: AppColors.textPrimary),
                title: Text('Copy content', style: GoogleFonts.outfit(color: AppColors.textPrimary)),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: post.content ?? ''));
                  Navigator.pop(context);
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: Text('Content copied to clipboard', style: GoogleFonts.outfit()),
                      backgroundColor: const Color(0xFF7C3AED),
                    ),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.cancel, color: AppColors.textSecondary),
                title: Text('Cancel', style: GoogleFonts.outfit(color: AppColors.textSecondary)),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showCommentsSheet(PostModel post) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF13132B),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            top: 20, left: 16, right: 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Text('Comments (${post.commentsCount})', style: GoogleFonts.outfit(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              // Dummy list since comments features are seed-only / placeholders
              SizedBox(
                height: 150,
                child: Center(
                  child: Text('No comments yet.\nBe the first to comment!',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(color: Colors.white54, fontSize: 14)),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Add a comment...',
                        hintStyle: GoogleFonts.outfit(color: Colors.white38),
                        filled: true,
                        fillColor: const Color(0xFF202040),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.send, color: Color(0xFF7C3AED)),
                    onPressed: () {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(content: Text('Comment posted! ✨', style: GoogleFonts.outfit()), backgroundColor: const Color(0xFF059669)),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPostFeedSection() {
    if (_loadingFeed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: CircularProgressIndicator(
            color: const Color(0xFF7C3AED),
            strokeWidth: 2.5,
          ),
        ),
      );
    }

    if (_feedPosts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.photo_library_outlined, size: 48, color: AppColors.textSecondary),
              SizedBox(height: 16),
              Text(
                'No posts yet',
                style: _outfit(16, FontWeight.bold, AppColors.textPrimary),
              ),
              SizedBox(height: 6),
              Text(
                'Be the first one to share a post! ✨',
                style: _outfit(13, FontWeight.normal, AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Text('Your Feed', style: _outfit(17, FontWeight.w700, AppColors.textPrimary)),
        ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _feedPosts.length,
          itemBuilder: (context, index) {
            final post = _feedPosts[index];
            return _buildRealPostItem(post);
          },
        ),
      ],
    );
  }

  Widget _buildRealPostItem(PostModel post) {
    String timeAgo = 'Just now';
    final diff = DateTime.now().difference(post.createdAt);
    if (diff.inDays > 0) {
      timeAgo = '${diff.inDays} days ago';
    } else if (diff.inHours > 0) {
      timeAgo = '${diff.inHours} hours ago';
    } else if (diff.inMinutes > 0) {
      timeAgo = '${diff.inMinutes} minutes ago';
    }

    final creatorName = post.creator?['display_name'] ?? post.creator?['name'] ?? (post.userId == ApiService().currentUser?.id ? ApiService().currentUser?.name : 'Cerebr00 User');
    String handleStr = post.creator?['username'] ?? post.creator?['handle'] ?? (post.userId == ApiService().currentUser?.id ? ApiService().currentUser?.handle : 'user');
    final creatorHandle = handleStr.startsWith('@') ? handleStr : '@$handleStr';
    final creatorAvatar = post.creator?['avatar_url'] ?? (post.userId == ApiService().currentUser?.id ? ApiService().currentUser?.avatarUrl : '') ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Post Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.surface,
                  backgroundImage: creatorAvatar.startsWith('http')
                      ? NetworkImage(creatorAvatar)
                      : (creatorAvatar.isNotEmpty ? AssetImage(creatorAvatar) as ImageProvider : null),
                  child: creatorAvatar.isEmpty
                      ? Icon(Icons.person_rounded, color: AppColors.textSecondary, size: 18)
                      : null,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(creatorName ?? 'Cerebr00 User', style: _outfit(14, FontWeight.bold, AppColors.textPrimary)),
                      Text(timeAgo, style: _outfit(11, FontWeight.normal, AppColors.textMuted)),
                    ],
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _showPostOptions(post),
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Icon(Icons.more_vert, color: AppColors.textPrimary, size: 22),
                  ),
                ),
              ],
            ),
          ),
          
          // Post Content (Image or Gradient Text box)
          if (post.mediaUrls.isNotEmpty)
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 400),
              child: Image.network(
                post.mediaUrls.first,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 200,
                  color: AppColors.surface,
                  child: Center(child: Icon(Icons.broken_image, color: AppColors.textSecondary)),
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [const Color(0xFF7C3AED).withOpacity(0.85), const Color(0xFFF59E0B).withOpacity(0.85)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Text(
                post.content ?? '',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          
          // Post Actions
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    final currLiked = _likedPostIds[post.id] ?? post.isLiked;
                    final nextLiked = !currLiked;
                    final currLikes = _postLikesCount[post.id] ?? post.likesCount;
                    setState(() {
                      _likedPostIds[post.id] = nextLiked;
                      _postLikesCount[post.id] = currLikes + (nextLiked ? 1 : -1);
                    });
                    ApiService().likePost(post.id);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Icon(
                      (_likedPostIds[post.id] ?? post.isLiked)
                          ? Icons.favorite
                          : Icons.favorite_border,
                      color: (_likedPostIds[post.id] ?? post.isLiked)
                          ? const Color(0xFFEF4444)
                          : AppColors.textPrimary,
                      size: 26,
                    ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _showCommentsSheet(post),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Icon(Icons.chat_bubble_outline, color: AppColors.textPrimary, size: 24),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: 'Check out this post: ${post.content ?? ""}'));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Post sharing link copied!', style: GoogleFonts.outfit()), backgroundColor: const Color(0xFF7C3AED)),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Icon(Icons.send_outlined, color: AppColors.textPrimary, size: 24),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Post saved! 📌', style: GoogleFonts.outfit()), backgroundColor: const Color(0xFF7C3AED)),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Icon(Icons.bookmark_border, color: AppColors.textPrimary, size: 26),
                  ),
                ),
              ],
            ),
          ),
          
          // Likes & Caption
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_postLikesCount[post.id] ?? post.likesCount} likes', style: _outfit(13, FontWeight.bold, AppColors.textPrimary)),
                SizedBox(height: 4),
                if (post.mediaUrls.isNotEmpty && post.content != null && post.content!.isNotEmpty) ...[
                  RichText(
                    text: TextSpan(
                      style: _outfit(13, FontWeight.normal, AppColors.textPrimary),
                      children: [
                        TextSpan(text: '$creatorHandle ', style: const TextStyle(fontWeight: FontWeight.bold)),
                        TextSpan(text: post.content!),
                      ],
                    ),
                  ),
                  SizedBox(height: 4),
                ],
                if (post.commentsCount > 0)
                  GestureDetector(
                    onTap: () => _showCommentsSheet(post),
                    child: Text('View all ${post.commentsCount} comments', style: _outfit(13, FontWeight.normal, AppColors.textMuted)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAddStoryDialog() {
    final textController = TextEditingController();
    Uint8List? selectedImageBytes;
    String? base64Str;

    Future<void> pickImage(ImageSource source, StateSetter setDialogState) async {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: source, imageQuality: 70, maxWidth: 800);
      if (file != null) {
        final bytes = await file.readAsBytes();
        final ext = file.path.split('.').last.toLowerCase();
        final mime = ext == 'png' ? 'image/png' : 'image/jpeg';
        final encoded = base64Encode(bytes);
        setDialogState(() {
          selectedImageBytes = bytes;
          base64Str = '[IMAGE] data:$mime;base64,$encoded';
        });
      }
    }

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.surface,
              title: Text(
                'Create a Story',
                style: GoogleFonts.outfit(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selectedImageBytes != null)
                      Container(
                        height: 150,
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(selectedImageBytes!, fit: BoxFit.cover),
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => pickImage(ImageSource.gallery, setDialogState),
                          icon: Icon(Icons.photo_library, color: AppColors.textPrimary, size: 18),
                          label: Text('Gallery', style: TextStyle(color: AppColors.textPrimary)),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.surfaceLight),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => pickImage(ImageSource.camera, setDialogState),
                          icon: Icon(Icons.camera_alt, color: AppColors.textPrimary, size: 18),
                          label: Text('Camera', style: TextStyle(color: AppColors.textPrimary)),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.surfaceLight),
                        ),
                      ],
                    ),
                    SizedBox(height: 16),
                    TextField(
                      controller: textController,
                      maxLines: 3,
                      style: TextStyle(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        hintText: "What's on your mind?",
                        hintStyle: TextStyle(color: AppColors.textMuted),
                        filled: true,
                        fillColor: AppColors.surfaceLight,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C3AED),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () async {
                    final content = textController.text.trim();
                    if (content.isNotEmpty || base64Str != null) {
                      Navigator.pop(context);
                      final story = await ApiService().uploadStory(
                        content,
                        mediaUrl: base64Str, // pass null if no image (not empty string)
                      );
                      if (story != null && context.mounted) {
                        _loadStories();
                        // Show snackbar with "Add to Highlight" action
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Story posted! ✨', style: GoogleFonts.outfit()),
                            backgroundColor: const Color(0xFF059669),
                            duration: const Duration(seconds: 4),
                            action: SnackBarAction(
                              label: 'Add to Highlight',
                              textColor: Colors.white,
                              onPressed: () => _showAddStoryToHighlightSheet(story),
                            ),
                          ),
                        );
                      }
                    }
                  },
                  child: Text('Post', style: TextStyle(color: AppColors.textPrimary)),
                ),
              ],
            );
          }
        );
      },
    );
  }

  void _showAddStoryToHighlightSheet(dynamic story) async {
    final highlights = await ApiService().fetchHighlights(ApiService().currentUser?.id ?? '');
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (_) => _HomeHighlightPickerSheet(story: story, highlights: highlights),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // SECTION 3 – PEOPLE RECOMMENDATIONS
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildPeopleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Public Reels', style: _outfit(17, FontWeight.w700, AppColors.textPrimary)),
                  SizedBox(height: 2),
                  Text(
                    'Trending short videos',
                    style: _outfit(12, FontWeight.w400, AppColors.textSecondary),
                  ),
                ],
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  Navigator.pushNamed(context, '/upload-reel').then((uploaded) {
                    if (uploaded == true) {
                      _loadReels();
                    }
                  });
                },
                child: Row(
                  children: [
                    Icon(Icons.add_circle_outline_rounded, size: 14, color: AppColors.textPrimary),
                    SizedBox(width: 4),
                    Text('Add Reel', style: _outfit(13, FontWeight.w600, AppColors.textPrimary)),
                  ],
                ),
              ),
              SizedBox(width: 16),
              GestureDetector(
                onTap: () {
                  if (_reels.isNotEmpty) {
                    Navigator.pushNamed(
                      context,
                      '/reels-viewer',
                      arguments: {
                        'reels': _reels,
                        'initialIndex': 0,
                      },
                    ).then((_) => _loadReels());
                  }
                },
                child: Text('Watch all', style: _outfit(13, FontWeight.w500, const Color(0xFFB91C1C))),
              ),
            ],
          ),
        ),
        SizedBox(height: 14),
        SizedBox(
          height: 204,
          child: _isLoadingReels
              ? Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFB91C1C)),
                  ),
                )
              : _reels.isEmpty
                  ? Center(
                      child: Text(
                        'No public reels found',
                        style: _outfit(14, FontWeight.w500, AppColors.textSecondary),
                      ),
                    )
                  : ListView.builder(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _reels.length,
                      itemBuilder: (_, i) => _buildReelCard(i),
                    ),
        ),
      ],
    );
  }

  Widget _buildReelCard(int index) {
    final reel = _reels[index];
    return GestureDetector(
      onTap: () {
        Navigator.pushNamed(
          context,
          '/reels-viewer',
          arguments: {
            'reels': _reels,
            'initialIndex': index,
          },
        ).then((_) => _loadReels());
      },
      child: Container(
        width: 140,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.55),
              blurRadius: 14,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                reel.thumbnailUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: AppColors.surfaceLight,
                  child: Icon(Icons.videocam_rounded, color: AppColors.textHint, size: 40),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.transparent, Color(0xEE000000)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.4, 1.0],
                  ),
                ),
              ),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.4),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: AppColors.textPrimary,
                    size: 24,
                  ),
                ),
              ),
              Positioned(
                bottom: 12,
                left: 12,
                right: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      reel.creator.name,
                      style: _outfit(12, FontWeight.w700, AppColors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 2),
                    Text(
                      reel.caption,
                      style: _outfit(10, FontWeight.w400, AppColors.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // SECTION 4 – CHAT LIST
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildChatListSection() {
    if (_isLoadingChats) {
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
          ),
        ),
      );
    }

    final filteredRooms = _chatRooms.where((room) {
      if (_selectedTabIndex == 1) return !room.isGroup; // Personal
      if (_selectedTabIndex == 2) return room.isGroup;  // Groups
      if (_selectedTabIndex == 3) return room.unreadCount > 0; // Unanswered
      return true; // All
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (filteredRooms.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Active Chats', style: _outfit(17, FontWeight.w700, AppColors.textPrimary)),
                Text('${filteredRooms.length} active', style: _outfit(13, FontWeight.w500, const Color(0xFFB91C1C))),
              ],
            ),
          ),
          SizedBox(height: 12),
          ...filteredRooms.map((room) => _buildActiveChatItem(room)),
          SizedBox(height: 24),
        ],

        // Show suggestions/matches to start new chats
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            _chatRooms.isEmpty ? 'Start a New Chat' : 'Suggested Matches',
            style: _outfit(17, FontWeight.w700, AppColors.textPrimary),
          ),
        ),
        SizedBox(height: 12),
        if (_suggestedMatches.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Text(
              'No matches found. Update your preferences in Discover!',
              style: _outfit(14, FontWeight.w400, Colors.grey),
            ),
          )
        else
          ..._suggestedMatches.map((m) => _buildMatchChatItem(m)),
      ],
    );
  }

  Widget _buildActiveChatItem(ChatRoom room) {
    final otherUser = room.participants.isNotEmpty ? room.participants.first : null;
    final avatarColor = _getAvatarColor(room.name);
    final lastMsgText = room.lastMessage?.content ?? 'Tap to start chatting';
    
    // Formatting time/timestamp
    String timeStr = 'Now';
    if (room.lastMessage != null) {
      final diff = DateTime.now().difference(room.lastMessage!.timestamp);
      if (diff.inMinutes < 1) {
        timeStr = 'now';
      } else if (diff.inHours < 1) {
        timeStr = '${diff.inMinutes}m';
      } else if (diff.inDays < 1) {
        timeStr = '${diff.inHours}h';
      } else {
        timeStr = '${diff.inDays}d';
      }
    }

    return GestureDetector(
      onTap: () {
        if (room.isGroup) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => GroupChatScreen(
                groupId: room.id,
                groupName: room.name,
              ),
            ),
          ).then((_) => _loadChatRooms(silent: true));
        } else {
          if (otherUser != null) {
            Navigator.pushNamed(context, '/chat', arguments: otherUser);
          }
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.divider, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            // Avatar + online dot
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        avatarColor,
                        avatarColor.withOpacity(0.45),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: avatarColor.withOpacity(0.3),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      room.name.isNotEmpty ? room.name[0].toUpperCase() : 'U',
                      style: _outfit(18, FontWeight.w800, AppColors.textPrimary),
                    ),
                  ),
                ),
                if (room.isOnline)
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.background, width: 2.5),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(width: 16),
            // Name + last message
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    room.name,
                    style: _outfit(16, FontWeight.w700, AppColors.textPrimary),
                  ),
                  SizedBox(height: 4),
                  Text(
                    lastMsgText,
                    style: _outfit(13, FontWeight.w400, AppColors.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            SizedBox(width: 8),
            // Time + unread count
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  timeStr,
                  style: _outfit(11, FontWeight.w400, AppColors.textMuted),
                ),
                if (room.unreadCount > 0) ...[
                  SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Color(0xFFB91C1C),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      room.unreadCount.toString(),
                      style: _outfit(10, FontWeight.w700, AppColors.textPrimary),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchChatItem(MatchResult match) {
    final avatarColor = _getAvatarColor(match.user.name);
    return GestureDetector(
      onTap: () {
        Navigator.pushNamed(context, '/chat', arguments: match.user);
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.divider, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            // Avatar
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    avatarColor,
                    avatarColor.withOpacity(0.45),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: avatarColor.withOpacity(0.3),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  match.user.name.isNotEmpty ? match.user.name[0].toUpperCase() : 'U',
                  style: _outfit(18, FontWeight.w800, AppColors.textPrimary),
                ),
              ),
            ),
            SizedBox(width: 16),
            // Name + compatibility
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        match.user.name,
                        style: _outfit(16, FontWeight.w700, AppColors.textPrimary),
                      ),

                    ],
                  ),
                  SizedBox(height: 4),
                  Text(
                    match.user.bio.isNotEmpty ? match.user.bio : 'Tap to start chatting',
                    style: _outfit(13, FontWeight.w400, AppColors.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            SizedBox(width: 8),
            // Start Chat button icon
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surfaceLight,
                border: Border.all(color: AppColors.border, width: 0.8),
              ),
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                color: Color(0xFF7C3AED),
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // SECTION 5 – COMMUNITIES
  // ──────────────────────────────────────────────────────────────────────────

  Future<void> _showJoinPrivateCommunityDialog() async {
    final inviteController = TextEditingController();
    bool isDialogLoading = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surfaceLight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Join Private Community',
            style: GoogleFonts.outfit(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 20),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter the 8-character invite code or the share link:',
                style: GoogleFonts.outfit(color: AppColors.textSecondary, fontSize: 14),
              ),
              SizedBox(height: 16),
              TextField(
                controller: inviteController,
                style: TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'e.g. abc123xyz',
                  hintStyle: TextStyle(color: AppColors.textHint),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isDialogLoading ? null : () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: isDialogLoading
                  ? null
                  : () async {
                      final input = inviteController.text.trim();
                      if (input.isEmpty) return;

                      setDialogState(() {
                        isDialogLoading = true;
                      });

                      final comm = await ApiService().joinPrivateCommunity(input);

                      setDialogState(() {
                        isDialogLoading = false;
                      });

                      if (comm != null) {
                        Navigator.pop(ctx); // Close dialog
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text('Joined ${comm.name} successfully!'),
                            backgroundColor: Colors.green,
                          ),
                        );
                        // Navigate directly to community detail
                        Navigator.push(
                          this.context,
                          MaterialPageRoute(
                            builder: (_) => CommunityDetailScreen(
                              communityData: {
                                'id': comm.id,
                                'name': comm.name,
                                'ownerId': comm.ownerId,
                              },
                            ),
                          ),
                        ).then((_) => _loadCommunities());
                      } else {
                        setDialogState(() {});
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text('Invalid invite code or link.'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    },
              child: isDialogLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: AppColors.textPrimary, strokeWidth: 2),
                    )
                  : Text('Join', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommunitiesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Communities', style: _outfit(24, FontWeight.w800, AppColors.textPrimary)),
                  SizedBox(height: 2),
                  Text(
                    'Popular chat rooms',
                    style: _outfit(14, FontWeight.w400, AppColors.textSecondary),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: _showJoinPrivateCommunityDialog,
                icon: Icon(Icons.link, color: Color(0xFF7C3AED), size: 20),
                label: Text(
                  'Join',
                  style: _outfit(14, FontWeight.w600, const Color(0xFF7C3AED)),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 20),
        SizedBox(
          height: 180,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: _communities.length + 2,
            itemBuilder: (_, i) {
              if (i == 0) return _buildCreateCommunityButton(context);
              if (i == 1) return _buildExploreCommunitiesButton(context);
              return _buildCommunityItem(_communities[i - 2]);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCreateCommunityButton(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final result = await Navigator.pushNamed(context, '/create_community');
        if (result == true) {
          _loadCommunities();
        }
      },
      child: Container(
        width: 140,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFF333333), width: 2),
              ),
              alignment: Alignment.center,
              child: Icon(Icons.add, color: AppColors.textPrimary, size: 48),
            ),
            SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Create New',
                style: _outfit(15, FontWeight.w500, AppColors.textPrimary),
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExploreCommunitiesButton(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final result = await Navigator.pushNamed(context, '/communities');
        if (result == true) {
          _loadCommunities();
        }
      },
      child: Container(
        width: 140,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFF333333), width: 2),
              ),
              alignment: Alignment.center,
              child: Icon(Icons.explore_outlined, color: AppColors.accentPurple, size: 48),
            ),
            SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Explore All',
                style: _outfit(15, FontWeight.w500, AppColors.textPrimary),
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommunityItem(_Community community) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CommunityDetailScreen(communityData: {
              'id': community.id,
              'name': community.name,
              'ownerId': community.ownerId,
            }),
          ),
        ).then((_) => _loadCommunities()); // Refresh after returning
      },
      child: Container(
        width: 140,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 140,
              height: 140,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(community.icon, color: AppColors.textPrimary, size: 24),
                      ),
                      CircleAvatar(
                        radius: 27,
                        backgroundImage: NetworkImage(community.images[0]),
                        backgroundColor: AppColors.divider,
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CircleAvatar(
                        radius: 27,
                        backgroundImage: NetworkImage(community.images[1]),
                        backgroundColor: AppColors.divider,
                      ),
                      CircleAvatar(
                        radius: 27,
                        backgroundImage: NetworkImage(community.images[2]),
                        backgroundColor: AppColors.divider,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                community.name,
                style: _outfit(15, FontWeight.w500, AppColors.textPrimary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // BOTTOM NAV BAR
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildBottomNav() {
    final List<Map<String, dynamic>> navItems = [
      {'icon': Icons.home_rounded,         'label': 'Home'},
      {'icon': Icons.explore_rounded,      'label': 'Discover'},
      {'icon': Icons.chat_bubble_rounded,  'label': 'Chat'},
      {'icon': Icons.person_rounded,       'label': 'Profile'},
    ];

    final totalUnread = _chatRooms.fold<int>(0, (sum, room) => sum + room.unreadCount);

    return Container(
      height: 76,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.divider, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0x33000000)
                : const Color(0x05000000),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(navItems.length, (i) {
          final selected = _selectedNavIndex == i;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              setState(() => _selectedNavIndex = i);
              if (i == 2) {
                _loadChatRooms();
              }
            },
            child: SizedBox(
              width: 70,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      gradient: selected
                          ? LinearGradient(
                              colors: [Color(0x287C3AED), Color(0x28F59E0B)],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              )
                          : null,
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          navItems[i]['icon'] as IconData,
                          color: selected ? AppColors.textPrimary : AppColors.textHint,
                          size: 24,
                        ),
                        if (i == 2 && totalUnread > 0)
                          Positioned(
                            right: -5,
                            top: -5,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Color(0xFFB91C1C),
                                shape: BoxShape.circle,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 15,
                                minHeight: 15,
                              ),
                              child: Center(
                                child: Text(
                                  totalUnread > 9 ? '9+' : totalUnread.toString(),
                                  style: GoogleFonts.outfit(
                                    color: AppColors.textPrimary,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: 3),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: selected ? 22 : 0,
                    height: 3,
                    decoration: selected
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            gradient: LinearGradient(
                              colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF7C3AED).withOpacity(0.5),
                                blurRadius: 6,
                                spreadRadius: 1,
                              ),
                            ],
                          )
                        : null,
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _StoryViewerDialog extends StatefulWidget {
  final StoryModel story;
  const _StoryViewerDialog({required this.story});

  @override
  State<_StoryViewerDialog> createState() => _StoryViewerDialogState();
}

class _StoryViewerDialogState extends State<_StoryViewerDialog> {
  double _progress = 0.0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    const duration = Duration(milliseconds: 50);
    const totalDuration = 4000;
    int elapsed = 0;
    _timer = Timer.periodic(duration, (timer) {
      elapsed += 50;
      if (mounted) {
        setState(() {
          _progress = elapsed / totalDuration;
        });
      }
      if (elapsed >= totalDuration) {
        timer.cancel();
        Navigator.pop(context);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            color: Colors.black.withOpacity(0.95),
          ),
          if (widget.story.mediaUrl != null && widget.story.mediaUrl!.isNotEmpty)
            Image.network(
              widget.story.mediaUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFFEF4444)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1E1B4B), Color(0xFF311042)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          Container(
            color: Colors.black.withOpacity(0.35),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                widget.story.content,
                style: GoogleFonts.outfit(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 20,
            left: 16,
            right: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: _progress,
                    backgroundColor: AppColors.border,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.textPrimary),
                    minHeight: 3,
                  ),
                ),
                SizedBox(height: 12),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundImage: widget.story.creator.avatarUrl != null &&
                              widget.story.creator.avatarUrl!.length > 1
                          ? NetworkImage(widget.story.creator.avatarUrl!)
                          : null,
                      backgroundColor: const Color(0xFF7C3AED),
                      child: widget.story.creator.avatarUrl == null ||
                              widget.story.creator.avatarUrl!.length <= 1
                          ? Text(
                              widget.story.creator.name.isNotEmpty
                                  ? widget.story.creator.name[0].toUpperCase()
                                  : '?',
                              style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                            )
                          : null,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.story.creator.name,
                            style: GoogleFonts.outfit(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            widget.story.creator.handle,
                            style: GoogleFonts.outfit(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: AppColors.textPrimary),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Home Highlight Picker Sheet ───────────────────────────────────────────────
class _HomeHighlightPickerSheet extends StatefulWidget {
  final StoryModel story;
  final List<HighlightModel> highlights;
  const _HomeHighlightPickerSheet({required this.story, required this.highlights});

  @override
  State<_HomeHighlightPickerSheet> createState() => _HomeHighlightPickerSheetState();
}

class _HomeHighlightPickerSheetState extends State<_HomeHighlightPickerSheet> {
  bool _loading = false;
  final _titleCtrl = TextEditingController();

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _addToHighlight(HighlightModel h) async {
    setState(() => _loading = true);
    await ApiService().addStoryToHighlight(h.id, widget.story.id);
    setState(() => _loading = false);
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Added to "${h.title}" ✨', style: GoogleFonts.outfit(color: Colors.white)),
        backgroundColor: const Color(0xFF7C3AED),
        duration: const Duration(seconds: 2),
      ));
    }
  }

  Future<void> _createAndAdd() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    setState(() => _loading = true);
    final newHighlight = await ApiService().createHighlight(title, coverUrl: widget.story.mediaUrl);
    if (newHighlight != null) {
      await ApiService().addStoryToHighlight(newHighlight.id, widget.story.id);
    }
    setState(() => _loading = false);
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Highlight "$title" created ✨', style: GoogleFonts.outfit(color: Colors.white)),
        backgroundColor: const Color(0xFF059669),
        duration: const Duration(seconds: 2),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20, right: 20, top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 28,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle bar
          Center(
            child: Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Text('Add to Highlight', style: GoogleFonts.outfit(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          if (widget.highlights.isNotEmpty) ...[
            Text('Choose existing', style: GoogleFonts.outfit(color: Colors.white54, fontSize: 13)),
            const SizedBox(height: 10),
            SizedBox(
              height: 90,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: widget.highlights.length,
                itemBuilder: (_, i) {
                  final h = widget.highlights[i];
                  return GestureDetector(
                    onTap: _loading ? null : () => _addToHighlight(h),
                    child: Container(
                      width: 70,
                      margin: const EdgeInsets.only(right: 12),
                      child: Column(
                        children: [
                          Container(
                            width: 60, height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFF7C3AED), width: 2),
                              color: const Color(0xFF1E1E3A),
                            ),
                            child: ClipOval(
                              child: h.coverUrl != null
                                  ? Image.network(h.coverUrl!, fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(Icons.star, color: Colors.white54))
                                  : const Icon(Icons.star, color: Color(0xFF7C3AED)),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(h.title,
                              style: GoogleFonts.outfit(color: Colors.white70, fontSize: 11),
                              overflow: TextOverflow.ellipsis, maxLines: 1, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
          Text('Create new', style: GoogleFonts.outfit(color: Colors.white54, fontSize: 13)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _titleCtrl,
                  style: GoogleFonts.outfit(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Highlight name...',
                    hintStyle: GoogleFonts.outfit(color: Colors.white38),
                    filled: true,
                    fillColor: const Color(0xFF252545),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _loading
                  ? const SizedBox(width: 46, height: 46, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF7C3AED)))
                  : ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                      onPressed: _createAndAdd,
                      child: Text('Create', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600)),
                    ),
            ],
          ),
        ],
      ),
    );
  }
}

