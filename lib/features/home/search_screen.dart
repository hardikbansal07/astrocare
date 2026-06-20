import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/models.dart';
import '../../data/services/api_service.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  
  List<UserModel> _searchResults = [];
  bool _isLoading = false;
  Timer? _debounce;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _scrollController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      final text = _searchController.text.trim();
      if (text != _query) {
        setState(() {
          _query = text;
        });
        _performSearch();
      }
    });
  }

  Future<void> _performSearch() async {
    if (_query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isLoading = false;
      });
      return;
    }

    setState(() => _isLoading = true);

    try {
      final results = await ApiService().searchUsers(_query);
      if (mounted) {
        setState(() {
          _searchResults = results;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Search failed: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _toggleFollow(UserModel user, int index) async {
    HapticFeedback.mediumImpact();
    final isFollowing = user.isFollowing;
    
    // Optimistically update UI
    setState(() {
      _searchResults[index] = UserModel(
        id: user.id,
        name: user.name,
        handle: user.handle,
        avatarUrl: user.avatarUrl,
        bio: user.bio,
        quote: user.quote,
        location: user.location,
        interests: user.interests,
        tags: user.tags,
        followers: isFollowing ? user.followers - 1 : user.followers + 1,
        following: user.following,
        posts: user.posts,
        gender: user.gender,
        nakshatra: user.nakshatra,
        pada: user.pada,
        isOnline: user.isOnline,
        isVerified: user.isVerified,
        isFollowing: !isFollowing,
      );
    });

    bool success;
    if (isFollowing) {
      success = await ApiService().unfollowUser(user.id);
    } else {
      success = await ApiService().followUser(user.id);
    }

    if (!success && mounted) {
      // Revert if API failed
      setState(() {
        _searchResults[index] = user;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Action failed. Please try again.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildSearchInput(),
          Expanded(
            child: _buildBody(),
          ),
        ],
      ),
    );
  }

  // ── Custom AppBar ──────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.background,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      title: Text(
        'Find Friends',
        style: GoogleFonts.outfit(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }

  // ── Search Input ───────────────────────────────────────────────────────────
  Widget _buildSearchInput() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF141414),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2D2D2D)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          autofocus: true,
          style: GoogleFonts.outfit(color: Colors.white, fontSize: 15),
          cursorColor: AppColors.accentPurple,
          decoration: InputDecoration(
            hintText: 'Search by username...',
            hintStyle: GoogleFonts.outfit(
              color: const Color(0xFF9CA3AF).withOpacity(0.5),
              fontSize: 14,
            ),
            prefixIcon: const Icon(Icons.search_rounded, color: Colors.grey, size: 22),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded, color: Colors.grey, size: 20),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {
                        _query = '';
                        _searchResults = [];
                      });
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
      ),
    );
  }

  // ── Main Body ──────────────────────────────────────────────────────────────
  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(AppColors.accentPurple),
        ),
      );
    }

    if (_query.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF141414),
                border: Border.all(color: const Color(0xFF2D2D2D)),
              ),
              child: const Icon(
                Icons.search_rounded,
                color: Colors.grey,
                size: 40,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Search friends by username',
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Enter a unique username to lookup profiles.',
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary.withOpacity(0.6),
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    if (_searchResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF141414),
                border: Border.all(color: const Color(0xFF2D2D2D)),
              ),
              child: const Icon(
                Icons.person_search_rounded,
                color: AppColors.accentRed,
                size: 40,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No users found',
              style: GoogleFonts.outfit(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Try searching with another username.',
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
      physics: const BouncingScrollPhysics(),
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final user = _searchResults[index];
        return _buildUserCard(user, index);
      },
    );
  }

  // ── User Result Card ───────────────────────────────────────────────────────
  Widget _buildUserCard(UserModel user, int index) {
    final initials = user.name.isNotEmpty
        ? user.name.split(' ').map((w) => w[0]).take(2).join().toUpperCase()
        : 'U';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141414),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF2D2D2D)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              Navigator.pushNamed(
                context,
                '/profile',
                arguments: {
                  'user': user,
                  'compatibilityScore': 94.5,
                  'isOwnProfile': false,
                },
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      // Avatar
                      Stack(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: user.avatarUrl != null && user.avatarUrl!.startsWith('data:image/')
                                ? ClipOval(
                                    child: Image.memory(
                                      base64Decode(user.avatarUrl!.split(',')[1]),
                                      width: 52,
                                      height: 52,
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                : (user.avatarUrl != null && user.avatarUrl!.startsWith('http')
                                    ? ClipOval(
                                        child: Image.network(
                                          user.avatarUrl!,
                                          width: 52,
                                          height: 52,
                                          fit: BoxFit.cover,
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          initials,
                                          style: GoogleFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      )),
                          ),
                          if (user.isOnline)
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: AppColors.onlineGreen,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: const Color(0xFF141414), width: 2.5),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 14),

                      // User Info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user.handle,
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Follow / Following Button
                      GestureDetector(
                        onTap: () => _toggleFollow(user, index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            gradient: user.isFollowing
                                ? null
                                : const LinearGradient(
                                    colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                                  ),
                            color: user.isFollowing ? Colors.transparent : null,
                            borderRadius: BorderRadius.circular(10),
                            border: user.isFollowing
                                ? Border.all(color: const Color(0xFF2D2D2D), width: 1.5)
                                : null,
                          ),
                          child: Text(
                            user.isFollowing ? 'Following' : 'Follow',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: user.isFollowing ? const Color(0xFF9CA3AF) : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (user.bio.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        user.bio,
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          color: AppColors.textSecondary.withOpacity(0.8),
                          height: 1.35,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Divider(color: Color(0xFF222222), height: 1),
                  const SizedBox(height: 10),

                  // Actions Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildActionIcon(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: 'Chat',
                        onTap: () {
                          Navigator.pushNamed(context, '/chat', arguments: user);
                        },
                      ),
                      _buildActionIcon(
                        icon: Icons.call_outlined,
                        label: 'Voice Call',
                        onTap: () {
                          Navigator.pushNamed(context, '/chat', arguments: {
                            'user': user,
                            'startCall': 'voice',
                          });
                        },
                      ),
                      _buildActionIcon(
                        icon: Icons.videocam_outlined,
                        label: 'Video Call',
                        onTap: () {
                          Navigator.pushNamed(context, '/chat', arguments: {
                            'user': user,
                            'startCall': 'video',
                          });
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionIcon({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.textSecondary, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
