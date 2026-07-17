import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/api_service.dart';
import '../../data/models/models.dart';
import 'community_detail_screen.dart';

class CommunitiesScreen extends StatefulWidget {
  const CommunitiesScreen({super.key});

  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen> {
  List<CommunityModel> _allCommunities = [];
  bool _isLoading = false;
  String _searchQuery = '';
  int _selectedCategory = 0;

  final List<String> _categories = [
    'All',
    'Design',
    'Tech',
    'Art',
    'Music',
    'Health',
    'Travel',
  ];

  @override
  void initState() {
    super.initState();
    _loadCommunities();
  }

  Future<void> _loadCommunities() async {
    setState(() => _isLoading = true);
    try {
      final results = await ApiService().fetchCommunities();
      setState(() {
        _allCommunities = results;
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleJoinCommunity(CommunityModel community) async {
    final success = await ApiService().joinCommunity(community.id);
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Successfully joined "${community.name}"!',
              style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.white)),
          backgroundColor: AppColors.onlineGreen,
        ),
      );
      _loadCommunities();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to join community',
              style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.white)),
          backgroundColor: AppColors.accentRed,
        ),
      );
    }
  }

  String _formatMembers(int count) {
    if (count >= 1000) {
      final double k = count / 1000;
      return '${k % 1 == 0 ? k.toInt() : k.toStringAsFixed(1)}K';
    }
    return count.toString();
  }

  Color _getCategoryColor(String name) {
    final hash = name.hashCode.abs();
    final colors = [
      const Color(0xFF7C3AED),
      const Color(0xFF3B82F6),
      const Color(0xFFEF4444),
      const Color(0xFFF59E0B),
      const Color(0xFF22C55E),
      const Color(0xFF06B6D4),
    ];
    return colors[hash % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    // Filter by search query and category
    final filtered = _allCommunities.where((c) {
      final matchesSearch = c.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          c.description.toLowerCase().contains(_searchQuery.toLowerCase());
      
      if (_selectedCategory == 0) return matchesSearch;
      
      final cat = _categories[_selectedCategory].toLowerCase();
      final matchesCategory = c.name.toLowerCase().contains(cat) ||
          c.description.toLowerCase().contains(cat);
      return matchesSearch && matchesCategory;
    }).toList();

    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // â”€â”€ Sliver App Bar â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            SliverAppBar(
              backgroundColor: AppColors.background,
              elevation: 0,
              floating: true,
              snap: true,
              pinned: true,
              automaticallyImplyLeading: true,
              iconTheme: IconThemeData(color: AppColors.textPrimary),
              title: Text(
                'Explore Communities',
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              actions: [
                IconButton(
                  icon: Icon(Icons.add_circle_outline_rounded, color: AppColors.textPrimary, size: 26),
                  onPressed: _showCreateOrJoinDialog,
                ),
              ],
            ),

            // â”€â”€ Search input field â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border, width: 1),
                  ),
                  child: TextField(
                    style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      icon: Icon(Icons.search_rounded, color: AppColors.textSecondary, size: 20),
                      hintText: 'Search communities by name...',
                      hintStyle: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textMuted),
                      border: InputBorder.none,
                    ),
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                      });
                    },
                  ),
                ),
              ),
            ),

            // â”€â”€ Category Filter â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 10),
                child: SizedBox(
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
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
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
                              color: selected ? AppColors.background : AppColors.textSecondary,
                              fontSize: 13,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

            // â”€â”€ List Grid view â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            if (_isLoading)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              )
            else if (filtered.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Text(
                    'No communities found.',
                    style: GoogleFonts.outfit(color: AppColors.textSecondary, fontSize: 15),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final community = filtered[index];
                      final commColor = _getCategoryColor(community.name);
                      final isJoined = community.isJoined;

                      return GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CommunityDetailScreen(
                                communityData: {
                                  'id': community.id,
                                  'name': community.name,
                                },
                              ),
                            ),
                          );
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.cardBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border, width: 1),
                          ),
                          clipBehavior: Clip.hardEdge,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Gradient Header
                              Container(
                                height: 75,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      commColor,
                                      commColor.withOpacity(0.55),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    community.name.isNotEmpty ? community.name[0].toUpperCase() : 'C',
                                    style: GoogleFonts.outfit(
                                      color: Colors.white,
                                      fontSize: 32,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),

                              // Body
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        community.name,
                                        style: GoogleFonts.outfit(
                                          color: AppColors.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      SizedBox(height: 3),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.people_outline_rounded,
                                            size: 11,
                                            color: AppColors.textSecondary.withOpacity(0.7),
                                          ),
                                          SizedBox(width: 3),
                                          Text(
                                            '${_formatMembers(community.memberCount)} members',
                                            style: GoogleFonts.outfit(
                                              color: AppColors.textSecondary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w400,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const Spacer(),
                                      GestureDetector(
                                        onTap: () => _toggleJoinCommunity(community),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 220),
                                          width: double.infinity,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            gradient: isJoined
                                                ? null
                                                : LinearGradient(
                                                    colors: [
                                                      commColor,
                                                      commColor.withOpacity(0.72),
                                                    ],
                                                    begin: Alignment.centerLeft,
                                                    end: Alignment.centerRight,
                                                  ),
                                            color: isJoined ? AppColors.surfaceLight : null,
                                            borderRadius: BorderRadius.circular(10),
                                            border: isJoined ? Border.all(color: AppColors.border, width: 1) : null,
                                          ),
                                          child: Center(
                                            child: Text(
                                              isJoined ? 'Joined âœ“' : 'Join',
                                              style: GoogleFonts.outfit(
                                                color: isJoined ? AppColors.textSecondary : AppColors.textPrimary,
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
                        ),
                      );
                    },
                    childCount: filtered.length,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.85,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showCreateOrJoinDialog() {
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
              leading: Icon(Icons.group_add_rounded, color: AppColors.textPrimary),
              title: Text('Create a Community', style: GoogleFonts.outfit(color: AppColors.textPrimary)),
              subtitle: Text('Start a new public or private group', style: GoogleFonts.outfit(color: AppColors.textMuted, fontSize: 11)),
              onTap: () {
                Navigator.pop(context);
                _showCreateCommunityForm();
              },
            ),
            ListTile(
              leading: Icon(Icons.vpn_key_rounded, color: AppColors.textPrimary),
              title: Text('Join with Invite Code', style: GoogleFonts.outfit(color: AppColors.textPrimary)),
              subtitle: Text('Enter 8-digit code to join a private group', style: GoogleFonts.outfit(color: AppColors.textMuted, fontSize: 11)),
              onTap: () {
                Navigator.pop(context);
                _showJoinPrivateForm();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateCommunityForm() {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    bool isPrivate = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text('Create Community', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  style: TextStyle(color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Community Name',
                    labelStyle: TextStyle(color: AppColors.textSecondary),
                    hintText: 'e.g. Astro Lovers',
                    hintStyle: TextStyle(color: AppColors.textMuted),
                  ),
                ),
                SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  style: TextStyle(color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Description',
                    labelStyle: TextStyle(color: AppColors.textSecondary),
                    hintText: 'What is this community about?',
                    hintStyle: TextStyle(color: AppColors.textMuted),
                  ),
                ),
                SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Private Group', style: GoogleFonts.outfit(color: AppColors.textPrimary)),
                    Switch(
                      value: isPrivate,
                      activeColor: const Color(0xFF7C3AED),
                      onChanged: (val) {
                        setDialogState(() {
                          isPrivate = val;
                        });
                      },
                    ),
                  ],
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
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7C3AED)),
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final desc = descCtrl.text.trim();
                if (name.isNotEmpty) {
                  Navigator.pop(context);
                  final success = await ApiService().createCommunity(name, desc, isPrivate: isPrivate);
                  if (success) {
                    _loadCommunities();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Community "$name" created successfully!', style: GoogleFonts.outfit()),
                        backgroundColor: AppColors.onlineGreen,
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to create community', style: GoogleFonts.outfit()),
                        backgroundColor: AppColors.accentRed,
                      ),
                    );
                  }
                }
              },
              child: Text('Create', style: TextStyle(color: AppColors.textPrimary)),
            ),
          ],
        ),
      ),
    );
  }

  void _showJoinPrivateForm() {
    final codeCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Join Private Group', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: codeCtrl,
          style: TextStyle(color: AppColors.textPrimary),
          decoration: InputDecoration(
            labelText: 'Invite Code',
            labelStyle: TextStyle(color: AppColors.textSecondary),
            hintText: 'Enter 8-digit invite code',
            hintStyle: TextStyle(color: AppColors.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7C3AED)),
            onPressed: () async {
              final code = codeCtrl.text.trim();
              if (code.isNotEmpty) {
                Navigator.pop(context);
                final community = await ApiService().joinPrivateCommunity(code);
                if (community != null) {
                  _loadCommunities();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Successfully joined private group "${community.name}"!', style: GoogleFonts.outfit()),
                      backgroundColor: AppColors.onlineGreen,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Failed to join. Please check your invite code.', style: GoogleFonts.outfit()),
                      backgroundColor: AppColors.accentRed,
                    ),
                  );
                }
              }
            },
            child: Text('Join', style: TextStyle(color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }
}
