
/// Mock data models - will be replaced with API responses

class UserModel {
  final String id;
  final String name;
  final String handle;
  final String? avatarUrl;
  final String? coverUrl;
  final String bio;
  final String quote;
  final String location;
  final List<String> interests;
  final List<String> tags;
  final int followers;
  final int following;
  final int posts;
  final bool isOnline;
  final bool isVerified;
  final bool isFollowing;
  final double activityLevel;
  final String activityLabel;
  final String? gender;
  final int? nakshatra;
  final int? pada;
  final bool matchLifePartner;
  final bool matchBusinessPartner;
  final bool matchFriend;

  const UserModel({
    required this.id,
    required this.name,
    required this.handle,
    this.avatarUrl,
    this.coverUrl,
    required this.bio,
    required this.quote,
    required this.location,
    required this.interests,
    required this.tags,
    required this.followers,
    required this.following,
    required this.posts,
    this.isOnline = false,
    this.isVerified = false,
    this.isFollowing = false,
    this.activityLevel = 0.8,
    this.activityLabel = 'High',
    this.gender,
    this.nakshatra,
    this.pada,
    this.matchLifePartner = true,
    this.matchBusinessPartner = true,
    this.matchFriend = true,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
        id: json['id'] ?? json['user_id'] ?? '',
        name: json['name'] ?? json['display_name'] ?? '',
        handle: json['handle'] ?? '@${(json['display_name'] ?? json['name'] ?? '').toString().toLowerCase().replaceAll(' ', '')}',
        avatarUrl: json['avatarUrl'] ?? json['avatar_url'],
        coverUrl: json['coverUrl'] ?? json['cover_url'],
        bio: json['bio'] ?? '',
        quote: json['quote'] ?? json['interests'] ?? '',
        location: json['location'] ?? '',
        interests: List<String>.from(json['interests_list'] ?? (json['interests'] is List ? json['interests'] : (json['interests'] is String && (json['interests'] as String).isNotEmpty ? (json['interests'] as String).split(',').map((e) => e.trim()).toList() : []))),
        tags: List<String>.from(json['tags'] ?? []),
        followers: json['followers'] ?? json['followers_count'] ?? 0,
        following: json['following'] ?? json['following_count'] ?? 0,
        posts: json['posts'] ?? json['posts_count'] ?? 0,
        isOnline: json['isOnline'] ?? false,
        isVerified: json['isVerified'] ?? false,
        isFollowing: json['isFollowing'] ?? json['is_following'] ?? false,
        activityLevel: (json['activityLevel'] ?? 0.8).toDouble(),
        activityLabel: json['activityLabel'] ?? 'Medium',
        gender: json['gender'],
        nakshatra: json['nakshatra'],
        pada: json['pada'],
        matchLifePartner: json['match_life_partner'] ?? true,
        matchBusinessPartner: json['match_business_partner'] ?? true,
        matchFriend: json['match_friend'] ?? true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'handle': handle,
        'avatarUrl': avatarUrl,
        'coverUrl': coverUrl,
        'bio': bio,
        'quote': quote,
        'location': location,
        'interests': interests,
        'tags': tags,
        'followers': followers,
        'following': following,
        'posts': posts,
        'isOnline': isOnline,
        'isVerified': isVerified,
        'isFollowing': isFollowing,
        'activityLevel': activityLevel,
        'activityLabel': activityLabel,
        'gender': gender,
        'nakshatra': nakshatra,
        'pada': pada,
        'match_life_partner': matchLifePartner,
        'match_business_partner': matchBusinessPartner,
        'match_friend': matchFriend,
      };
}

class MatchResult {
  final UserModel user;
  final double compatibilityScore;
  final List<String> commonInterests;
  final String matchReason;

  const MatchResult({
    required this.user,
    required this.compatibilityScore,
    required this.commonInterests,
    required this.matchReason,
  });

  factory MatchResult.fromJson(Map<String, dynamic> json) => MatchResult(
        user: UserModel.fromJson(json),
        compatibilityScore: (json['compatibility_score'] ?? json['compatibilityScore'] ?? 0.0).toDouble(),
        commonInterests: List<String>.from(json['commonInterests'] ?? []),
        matchReason: json['matchReason'] ?? 'Compatible matching values',
      );
}

class CompatibilityMetric {
  final String name;
  final double score;
  final double maxScore;
  final String goal;

