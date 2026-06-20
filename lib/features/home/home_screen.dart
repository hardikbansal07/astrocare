import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/models/models.dart';
import '../../data/services/api_service.dart';
import '../../data/services/websocket_service.dart';
import '../communities/community_detail_screen.dart';
import '../../main.dart';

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

class _HomeScreenState extends State<HomeScreen> {
  // ── State ──────────────────────────────────────────────────────────────────
  int _selectedTabIndex = 0;
  int _selectedNavIndex = 0;

  final List<String> _filterTabs = ['All', 'Personal', 'Groups', 'Unanswered'];

  static const List<_StoryUser> _stories = [
    _StoryUser(
      name: 'Priya',
      ringColor: Color(0xFFB91C1C),
      unread: 3,
      avatarUrl: 'https://picsum.photos/seed/p1/150/150',
    ),
    _StoryUser(
      name: 'Arjun',
      ringColor: Color(0xFF7C3AED),
      unread: 1,
      avatarUrl: 'https://picsum.photos/seed/p3/150/150',
    ),
    _StoryUser(
      name: 'Zara',
      ringColor: Color(0xFFF59E0B),
      unread: 5,
      avatarUrl: 'https://picsum.photos/seed/p5/150/150',
    ),
    _StoryUser(
      name: 'Rohan',
      ringColor: Color(0xFF2563EB),
      unread: 2,
      avatarUrl: 'https://picsum.photos/seed/p7/150/150',
    ),
    _StoryUser(
      name: 'Ananya',
      ringColor: Color(0xFFB91C1C),
      unread: 0,
      avatarUrl: 'https://picsum.photos/seed/p9/150/150',
    ),
    _StoryUser(
      name: 'Dev',
      ringColor: Color(0xFF7C3AED),
      unread: 4,
      avatarUrl: 'https://picsum.photos/seed/p11/150/150',
    ),
  ];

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

  StreamSubscription? _globalCallSubscription;

