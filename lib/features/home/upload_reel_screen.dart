import 'dart:io' as io;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/api_service.dart';
import '../creation/media_editor_suite.dart';
import '../creation/advanced_post_settings_screen.dart';

class UploadReelScreen extends StatefulWidget {
  const UploadReelScreen({super.key});

  @override
  State<UploadReelScreen> createState() => _UploadReelScreenState();
}

class _UploadReelScreenState extends State<UploadReelScreen> {
  XFile? _videoFile;
  VideoPlayerController? _videoController;
  XFile? _thumbnailFile;
  final TextEditingController _captionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  String? _errorMessage;
  Map<String, dynamic>? _editorResult;

  @override
  void dispose() {
    _videoController?.dispose();
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickVideo(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickVideo(
        source: source,
        maxDuration: const Duration(seconds: 60),
      );
      if (file != null) {
        // Initialize video player preview
        final controller = kIsWeb
            ? VideoPlayerController.networkUrl(Uri.parse(file.path))
            : VideoPlayerController.file(io.File(file.path));
        await controller.initialize();
        
        setState(() {
          _videoFile = file;
          _videoController?.dispose();
          _videoController = controller;
          _errorMessage = null;
        });
        
        controller.setLooping(true);
        controller.play();

        // Open Media Editor Suite for Video Filtering, Audio & Trimming
        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MediaEditorSuite(
                mediaFile: file,
                isVideo: true,
                onComplete: (result) {
                  setState(() => _editorResult = result);
                  Navigator.pop(context);
                },
              ),
            ),
          );
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to pick or initialize video: $e';
      });
    }
  }

  Future<void> _pickThumbnail() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (file != null) {
        setState(() {
          _thumbnailFile = file;
        });
      }
    } catch (e) {
      debugPrint('Failed to pick thumbnail: $e');
    }
  }

  void _openAdvancedSettings() {
    final captionText = _captionController.text.trim();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdvancedPostSettingsScreen(
          initialCaption: captionText,
          onPublish: (metadata) => _uploadReelWithMetadata(metadata),
        ),
      ),
    );
  }

  Future<void> _uploadReelWithMetadata(Map<String, dynamic> metadata) async {
    if (_videoFile == null || _isUploading) return;

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.0;
      _errorMessage = null;
    });

    try {
      final caption = (metadata['caption'] as String?)?.trim() ?? _captionController.text.trim();
      final result = await ApiService().uploadReel(
        _videoFile!,
        caption,
        thumbnailFile: _thumbnailFile,
        onProgress: (sent, total) {
          if (total > 0) {
            setState(() {
              _uploadProgress = sent / total;
            });
          }
        },
      );

      if (result != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Reel uploaded successfully! 🎬✨',
                style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              backgroundColor: AppColors.onlineGreen,
            ),
          );
          Navigator.pop(context, true);
        }
      } else {
        setState(() {
          _isUploading = false;
          _errorMessage = 'Upload failed. Please try again.';
        });
      }
    } catch (e) {
      setState(() {
        _isUploading = false;
        _errorMessage = 'Error: $e';
      });
    }
  }

  TextStyle _outfit(double size, FontWeight weight, Color color) {
    return GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Create Reel',
          style: _outfit(20, FontWeight.w800, AppColors.textPrimary),
        ),
        actions: [
          if (_videoFile != null && !_isUploading)
            TextButton(
              onPressed: _openAdvancedSettings,
              child: Text(
                'Next',
                style: _outfit(16, FontWeight.w700, const Color(0xFF7C3AED)),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              // Error banner
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.accentRed.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.accentRed.withOpacity(0.3)),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: _outfit(14, FontWeight.w500, AppColors.accentRed),
                  ),
                ),
                SizedBox(height: 20),
              ],

              // Video preview or picker box
              AspectRatio(
                aspectRatio: 9 / 16,
                child: Container(
                  height: 380,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border, width: 1.5),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: _videoController != null && _videoController!.value.isInitialized
                      ? Stack(
                          alignment: Alignment.center,
                          children: [
                            GestureDetector(
                              onTap: () {
                                if (_videoController!.value.isPlaying) {
                                  _videoController!.pause();
                                } else {
                                  _videoController!.play();
                                }
                                setState(() {});
                              },
                              child: VideoPlayer(_videoController!),
                            ),
                            if (!_videoController!.value.isPlaying)
                              IgnorePointer(
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.black38,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.play_arrow_rounded,
                                    size: 40,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            if (!_isUploading)
                              Positioned(
                                top: 12,
                                right: 12,
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _videoFile = null;
                                      _videoController?.dispose();
                                      _videoController = null;
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.video_library_rounded,
                              size: 48,
                              color: AppColors.textSecondary.withOpacity(0.5),
                            ),
                            SizedBox(height: 16),
                            Text(
                              'Select a short video to share',
                              style: _outfit(14, FontWeight.w500, AppColors.textSecondary),
                              textAlign: TextAlign.center,
                            ),
                            SizedBox(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: AppColors.border),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  ),
                                  onPressed: () => _pickVideo(ImageSource.gallery),
                                  icon: Icon(Icons.photo_library_rounded, color: AppColors.textPrimary, size: 18),
                                  label: Text(
                                    'Gallery',
                                    style: _outfit(14, FontWeight.w600, AppColors.textPrimary),
                                  ),
                                ),
                                SizedBox(width: 12),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: AppColors.border),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  ),
                                  onPressed: () => _pickVideo(ImageSource.camera),
                                  icon: Icon(Icons.videocam_rounded, color: AppColors.textPrimary, size: 18),
                                  label: Text(
                                    'Camera',
                                    style: _outfit(14, FontWeight.w600, AppColors.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
              ),

              if (_videoFile != null) ...[
                SizedBox(height: 24),
                Text(
                  'Cover / Thumbnail',
                  style: _outfit(14, FontWeight.w700, AppColors.textSecondary),
                ),
                SizedBox(height: 8),
                GestureDetector(
                  onTap: _isUploading ? null : _pickThumbnail,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border, width: 1.5),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _thumbnailFile != null
                              ? (kIsWeb
                                  ? Image.network(
                                      _thumbnailFile!.path,
                                      width: 50,
                                      height: 50,
                                      fit: BoxFit.cover,
                                    )
                                  : Image.file(
                                      io.File(_thumbnailFile!.path),
                                      width: 50,
                                      height: 50,
                                      fit: BoxFit.cover,
                                    ))
                              : Container(
                                  width: 50,
                                  height: 50,
                                  color: AppColors.border.withOpacity(0.5),
                                  child: Icon(
                                    Icons.video_camera_back_rounded,
                                    color: AppColors.textMuted,
                                    size: 24,
                                  ),
                                ),
                        ),
                        SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _thumbnailFile != null ? 'Custom cover selected' : 'Auto-extracted cover',
                                style: _outfit(14, FontWeight.w600, AppColors.textPrimary),
                              ),
                              SizedBox(height: 2),
                              Text(
                                _thumbnailFile != null 
                                    ? 'Tap to change cover image' 
                                    : 'Tap to choose custom thumbnail from gallery',
                                style: _outfit(12, FontWeight.w500, AppColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                        if (_thumbnailFile != null && !_isUploading)
                          IconButton(
                            icon: Icon(Icons.delete_rounded, color: AppColors.accentRed, size: 20),
                            onPressed: () {
                              setState(() {
                                _thumbnailFile = null;
                              });
                            },
                          )
                        else
                          Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textMuted,
                          ),
                      ],
                    ),
                  ),
                ),
              ],

              SizedBox(height: 24),

              // Caption input box
              Text(
                'Caption',
                style: _outfit(14, FontWeight.w700, AppColors.textSecondary),
              ),
              SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border, width: 1.5),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: TextField(
                  controller: _captionController,
                  maxLines: 3,
                  style: _outfit(14, FontWeight.w500, AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Write a caption, add tags (#vibes, #life)...',
                    hintStyle: _outfit(14, FontWeight.w400, AppColors.textMuted),
                    border: InputBorder.none,
                  ),
                ),
              ),

              SizedBox(height: 32),

              // Upload progress indicator
              if (_isUploading)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LinearProgressIndicator(
                      value: _uploadProgress,
                      backgroundColor: AppColors.surfaceLight,
                      color: const Color(0xFF7C3AED),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        'Uploading Reel... ${(_uploadProgress * 100).toInt()}%',
                        style: _outfit(13, FontWeight.w600, AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (_isUploading)
          Positioned.fill(
            child: Container(
              color: Colors.black.withOpacity(0.6),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Color(0xFF7C3AED)),
                    const SizedBox(height: 20),
                    Text(
                      'Uploading Reel... ${(_uploadProgress * 100).toInt()}%',
                      style: _outfit(16, FontWeight.w700, Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  ),
);
}
}
