import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';

// ─── Inline Community Data ────────────────────────────────────────────────────
class _CommunityData {
  final String name;
  final String emoji;
  final Color color;
  final int members;
  bool joined;

  _CommunityData({
    required this.name,
    required this.emoji,
    required this.color,
    required this.members,
    this.joined = false,
  });
}

// ─── Communities Screen ───────────────────────────────────────────────────────
class CommunitiesScreen extends StatefulWidget {
  const CommunitiesScreen({super.key});

  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen> {
  // ── State ──────────────────────────────────────────────────────────────────
  int _selectedCategory = 0;
  bool _featuredJoined = false;

  final List<String> _categories = [
    'All',
    'Design',
    'Tech',
    'Art',
    'Music',
    'Health',
    'Travel',
  ];

  final List<_CommunityData> _communities = [
    _CommunityData(
      name: 'Design Hub',
      emoji: '🎨',
      color: const Color(0xFF7C3AED),
      members: 12400,
    ),
    _CommunityData(
      name: 'Tech Minds',
      emoji: '💻',
      color: const Color(0xFF3B82F6),
      members: 28900,
      joined: true,
    ),
    _CommunityData(
      name: 'Art Studio',
      emoji: '✨',
      color: const Color(0xFFEF4444),
      members: 8700,
    ),
    _CommunityData(
      name: 'Music Lounge',
      emoji: '🎵',
      color: const Color(0xFFF59E0B),
      members: 6300,
      joined: true,
    ),
    _CommunityData(
      name: 'Fitness Warriors',
      emoji: '💪',
      color: const Color(0xFF22C55E),
      members: 19200,
    ),
    _CommunityData(
      name: 'Wanderlust',
      emoji: '✈️',
      color: const Color(0xFF06B6D4),
      members: 31000,
    ),
  ];

  // ── Helpers ────────────────────────────────────────────────────────────────
  String _formatMembers(int count) {
    if (count >= 1000) {
      final double k = count / 1000;
      return '${k % 1 == 0 ? k.toInt() : k.toStringAsFixed(1)}K';
    }
    return count.toString();
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── Sliver App Bar ─────────────────────────────────────────────────
          SliverAppBar(
            backgroundColor: AppColors.background,
            elevation: 0,
            floating: true,
            snap: true,
            automaticallyImplyLeading: false,
            toolbarHeight: 64,
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Communities',
                  style: GoogleFonts.outfit(
                    color: AppColors.textPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                GestureDetector(
                  onTap: () {},
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border, width: 1),
                    ),
                    child: Icon(
                      Icons.search_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Featured Banner ────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _buildFeaturedBanner(),
            ),
          ),

          // ── Category Filter ────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 4),
              child: _buildCategoryFilter(),
            ),
          ),