  @override
  void initState() {
    super.initState();
    _loadCommunities();
    _loadChatRooms();

    // Connect WebSocket globally so this user is online to receive calls/messages
    final currentUserId = ApiService().currentUser?.id ?? '0';
    WebSocketService().connect(currentUserId);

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
              bio: 'Astrological Compatibility Match',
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
        }
      } else if (parsed['call_event'] == null && parsed['content'] != null) {
        // This is a regular chat message event!
        final content = parsed['content']?.toString() ?? '';

        // 1. If currently in the Chat list tab, reload conversations
        if (_selectedNavIndex == 2) {
          _loadChatRooms();
        }

        // 2. If the chat screen for this user is not open, show a SnackBar notification
        if (WebSocketService().activeChatUserId != senderId) {
          AstroCareApp.messengerKey.currentState?.hideCurrentSnackBar();
          AstroCareApp.messengerKey.currentState?.showSnackBar(
            SnackBar(
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('New Message from $senderName', style: GoogleFonts.outfit(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 13)),
                  Text(content, style: GoogleFonts.outfit(color: Colors.white70, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
              backgroundColor: const Color(0xFF141414),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFF2A2A2A), width: 1),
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
                      bio: 'Astrological Compatibility Match',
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
    _globalCallSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadChatRooms() async {
    if (!mounted) return;
    setState(() => _isLoadingChats = true);
    try {
      final rooms = await ApiService().fetchChatRooms();
      final matches = await ApiService().fetchMatches();
      if (mounted) {
        setState(() {
          _chatRooms = rooms;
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

  // ── Typography helper ──────────────────────────────────────────────────────
  TextStyle _outfit(double size, FontWeight weight, Color color) =>
      GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);

  // ══════════════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080808),
      appBar: _buildAppBar(),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            if (_selectedNavIndex == 2) ...[
              _buildFilterTabs(),
              const SizedBox(height: 26),
              _buildChatListSection(),
            ] else ...[
              _buildStoriesSection(),
              const SizedBox(height: 30),
              _buildPeopleSection(),
              const SizedBox(height: 30),
              _buildCommunitiesSection(),
            ],
            const SizedBox(height: 110),
          ],
        ),
      ),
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
      backgroundColor: const Color(0xFF080808),
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 22,
      title: Text(
        title,
        style: _outfit(28, FontWeight.w800, Colors.white),
      ),
      actions: [
        Container(
          margin: const EdgeInsets.only(right: 18),
          decoration: BoxDecoration(
            color: const Color(0xFF141414),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xFF2D2D2D), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.4),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: IconButton(
            icon: const Icon(Icons.search_rounded, color: Colors.white, size: 22),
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
                  selected ? Colors.white : const Color(0xFF6B7280),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Active Now', style: _outfit(17, FontWeight.w700, Colors.white)),
              GestureDetector(
                onTap: () {},
                child: Text('See all', style: _outfit(13, FontWeight.w500, const Color(0xFFB91C1C))),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 108,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _stories.length,
            itemBuilder: (_, i) => _buildStoryItem(_stories[i]),
          ),
        ),
      ],
    );
  }

  Widget _buildStoryItem(_StoryUser user) {
    return SizedBox(
      width: 76,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              // Glowing ring border
              Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      user.ringColor,
                      user.ringColor.withOpacity(0.35),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: user.ringColor.withOpacity(0.45),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(2.8),
                child: Container(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF080808),
                  ),
                  padding: const EdgeInsets.all(2),
                  child: CircleAvatar(
                    backgroundImage: NetworkImage(user.avatarUrl),
                    backgroundColor: const Color(0xFF1E1E1E),
                  ),
                ),
              ),
              // Online green dot
              Positioned(
                bottom: 2,
                right: 2,
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    color: const Color(0xFF22C55E),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF080808), width: 2),
                  ),
                ),
              ),
              // Unread badge
              if (user.unread > 0)
                Positioned(
                  top: -3,
                  right: -3,
                  child: Container(
                    width: 21,
                    height: 21,
                    decoration: BoxDecoration(
                      color: const Color(0xFFB91C1C),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF080808), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFB91C1C).withOpacity(0.55),
                          blurRadius: 7,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${user.unread}',
                      style: _outfit(9, FontWeight.w800, Colors.white),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            user.name,
            style: _outfit(11, FontWeight.w500, const Color(0xFF9CA3AF)),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            textAlign: TextAlign.center,
          ),
        ],
      ),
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
                  Text('People', style: _outfit(17, FontWeight.w700, Colors.white)),
                  const SizedBox(height: 2),
                  Text(
                    'Friends recommendations',
                    style: _outfit(12, FontWeight.w400, const Color(0xFF9CA3AF)),
                  ),
                ],
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {},
                child: Text('See all', style: _outfit(13, FontWeight.w500, const Color(0xFFB91C1C))),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 204,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _people.length,
            itemBuilder: (_, i) => _buildPeopleCard(i),
          ),
        ),
      ],
    );
  }

  Widget _buildPeopleCard(int index) {
    final person = _people[index];
    return Container(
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
            // Background image
            Image.network(
              person.imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: const Color(0xFF1E1E1E),
                child: const Icon(Icons.person_rounded, color: Color(0xFF4B5563), size: 52),
              ),
            ),
            // Dark gradient overlay (bottom heavy)
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, Color(0xEE000000)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.38, 1.0],
                ),
              ),
            ),
            // Slight top vignette for button readability
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.black.withOpacity(0.3), Colors.transparent],
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                ),
              ),
            ),
            // FOLLOW button – top right
            Positioned(
              top: 10,
              right: 10,
              child: GestureDetector(
                onTap: () => setState(() => _people[index].followed = !_people[index].followed),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: person.followed
                        ? const LinearGradient(
                            colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          )
                        : null,
                    color: person.followed ? null : Colors.black.withOpacity(0.55),
                    border: person.followed
                        ? null
                        : Border.all(color: Colors.white.withOpacity(0.75), width: 1),
                  ),
                  child: Text(
                    person.followed ? '✓ Following' : 'FOLLOW',
                    style: _outfit(9, FontWeight.w700, Colors.white),
                  ),
                ),
              ),
            ),
            // Name – bottom left
            Positioned(
              bottom: 12,
              left: 12,
              right: 12,
              child: Text(
                person.name,
                style: _outfit(15, FontWeight.w700, Colors.white),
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
  // SECTION 4 – CHAT LIST
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildChatListSection() {
    if (_isLoadingChats) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_chatRooms.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Active Chats', style: _outfit(17, FontWeight.w700, Colors.white)),
                Text('${_chatRooms.length} active', style: _outfit(13, FontWeight.w500, const Color(0xFFB91C1C))),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ..._chatRooms.map((room) => _buildActiveChatItem(room)),
          const SizedBox(height: 24),
        ],

        // Show suggestions/matches to start new chats
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            _chatRooms.isEmpty ? 'Start a New Chat' : 'Suggested Matches',
            style: _outfit(17, FontWeight.w700, Colors.white),
          ),
        ),
        const SizedBox(height: 12),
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
        if (otherUser != null) {
          Navigator.pushNamed(context, '/chat', arguments: otherUser);
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: const Color(0xFF141414),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF2A2A2A), width: 1),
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
                      style: _outfit(18, FontWeight.w800, Colors.white),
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
                        border: Border.all(color: const Color(0xFF080808), width: 2.5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 16),
            // Name + last message
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    room.name,
                    style: _outfit(16, FontWeight.w700, Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    lastMsgText,
                    style: _outfit(13, FontWeight.w400, const Color(0xFF9CA3AF)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Time + unread count
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  timeStr,
                  style: _outfit(11, FontWeight.w400, const Color(0xFF6B7280)),
                ),
                if (room.unreadCount > 0) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: const BoxDecoration(
                      color: Color(0xFFB91C1C),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      room.unreadCount.toString(),
                      style: _outfit(10, FontWeight.w700, Colors.white),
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
          color: const Color(0xFF141414),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF2A2A2A), width: 1),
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
                  style: _outfit(18, FontWeight.w800, Colors.white),
                ),
              ),
            ),
            const SizedBox(width: 16),
            // Name + compatibility
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        match.user.name,
                        style: _outfit(16, FontWeight.w700, Colors.white),
                      ),
                      const SizedBox(width: 8),
                      // Score Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7C3AED).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFF7C3AED).withOpacity(0.3), width: 0.8),
                        ),
                        child: Text(
                          '${match.compatibilityScore.toStringAsFixed(1)}%',
                          style: _outfit(10, FontWeight.w700, const Color(0xFFC084FC)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    match.user.bio.isNotEmpty ? match.user.bio : 'Tap to start chatting',
                    style: _outfit(13, FontWeight.w400, const Color(0xFF9CA3AF)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Start Chat button icon
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1E1E1E),
                border: Border.all(color: const Color(0xFF2D2D2D), width: 0.8),
              ),
              child: const Icon(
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

  Widget _buildCommunitiesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Communities', style: _outfit(24, FontWeight.w800, Colors.white)),
              const SizedBox(height: 2),
              Text(
                'Popular chat rooms',
                style: _outfit(14, FontWeight.w400, const Color(0xFF9CA3AF)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 180,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: _communities.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) return _buildCreateCommunityButton(context);
              return _buildCommunityItem(_communities[i - 1]);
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
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFF333333), width: 2),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.add, color: Colors.white, size: 48),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Create New',
                style: _outfit(15, FontWeight.w500, Colors.white),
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
                color: const Color(0xFF1E1E1E),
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
                        decoration: const BoxDecoration(
                          color: Color(0xFF141414),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(community.icon, color: Colors.white, size: 24),
                      ),
                      CircleAvatar(
                        radius: 27,
                        backgroundImage: NetworkImage(community.images[0]),
                        backgroundColor: const Color(0xFF2A2A2A),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CircleAvatar(
                        radius: 27,
                        backgroundImage: NetworkImage(community.images[1]),
                        backgroundColor: const Color(0xFF2A2A2A),
                      ),
                      CircleAvatar(
                        radius: 27,
                        backgroundImage: NetworkImage(community.images[2]),
                        backgroundColor: const Color(0xFF2A2A2A),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                community.name,
                style: _outfit(15, FontWeight.w500, Colors.white),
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

    return Container(
      height: 76,
      decoration: const BoxDecoration(
        color: Color(0xFF141414),
        border: Border(
          top: BorderSide(color: Color(0xFF2A2A2A), width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF000000),
            blurRadius: 24,
            offset: Offset(0, -6),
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
              if (i == 1) {
                Navigator.pushNamed(context, '/discover');
              } else if (i == 3) {
                Navigator.pushNamed(context, '/profile');
              } else {
                setState(() => _selectedNavIndex = i);
                if (i == 2) {
                  _loadChatRooms();
                }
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
                          ? const LinearGradient(
                              colors: [Color(0x287C3AED), Color(0x28F59E0B)],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            )
                          : null,
                    ),
                    child: Icon(
                      navItems[i]['icon'] as IconData,
                      color: selected ? Colors.white : const Color(0xFF4B5563),
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 3),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: selected ? 22 : 0,
                    height: 3,
                    decoration: selected
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            gradient: const LinearGradient(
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
