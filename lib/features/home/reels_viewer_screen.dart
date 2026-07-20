import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import '../../data/models/models.dart';
import '../../data/services/api_service.dart';

class ReelsViewerScreen extends StatefulWidget {
  final List<ReelModel> reels;
  final int initialIndex;

  const ReelsViewerScreen({
    super.key,
    required this.reels,
    required this.initialIndex,
  });

  @override
  State<ReelsViewerScreen> createState() => _ReelsViewerScreenState();
}

class _ReelsViewerScreenState extends State<ReelsViewerScreen> {
  late PageController _pageController;
  late int _currentIndex;
  late List<ReelModel> _reelsList;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _reelsList = List.from(widget.reels);
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // PageView for vertical swiping
          PageView.builder(
            scrollDirection: Axis.vertical,
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            itemCount: _reelsList.length,
            itemBuilder: (context, index) {
              return ReelPage(
                reel: _reelsList[index],
                isPlaying: index == _currentIndex,
                onReelUpdated: (updatedReel) {
                  setState(() {
                    _reelsList[index] = updatedReel;
                  });
                },
              );
            },
          ),
          
          // Top Bar (Back button, Title)
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 10,
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 22),
                  onPressed: () => Navigator.pop(context),
                ),
                SizedBox(width: 8),
                Text(
                  'Public Reels',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    shadows: [
                      Shadow(
                        blurRadius: 10,
                        color: Colors.black.withOpacity(0.6),
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ReelPage extends StatefulWidget {
  final ReelModel reel;
  final bool isPlaying;
  final ValueChanged<ReelModel> onReelUpdated;

  const ReelPage({
    super.key,
    required this.reel,
    required this.isPlaying,
    required this.onReelUpdated,
  });

  @override
  State<ReelPage> createState() => _ReelPageState();
}

class _ReelPageState extends State<ReelPage> with SingleTickerProviderStateMixin {
  VideoPlayerController? _videoController;
  bool _isInitialized = false;
  bool _isMuted = true; // Default to muted for web autoplay compatibility
  bool _showPlayPauseOverlay = false;
  bool _localLiked = false;
  late int _localLikesCount;
  bool _localFollowing = false;
  bool _isLoadingFollow = false;
  bool _viewIncremented = false;
  
  late AnimationController _likeAnimController;
  late Animation<double> _likeScaleAnimation;

  @override
  void initState() {
    super.initState();
    _localLiked = widget.reel.isLiked;
    _localLikesCount = widget.reel.likesCount;
    _localFollowing = widget.reel.creator.isFollowing;

    _likeAnimController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _likeScaleAnimation = Tween<double>(begin: 0.0, end: 1.2).animate(
      CurvedAnimation(parent: _likeAnimController, curve: Curves.bounceOut),
    );

    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    try {
      final uri = Uri.parse(widget.reel.videoUrl);
      _videoController = VideoPlayerController.networkUrl(uri);
      
      await _videoController!.initialize();
      await _videoController!.setLooping(true);
      await _videoController!.setVolume(_isMuted ? 0 : 1);
      
      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
        
        if (widget.isPlaying) {
          _videoController!.play();
          _incrementViewOnce();
        }
      }
    } catch (e) {
      debugPrint('Error initializing video: $e');
    }
  }

  void _incrementViewOnce() {
    if (_viewIncremented) return;
    _viewIncremented = true;
    ApiService().incrementReelView(widget.reel.id);
  }

  @override
  void didUpdateWidget(covariant ReelPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    // Play or pause based on page focus
    if (_videoController != null && _isInitialized) {
      if (widget.isPlaying) {
        _videoController!.play();
        _incrementViewOnce();
      } else {
        _videoController!.pause();
      }
    }

    if (oldWidget.reel.creator.isFollowing != widget.reel.creator.isFollowing) {
      setState(() {
        _localFollowing = widget.reel.creator.isFollowing;
      });
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _likeAnimController.dispose();
    super.dispose();
  }

  void _togglePlayPause() {
    if (_videoController == null || !_isInitialized) return;
    
    setState(() {
      if (_videoController!.value.isPlaying) {
        _videoController!.pause();
        _showPlayPauseOverlay = true;
      } else {
        _videoController!.play();
        _showPlayPauseOverlay = true;
      }
    });

    Timer(const Duration(milliseconds: 650), () {
      if (mounted) {
        setState(() {
          _showPlayPauseOverlay = false;
        });
      }
    });
  }

  void _toggleMute() {
    if (_videoController == null) return;
    setState(() {
      _isMuted = !_isMuted;
      _videoController!.setVolume(_isMuted ? 0 : 1);
    });
  }

  void _toggleLike() {
    setState(() {
      _localLiked = !_localLiked;
      if (_localLiked) {
        _localLikesCount += 1;
        _likeAnimController.forward().then((_) => _likeAnimController.reverse());
      } else {
        _localLikesCount -= 1;
      }
    });

    // Call API in the background to persist the like on server
    ApiService().likeReel(widget.reel.id, _localLiked).then((serverLiked) {
      if (serverLiked != _localLiked && mounted) {
        setState(() {
          _localLiked = serverLiked;
          if (_localLiked) {
            _localLikesCount = widget.reel.likesCount + (widget.reel.isLiked ? 0 : 1);
          } else {
            _localLikesCount = widget.reel.likesCount - (widget.reel.isLiked ? 1 : 0);
          }
        });
      }
    });

    widget.onReelUpdated(
      ReelModel(
        id: widget.reel.id,
        videoUrl: widget.reel.videoUrl,
        thumbnailUrl: widget.reel.thumbnailUrl,
        caption: widget.reel.caption,
        likesCount: _localLikesCount,
        isLiked: _localLiked,
        creator: widget.reel.creator,
      ),
    );
  }

  Future<void> _toggleFollow() async {
    if (_isLoadingFollow) return;
    setState(() {
      _isLoadingFollow = true;
    });

    final success = _localFollowing
        ? await ApiService().unfollowUser(widget.reel.creator.id)
        : await ApiService().followUser(widget.reel.creator.id);

    if (success && mounted) {
      setState(() {
        _localFollowing = !_localFollowing;
      });

      // Update the main model creator follow state
      final updatedCreator = UserModel(
        id: widget.reel.creator.id,
        name: widget.reel.creator.name,
        handle: widget.reel.creator.handle,
        avatarUrl: widget.reel.creator.avatarUrl,
        coverUrl: widget.reel.creator.coverUrl,
        bio: widget.reel.creator.bio,
        quote: widget.reel.creator.quote,
        location: widget.reel.creator.location,
        interests: widget.reel.creator.interests,
        tags: widget.reel.creator.tags,
        followers: widget.reel.creator.followers + (_localFollowing ? 1 : -1),
        following: widget.reel.creator.following,
        posts: widget.reel.creator.posts,
        isOnline: widget.reel.creator.isOnline,
        isVerified: widget.reel.creator.isVerified,
        isFollowing: _localFollowing,
        activityLevel: widget.reel.creator.activityLevel,
        activityLabel: widget.reel.creator.activityLabel,
        gender: widget.reel.creator.gender,
        nakshatra: widget.reel.creator.nakshatra,
        pada: widget.reel.creator.pada,
      );

      widget.onReelUpdated(
        ReelModel(
          id: widget.reel.id,
          videoUrl: widget.reel.videoUrl,
          thumbnailUrl: widget.reel.thumbnailUrl,
          caption: widget.reel.caption,
          likesCount: _localLikesCount,
          isLiked: _localLiked,
          creator: updatedCreator,
        ),
      );
    }

    if (mounted) {
      setState(() {
        _isLoadingFollow = false;
      });
    }
  }

  void _navigateToProfile() {
    _videoController?.pause();
    Navigator.pushNamed(
      context,
      '/profile',
      arguments: {
        'user': widget.reel.creator,
        'isOwnProfile': widget.reel.creator.id == ApiService().currentUser?.id,
      },
    ).then((_) {
      if (widget.isPlaying && mounted) {
        _videoController?.play();
      }
    });
  }

  Future<void> _confirmDeleteReel() async {
    _videoController?.pause();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF13132B),
        title: Text('Delete Reel?', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to permanently delete this reel?', style: GoogleFonts.outfit(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel', style: const TextStyle(color: Colors.white54))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Delete', style: const TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm == true) {
      final success = await ApiService().deleteReel(widget.reel.id);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Reel deleted successfully', style: GoogleFonts.outfit()),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.pop(context, true); // Pop out of reels viewer with refresh signal
      }
    } else {
      if (widget.isPlaying && mounted) {
        _videoController?.play();
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Video Player or Loading/Thumbnail (background tap target for play/pause)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _togglePlayPause,
          onDoubleTap: _toggleMute,
          child: _isInitialized && _videoController != null
              ? Center(
                  child: AspectRatio(
                    aspectRatio: _videoController!.value.aspectRatio,
                    child: VideoPlayer(_videoController!),
                  ),
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      widget.reel.thumbnailUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(color: Colors.black),
                    ),
                    Center(
                      child: kIsWeb
                          ? Icon(
                              Icons.play_circle_outline_rounded,
                              size: 72,
                              color: Colors.white.withOpacity(0.85),
                            )
                          : CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                    ),
                  ],
                ),
        ),
        
        // Bottom Shadow Gradient for Text Readability (IgnorePointer ensures buttons receive clicks)
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withOpacity(0.6),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withOpacity(0.7),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.2, 0.7, 1.0],
                ),
              ),
            ),
          ),
        ),

          // Play/Pause Overlay Animation Icon
          if (_showPlayPauseOverlay)
            Center(
              child: AnimatedOpacity(
                opacity: _showPlayPauseOverlay ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _videoController?.value.isPlaying == true
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    color: Colors.white,
                    size: 40,
                  ),
                ),
              ),
            ),

          // double tap heart animation overlay
          Center(
            child: ScaleTransition(
              scale: _likeScaleAnimation,
              child: Icon(
                Icons.favorite_rounded,
                color: Color(0xFFEF4444),
                size: 100,
              ),
            ),
          ),

          // Bottom Left Overlay details (Creator, caption)
          Positioned(
            left: 16,
            bottom: 24,
            right: 80, // Leave space for Right Actions
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: _navigateToProfile,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Mini Avatar
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                          gradient: LinearGradient(
                            colors: [Color(0xFF7C3AED), Color(0xFFEF4444)],
                          ),
                        ),
                        child: ClipOval(
                          child: widget.reel.creator.avatarUrl != null &&
                                  widget.reel.creator.avatarUrl!.length > 1
                              ? Image.network(
                                  widget.reel.creator.avatarUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Center(
                                    child: Text(
                                      widget.reel.creator.name.isNotEmpty
                                          ? widget.reel.creator.name[0]
                                          : '?',
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                )
                              : Center(
                                  child: Text(
                                    widget.reel.creator.name.isNotEmpty
                                        ? widget.reel.creator.name[0]
                                        : '?',
                                    style: GoogleFonts.outfit(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      SizedBox(width: 8),
                      // Creator name & handle
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.reel.creator.name,
                            style: GoogleFonts.outfit(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            widget.reel.creator.handle,
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 10),
                // Caption
                Text(
                  widget.reel.caption,
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.white,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Action Overlay Bar (Right hand side)
          Positioned(
            right: 16,
            bottom: 30,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Profile Avatar & Follow Button
                Stack(
                  alignment: Alignment.bottomCenter,
                  clipBehavior: Clip.none,
                  children: [
                    GestureDetector(
                      onTap: _navigateToProfile,
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFEF4444), width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.3),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: widget.reel.creator.avatarUrl != null &&
                                  widget.reel.creator.avatarUrl!.length > 1
                              ? Image.network(
                                  widget.reel.creator.avatarUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: Colors.grey[900],
                                    child: Icon(Icons.person, color: Colors.white, size: 24),
                                  ),
                                )
                              : Container(
                                  color: Colors.blueGrey[800],
                                  child: Center(
                                    child: Text(
                                      widget.reel.creator.name.isNotEmpty
                                          ? widget.reel.creator.name[0].toUpperCase()
                                          : '?',
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 20,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    // Follow toggle button
                    if (widget.reel.creator.id != ApiService().currentUser?.id)
                      Positioned(
                        bottom: -8,
                        child: GestureDetector(
                          onTap: _toggleFollow,
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFF7C3AED), Color(0xFFEF4444)],
                              ),
                              border: Border.all(color: Colors.black, width: 1.5),
                            ),
                            child: Center(
                              child: _isLoadingFollow
                                  ? SizedBox(
                                      width: 10,
                                      height: 10,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    )
                                  : Icon(
                                      _localFollowing ? Icons.check_rounded : Icons.add_rounded,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 26),

                // Like Button
                IconButton(
                  icon: Icon(
                    _localLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: _localLiked ? const Color(0xFFEF4444) : Colors.white,
                    size: 32,
                  ),
                  onPressed: _toggleLike,
                ),
                Text(
                  _localLikesCount.toString(),
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 18),

                // Volume / Mute Button
                IconButton(
                  icon: Icon(
                    _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                  onPressed: _toggleMute,
                ),
                Text(
                  _isMuted ? 'Muted' : 'Volume',
                  style: GoogleFonts.outfit(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 18),

                // Share Button (mock share)
                IconButton(
                  icon: Icon(
                    Icons.reply_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Reel link copied to clipboard!', style: GoogleFonts.outfit()),
                        backgroundColor: const Color(0xFF7C3AED),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                ),
                Text(
                  'Share',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                // Delete Button (if own reel)
                if (widget.reel.creator.id == ApiService().currentUser?.id) ...[
                  const SizedBox(height: 18),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.redAccent,
                      size: 32,
                    ),
                    onPressed: _confirmDeleteReel,
                  ),
                  Text(
                    'Delete',
                    style: GoogleFonts.outfit(
                      color: Colors.redAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