  const CompatibilityMetric({
    required this.name,
    required this.score,
    required this.maxScore,
    required this.goal,
  });

  factory CompatibilityMetric.fromJson(Map<String, dynamic> json) => CompatibilityMetric(
        name: json['name'] ?? '',
        score: (json['score'] ?? 0.0).toDouble(),
        maxScore: (json['max_score'] ?? 0.0).toDouble(),
        goal: json['goal'] ?? '',
      );
}

class CompatibilityBreakdown {
  final double score;
  final double totalPoints;
  final double maxPoints;
  final List<CompatibilityMetric> breakdown;

  const CompatibilityBreakdown({
    required this.score,
    required this.totalPoints,
    required this.maxPoints,
    required this.breakdown,
  });

  factory CompatibilityBreakdown.fromJson(Map<String, dynamic> json) => CompatibilityBreakdown(
        score: (json['score'] ?? 0.0).toDouble(),
        totalPoints: (json['total_points'] ?? 0.0).toDouble(),
        maxPoints: (json['max_points'] ?? 0.0).toDouble(),
        breakdown: (json['breakdown'] as List<dynamic>? ?? [])
            .map((e) => CompatibilityMetric.fromJson(e))
            .toList(),
      );
}

class MessageModel {
  final String id;
  final String senderId;
  final String receiverId;
  final String senderName;
  final String? senderAvatar;
  final String content;
  final MessageType type;
  final DateTime timestamp;
  final bool isRead;
  final String? mediaUrl;
  final String reactions;

  const MessageModel({
    required this.id,
    required this.senderId,
    this.receiverId = '',
    required this.senderName,
    this.senderAvatar,
    required this.content,
    required this.type,
    required this.timestamp,
    this.isRead = false,
    this.mediaUrl,
    this.reactions = '[]',
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) => MessageModel(
        id: json['id']?.toString() ?? '',
        senderId: json['senderId']?.toString() ?? json['sender_id']?.toString() ?? '',
        receiverId: json['receiverId']?.toString() ?? json['receiver_id']?.toString() ?? '',
        senderName: json['senderName'] ?? '',
        senderAvatar: json['senderAvatar'],
        content: json['content'] ?? '',
        type: MessageType.values.firstWhere(
          (e) => e.name == json['type'],
          orElse: () => MessageType.text,
        ),
        timestamp: DateTime.tryParse(json['timestamp'] ?? json['created_at'] ?? '') ?? DateTime.now(),
        isRead: json['isRead'] == true || json['is_read'] == true,
        mediaUrl: json['mediaUrl'] ?? json['media_url'],
        reactions: json['reactions']?.toString() ?? '[]',
      );
}

enum MessageType { text, image, video, audio, system }

/// Represents a user-created group for group chat and group calls.
class GroupModel {
  final String id;
  final String name;
  final String? avatarUrl;
  final String adminId;
  final List<String> memberIds;
  final String? lastMessage;
  final DateTime? lastMessageTime;
  final int unreadCount;

  const GroupModel({
    required this.id,
    required this.name,
    this.avatarUrl,
    required this.adminId,
    this.memberIds = const [],
    this.lastMessage,
    this.lastMessageTime,
    this.unreadCount = 0,
  });

  factory GroupModel.fromJson(Map<String, dynamic> json) => GroupModel(
        id: json['id']?.toString() ?? '',
        name: json['name'] ?? 'Group',
        avatarUrl: json['avatar_url'] ?? json['avatarUrl'],
        adminId: json['admin_id']?.toString() ?? json['adminId']?.toString() ?? '',
        memberIds: List<String>.from(
          (json['member_ids'] ?? json['memberIds'] ?? []).map((e) => e.toString()),
        ),
        lastMessage: json['last_message'],
        lastMessageTime: json['last_message_time'] != null
            ? DateTime.tryParse(json['last_message_time'].toString())
            : null,
        unreadCount: json['unread_count'] ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'avatarUrl': avatarUrl,
        'adminId': adminId,
        'memberIds': memberIds,
        'lastMessage': lastMessage,
        'unreadCount': unreadCount,
      };
}

class ChatRoom {
  final String id;
  final String name;
  final String? avatarUrl;
  final MessageModel? lastMessage;
  final int unreadCount;
  final bool isGroup;
  final bool isOnline;
  final List<UserModel> participants;

  const ChatRoom({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.lastMessage,
    this.unreadCount = 0,
    this.isGroup = false,
    this.isOnline = false,
    this.participants = const [],
  });

