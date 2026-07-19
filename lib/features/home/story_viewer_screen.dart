import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/models/models.dart';
import '../../data/services/api_service.dart';
import '../../data/services/websocket_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ══════════════════════════════════════════════════════════════════════════════
// Instagram-Style Story Viewer Screen
// ══════════════════════════════════════════════════════════════════════════════

class StoryViewerScreen extends StatefulWidget {
  /// All stories grouped by user: [[user1story1, user1story2], [user2story1...]]
  final List<List<StoryModel>> userStories;
  final int initialUserIndex;

  const StoryViewerScreen({
    super.key,
    required this.userStories,
    this.initialUserIndex = 0,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen>
    with TickerProviderStateMixin {
  late final PageController _pageController;
  int _currentUserIndex = 0;
  int _currentStoryIndex = 0;

  // Per-story progress animation
  AnimationController? _progressCtrl;
  static const _storyDuration = Duration(seconds: 6);

  final TextEditingController _replyCtrl = TextEditingController();
  bool _isPaused = false;

  static const List<List<Color>> _gradients = [
    [Color(0xFF7C3AED), Color(0xFF4C1D95)],
    [Color(0xFFB91C1C), Color(0xFF7F1D1D)],
    [Color(0xFF0EA5E9), Color(0xFF1E3A8A)],
    [Color(0xFF059669), Color(0xFF14532D)],
    [Color(0xFFF59E0B), Color(0xFF92400E)],
    [Color(0xFFEC4899), Color(0xFF831843)],
  ];

  @override
  void initState() {
    super.initState();
    _currentUserIndex = widget.initialUserIndex;
    _pageController = PageController(initialPage: widget.initialUserIndex);
    _startStory();
  }

  @override
  void dispose() {
    _progressCtrl?.dispose();
    _pageController.dispose();
    _replyCtrl.dispose();
    super.dispose();
  }

  List<StoryModel> get _currentUserStories =>
      widget.userStories[_currentUserIndex];

  StoryModel get _currentStory =>
      _currentUserStories[_currentStoryIndex];

  void _startStory() {
    _progressCtrl?.dispose();
    _progressCtrl = AnimationController(vsync: this, duration: _storyDuration);
    _progressCtrl!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _nextStory();
      }
    });
    _progressCtrl!.forward();
    _markStoryAsSeen();
  }

  Future<void> _markStoryAsSeen() async {
    final story = _currentStory;
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getStringList('seen_stories') ?? [];
    if (!seen.contains(story.id)) {
      seen.add(story.id);
      await prefs.setStringList('seen_stories', seen);
    }
  }

  void _nextStory() {
    if (_currentStoryIndex < _currentUserStories.length - 1) {
      setState(() => _currentStoryIndex++);
      _startStory();
    } else {
      _nextUser();
    }
  }

  void _prevStory() {
    if (_currentStoryIndex > 0) {
      setState(() => _currentStoryIndex--);
      _startStory();
    } else {
      _prevUser();
    }
  }

  void _nextUser() {
    if (_currentUserIndex < widget.userStories.length - 1) {
      setState(() {
        _currentUserIndex++;
        _currentStoryIndex = 0;
      });
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      _startStory();
    } else {
      Navigator.pop(context);
    }
  }

  void _prevUser() {
    if (_currentUserIndex > 0) {
      setState(() {
        _currentUserIndex--;
        _currentStoryIndex = 0;
      });
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      _startStory();
    }
  }

  void _pause() {
    if (!_isPaused) {
      _progressCtrl?.stop();
      setState(() => _isPaused = true);
    }
  }