          // ── Section Title ──────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Popular Communities',
                    style: GoogleFonts.outfit(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                  Text(
                    'See all',
                    style: GoogleFonts.outfit(
                      color: AppColors.accentPurple,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Communities Grid ───────────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, index) =>
                    _buildCommunityCard(_communities[index], index),
                childCount: _communities.length,
              ),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.80,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Featured Banner Widget ─────────────────────────────────────────────────
  Widget _buildFeaturedBanner() {
    return Container(
      height: 180,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C3AED).withOpacity(0.30),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Decorative bubbles
          Positioned(
            right: -18,
            top: -28,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.textPrimary.withOpacity(0.06),
              ),
            ),
          ),
          Positioned(
            right: 50,
            bottom: -55,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.textPrimary.withOpacity(0.05),
              ),
            ),
          ),

          // Content
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Featured chip
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.textPrimary.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.textPrimary.withOpacity(0.28),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFF59E0B),
                        ),
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Featured',
                        style: GoogleFonts.outfit(
                          color: AppColors.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 10),

                // Name
                Text(
                  'Creative Collective',
                  style: GoogleFonts.outfit(
                    color: AppColors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                SizedBox(height: 4),

                // Member count
                Row(
                  children: [
                    Icon(
                      Icons.people_rounded,
                      color: AppColors.textSecondary,
                      size: 13,
                    ),
                    SizedBox(width: 4),
                    Text(
                      '48.2K members',
                      style: GoogleFonts.outfit(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 6),

                // Description
                Text(
                  'Artists, designers & creators uniting to inspire the world',
                  style: GoogleFonts.outfit(
                    color: AppColors.textPrimary.withOpacity(0.72),
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    height: 1.45,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),

                const Spacer(),

                // Join Now button (bottom-right)
                Align(
                  alignment: Alignment.bottomRight,
                  child: GestureDetector(
                    onTap: () =>
                        setState(() => _featuredJoined = !_featuredJoined),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 9),
                      decoration: BoxDecoration(
                        color: _featuredJoined
                            ? AppColors.textPrimary.withOpacity(0.15)
                            : AppColors.textPrimary,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: AppColors.textPrimary.withOpacity(0.45),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _featuredJoined ? 'Joined ✓' : 'Join Now',
                            style: GoogleFonts.outfit(
                              color: _featuredJoined
                                  ? AppColors.textPrimary
                                  : const Color(0xFF7C3AED),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                          if (!_featuredJoined) ...[
                            SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_rounded,
                              color: Color(0xFF7C3AED),
                              size: 14,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Category Filter Widget ─────────────────────────────────────────────────
  Widget _buildCategoryFilter() {
    return SizedBox(
      height: 38,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final selected = _selectedCategory == index;
          return GestureDetector(
            onTap: () => setState(() => _selectedCategory = index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(right: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? AppColors.textPrimary : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? AppColors.textPrimary : AppColors.border,
                  width: 1.2,
                ),
              ),
              child: Text(
                _categories[index],
                style: GoogleFonts.outfit(
                  color: selected
                      ? AppColors.background
                      : AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight:
                      selected ? FontWeight.w700 : FontWeight.w500,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Community Card Widget ──────────────────────────────────────────────────
  Widget _buildCommunityCard(_CommunityData community, int index) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      clipBehavior: Clip.hardEdge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Gradient Header ────────────────────────────────────────────
          Container(
            height: 92,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  community.color,
                  community.color.withOpacity(0.55),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Stack(
              children: [
                // Decorative circle
                Positioned(
                  right: -14,
                  top: -14,
                  child: Container(
                    width: 75,
                    height: 75,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.textPrimary.withOpacity(0.08),
                    ),
                  ),
                ),
                Positioned(
                  left: -10,
                  bottom: -20,
                  child: Container(
                    width: 55,
                    height: 55,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withOpacity(0.10),
                    ),
                  ),
                ),
                // Emoji
                Center(
                  child: Text(
                    community.emoji,
                    style: TextStyle(fontSize: 36),
                  ),
                ),
              ],
            ),
          ),

          // ── Card Body ──────────────────────────────────────────────────
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Name
                  Text(
                    community.name,
                    style: GoogleFonts.outfit(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 3),

                  // Member count
                  Row(
                    children: [
                      Icon(
                        Icons.people_outline_rounded,
                        size: 11,
                        color: AppColors.textSecondary.withOpacity(0.7),
                      ),
                      SizedBox(width: 3),
                      Text(
                        '${_formatMembers(community.members)} members',
                        style: GoogleFonts.outfit(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),

                  const Spacer(),

                  // Join / Joined button
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _communities[index].joined =
                            !_communities[index].joined;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: double.infinity,
                      height: 32,
                      decoration: BoxDecoration(
                        gradient: community.joined
                            ? null
                            : LinearGradient(
                                colors: [
                                  community.color,
                                  community.color.withOpacity(0.72),
                                ],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ),
                        color: community.joined
                            ? AppColors.surfaceLight
                            : null,
                        borderRadius: BorderRadius.circular(10),
                        border: community.joined
                            ? Border.all(
                                color: AppColors.border, width: 1)
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          community.joined ? 'Joined ✓' : 'Join',
                          style: GoogleFonts.outfit(
                            color: community.joined
                                ? AppColors.textSecondary
                                : AppColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