  factory ChatRoom.fromJson(Map<String, dynamic> json) => ChatRoom(
        id: json['id'] ?? '',
        name: json['name'] ?? '',
        avatarUrl: json['avatarUrl'],
        unreadCount: json['unreadCount'] ?? 0,
        isGroup: json['isGroup'] ?? false,
        isOnline: json['isOnline'] ?? false,
        participants: (json['participants'] as List<dynamic>? ?? [])
            .map((e) => UserModel.fromJson(e))
            .toList(),
      );
}

class CommunityModel {
  final String id;
  final String name;
  final String description;
  final String? iconUrl;
  final String category;
  final int memberCount;
  final int postCount;
  final bool isJoined;
  final String color;
  final String ownerId;
  final bool isPrivate;
  final String? inviteCode;

  const CommunityModel({
    required this.id,
    required this.name,
    required this.description,
    this.iconUrl,
    required this.category,
    required this.memberCount,
    required this.postCount,
    this.isJoined = false,
    this.color = '0xFF1E1E1E',
    this.ownerId = '',
    this.isPrivate = false,
    this.inviteCode,
  });

  factory CommunityModel.fromJson(Map<String, dynamic> json) => CommunityModel(
        id: json['id'] ?? '',
        name: json['name'] ?? '',
        description: json['description'] ?? '',
        iconUrl: json['iconUrl'] ?? json['avatar_url'],
        category: json['category'] ?? 'Group',
        memberCount: json['memberCount'] ?? json['member_count'] ?? 0,
        postCount: json['postCount'] ?? 0,
        isJoined: json['isJoined'] ?? json['is_joined'] ?? false,
        color: json['color'] ?? '0xFF1E1E1E',
        ownerId: json['ownerId'] ?? json['owner_id'] ?? '',
        isPrivate: json['is_private'] ?? false,
        inviteCode: json['invite_code'],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'avatar_url': iconUrl,
        'category': category,
        'member_count': memberCount,
        'postCount': postCount,
        'is_joined': isJoined,
        'color': color,
        'owner_id': ownerId,
        'is_private': isPrivate,
        'invite_code': inviteCode,
      };
}

// ─────────────────────────────────────────────
//  MOCK DATA  (replace with real API calls later)
// ─────────────────────────────────────────────

class MockData {
  static final List<UserModel> users = [
    const UserModel(
      id: '1',
      name: 'Priya Sharma',
      handle: '@priyasharma',
      bio: 'Designer → Product Thinker\nI love clean lines and clear ideas\nMumbai → Delhi',
      quote: '"I create. I think. I develop."',
      location: 'Mumbai, India',
      interests: ['Design', 'Photography', 'Travel'],
      tags: ['#Minimalism', '#DesignThinking', '#Photography'],
      followers: 12400,
      following: 287,
      posts: 47,
      isOnline: true,
      activityLabel: 'High',
      activityLevel: 0.9,
    ),
    const UserModel(
      id: '2',
      name: 'Arjun Mehta',
      handle: '@arjunmehta',
      bio: 'Software Engineer | Open Source\nBuilding the future one commit at a time\nBangalore',
      quote: '"Code is poetry. Build it beautifully."',
      location: 'Bangalore, India',
      interests: ['Coding', 'AI', 'Gaming'],
      tags: ['#OpenSource', '#AI', '#Flutter'],
      followers: 8900,
      following: 412,
      posts: 134,
      isOnline: false,
      activityLabel: 'Medium',
      activityLevel: 0.6,
    ),
    const UserModel(
      id: '3',
      name: 'Zara Khan',
      handle: '@zarakhan',
      bio: 'Fashion Influencer | Content Creator\nStyle is a way to say who you are\nDelhi → Paris',
      quote: '"Fashion is the armor to survive everyday life."',
      location: 'Delhi, India',
      interests: ['Fashion', 'Art', 'Travel'],
      tags: ['#Fashion', '#Lifestyle', '#Travel'],
      followers: 31700,
      following: 895,
      posts: 289,
      isOnline: true,
      activityLabel: 'Very High',
      activityLevel: 0.95,
    ),
    const UserModel(
      id: '4',
      name: 'Rohan Verma',
      handle: '@rohanverma',
      bio: 'Music Producer | Beat Maker\nSound is my canvas\nChennai',
      quote: '"Music gives color to the air of the moment."',
      location: 'Chennai, India',
      interests: ['Music', 'Art', 'Technology'],
      tags: ['#Music', '#Producer', '#Beats'],
      followers: 5600,
      following: 234,
      posts: 67,
      isOnline: true,
      activityLabel: 'High',
      activityLevel: 0.8,
    ),
    const UserModel(
      id: '5',
      name: 'Ananya Patel',
      handle: '@ananyapatel',
      bio: 'Fitness Coach | Nutritionist\nYour body is your temple\nAhmedabad',
      quote: '"Sweat now, shine later."',
      location: 'Ahmedabad, India',
      interests: ['Fitness', 'Health', 'Cooking'],
      tags: ['#Fitness', '#Health', '#Wellness'],
      followers: 21000,
      following: 567,
      posts: 198,
      isOnline: false,
      activityLabel: 'High',
      activityLevel: 0.85,
    ),
    const UserModel(
      id: '6',
      name: 'Dev Kapoor',
      handle: '@devkapoor',
      bio: 'Entrepreneur | Startup Founder\nBuilding something that matters\nHyderabad',
      quote: '"Risk more than others think is safe."',
      location: 'Hyderabad, India',
      interests: ['Business', 'Tech', 'Travel'],
      tags: ['#Startup', '#Entrepreneur', '#Innovation'],
      followers: 15300,
      following: 178,
      posts: 92,
      isOnline: true,
      activityLabel: 'Medium',
      activityLevel: 0.65,
    ),
  ];

