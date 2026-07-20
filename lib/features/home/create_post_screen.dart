import 'dart:io' as io;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/api_service.dart';
import '../creation/media_editor_suite.dart';
import '../creation/advanced_post_settings_screen.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  XFile? _imageFile;
  final TextEditingController _contentController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  
  bool _isSharing = false;
  String? _errorMessage;
  Map<String, dynamic>? _editorResult;

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 85,
      );
      if (file != null) {
        setState(() {
          _imageFile = file;
          _errorMessage = null;
        });

        // Open Media Editor Suite
        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MediaEditorSuite(
                mediaFile: file,
                isVideo: false,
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
        _errorMessage = 'Failed to pick image: $e';
      });
    }
  }

  void _openAdvancedSettings() {
    final contentText = _contentController.text.trim();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdvancedPostSettingsScreen(
          initialCaption: contentText,
          onPublish: (metadata) => _sharePostWithMetadata(metadata),
        ),
      ),
    );
  }

  Future<void> _sharePostWithMetadata(Map<String, dynamic> metadata) async {
    final contentText = (metadata['caption'] as String?)?.trim() ?? _contentController.text.trim();
    if (contentText.isEmpty && _imageFile == null) {
      setState(() {
        _errorMessage = 'Post content cannot be empty.';
      });
      return;
    }

    setState(() {
      _isSharing = true;
      _errorMessage = null;
    });

    try {
      List<String>? mediaUrls;
      
      // Upload image first if present
      if (_imageFile != null) {
        final uploadedUrl = await ApiService().uploadFile(_imageFile!);
        if (uploadedUrl == null) {
          setState(() {
            _isSharing = false;
            _errorMessage = 'Failed to upload image. Please try again.';
          });
          return;
        }
        mediaUrls = [uploadedUrl];
      }

      // Create post with full metadata
      final audioTrack = _editorResult?['audioTrack'] as AudioTrack?;
      final post = await ApiService().createPost(
        contentText,
        mediaUrls: mediaUrls,
        location: metadata['location'] as String?,
        collaborators: metadata['collaborators'] as List<String>?,
        audioTrackTitle: audioTrack?.title,
        soundEnabled: _editorResult?['soundEnabled'] ?? true,
        hideLikesCount: metadata['hideLikesCount'] ?? false,
        disableComments: metadata['disableComments'] ?? false,
        filterName: _editorResult?['filterName'],
      );

      if (post != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Post shared successfully! 📸✨',
                style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              backgroundColor: AppColors.onlineGreen,
            ),
          );
          Navigator.pop(context, true); // Pop out to feed
          Navigator.pop(context, true);
        }
      } else {
        setState(() {
          _isSharing = false;
          _errorMessage = 'Failed to create post. Please try again.';
        });
      }
    } catch (e) {
      setState(() {
        _isSharing = false;
        _errorMessage = 'Error: $e';
      });
    }
  }
      setState(() {
        _isSharing = false;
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
          'Create Post',
          style: _outfit(20, FontWeight.w800, AppColors.textPrimary),
        ),
        actions: [
          if (!_isSharing)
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
        child: SingleChildScrollView(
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

              // Post description text input
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border, width: 1.5),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: TextField(
                  controller: _contentController,
                  maxLines: 6,
                  style: _outfit(15, FontWeight.w500, AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: "What's on your mind? Share updates, links, or ideas...",
                    hintStyle: _outfit(15, FontWeight.w400, AppColors.textMuted),
                    border: InputBorder.none,
                  ),
                ),
              ),

              SizedBox(height: 24),

              // Image upload/selector card
              Text(
                'Add Photo',
                style: _outfit(14, FontWeight.w700, AppColors.textSecondary),
              ),
              SizedBox(height: 8),
              
              if (_imageFile != null)
                Stack(
                  alignment: Alignment.topRight,
                  children: [
                    Container(
                      height: 260,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border, width: 1.5),
                      ),
                      clipBehavior: Clip.hardEdge,
                      child: kIsWeb
                          ? Image.network(
                              _imageFile!.path,
                              fit: BoxFit.cover,
                            )
                          : Image.file(
                              io.File(_imageFile!.path),
                              fit: BoxFit.cover,
                            ),
                    ),
                    if (!_isSharing)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _imageFile = null;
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
              else
                GestureDetector(
                  onTap: () {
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
                              leading: Icon(Icons.photo_library_rounded, color: AppColors.textPrimary),
                              title: Text('Choose from Gallery', style: GoogleFonts.outfit(color: AppColors.textPrimary)),
                              onTap: () {
                                Navigator.pop(context);
                                _pickImage(ImageSource.gallery);
                              },
                            ),
                            ListTile(
                              leading: Icon(Icons.camera_alt_rounded, color: AppColors.textPrimary),
                              title: Text('Take a Photo', style: GoogleFonts.outfit(color: AppColors.textPrimary)),
                              onTap: () {
                                Navigator.pop(context);
                                _pickImage(ImageSource.camera);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  child: Container(
                    height: 160,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border, width: 1.5),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate_rounded,
                          size: 36,
                          color: AppColors.textSecondary.withOpacity(0.5),
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Upload photo to go with post',
                          style: _outfit(13, FontWeight.w500, AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),

              SizedBox(height: 36),

              // Sharing/Publishing loading indicator
              if (_isSharing)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
                      ),
                    ),
                    SizedBox(height: 16),
                    Center(
                      child: Text(
                        'Sharing post to feed...',
                        style: _outfit(14, FontWeight.w600, AppColors.textSecondary),
                      ),
                    ),
                  ],
                )
              else
                GestureDetector(
                  onTap: _sharePost,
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
                        'SHARE POST 📸',
                        style: _outfit(15, FontWeight.w700, AppColors.textPrimary),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
