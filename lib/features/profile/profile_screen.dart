import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/utils/webcam_helper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_provider.dart';
import '../../data/models/models.dart';
import '../../data/services/api_service.dart';
import '../communities/community_detail_screen.dart';
import '../home/story_viewer_screen.dart';
import '../auth/profile_setup_screen.dart';

// ─────────────────────────────────────────────────────────────
//  Profile Screen
// ─────────────────────────────────────────────────────────────

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.user,
    this.compatibilityScore,
    this.isOwnProfile = false,
    this.isTab = false,
  });

  final UserModel? user;
  final double? compatibilityScore;
  final bool isOwnProfile;
  final bool isTab;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with TickerProviderStateMixin {
  // ── State ──────────────────────────────────────────────────
  bool _isFollowing = false;
  bool _appBarCollapsed = false;
  late final ScrollController _scrollController;
  late final AnimationController _pulseCtrl;
  late final AnimationController _scoreCtrl;
  late Animation<double> _scoreAnim;

  // ── Data ───────────────────────────────────────────────────
  late UserModel _user;
  late double _score;
  String _matchType = 'life_partner';
  CompatibilityBreakdown? _compatibilityBreakdown;
  bool _loadingBreakdown = false;
  bool _initializedFromArgs = false;
  bool _isOwnProfileState = false;
  bool _loadingOwnProfile = false;
  bool _showCompatibility = false;
  List<PostModel> _posts = [];
  bool _loadingPosts = false;
  int _selectedTab = 0; // 0: All, 1: Posts, 2: Reels
  List<ReelModel> _userReels = [];
  bool _loadingReels = false;
  List<CommunityModel> _userCommunities = [];
  bool _loadingCommunities = false;
  List<HighlightModel> _highlights = [];
  bool _loadingHighlights = false;

  // ── Fixed mock interests / post colours ───────────────────
  static const List<String> _interests = [
    '#Minimalism',
    '#DesignThinking',
    '#Photography',
    '#Art',
    '#Travel',
    '#UX',
    '#Visual',
  ];

  static const List<List<Color>> _postGradients = [
    [Color(0xFF7C3AED), Color(0xFF4C1D95)],
    [Color(0xFFB91C1C), Color(0xFF7F1D1D)],
    [Color(0xFFF59E0B), Color(0xFF92400E)],
    [Color(0xFF3B82F6), Color(0xFF1E3A8A)],
    [Color(0xFF22C55E), Color(0xFF14532D)],
    [Color(0xFFEC4899), Color(0xFF831843)],
    [Color(0xFF06B6D4), Color(0xFF164E63)],
    [Color(0xFF8B5CF6), Color(0xFF4C1D95)],
    [Color(0xFFEF4444), Color(0xFF7F1D1D)],
  ];

  static const List<String> _nakshatrasList = [
    "Ashwini", "Bharani", "Krittika", "Rohini", "Mrigshira", "Ardra", "Punarvasu", "Pushya", "Ashlesha",
    "Magha", "Purva Phalguni", "Uttara Phalguni", "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha", "Jyestha",
    "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana", "Dhanishta", "Satabhisha", "Purva Bhadrapada", "Uttara Bhadrapada", "Revati"
  ];

  String _getAstroText() {
    final nak = _user.nakshatra;
    final pad = _user.pada;
    if (nak != null && nak >= 1 && nak <= 27) {
      final name = _nakshatrasList[nak - 1];
      final padaStr = pad != null ? " (Pada $pad)" : "";
      return "$name$padaStr";
    }
    return "Not Calculated";
  }



  // ── Lifecycle ──────────────────────────────────────────────
  @override
  void initState() {
    super.initState();

    // Pulse animation for online dot
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    // Score count-up animation
    _scoreCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    // Scroll listener to detect SliverAppBar collapse
    _scrollController = ScrollController()
      ..addListener(() {
        final collapsed = _scrollController.offset > 160;
        if (collapsed != _appBarCollapsed) {
          setState(() => _appBarCollapsed = collapsed);
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedFromArgs) {
      final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      bool checkIsOwn = widget.isOwnProfile;

      if (args != null) {
        _user = args['user'] as UserModel;
        _score = (args['compatibilityScore'] as num?)?.toDouble() ?? 94.5;
        _showCompatibility = args.containsKey('compatibilityScore') && args['compatibilityScore'] != null;
        _matchType = args['matchType'] as String? ?? 'life_partner';
        checkIsOwn = args['isOwnProfile'] as bool? ?? false;

        _scoreAnim = Tween<double>(begin: 0, end: _score).animate(
          CurvedAnimation(parent: _scoreCtrl, curve: Curves.easeOutCubic),
        );
        _scoreCtrl.forward();
        _isOwnProfileState = checkIsOwn;
        _isFollowing = _user.isFollowing;
        _initializedFromArgs = true;
        _onUserLoaded();

        if (!_isOwnProfileState && _user.id.isNotEmpty) {
          if (_showCompatibility) {
            _loadCompatibilityBreakdown();
          }
          _loadFreshOtherProfile();
        }
      } else {
        final api = ApiService();
        final currentUser = api.currentUser;
        if (currentUser != null) {
          _user = currentUser;
          _score = 100.0;
          _matchType = 'life_partner';
          checkIsOwn = true;

          _scoreAnim = Tween<double>(begin: 0, end: _score).animate(
            CurvedAnimation(parent: _scoreCtrl, curve: Curves.easeOutCubic),
          );
          _scoreCtrl.forward();
          _isOwnProfileState = checkIsOwn;
          _isFollowing = _user.isFollowing;
          _initializedFromArgs = true;
          _onUserLoaded();
        } else if (api.isAuthenticated) {
          _loadingOwnProfile = true;
          api.fetchUserProfile().then((user) {
            if (mounted) {
              setState(() {
                _loadingOwnProfile = false;
                if (user != null) {
                  _user = user;
                  _score = 100.0;
                  checkIsOwn = true;
                } else {
                  _user = widget.user ?? MockData.users[0];
                  _score = widget.compatibilityScore ?? 94.5;
                  _showCompatibility = widget.compatibilityScore != null;
                  checkIsOwn = widget.isOwnProfile;
                }
                _scoreAnim = Tween<double>(begin: 0, end: _score).animate(
                  CurvedAnimation(parent: _scoreCtrl, curve: Curves.easeOutCubic),
                );
                _scoreCtrl.forward();
                _isOwnProfileState = checkIsOwn;
                _isFollowing = _user.isFollowing;
                _initializedFromArgs = true;
                _onUserLoaded();

                if (!_isOwnProfileState && _user.id.isNotEmpty) {
                  if (_showCompatibility) {
                    _loadCompatibilityBreakdown();
                  }
                  _loadFreshOtherProfile();
                }
              });
            }
          });
        } else {
          _user = widget.user ?? MockData.users[0];
          _score = widget.compatibilityScore ?? 94.5;
          _showCompatibility = widget.compatibilityScore != null;
          _matchType = 'life_partner';

          _scoreAnim = Tween<double>(begin: 0, end: _score).animate(
            CurvedAnimation(parent: _scoreCtrl, curve: Curves.easeOutCubic),
          );
          _scoreCtrl.forward();
          _isOwnProfileState = checkIsOwn;
          _isFollowing = _user.isFollowing;
          _initializedFromArgs = true;
          _onUserLoaded();

          if (!_isOwnProfileState && _user.id.isNotEmpty) {
            if (_showCompatibility) {
              _loadCompatibilityBreakdown();
            }
            _loadFreshOtherProfile();
          }
        }
      }
    }
  }

  void _loadFreshOtherProfile() {
    final username = _user.handle.startsWith('@') ? _user.handle.substring(1) : _user.handle;
    if (username.isEmpty) return;
    ApiService().fetchOtherUserProfile(username).then((freshUser) {
      if (mounted && freshUser != null) {
        setState(() {
          _user = freshUser;
          _isFollowing = freshUser.isFollowing;
          _onUserLoaded();
        });
      }
    });
  }

  void _loadOwnProfileData() {
    setState(() => _loadingOwnProfile = true);
    ApiService().fetchUserProfile().then((user) {
      if (mounted) {
        setState(() {
          _loadingOwnProfile = false;
          if (user != null) {
            _user = user;
          }
          _onUserLoaded();
        });
      }
    });
  }

  Future<void> _loadCompatibilityBreakdown() async {
    setState(() => _loadingBreakdown = true);
    try {
      final result = await ApiService().fetchCompatibility(_user.id, matchType: _matchType);
      if (mounted) {
        setState(() {
          _compatibilityBreakdown = result;
          _loadingBreakdown = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading compatibility breakdown: $e');
      if (mounted) {
        setState(() => _loadingBreakdown = false);
      }
    }
  }

  void _loadPosts() {
    if (_user.id.isEmpty) return;
    setState(() {
      _loadingPosts = true;
      _loadingReels = true;
      _loadingCommunities = true;
    });

    ApiService().fetchUserPosts(_user.id).then((list) {
      if (mounted) {
        setState(() {
          _posts = list;
          _loadingPosts = false;
        });
      }
    }).catchError((e) {
      if (mounted) {
        setState(() => _loadingPosts = false);
      }
    });

    ApiService().fetchReels(userId: _user.id).then((list) {
      if (mounted) {
        setState(() {
          _userReels = list.where((r) => !r.id.startsWith('r') && !r.videoUrl.contains('mixkit.co')).toList();
          _loadingReels = false;
        });
      }
    }).catchError((e) {
      if (mounted) {
        setState(() => _loadingReels = false);
      }
    });

    ApiService().fetchCommunities().then((list) {
      if (mounted) {
        setState(() {
          _userCommunities = list.where((c) => c.isJoined || c.ownerId == ApiService().currentUser?.id).toList();
          _loadingCommunities = false;
        });
      }
    }).catchError((e) {
      if (mounted) {
        setState(() => _loadingCommunities = false);
      }
    });

    ApiService().fetchHighlights(_user.id).then((list) {
      if (mounted) {
        setState(() {
          _highlights = list;
          _loadingHighlights = false;
        });
      }
    }).catchError((e) {
      if (mounted) setState(() => _loadingHighlights = false);
    });
  }

  void _onUserLoaded() {
    _loadPosts();
  }

  void _showPostDetailsDialog(PostModel post) {
    bool isLiked = post.isLiked;
    int likesCount = post.likesCount;
    final isMine = _isOwnProfileState || post.userId == ApiService().currentUser?.id;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141416),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.8,
              maxChildSize: 0.95,
              minChildSize: 0.5,
              builder: (context, scrollController) {
                return SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 5,
                          margin: const EdgeInsets.only(bottom: 15),
                          decoration: BoxDecoration(
                            color: Colors.grey[700],
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _user.name.isNotEmpty ? _user.name[0].toUpperCase() : 'U',
                              style: GoogleFonts.outfit(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _user.name,
                                  style: GoogleFonts.outfit(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  _user.handle,
                                  style: GoogleFonts.outfit(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isMine)
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                              onPressed: () async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    backgroundColor: AppColors.surfaceLight,
                                    title: Text('Delete Post?', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
                                    content: Text('Are you sure you want to delete this post?', style: GoogleFonts.outfit(color: Colors.white70)),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
                                      TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
                                    ],
                                  ),
                                );
                                if (confirm == true) {
                                  final ok = await ApiService().deletePost(post.id);
                                  if (ok) {
                                    Navigator.pop(context);
                                    setState(() {
                                      _posts.removeWhere((p) => p.id == post.id);
                                    });
                                    _showSnackBar('Post deleted successfully');
                                  }
                                }
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (post.mediaUrls.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.network(
                            post.mediaUrls.first,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      if (post.content != null && post.content!.isNotEmpty)
                        Text(
                          post.content!,
                          style: GoogleFonts.outfit(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            height: 1.4,
                          ),
                        ),
                      const SizedBox(height: 16),
                      const Divider(color: Color(0xFF2E2E36)),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              setSheetState(() {
                                isLiked = !isLiked;
                                likesCount += isLiked ? 1 : -1;
                              });
                              ApiService().likePost(post.id);
                            },
                            child: Row(
                              children: [
                                Icon(
                                  isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                  color: isLiked ? const Color(0xFFEF4444) : Colors.grey,
                                  size: 24,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '$likesCount likes',
                                  style: GoogleFonts.outfit(color: isLiked ? const Color(0xFFEF4444) : Colors.grey, fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 24),
                          Row(
                            children: [
                              const Icon(Icons.chat_bubble_outline_rounded, color: Colors.grey, size: 20),
                              const SizedBox(width: 6),
                              Text(
                                '${post.commentsCount} comments',
                                style: GoogleFonts.outfit(color: Colors.grey, fontSize: 13),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _scoreCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ── Helpers ────────────────────────────────────────────────
  String _formatNumber(int n) {
    if (n >= 1000) {
      final k = n / 1000;
      return '${k.toStringAsFixed(k.truncateToDouble() == k ? 0 : 1)}K';
    }
    return n.toString();
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.outfit(color: AppColors.textPrimary)),
        backgroundColor: AppColors.surface,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  //  BUILD
  // ──────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));

    if (_loadingOwnProfile) {
      return Scaffold(
        drawerEnableOpenDragGesture: false,
        endDrawerEnableOpenDragGesture: false,
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
          ),
        ),
      );
    }

    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ① SliverAppBar hero
          _buildSliverAppBar(),

          // ② All remaining content as a single SliverList
          SliverList(
            delegate: SliverChildListDelegate([
              SizedBox(height: 24),

              // Profile header
              _buildProfileHeader(),
              SizedBox(height: 20),

              // Stats row
              _buildStatsRow(),
              SizedBox(height: 20),

              // Compatibility score (only when viewing others from Discover)
              if (!_isOwnProfileState && _showCompatibility) ...[
                _buildCompatibilityCard(),
                SizedBox(height: 20),
                _buildCompatibilityBreakdown(),
                SizedBox(height: 20),
              ],

              // Bio section
              _buildBioSection(),
              SizedBox(height: 20),

              // Interest tags
              _buildInterestTags(),
              SizedBox(height: 24),

              // Action buttons
              _buildActionButtons(),
              SizedBox(height: 28),

              // Communities
              _buildCommunitiesSection(),
              SizedBox(height: 28),

              // Stories
              _buildUserStoriesSection(),
              SizedBox(height: 28),

              // Posts grid
              _buildPostsSection(),
              SizedBox(height: 40),
            ]),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  //  SETTINGS BOTTOM SHEET (Theme switcher)
  // ──────────────────────────────────────────────────────────
  void _showSettingsBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (context) {
        return Consumer<ThemeProvider>(
          builder: (context, themeProvider, _) {
            return Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: AppColors.border, width: 1),
              ),
              padding: const EdgeInsets.only(top: 8, bottom: 24, left: 20, right: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Drag handle
                  Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.textMuted.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  SizedBox(height: 20),
                  Text(
                    'Settings',
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 24),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border, width: 0.5),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            themeProvider.isDarkMode 
                                ? Icons.dark_mode_rounded 
                                : Icons.light_mode_rounded,
                            color: AppColors.accentPurple,
                          ),
                          title: Text(
                            'Theme Mode',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            themeProvider.isDarkMode ? 'Dark Mode Active' : 'Light Mode Active',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: Switch.adaptive(
                            value: themeProvider.isDarkMode,
                            activeThumbColor: AppColors.accentPurple,
                            onChanged: (value) {
                              themeProvider.toggleTheme(value);
                            },
                          ),
                        ),
                        Divider(color: AppColors.border, height: 1),
                        ListTile(
                          onTap: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                backgroundColor: AppColors.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(color: AppColors.border, width: 0.5),
                                ),
                                title: Text(
                                  'Logout',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                content: Text(
                                  'Are you sure you want to log out of your account?',
                                  style: GoogleFonts.outfit(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context, false),
                                    child: Text(
                                      'Cancel',
                                      style: GoogleFonts.outfit(
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(context, true),
                                    child: Text(
                                      'Logout',
                                      style: GoogleFonts.outfit(
                                        color: AppColors.accentRed,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );

                            if (confirm == true && context.mounted) {
                              await ApiService().logout();
                              if (context.mounted) {
                                Navigator.pushNamedAndRemoveUntil(
                                  context,
                                  '/login',
                                  (route) => false,
                                );
                              }
                            }
                          },
                          leading: Icon(
                            Icons.logout_rounded,
                            color: AppColors.accentRed,
                          ),
                          title: Text(
                            'Logout',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w600,
                              color: AppColors.accentRed,
                            ),
                          ),
                          subtitle: Text(
                            'Sign out of your account safely',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 20),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ──────────────────────────────────────────────────────────
  //  ① SLIVER APP BAR
  // ──────────────────────────────────────────────────────────
  SliverAppBar _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 230,
      pinned: true,
      stretch: true,
      backgroundColor:
          _appBarCollapsed ? AppColors.background : Colors.transparent,
      elevation: 0,
      automaticallyImplyLeading: false,
      leading: widget.isTab
          ? null
          : _buildAppBarIcon(
              onTap: () => Navigator.maybePop(context),
              icon: Icons.arrow_back_ios_new_rounded,
            ),
      actions: [
        if (_isOwnProfileState)
          _buildAppBarIcon(
            onTap: () => _showSettingsBottomSheet(context),
            icon: Icons.settings_rounded,
          ),
        _buildAppBarIcon(
          onTap: () => _showSnackBar('Share profile link copied! 🔗'),
          icon: Icons.ios_share_rounded,
        ),
        SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: [StretchMode.zoomBackground, StretchMode.fadeTitle],
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Base gradient texture
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: Theme.of(context).brightness == Brightness.dark
                      ? [
                          AppColors.cardBg,
                          const Color(0xFF0F0A1A),
                          const Color(0xFF0A0A0A),
                        ]
                      : [
                          const Color(0xFFFFFFFF),
                          const Color(0xFFF9FAFB),
                          const Color(0xFFF3F4F6),
                        ],
                  stops: [0.0, 0.5, 1.0],
                ),
              ),
            ),

            // Decorative geometric blobs
            Positioned(
              top: -40,
              right: -40,
              child: _buildBlob(180, const Color(0xFF7C3AED), 0.18),
            ),
            Positioned(
              top: 60,
              left: -30,
              child: _buildBlob(120, const Color(0xFFB91C1C), 0.15),
            ),
            Positioned(
              bottom: 60,
              right: 40,
              child: _buildBlob(100, const Color(0xFFF59E0B), 0.12),
            ),

            // Mesh / grid texture overlay
            CustomPaint(
              painter: _GridPainter(),
            ),

            // Avatar placeholder (large, centre)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: 30),
                  _buildHeroAvatar(),
                ],
              ),
            ),

            // Online indicator top-right
            if (_user.isOnline)
              Positioned(
                top: MediaQuery.of(context).padding.top + 52,
                right: 16,
                child: _buildOnlineIndicator(),
              ),

            // Bottom gradient fade to background
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                height: 110,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, AppColors.background],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBarIcon({
    required VoidCallback onTap,
    required IconData icon,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.all(8),
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: isDark ? Colors.black.withAlpha(120) : AppColors.surfaceLight.withOpacity(0.8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border.withAlpha(isDark ? 80 : 30)),
        ),
        child: Icon(icon, color: AppColors.textPrimary, size: 18),
      ),
    );
  }

  Widget _buildBlob(double size, Color color, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withAlpha((opacity * 255).round()),
      ),
    );
  }

  Widget _buildHeroAvatar() {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        // Glow ring
        Container(
          width: 116,
          height: 116,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7C3AED).withAlpha(100),
                blurRadius: 28,
                spreadRadius: 4,
              ),
            ],
          ),
        ),
        // White border ring
        Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.cardBg,
          ),
        ),
        // Inner avatar
        Container(
          width: 106,
          height: 106,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2D1F6B), Color(0xFF4C1D95)],
            ),
          ),
          child: _user.avatarUrl != null && _user.avatarUrl!.startsWith('data:image/')
              ? ClipOval(
                  child: Image.memory(
                    base64Decode(_user.avatarUrl!.split(',')[1]),
                    width: 106,
                    height: 106,
                    fit: BoxFit.cover,
                  ),
                )
              : (_user.avatarUrl != null && _user.avatarUrl!.startsWith('http')
                  ? ClipOval(
                      child: Image.network(
                        _user.avatarUrl!,
                        width: 106,
                        height: 106,
                        fit: BoxFit.cover,
                      ),
                    )
                  : Center(
                      child: Text(
                        _user.name.isNotEmpty
                            ? _user.name.split(' ').map((w) => w[0]).take(2).join()
                            : 'PS',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2,
                        ),
                      ),
                    )),
        ),
        // Camera upload button (only own profile)
        if (_isOwnProfileState)
          Positioned(
            bottom: 2,
            right: 2,
            child: GestureDetector(
              onTap: _pickAndUploadAvatar,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)],
                  ),
                  border: Border.all(color: AppColors.background, width: 2),
                ),
                child: Icon(Icons.camera_alt_rounded, color: AppColors.textPrimary, size: 16),
              ),
            ),
          ),
        // Verified badge on ring
        if (_user.isVerified)
          Positioned(
            bottom: 4,
            right: 4,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF3B82F6),
              ),
              child: Icon(Icons.verified_rounded,
                  color: AppColors.textPrimary, size: 14),
            ),
          ),
      ],
    );
  }

  Future<void> _pickAndUploadAvatar() async {
    // Show source selection
    final source = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
              SizedBox(height: 20),
              Text('Change Profile Photo', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 18)),
              SizedBox(height: 16),
              ListTile(
                leading: Container(width: 44, height: 44, decoration: BoxDecoration(color: const Color(0xFF7C3AED).withValues(alpha: 0.15), shape: BoxShape.circle), child: Icon(Icons.camera_alt_rounded, color: Color(0xFF7C3AED))),
                title: Text('Camera', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 16)),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              ListTile(
                leading: Container(width: 44, height: 44, decoration: BoxDecoration(color: const Color(0xFFB91C1C).withValues(alpha: 0.15), shape: BoxShape.circle), child: Icon(Icons.photo_library_rounded, color: Color(0xFFB91C1C))),
                title: Text('Gallery', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 16)),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;
    try {
      String? dataUrl;
      if (source == 'camera') {
        if (kIsWeb) {
          dataUrl = await captureWebcamPhoto(context);
        } else {
          final picker = ImagePicker();
          final file = await picker.pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 800);
          if (file != null) {
            final bytes = await file.readAsBytes();
            final ext = file.path.split('.').last.toLowerCase();
            final mime = ext == 'png' ? 'image/png' : 'image/jpeg';
            final base64Str = base64Encode(bytes);
            dataUrl = 'data:$mime;base64,$base64Str';
          }
        }
      } else {
        final picker = ImagePicker();
        final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 800);
        if (file != null) {
          final bytes = await file.readAsBytes();
          final ext = file.path.split('.').last.toLowerCase();
          final mime = ext == 'png' ? 'image/png' : 'image/jpeg';
          final base64Str = base64Encode(bytes);
          dataUrl = 'data:$mime;base64,$base64Str';
        }
      }

      if (dataUrl == null) return;
      // Upload
      final ok = await ApiService().updateAvatarUrl(dataUrl);
      if (ok && mounted) {
        setState(() {
          _user = UserModel(
            id: _user.id, name: _user.name, handle: _user.handle,
            avatarUrl: dataUrl!, bio: _user.bio, quote: _user.quote,
            location: _user.location, interests: _user.interests, tags: _user.tags,
            followers: _user.followers, following: _user.following, posts: _user.posts,
            gender: _user.gender, nakshatra: _user.nakshatra, pada: _user.pada,
            isOnline: _user.isOnline, isVerified: _user.isVerified,
          );
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Profile photo updated! 📸', style: GoogleFonts.outfit()),
          backgroundColor: const Color(0xFF059669),
        ));
      }
    } catch (e) {
      debugPrint('Avatar pick error: $e');
    }
  }

  Widget _buildOnlineIndicator() {
    return AnimatedBuilder(
      animation: _pulseCtrl,
      builder: (_, __) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.black.withAlpha(160),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFF22C55E).withAlpha(
                  (80 + 60 * _pulseCtrl.value).round()),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF22C55E),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF22C55E).withAlpha(
                          (100 + 80 * _pulseCtrl.value).round()),
                      blurRadius: 6 + 4 * _pulseCtrl.value,
                    ),
                  ],
                ),
              ),
              SizedBox(width: 5),
              Text(
                'online',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF22C55E),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ──────────────────────────────────────────────────────────
  //  ② PROFILE HEADER
  // ──────────────────────────────────────────────────────────
  Widget _buildProfileHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Name
              Expanded(
                child: Text(
                  _user.name,
                  style: GoogleFonts.outfit(
                    color: AppColors.textPrimary,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),

              // Threads-like activity icon
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Icon(
                  Icons.hub_outlined,
                  color: AppColors.textSecondary,
                  size: 18,
                ),
              ),
            ],
          ),
          SizedBox(height: 6),

          // Handle + verified row
          Row(
            children: [
              Text(
                _user.handle,
                style: GoogleFonts.outfit(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
              ),
              if (_user.isVerified) ...[
                SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1D4ED8).withAlpha(30),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: const Color(0xFF3B82F6).withAlpha(60)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_rounded,
                          color: Color(0xFF3B82F6), size: 11),
                      SizedBox(width: 3),
                      Text(
                        'Verified',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF3B82F6),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),


        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  //  ③ STATS ROW
  // ──────────────────────────────────────────────────────────
  Widget _buildStatsRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            _buildStat(
              label: 'Followers',
              value: _formatNumber(_user.followers),
              valueColor: AppColors.textPrimary,
            ),
            _buildStatDivider(),
            _buildStat(
              label: 'Following',
              value: _formatNumber(_user.following),
              valueColor: AppColors.textPrimary,
            ),
            _buildStatDivider(),
            _buildStat(
              label: 'Posts',
              value: _user.posts.toString(),
              valueColor: AppColors.textPrimary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStat({
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: GoogleFonts.outfit(
              color: valueColor,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          SizedBox(height: 3),
          Text(
            label,
            style: GoogleFonts.outfit(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatDivider() {
    return Container(
      width: 1,
      height: 36,
      color: AppColors.divider,
    );
  }

  // ──────────────────────────────────────────────────────────
  //  ④ COMPATIBILITY SCORE
  // ──────────────────────────────────────────────────────────
  Widget _buildCompatibilityCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF7C3AED).withAlpha(220),
              const Color(0xFF22C55E).withAlpha(180),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppColors.textPrimary.withAlpha(20),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7C3AED).withAlpha(60),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            // Header row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Compatibility Score',
                  style: GoogleFonts.outfit(
                    color: AppColors.textPrimary.withAlpha(200),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.6,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.textPrimary.withAlpha(25),
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: AppColors.textPrimary.withAlpha(40)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_rounded,
                          color: AppColors.textPrimary, size: 12),
                      SizedBox(width: 4),
                      Text(
                        'Perfect Match',
                        style: GoogleFonts.outfit(
                          color: AppColors.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            SizedBox(height: 20),

            // Animated score
            AnimatedBuilder(
              animation: _scoreAnim,
              builder: (_, __) {
                return Text(
                  '${_scoreAnim.value.toStringAsFixed(1)}%',
                  style: GoogleFonts.outfit(
                    color: AppColors.textPrimary,
                    fontSize: 52,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -2,
                    height: 1,
                  ),
                );
              },
            ),

            SizedBox(height: 16),

            // Progress bar
            Container(
              height: 6,
              decoration: BoxDecoration(
                color: AppColors.textPrimary.withAlpha(30),
                borderRadius: BorderRadius.circular(3),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: _score / 100,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.textPrimary,
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.textPrimary.withAlpha(120),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            SizedBox(height: 12),

            Text(
              'You and ${_user.name.split(' ').first} are a cosmic match ✨',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: AppColors.textPrimary.withAlpha(190),
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  //  ⑤ BIO SECTION
  // ──────────────────────────────────────────────────────────
  Widget _buildBioSection() {
    final bioLines = _user.bio.split('\n');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Quote
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF7C3AED).withAlpha(18),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: const Color(0xFF7C3AED).withAlpha(40)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFF7C3AED),
                          Color(0xFFF59E0B),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _user.quote,
                      style: GoogleFonts.outfit(
                        color: AppColors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        fontStyle: FontStyle.italic,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 16),

            // Bio lines
            ...bioLines.map((line) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 7),
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFF59E0B),
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          line,
                          style: GoogleFonts.outfit(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),

            SizedBox(height: 4),

            // Location
            Row(
              children: [
                Icon(Icons.location_pin,
                    color: Color(0xFFB91C1C), size: 15),
                SizedBox(width: 6),
                Text(
                  _user.location,
                  style: GoogleFonts.outfit(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  //  ⑥ INTEREST TAGS
  // ──────────────────────────────────────────────────────────
  Widget _buildInterestTags() {
    final userInterests = _user.interests;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSectionHeading('Interests'),
              if (widget.isOwnProfile)
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfileSetupScreen()),
                    ).then((_) => _loadOwnProfileData());
                  },
                  child: Row(
                    children: [
                      const Icon(Icons.edit_outlined, color: Color(0xFF7C3AED), size: 14),
                      const SizedBox(width: 4),
                      Text(
                        'Edit',
                        style: GoogleFonts.outfit(color: const Color(0xFF7C3AED), fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (userInterests.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: userInterests.map((tag) => _buildInterestChip(tag)).toList(),
            )
          else
            Text(
              widget.isOwnProfile ? 'No interests added yet. Tap Edit to add.' : 'No interests specified.',
              style: GoogleFonts.outfit(color: AppColors.textSecondary, fontSize: 13, fontStyle: FontStyle.italic),
            ),
        ],
      ),
    );
  }

  Widget _buildInterestChip(String tag) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        tag,
        style: GoogleFonts.outfit(
          color: AppColors.textSecondary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  //  ⑦ ACTION BUTTONS
  // ──────────────────────────────────────────────────────────
  Widget _buildActionButtons() {
    if (_isOwnProfileState) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: GestureDetector(
                onTap: () {
                  Navigator.pushNamed(context, '/profile-setup').then((_) {
                    _loadOwnProfileData();
                  });
                },
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF7C3AED).withOpacity(0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      'EDIT PROFILE',
                      style: GoogleFonts.outfit(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              flex: 1,
              child: GestureDetector(
                onTap: () {
                  Navigator.pushNamed(context, '/create-post').then((uploaded) {
                    if (uploaded == true) {
                      _loadPosts();
                    }
                  });
                },
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border, width: 1.5),
                  ),
                  child: Center(
                    child: Text(
                      '+ POST',
                      style: GoogleFonts.outfit(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              flex: 1,
              child: GestureDetector(
                onTap: () {
                  Navigator.pushNamed(context, '/upload-reel').then((uploaded) {
                    if (uploaded == true) {
                      _loadOwnProfileData();
                    }
                  });
                },
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border, width: 1.5),
                  ),
                  child: Center(
                    child: Text(
                      '+ REEL',
                      style: GoogleFonts.outfit(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          // Primary Follow / Following button
          GestureDetector(
            onTap: () async {
              HapticFeedback.mediumImpact();
              final previousState = _isFollowing;
              setState(() {
                _isFollowing = !_isFollowing;
                if (_isFollowing) {
                  _user = UserModel(
                    id: _user.id,
                    name: _user.name,
                    handle: _user.handle,
                    avatarUrl: _user.avatarUrl,
                    bio: _user.bio,
                    quote: _user.quote,
                    location: _user.location,
                    interests: _user.interests,
                    tags: _user.tags,
                    followers: _user.followers + 1,
                    following: _user.following,
                    posts: _user.posts,
                    gender: _user.gender,
                    nakshatra: _user.nakshatra,
                    pada: _user.pada,
                    isOnline: _user.isOnline,
                    isVerified: _user.isVerified,
                    isFollowing: true,
                  );
                } else {
                  _user = UserModel(
                    id: _user.id,
                    name: _user.name,
                    handle: _user.handle,
                    avatarUrl: _user.avatarUrl,
                    bio: _user.bio,
                    quote: _user.quote,
                    location: _user.location,
                    interests: _user.interests,
                    tags: _user.tags,
                    followers: _user.followers > 0 ? _user.followers - 1 : 0,
                    following: _user.following,
                    posts: _user.posts,
                    gender: _user.gender,
                    nakshatra: _user.nakshatra,
                    pada: _user.pada,
                    isOnline: _user.isOnline,
                    isVerified: _user.isVerified,
                    isFollowing: false,
                  );
                }
              });

              bool success;
              if (previousState) {
                success = await ApiService().unfollowUser(_user.id);
              } else {
                success = await ApiService().followUser(_user.id);
              }

              if (!success && mounted) {
                setState(() {
                  _isFollowing = previousState;
                  _user = UserModel(
                    id: _user.id,
                    name: _user.name,
                    handle: _user.handle,
                    avatarUrl: _user.avatarUrl,
                    bio: _user.bio,
                    quote: _user.quote,
                    location: _user.location,
                    interests: _user.interests,
                    tags: _user.tags,
                    followers: previousState ? _user.followers + 1 : (_user.followers > 0 ? _user.followers - 1 : 0),
                    following: _user.following,
                    posts: _user.posts,
                    gender: _user.gender,
                    nakshatra: _user.nakshatra,
                    pada: _user.pada,
                    isOnline: _user.isOnline,
                    isVerified: _user.isVerified,
                    isFollowing: previousState,
                  );
                });
                _showSnackBar('Action failed. Please try again.');
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeInOut,
              width: double.infinity,
              height: 52,
              decoration: BoxDecoration(
                gradient: _isFollowing ? null : LinearGradient(
                  colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                color: _isFollowing ? Colors.transparent : null,
                borderRadius: BorderRadius.circular(14),
                border: _isFollowing
                    ? Border.all(color: AppColors.border, width: 1.5)
                    : null,
                boxShadow: _isFollowing
                    ? null
                    : [
                        BoxShadow(
                          color: const Color(0xFF7C3AED).withAlpha(80),
                          blurRadius: 20,
                          offset: const Offset(0, 6),
                        ),
                      ],
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isFollowing)
                      Icon(Icons.check_rounded,
                          color: AppColors.textSecondary, size: 16),
                    if (_isFollowing) SizedBox(width: 6),
                    Text(
                      _isFollowing ? 'FOLLOWING' : 'FOLLOW',
                      style: GoogleFonts.outfit(
                        color: _isFollowing
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          SizedBox(height: 14),

          // Icon action row
          Row(
            children: [
              _buildIconActionButton(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'Message',
                onTap: () => Navigator.pushNamed(context, '/chat', arguments: _user),
              ),
              SizedBox(width: 12),
              _buildIconActionButton(
                icon: Icons.call_outlined,
                label: 'Call',
                onTap: () => Navigator.pushNamed(context, '/chat', arguments: {
                  'user': _user,
                  'startCall': 'voice',
                }),
              ),
              SizedBox(width: 12),
              _buildIconActionButton(
                icon: Icons.videocam_outlined,
                label: 'Video',
                onTap: () => Navigator.pushNamed(context, '/chat', arguments: {
                  'user': _user,
                  'startCall': 'video',
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIconActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Icon(icon, color: AppColors.textPrimary, size: 22),
              SizedBox(height: 6),
              Text(
                label,
                style: GoogleFonts.outfit(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  //  ⑧ COMMUNITIES SECTION
  // ──────────────────────────────────────────────────────────
  Widget _buildCommunitiesSection() {
    if (_loadingCommunities) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: CircularProgressIndicator(color: const Color(0xFF7C3AED), strokeWidth: 2),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _buildSectionHeading('Communities'),
        ),
        SizedBox(height: 16),
        SizedBox(
          height: 100,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _userCommunities.length + (_isOwnProfileState ? 1 : 0),
            itemBuilder: (context, index) {
              if (_isOwnProfileState && index == 0) {
                return _buildNewCommunityButton();
              }
              final c = _userCommunities[_isOwnProfileState ? index - 1 : index];
              return _buildCommunityHighlightItem(c);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNewCommunityButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: GestureDetector(
        onTap: () {
          Navigator.pushNamed(context, '/communities');
        },
        child: Column(
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.textSecondary, width: 1.5, style: BorderStyle.solid),
                color: AppColors.surface,
              ),
              child: Icon(Icons.add, color: AppColors.textPrimary, size: 28),
            ),
            SizedBox(height: 6),
            Text('Join', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildCommunityHighlightItem(CommunityModel c) {
    final colors = [
      const Color(0xFF7C3AED),
      const Color(0xFF3B82F6),
      const Color(0xFFEF4444),
      const Color(0xFFF59E0B),
      const Color(0xFF22C55E),
      const Color(0xFF06B6D4),
    ];
    final hash = c.name.hashCode.abs();
    final itemColors = [colors[hash % colors.length], colors[(hash + 1) % colors.length]];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CommunityDetailScreen(communityData: c.toJson()),
            ),
          );
        },
        child: Column(
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: itemColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Center(
                child: Icon(Icons.groups_outlined, color: Colors.white, size: 26),
              ),
            ),
            SizedBox(height: 6),
            SizedBox(
              width: 76,
              child: Text(
                c.name,
                style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 12),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  //  ⑨ POSTS GRID
  // ──────────────────────────────────────────────────────────
  // ──────────────────────────────────────────────────────────────────────────
  //  STORIES SECTION
  // ──────────────────────────────────────────────────────────────────────────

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
                        mediaUrl: base64Str ?? '',
                      );
                      if (story != null) {
                        _loadPosts(); // Refresh profile content (reloads posts, reels, communities, stories)
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Story posted successfully!', style: GoogleFonts.outfit()),
                            backgroundColor: const Color(0xFF059669),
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

  Widget _buildUserStoriesSection() {
    if (_loadingHighlights) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator(color: Color(0xFF7C3AED), strokeWidth: 2)),
      );
    }

    // Show section only if there are highlights OR it's own profile
    if (_highlights.isEmpty && !_isOwnProfileState) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _buildSectionHeading('Highlights'),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 100,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _highlights.length + (_isOwnProfileState ? 1 : 0),
            itemBuilder: (context, index) {
              if (_isOwnProfileState && index == 0) {
                return _buildNewHighlightButton();
              }
              final h = _highlights[_isOwnProfileState ? index - 1 : index];
              return _buildHighlightItem(h);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNewHighlightButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: GestureDetector(
        onTap: _showCreateHighlightDialog,
        child: Column(
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.textSecondary, width: 1.5),
                color: AppColors.surface,
              ),
              child: const Icon(Icons.add, color: Colors.white, size: 28),
            ),
            const SizedBox(height: 6),
            Text('New', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildHighlightItem(HighlightModel h) {
    return GestureDetector(
      onTap: () => _openHighlight(h),
      onLongPress: _isOwnProfileState ? () => _confirmDeleteHighlight(h) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          children: [
            Container(
              width: 70,
              height: 70,
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(0xFF7C3AED), Color(0xFFEC4899)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Container(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF141416),
                ),
                padding: const EdgeInsets.all(2),
                child: ClipOval(
                  child: h.coverUrl != null
                      ? Image.network(
                          h.coverUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: const Color(0xFF252545),
                            child: const Icon(Icons.star, color: Color(0xFF7C3AED), size: 28),
                          ),
                        )
                      : Container(
                          color: const Color(0xFF252545),
                          child: const Icon(Icons.star, color: Color(0xFF7C3AED), size: 28),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: 76,
              child: Text(
                h.title,
                style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 12),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openHighlight(HighlightModel h) {
    if (h.stories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No stories in "${h.title}" yet.', style: GoogleFonts.outfit()),
          backgroundColor: AppColors.surfaceLight,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StoryViewerScreen(
          userStories: [h.stories],
          initialUserIndex: 0,
        ),
      ),
    );
  }

  void _confirmDeleteHighlight(HighlightModel h) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceLight,
        title: Text('Delete Highlight?', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text('"${h.title}" will be removed.', style: GoogleFonts.outfit(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel', style: TextStyle(color: Colors.white54))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      await ApiService().deleteHighlight(h.id);
      setState(() => _highlights.removeWhere((x) => x.id == h.id));
    }
  }

  void _showCreateHighlightDialog() {
    final titleCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('New Highlight', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: titleCtrl,
          autofocus: true,
          style: TextStyle(color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Name your highlight...',
            hintStyle: TextStyle(color: AppColors.textMuted),
            filled: true,
            fillColor: AppColors.surfaceLight,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: TextStyle(color: AppColors.textMuted))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7C3AED), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            onPressed: () async {
              final title = titleCtrl.text.trim();
              if (title.isEmpty) return;
              Navigator.pop(ctx);
              final h = await ApiService().createHighlight(title);
              if (h != null && mounted) {
                setState(() => _highlights = [..._highlights, h]);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Highlight "$title" created! ✨', style: GoogleFonts.outfit()), backgroundColor: const Color(0xFF059669)),
                );
              }
            },
            child: Text('Create', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  List<dynamic> get _allMedia {
    final list = <dynamic>[];
    int pIndex = 0;
    int rIndex = 0;
    while (pIndex < _posts.length || rIndex < _userReels.length) {
      if (pIndex < _posts.length) {
        list.add(_posts[pIndex++]);
      }
      if (rIndex < _userReels.length) {
        list.add(_userReels[rIndex++]);
      }
    }
    return list;
  }

  Widget _buildRealReelCard(ReelModel reel, int index) {
    return GestureDetector(
      onTap: () {
        Navigator.pushNamed(
          context,
          '/reels-viewer',
          arguments: {
            'reels': [reel],
            'initialIndex': 0,
          },
        ).then((_) => _loadPosts());
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              reel.thumbnailUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: Colors.black87,
                child: Icon(Icons.video_library_rounded, color: Colors.white24, size: 28),
              ),
            ),
            Positioned(
              right: 6,
              top: 6,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black45,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateCard({required String type}) {
    return GestureDetector(
      onTap: () {
        if (type == 'post') {
          Navigator.pushNamed(context, '/create-post').then((uploaded) {
            if (uploaded == true) {
              _loadPosts();
            }
          });
        } else if (type == 'reel') {
          Navigator.pushNamed(context, '/upload-reel').then((uploaded) {
            if (uploaded == true) {
              _loadPosts();
            }
          });
        } else {
          showModalBottomSheet(
            context: context,
            backgroundColor: AppColors.background,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: Icon(Icons.add_photo_alternate_rounded, color: AppColors.textPrimary),
                    title: Text('Create Post', style: GoogleFonts.outfit(color: AppColors.textPrimary)),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.pushNamed(context, '/create-post').then((uploaded) {
                        if (uploaded == true) {
                          _loadPosts();
                        }
                      });
                    },
                  ),
                  ListTile(
                    leading: Icon(Icons.video_call_rounded, color: AppColors.textPrimary),
                    title: Text('Create Reel', style: GoogleFonts.outfit(color: AppColors.textPrimary)),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.pushNamed(context, '/upload-reel').then((uploaded) {
                        if (uploaded == true) {
                          _loadPosts();
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          );
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.border.withOpacity(0.5), width: 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              type == 'post'
                  ? Icons.add_photo_alternate_outlined
                  : type == 'reel'
                      ? Icons.video_call_outlined
                      : Icons.add_circle_outline_rounded,
              color: AppColors.textSecondary,
              size: 28,
            ),
            SizedBox(height: 6),
            Text(
              type == 'post'
                  ? 'Create Post'
                  : type == 'reel'
                      ? 'Create Reel'
                      : 'Create New',
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton(int index, String title, {required int itemsCount}) {
    final selected = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? const Color(0xFF7C3AED) : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: Column(
            children: [
              Text(
                title,
                style: GoogleFonts.outfit(
                  color: selected ? AppColors.textPrimary : AppColors.textSecondary,
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              SizedBox(height: 2),
              Text(
                '($itemsCount)',
                style: GoogleFonts.outfit(
                  color: selected ? const Color(0xFF7C3AED) : AppColors.textMuted,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPostsSection() {
    List<dynamic> items = [];
    String cardType = 'all';
    bool isLoading = false;
    
    if (_selectedTab == 0) {
      items = _allMedia;
      cardType = 'all';
      isLoading = _loadingPosts || _loadingReels;
    } else if (_selectedTab == 1) {
      items = _posts;
      cardType = 'post';
      isLoading = _loadingPosts;
    } else {
      items = _userReels;
      cardType = 'reel';
      isLoading = _loadingReels;
    }

    final totalCount = _isOwnProfileState ? items.length + 1 : items.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
            ),
            child: Row(
              children: [
                _buildTabButton(0, 'All', itemsCount: _posts.length + _userReels.length),
                _buildTabButton(1, 'Posts', itemsCount: _posts.length),
                _buildTabButton(2, 'Reels', itemsCount: _userReels.length),
              ],
            ),
          ),
        ),
        SizedBox(height: 12),

        if (isLoading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
              ),
            ),
          )
        else if (totalCount == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            child: Center(
              child: Text(
                'No content yet',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: Colors.grey,
                ),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                childAspectRatio: 1,
              ),
              itemCount: totalCount,
              itemBuilder: (context, i) {
                if (_isOwnProfileState) {
                  if (i == 0) {
                    return _buildCreateCard(type: cardType);
                  }
                  final item = items[i - 1];
                  if (item is PostModel) {
                    return _buildRealPostCard(item, i - 1);
                  } else {
                    return _buildRealReelCard(item as ReelModel, i - 1);
                  }
                } else {
                  final item = items[i];
                  if (item is PostModel) {
                    return _buildRealPostCard(item, i);
                  } else {
                    return _buildRealReelCard(item as ReelModel, i);
                  }
                }
              },
            ),
          ),
      ],
    );
  }

  Widget _buildRealPostCard(PostModel post, int index) {
    final grad = _postGradients[index % _postGradients.length];
    
    return GestureDetector(
      onTap: () => _showPostDetailsDialog(post),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
        ),
        clipBehavior: Clip.antiAlias,
        child: post.mediaUrls.isNotEmpty
            ? Image.network(
                post.mediaUrls.first,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: grad,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Center(
                    child: Icon(Icons.broken_image_outlined, color: AppColors.textSecondary),
                  ),
                ),
              )
            : Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: grad,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.all(8),
                alignment: Alignment.center,
                child: Text(
                  post.content ?? '',
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  //  SHARED WIDGETS
  // ──────────────────────────────────────────────────────────
  Widget _buildSectionHeading(String title) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 18,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
            ),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        SizedBox(width: 10),
        Text(
          title,
          style: GoogleFonts.outfit(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }

  Widget _buildCompatibilityBreakdown() {
    if (_loadingBreakdown) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
            ),
          ),
        ),
      );
    }

    if (_compatibilityBreakdown == null) {
      return const SizedBox.shrink();
    }

    final breakdown = _compatibilityBreakdown!.breakdown;
    final total = _compatibilityBreakdown!.totalPoints;
    final maxPoints = _compatibilityBreakdown!.maxPoints;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSectionHeading('Astrological Breakdown'),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7C3AED).withAlpha(60),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  '${total.toStringAsFixed(1)} / ${maxPoints.toStringAsFixed(0)} Pts',
                  style: GoogleFonts.outfit(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 14),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: breakdown.length,
            separatorBuilder: (_, __) => SizedBox(height: 12),
            itemBuilder: (context, index) {
              final metric = breakdown[index];
              final isFull = metric.score == metric.maxScore;
              final isZero = metric.score == 0;
              
              Color accentColor = const Color(0xFFF59E0B); // Amber for partial
              IconData statusIcon = Icons.star_half_rounded;
              if (isFull) {
                accentColor = const Color(0xFF22C55E); // Green for full
                statusIcon = Icons.verified_rounded;
              } else if (isZero) {
                accentColor = const Color(0xFFEF4444); // Red for zero
                statusIcon = Icons.info_outline_rounded;
              }

              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.border,
                    width: 1.0,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Metric score badge (Circle)
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C3AED).withAlpha(20),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF7C3AED).withAlpha(60),
                          width: 1.5,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          '${metric.score.toStringAsFixed(metric.score.truncateToDouble() == metric.score ? 0 : 1)}/${metric.maxScore.toStringAsFixed(0)}',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFFC084FC),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 14),
                    // Details
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                metric.name,
                                style: GoogleFonts.outfit(
                                  color: AppColors.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(width: 6),
                              Icon(
                                statusIcon,
                                color: accentColor.withAlpha(190),
                                size: 14,
                              ),
                            ],
                          ),
                          SizedBox(height: 4),
                          Text(
                            metric.goal,
                            style: GoogleFonts.outfit(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  Custom Painter: subtle grid texture for hero
// ─────────────────────────────────────────────────────────────
class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.textPrimary.withAlpha(6)
      ..strokeWidth = 0.6;

    const spacing = 28.0;

    // Vertical lines
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    // Horizontal lines
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Diagonal accent lines
    final accentPaint = Paint()
      ..color = const Color(0xFF7C3AED).withAlpha(14)
      ..strokeWidth = 1;

    for (double d = -size.height; d < size.width; d += 60) {
      canvas.drawLine(
        Offset(d, 0),
        Offset(d + size.height, size.height),
        accentPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