  static List<MatchResult> get matchResults => [
        MatchResult(
          user: users[0],
          compatibilityScore: 94.5,
          commonInterests: ['Design', 'Photography', 'Travel'],
          matchReason: 'You share similar creative interests and communication style',
        ),
        MatchResult(
          user: users[2],
          compatibilityScore: 87.2,
          commonInterests: ['Art', 'Travel'],
          matchReason: 'Your lifestyle and activity patterns align perfectly',
        ),
        MatchResult(
          user: users[3],
          compatibilityScore: 78.8,
          commonInterests: ['Music', 'Art'],
          matchReason: 'Strong compatibility in creative expression',
        ),
        MatchResult(
          user: users[4],
          compatibilityScore: 72.1,
          commonInterests: ['Health', 'Travel'],
          matchReason: 'Similar wellness goals and lifestyle choices',
        ),
        MatchResult(
          user: users[1],
          compatibilityScore: 65.3,
          commonInterests: ['Technology'],
          matchReason: 'Shared interest in technology and innovation',
        ),
        MatchResult(
          user: users[5],
          compatibilityScore: 58.7,
          commonInterests: ['Travel'],
          matchReason: 'Compatible ambition levels and goals',
        ),
      ];

  static List<ChatRoom> get chatRooms => [
        ChatRoom(
          id: 'c1',
          name: 'Priya Sharma',
          unreadCount: 3,
          isOnline: true,
          participants: [users[0]],
          lastMessage: MessageModel(
            id: 'm1',
            senderId: '1',
            senderName: 'Priya',
            content: 'Hey! Your match score was amazing 🔥',
            type: MessageType.text,
            timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
          ),
        ),
        ChatRoom(
          id: 'c2',
          name: 'Zara Khan',
          unreadCount: 1,
          isOnline: true,
          participants: [users[2]],
          lastMessage: MessageModel(
            id: 'm2',
            senderId: '3',
            senderName: 'Zara',
            content: 'That photo is absolutely stunning! 📸',
            type: MessageType.text,
            timestamp: DateTime.now().subtract(const Duration(minutes: 12)),
          ),
        ),
        ChatRoom(
          id: 'c3',
          name: 'Design Creators',
          unreadCount: 12,
          isGroup: true,
          participants: [users[0], users[1], users[2]],
          lastMessage: MessageModel(
            id: 'm3',
            senderId: '2',
            senderName: 'Arjun',
            content: 'Check out this new UI trend 👀',
            type: MessageType.text,
            timestamp: DateTime.now().subtract(const Duration(minutes: 34)),
          ),
        ),
        ChatRoom(
          id: 'c4',
          name: 'Rohan Verma',
          unreadCount: 0,
          isOnline: false,
          participants: [users[3]],
          lastMessage: MessageModel(
            id: 'm4',
            senderId: 'me',
            senderName: 'Me',
            content: 'Loved the new track! 🎵',
            type: MessageType.text,
            timestamp: DateTime.now().subtract(const Duration(hours: 2)),
          ),
        ),
        ChatRoom(
          id: 'c5',
          name: 'Ananya Patel',
          unreadCount: 0,
          isOnline: false,
          participants: [users[4]],
          lastMessage: MessageModel(
            id: 'm5',
            senderId: '5',
            senderName: 'Ananya',
            content: 'The workout plan is ready for you 💪',
            type: MessageType.text,
            timestamp: DateTime.now().subtract(const Duration(hours: 5)),
          ),
        ),
      ];