  void _resume() {
    if (_isPaused) {
      _progressCtrl?.forward();
      setState(() => _isPaused = false);
    }
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  List<Color> _gradientForIndex(int i) =>
      _gradients[i % _gradients.length];

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: true,
        body: PageView.builder(
          controller: _pageController,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.userStories.length,
          itemBuilder: (_, pageIndex) {
            if (pageIndex != _currentUserIndex) {
              return const SizedBox.shrink();
            }
            return _buildStoryPage(context);
          },
        ),
      ),
    );
  }

  Widget _buildStoryPage(BuildContext context) {
    final story = _currentStory;
    final creator = story.creator;
    final userIndex = _currentUserIndex;
    final stories = _currentUserStories;
    final currentUser = ApiService().currentUser;
    final isOwn = creator.id == currentUser?.id;
    final gradient = _gradientForIndex(userIndex);

    return GestureDetector(
      onLongPressStart: (_) {
        _pause();
        setState(() => _isPaused = true);
      },
      onLongPressEnd: (_) {
        _resume();
      },
      onTapDown: (details) {
        final screenW = MediaQuery.of(context).size.width;
        if (details.localPosition.dx < screenW / 2) {
          _prevStory();
        } else {
          _nextStory();
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Background ──────────────────────────────────────────────
          if (story.mediaUrl != null && story.mediaUrl!.isNotEmpty)
            story.mediaUrl!.startsWith('[IMAGE] ')
                ? () {
                    final parts = story.mediaUrl!.split('base64,');
                    if (parts.length < 2) return Container(decoration: BoxDecoration(gradient: LinearGradient(colors: gradient)));
                    return Image.memory(
                      base64Decode(parts[1]),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(decoration: BoxDecoration(gradient: LinearGradient(colors: gradient))),
                    );
                  }()
                : Image.network(
                    story.mediaUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: gradient,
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
                  colors: gradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),

          // ── Dark scrim ───────────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0x88000000), Colors.transparent, Color(0xCC000000)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.45, 1.0],
              ),
            ),
          ),

          // ── Story Content (center text) ──────────────────────────────
          if (story.content.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Text(
                  story.content,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    shadows: [Shadow(color: Colors.black.withValues(alpha: 0.7), blurRadius: 12)],
                  ),
                ),
              ),
            ),

          // ── Top: Progress Bars + Creator Info + Close ────────────────
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 12,
            right: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Progress bars
                Row(
                  children: List.generate(stories.length, (i) {
                    return Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        height: 2.8,
                        child: i < _currentStoryIndex
                            ? Container(color: Colors.white)
                            : i == _currentStoryIndex
                                ? AnimatedBuilder(
                                    animation: _progressCtrl!,
                                    builder: (_, __) => LinearProgressIndicator(
                                      value: _progressCtrl!.value,
                                      backgroundColor: Colors.white30,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      minHeight: 2.8,
                                    ),
                                  )
                                : Container(color: Colors.white30),
                      ),
                    );
                  }),
                ),
                SizedBox(height: 12),
                // Creator info + close
                Row(
                  children: [
                    // Avatar
                    CircleAvatar(
                      radius: 20,
                      backgroundImage: creator.avatarUrl != null && creator.avatarUrl!.length > 1
                          ? NetworkImage(creator.avatarUrl!)
                          : null,
                      backgroundColor: const Color(0xFF7C3AED),
                      child: creator.avatarUrl == null || creator.avatarUrl!.length <= 1
                          ? Text(
                              creator.name.isNotEmpty ? creator.name[0].toUpperCase() : '?',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            )
                          : null,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            creator.name,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              shadows: [Shadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 8)],
                            ),
                          ),
                          Text(
                            _timeAgo(story.createdAt),
                            style: GoogleFonts.outfit(color: Colors.white60, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    // Delete own story
                    if (isOwn)
                      GestureDetector(
                        onTap: () async {
                          _pause();
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              backgroundColor: AppColors.surfaceLight,
                              title: Text('Delete Story?', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel', style: TextStyle(color: Colors.white54))),
                                TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Delete', style: TextStyle(color: Colors.red))),
                              ],
                            ),
                          );
                          if (confirm == true) {
                            await ApiService().deleteStory(story.id);
                            if (context.mounted) Navigator.pop(context, true);
                          } else {
                            _resume();
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          child: Icon(Icons.delete_outline, color: Colors.white70, size: 22),
                        ),
                      ),
                    // ✨ Add to Highlight (own stories)
                    if (isOwn)
                      GestureDetector(
                        onTap: () {
                          _pause();
                          _showAddToHighlightSheet(context, story);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          child: Icon(Icons.star_border_rounded, color: Colors.white70, size: 22),
                        ),
                      ),
                    // Close
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        child: Icon(Icons.close, color: Colors.white, size: 24),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── Bottom: Reply bar ────────────────────────────────────────
          if (!isOwn)
            Positioned(
              bottom: MediaQuery.of(context).padding.bottom + 16,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: Colors.white30, width: 1),
                      ),
                      child: TextField(
                        controller: _replyCtrl,
                        style: GoogleFonts.outfit(color: Colors.white, fontSize: 15),
                        onTap: () { _pause(); },
                        decoration: InputDecoration(
                          hintText: 'Reply to ${creator.name.split(' ')[0]}...',
                          hintStyle: GoogleFonts.outfit(color: Colors.white54, fontSize: 15),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 10),
                  GestureDetector(
                    onTap: () {
                      final text = _replyCtrl.text.trim();
                      if (text.isNotEmpty) {
                        _replyCtrl.clear();
                        FocusScope.of(context).unfocus();
                        _resume();
                        WebSocketService().sendMessage(creator.id, 'Replying to story: $text');
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('Reply sent! ❤️', style: GoogleFonts.outfit()),
                          backgroundColor: const Color(0xFF7C3AED),
                          duration: const Duration(seconds: 2),
                        ));
                      }
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)],
                        ),
                      ),
                      child: Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),

          // ── Swipe nav zones (left/right transparent) ─────────────────
          // handled by GestureDetector onTapDown above
        ],
      ),
    );
  }

  void _showAddToHighlightSheet(BuildContext context, StoryModel story) async {
    final highlights = await ApiService().fetchHighlights(story.userId);
    _resume();
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _HighlightPickerSheet(story: story, highlights: highlights),
    );
  }
}

// ── Highlight Picker Bottom Sheet ─────────────────────────────────────────────
class _HighlightPickerSheet extends StatefulWidget {
  final StoryModel story;
  final List<HighlightModel> highlights;
  const _HighlightPickerSheet({required this.story, required this.highlights});

  @override
  State<_HighlightPickerSheet> createState() => _HighlightPickerSheetState();
}

class _HighlightPickerSheetState extends State<_HighlightPickerSheet> {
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
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Add to Highlight', style: GoogleFonts.outfit(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          // Existing highlights
          if (widget.highlights.isNotEmpty) ...[
            Text('Existing Highlights', style: GoogleFonts.outfit(color: Colors.white54, fontSize: 13)),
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
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFF7C3AED), width: 2),
                              color: const Color(0xFF1E1E3A),
                            ),
                            child: ClipOval(
                              child: h.coverUrl != null
                                  ? Image.network(h.coverUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.star, color: Colors.white54))
                                  : Icon(Icons.star, color: const Color(0xFF7C3AED)),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(h.title, style: GoogleFonts.outfit(color: Colors.white70, fontSize: 11), overflow: TextOverflow.ellipsis, maxLines: 1, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
          // Create new
          Text('Create New Highlight', style: GoogleFonts.outfit(color: Colors.white54, fontSize: 13)),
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