  static List<MessageModel> get chatMessages => [
        MessageModel(
          id: 'msg1',
          senderId: '1',
          senderName: 'Priya',
          content: 'Hey! I saw we matched at 94.5% 🔥',
          type: MessageType.text,
          timestamp: DateTime.now().subtract(const Duration(minutes: 30)),
        ),
        MessageModel(
          id: 'msg2',
          senderId: 'me',
          senderName: 'Me',
          content: 'Yes! I was surprised too. We have so much in common!',
          type: MessageType.text,
          timestamp: DateTime.now().subtract(const Duration(minutes: 28)),
        ),
        MessageModel(
          id: 'msg3',
          senderId: '1',
          senderName: 'Priya',
          content: 'I checked your portfolio, your design work is incredible! ✨',
          type: MessageType.text,
          timestamp: DateTime.now().subtract(const Duration(minutes: 25)),
        ),
        MessageModel(
          id: 'msg4',
          senderId: 'me',
          senderName: 'Me',
          content: 'Thank you so much! I love your photography too, especially the Mumbai series',
          type: MessageType.text,
          timestamp: DateTime.now().subtract(const Duration(minutes: 20)),
        ),
        MessageModel(
          id: 'msg5',
          senderId: '1',
          senderName: 'Priya',
          content: 'Would love to collaborate sometime! Maybe a design + photo project?',
          type: MessageType.text,
          timestamp: DateTime.now().subtract(const Duration(minutes: 15)),
        ),
        MessageModel(
          id: 'msg6',
          senderId: 'me',
          senderName: 'Me',
          content: 'That sounds amazing! I\'m in 🎨',
          type: MessageType.text,
          timestamp: DateTime.now().subtract(const Duration(minutes: 10)),
        ),
        MessageModel(
          id: 'msg7',
          senderId: '1',
          senderName: 'Priya',
          content: 'Perfect! Let\'s plan it. Are you free this weekend?',
          type: MessageType.text,
          timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
        ),
      ];

  static List<CommunityModel> get communities => [
        const CommunityModel(
          id: 'com1',
          name: 'Design Hub',
          description: 'UI/UX designers sharing ideas',
          category: 'Design',
          memberCount: 12400,
          postCount: 3200,
          color: '#7C3AED',
        ),
        const CommunityModel(
          id: 'com2',
          name: 'Tech Minds',
          description: 'Developers building the future',
          category: 'Technology',
          memberCount: 28900,
          postCount: 15600,
          isJoined: true,
          color: '#3B82F6',
        ),
        const CommunityModel(
          id: 'com3',
          name: 'Art Studio',
          description: 'Artists from all disciplines',
          category: 'Art',
          memberCount: 8700,
          postCount: 4300,
          color: '#EF4444',
        ),
        const CommunityModel(
          id: 'com4',
          name: 'Fitness Warriors',
          description: 'Healthy lifestyle community',
          category: 'Health',
          memberCount: 19200,
          postCount: 8900,
          color: '#22C55E',
        ),
        const CommunityModel(
          id: 'com5',
          name: 'Music Lounge',
          description: 'Musicians and music lovers',
          category: 'Music',
          memberCount: 6300,
          postCount: 2100,
          isJoined: true,
          color: '#F59E0B',
        ),
        const CommunityModel(
          id: 'com6',
          name: 'Wanderlust',
          description: 'Travel stories and tips',
          category: 'Travel',
          memberCount: 31000,
          postCount: 21000,
          color: '#06B6D4',
        ),
      ];
}

class ReelModel {
  final String id;
  final String videoUrl;
  final String thumbnailUrl;
  final String caption;
  final int likesCount;
  final bool isLiked;
  final UserModel creator;

  const ReelModel({
    required this.id,
    required this.videoUrl,
    required this.thumbnailUrl,
    required this.caption,
    required this.likesCount,
    this.isLiked = false,
    required this.creator,
  });

  factory ReelModel.fromJson(Map<String, dynamic> json) => ReelModel(
        id: json['id'] ?? '',
        videoUrl: json['video_url'] ?? json['videoUrl'] ?? '',
        thumbnailUrl: json['thumbnail_url'] ?? json['thumbnailUrl'] ?? '',
        caption: json['caption'] ?? '',
        likesCount: json['likes_count'] ?? json['likesCount'] ?? 0,
        isLiked: json['is_liked'] ?? json['isLiked'] ?? false,
        creator: UserModel.fromJson(json['creator'] ?? {}),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'video_url': videoUrl,
        'thumbnail_url': thumbnailUrl,
        'caption': caption,
        'likes_count': likesCount,
        'is_liked': isLiked,
        'creator': creator.toJson(),
      };
}

class StoryModel {
  final String id;
  final String userId;
  final String? mediaUrl;
  final String content;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final UserModel creator;

  const StoryModel({
    required this.id,
    required this.userId,
    this.mediaUrl,
    required this.content,
    required this.createdAt,
    this.expiresAt,
    required this.creator,
  });

  factory StoryModel.fromJson(Map<String, dynamic> json) => StoryModel(
        id: json['id'] ?? '',
        userId: json['user_id'] ?? json['userId'] ?? '',
        mediaUrl: json['media_url'] ?? json['mediaUrl'],
        content: json['content'] ?? '',
        createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
        expiresAt: json['expires_at'] != null ? DateTime.tryParse(json['expires_at']) : null,
        creator: UserModel.fromJson(json['creator'] ?? {}),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'media_url': mediaUrl,
        'content': content,
        'created_at': createdAt.toIso8601String(),
        'expires_at': expiresAt?.toIso8601String(),
        'creator': creator.toJson(),
      };
}

class PostModel {
  final String id;
  final String userId;
  final String? communityId;
  final String? content;
  final String postType;
  final int likesCount;
  final int commentsCount;
  final int sharesCount;
  final DateTime createdAt;
  final List<String> mediaUrls;
  final Map<String, dynamic>? creator;
  final bool isLiked;

  const PostModel({
    required this.id,
    required this.userId,
    this.communityId,
    this.content,
    required this.postType,
    required this.likesCount,
    required this.commentsCount,
    required this.sharesCount,
    required this.createdAt,
    required this.mediaUrls,
    this.creator,
    this.isLiked = false,
  });

  factory PostModel.fromJson(Map<String, dynamic> json) => PostModel(
        id: json['id']?.toString() ?? '',
        userId: json['user_id']?.toString() ?? json['userId']?.toString() ?? '',
        communityId: json['community_id']?.toString() ?? json['communityId']?.toString(),
        content: json['content']?.toString(),
        postType: json['post_type']?.toString() ?? json['postType']?.toString() ?? 'text',
        likesCount: json['likes_count'] as int? ?? json['likesCount'] as int? ?? 0,
        commentsCount: json['comments_count'] as int? ?? json['commentsCount'] as int? ?? 0,
        sharesCount: json['shares_count'] as int? ?? json['sharesCount'] as int? ?? 0,
        createdAt: DateTime.tryParse(json['created_at'] ?? json['createdAt'] ?? '') ?? DateTime.now(),
        mediaUrls: json['media_urls'] != null
            ? List<String>.from(json['media_urls'])
            : [],
        creator: json['user'] as Map<String, dynamic>?,
        isLiked: json['is_liked'] as bool? ?? false,
      );
}


class HighlightModel {
  final String id;
  final String userId;
  final String title;
  final String? coverUrl;
  final DateTime createdAt;
  final List<StoryModel> stories;

  const HighlightModel({
    required this.id,
    required this.userId,
    required this.title,
    this.coverUrl,
    required this.createdAt,
    required this.stories,
  });

  factory HighlightModel.fromJson(Map<String, dynamic> json) => HighlightModel(
        id: json['id']?.toString() ?? '',
        userId: json['user_id']?.toString() ?? '',
        title: json['title']?.toString() ?? 'Highlight',
        coverUrl: json['cover_url']?.toString(),
        createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
        stories: (json['stories'] as List<dynamic>? ?? [])
            .map((s) => StoryModel.fromJson(s as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'cover_url': coverUrl,
        'created_at': createdAt.toIso8601String(),
        'stories': stories.map((s) => s.toJson()).toList(),
      };
}
