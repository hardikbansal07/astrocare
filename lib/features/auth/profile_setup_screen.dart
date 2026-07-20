import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/utils/webcam_helper.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/api_service.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen>
    with SingleTickerProviderStateMixin {
  // ── Controllers ────────────────────────────────────────────────────────────
  final _usernameController = TextEditingController();
  final _nameController = TextEditingController();
  final _bioController = TextEditingController();
  final _locationController = TextEditingController();
  final _quoteController = TextEditingController();
  final _scrollController = ScrollController();

  // ── State ──────────────────────────────────────────────────────────────────
  final Set<String> _selectedInterests = {};
  int _bioCharCount = 0;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  String? _selectedGender;
  int? _selectedNakshatra;
  int? _selectedPada = 1;
  bool _matchLifePartner = true;
  bool _matchBusinessPartner = true;
  bool _matchFriend = true;
  bool _isSaving = false;

  XFile? _pickedImage;
  Uint8List? _pickedImageBytes;
  List<dynamic> _locationSuggestions = [];

  Future<void> _pickImage(ImageSource source) async {
    try {
      if (source == ImageSource.camera && kIsWeb) {
        final dataUrl = await captureWebcamPhoto(context);
        if (dataUrl != null) {
          final base64Str = dataUrl.split(',').last;
          final bytes = base64Decode(base64Str);
          setState(() {
            _pickedImage = XFile.fromData(bytes, mimeType: 'image/jpeg');
            _pickedImageBytes = bytes;
          });
        }
        return;
      }

      final picker = ImagePicker();
      final image = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 75,
      );
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _pickedImage = image;
          _pickedImageBytes = bytes;
        });
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  final List<String> _nakshatras = [
    "Ashwini", "Bharani", "Krittika", "Rohini", "Mrigshira", "Ardra", "Punarvasu", "Pushya", "Ashlesha",
    "Magha", "Purva Phalguni", "Uttara Phalguni", "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha", "Jyestha",
    "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana", "Dhanishta", "Satabhisha", "Purva Bhadrapada", "Uttara Bhadrapada", "Revati"
  ];

  // ── Data ───────────────────────────────────────────────────────────────────
  final List<String> _interests = [
    'Astrology',
    'Kundli',
    'Tarot',
    'Vedic Science',
    'Palmistry',
    'Numerology',
    'Horoscopes',
    'Meditation',
    'Yoga',
    'Astronomy',
    'Design',
    'Photography',
    'Music',
    'Travel',
    'Tech',
    'Art',
    'Fitness',
    'Business',
    'Gaming',
    'Cooking',
    'Fashion',
    'Books',
  ];

  @override
  void initState() {
    super.initState();
    final currentUser = ApiService().currentUser;
    if (currentUser != null) {
      _usernameController.text = currentUser.handle.startsWith('@')
          ? currentUser.handle.substring(1)
          : currentUser.handle;
      _nameController.text = currentUser.name.startsWith('User ') && currentUser.name.length > 5
          ? ''
          : currentUser.name;
      _bioController.text = currentUser.bio;
      _locationController.text = currentUser.location;
      _selectedGender = currentUser.gender;
      _matchLifePartner = currentUser.matchLifePartner ?? true;
      _matchBusinessPartner = currentUser.matchBusinessPartner ?? true;
      _matchFriend = currentUser.matchFriend ?? true;
      if (currentUser.interests.isNotEmpty) {
        _selectedInterests.addAll(currentUser.interests);
      }
    }
    _bioCharCount = _bioController.text.length;
    _bioController.addListener(() {
      setState(() => _bioCharCount = _bioController.text.length);
    });
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _nameController.dispose();
    _bioController.dispose();
    _locationController.dispose();
    _quoteController.dispose();
    _scrollController.dispose();
    _animController.dispose();
    super.dispose();
  }

  // ── Avatar Picker Dialog ───────────────────────────────────────────────────
  void _showAvatarPickerDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              SizedBox(height: 20),

              Text(
                'Choose Photo',
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Select how you want to add your photo',
                style: GoogleFonts.outfit(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              SizedBox(height: 24),

              // Options
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildAvatarOption(
                    icon: Icons.camera_alt_rounded,
                    label: 'Camera',
                    color: AppColors.accentPurple,
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.camera);
                    },
                  ),
                  _buildAvatarOption(
                    icon: Icons.photo_library_rounded,
                    label: 'Gallery',
                    color: AppColors.accentAmber,
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.gallery);
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAvatarOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: color.withOpacity(0.35), width: 1.5),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          SizedBox(height: 8),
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
    );
  }

  // ── Continue Action ────────────────────────────────────────────────────────
  void _onContinue() async {
    if (_isSaving) return;
    HapticFeedback.lightImpact();

    final usernameText = _usernameController.text.trim().toLowerCase();
    if (usernameText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Username cannot be empty.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    
    final unameRegex = RegExp(r'^[a-z0-9_]+$');
    if (!unameRegex.hasMatch(usernameText)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Username can only contain lowercase letters, numbers, and underscores.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (usernameText.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Username must be at least 3 characters.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Full name cannot be empty.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (_selectedGender == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please select Gender.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final canPopBefore = Navigator.canPop(context);

    setState(() {
      _isSaving = true;
    });

    final currentUser = ApiService().currentUser;
    final isInitialSetup = currentUser == null || currentUser.gender == null;

    final initials = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()[0].toUpperCase()
        : 'U';

    String? avatarUrlString;
    if (_pickedImageBytes != null) {
      avatarUrlString = 'data:image/jpeg;base64,' + base64Encode(_pickedImageBytes!);
    }

    final updatedUser = await ApiService().updateProfile(
      username: usernameText,
      fullName: _nameController.text.trim(),
      bio: _bioController.text.trim(),
      location: _locationController.text.trim(),
      interests: _selectedInterests.join(', '),
      quote: _quoteController.text.trim(),
      avatarUrl: avatarUrlString ?? (currentUser?.avatarUrl ?? initials),
      gender: _selectedGender,
      nakshatra: _selectedNakshatra,
      pada: _selectedPada,
      matchLifePartner: _matchLifePartner,
      matchBusinessPartner: _matchBusinessPartner,
      matchFriend: _matchFriend,
    );

    if (mounted) {
      setState(() {
        _isSaving = false;
      });
      if (updatedUser != null) {
        if (!isInitialSetup && canPopBefore) {
          Navigator.pop(context);
        } else {
          Navigator.pushReplacementNamed(context, '/home');
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update profile. Username may already be taken.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── Header ──────────────────────────────────────────────────────
            SliverToBoxAdapter(child: _buildHeader()),

            // ── Avatar Picker ────────────────────────────────────────────────
            SliverToBoxAdapter(child: _buildAvatarPicker()),

            // ── Form Fields ──────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 28),
                    _buildSectionLabel('Username'),
                    SizedBox(height: 8),
                    _buildTextField(
                      controller: _usernameController,
                      hint: 'e.g. priya_sharma',
                      icon: Icons.alternate_email_rounded,
                    ),
                    SizedBox(height: 20),

                    _buildSectionLabel('Full Name'),
                    SizedBox(height: 8),
                    _buildTextField(
                      controller: _nameController,
                      hint: 'e.g. Priya Sharma',
                      icon: Icons.person_outline_rounded,
                    ),
                    SizedBox(height: 20),

                    _buildSectionLabel('Bio'),
                    SizedBox(height: 8),
                    _buildBioField(),
                    SizedBox(height: 20),

                    _buildSectionLabel('Location'),
                    SizedBox(height: 8),
                    _buildLocationField(),
                    SizedBox(height: 20),

                    // --- Gender Selection ---
                    _buildSectionLabel('Gender'),
                    SizedBox(height: 8),
                    _buildGenderDropdown(),
                    SizedBox(height: 28),

                    // ── Interest Selection ─────────────────────────────────
                    _buildInterestsSection(),
                    const SizedBox(height: 28),

                    _buildMatchmakingIntentSection(),
                    const SizedBox(height: 28),

                    _buildSectionLabel('Your Life Motto'),
                    SizedBox(height: 8),
                    _buildTextField(
                      controller: _quoteController,
                      hint: '"Dream big. Work hard. Stay humble."',
                      icon: Icons.format_quote_rounded,
                    ),
                    SizedBox(height: 36),

                    // ── Continue Button ────────────────────────────────────
                    _buildContinueButton(),
                    SizedBox(height: 50),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Header Widget ──────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 16,
        left: 20,
        right: 20,
        bottom: 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Back placeholder / skip
              GestureDetector(
                onTap: () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  } else {
                    Navigator.pushReplacementNamed(context, '/home');
                  }
                },
                child: Text(
                  'Skip',
                  style: GoogleFonts.outfit(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 22),

          // Title
          Text(
            'Setup Your\nProfile ✨',
            style: GoogleFonts.outfit(
              color: AppColors.textPrimary,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              height: 1.15,
              letterSpacing: -0.8,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Let the world know who you are.\nMake it count.',
            style: GoogleFonts.outfit(
              color: AppColors.textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w400,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ── Avatar Picker Widget ───────────────────────────────────────────────────
  Widget _buildAvatarPicker() {
    final currentUser = ApiService().currentUser;
    return Center(
      child: GestureDetector(
        onTap: _showAvatarPickerDialog,
        child: Stack(
          children: [
            // Avatar circle
            Container(
              width: 108,
              height: 108,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF7C3AED).withOpacity(0.35),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: _pickedImageBytes != null
                  ? ClipOval(
                      child: Image.memory(
                        _pickedImageBytes!,
                        width: 108,
                        height: 108,
                        fit: BoxFit.cover,
                      ),
                    )
                  : (currentUser?.avatarUrl != null && currentUser!.avatarUrl!.startsWith('data:image/')
                      ? ClipOval(
                          child: Image.memory(
                            base64Decode(currentUser.avatarUrl!.split(',')[1]),
                            width: 108,
                            height: 108,
                            fit: BoxFit.cover,
                          ),
                        )
                      : (currentUser?.avatarUrl != null && currentUser!.avatarUrl!.startsWith('http')
                          ? ClipOval(
                              child: Image.network(
                                currentUser.avatarUrl!,
                                width: 108,
                                height: 108,
                                fit: BoxFit.cover,
                              ),
                            )
                          : Center(
                              child: Icon(
                                Icons.person_rounded,
                                color: AppColors.textPrimary.withOpacity(0.5),
                                size: 48,
                              ),
                            ))),
            ),

            // Camera badge
            Positioned(
              bottom: 2,
              right: 2,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.accentAmber,
                  border: Border.all(
                    color: AppColors.background,
                    width: 2.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accentAmber.withOpacity(0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.camera_alt_rounded,
                  color: AppColors.textPrimary,
                  size: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Section Label ──────────────────────────────────────────────────────────
  Widget _buildSectionLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.outfit(
        color: AppColors.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
    );
  }

  // ── Generic Text Field ─────────────────────────────────────────────────────
  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: TextField(
        controller: controller,
        style: GoogleFonts.outfit(
          color: AppColors.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.outfit(
            color: AppColors.textSecondary.withOpacity(0.5),
            fontSize: 14,
            fontWeight: FontWeight.w400,
          ),
          prefixIcon: Icon(icon, color: AppColors.textSecondary, size: 20),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
        cursorColor: AppColors.accentPurple,
      ),
    );
  }

  Widget _buildLocationField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.inputBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: TextField(
            controller: _locationController,
            onChanged: (val) async {
              if (val.trim().length > 2) {
                final results = await ApiService().searchCities(val);
                setState(() {
                  _locationSuggestions = results;
                });
              } else {
                setState(() {
                  _locationSuggestions = [];
                });
              }
            },
            style: GoogleFonts.outfit(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: 'e.g. Mumbai, India',
              hintStyle: GoogleFonts.outfit(
                color: AppColors.textSecondary.withOpacity(0.5),
                fontSize: 14,
                fontWeight: FontWeight.w400,
              ),
              prefixIcon: Icon(Icons.location_on_outlined, color: AppColors.textSecondary, size: 20),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            ),
            cursorColor: AppColors.accentPurple,
          ),
        ),
        if (_locationSuggestions.isNotEmpty) ...[
          SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(maxHeight: 180),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: _locationSuggestions.length,
              itemBuilder: (context, index) {
                final item = _locationSuggestions[index];
                final cityName = item['name'] ?? '';
                final admin1 = item['admin1'] ?? '';
                final country = item['country'] ?? '';
                final displayText = '$cityName${admin1.isNotEmpty ? ", $admin1" : ""}, $country';
                return ListTile(
                  dense: true,
                  title: Text(
                    displayText,
                    style: GoogleFonts.outfit(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onTap: () {
                    setState(() {
                      _locationController.text = displayText;
                      _locationSuggestions = [];
                    });
                  },
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  // ── Bio Field ──────────────────────────────────────────────────────────────
  Widget _buildBioField() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        children: [
          TextField(
            controller: _bioController,
            maxLines: 4,
            maxLength: 150,
            buildCounter: (context,
                    {required currentLength,
                    required isFocused,
                    required maxLength}) =>
                null,
            style: GoogleFonts.outfit(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w400,
              height: 1.5,
            ),
            decoration: InputDecoration(
              hintText:
                  'Tell people a little about yourself...',
              hintStyle: GoogleFonts.outfit(
                color: AppColors.textSecondary.withOpacity(0.5),
                fontSize: 14,
                fontWeight: FontWeight.w400,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.all(16),
            ),
            cursorColor: AppColors.accentPurple,
          ),

          // Character count
          Padding(
            padding:
                const EdgeInsets.only(left: 16, right: 16, bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Max 150 characters',
                  style: GoogleFonts.outfit(
                    color: AppColors.textSecondary.withOpacity(0.5),
                    fontSize: 11,
                  ),
                ),
                Text(
                  '$_bioCharCount / 150',
                  style: GoogleFonts.outfit(
                    color: _bioCharCount > 130
                        ? AppColors.accentRed
                        : AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAddCustomInterestDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF191932),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Add Custom Interest',
            style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Type interest...',
              hintStyle: GoogleFonts.outfit(color: Colors.white38),
              filled: true,
              fillColor: const Color(0xFF242445),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.outfit(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                final text = controller.text.trim();
                if (text.isNotEmpty) {
                  setState(() {
                    _selectedInterests.add(text);
                  });
                }
                Navigator.pop(context);
              },
              child: Text('Add', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  // ── Matchmaking Intent Section ─────────────────────────────────────────────
  Widget _buildMatchmakingIntentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('Matchmaking Preferences'),
        const SizedBox(height: 6),
        Text(
          'Select which matching pools your profile should appear in:',
          style: GoogleFonts.outfit(color: AppColors.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              _buildIntentSwitchRow(
                icon: Icons.favorite_rounded,
                iconColor: const Color(0xFFEC4899),
                title: 'Life Partner',
                subtitle: 'Match for life partner & marriage',
                value: _matchLifePartner,
                onChanged: (val) => setState(() => _matchLifePartner = val),
              ),
              const Divider(color: Colors.white12),
              _buildIntentSwitchRow(
                icon: Icons.work_rounded,
                iconColor: const Color(0xFF3B82F6),
                title: 'Business Partner',
                subtitle: 'Match for business & career collaboration',
                value: _matchBusinessPartner,
                onChanged: (val) => setState(() => _matchBusinessPartner = val),
              ),
              const Divider(color: Colors.white12),
              _buildIntentSwitchRow(
                icon: Icons.people_rounded,
                iconColor: const Color(0xFF22C55E),
                title: 'Friends & Connections',
                subtitle: 'Match for friendship & networking',
                value: _matchFriend,
                onChanged: (val) => setState(() => _matchFriend = val),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildIntentSwitchRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: iconColor.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
              Text(subtitle, style: GoogleFonts.outfit(color: Colors.white54, fontSize: 11)),
            ],
          ),
        ),
        Switch(
          value: value,
          activeColor: const Color(0xFF7C3AED),
          onChanged: onChanged,
        ),
      ],
    );
  }

  // ── Interests Section ──────────────────────────────────────────────────────
  Widget _buildInterestsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSectionLabel('Your Interests'),
            Text(
              '${_selectedInterests.length} selected',
              style: GoogleFonts.outfit(
                color: AppColors.accentPurple,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        SizedBox(height: 6),
        Text(
          'Pick at least 3 that describe you',
          style: GoogleFonts.outfit(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w400,
          ),
        ),
        SizedBox(height: 14),

        // Wrap grid of chips
        Builder(
          builder: (context) {
            // Combine preset interests and custom user-added interests
            final allChips = Set<String>.from(_interests)..addAll(_selectedInterests);
            return Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                ...allChips.map((interest) {
                  final selected = _selectedInterests.contains(interest);
                  final isCustom = !_interests.contains(interest);
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        if (selected) {
                          _selectedInterests.remove(interest);
                        } else {
                          _selectedInterests.add(interest);
                        }
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: selected
                            ? const LinearGradient(
                                colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              )
                            : null,
                        color: selected ? null : AppColors.cardBg,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: selected ? Colors.transparent : AppColors.border,
                          width: 1.2,
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF7C3AED).withOpacity(0.3),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            interest,
                            style: GoogleFonts.outfit(
                              color: selected ? AppColors.textPrimary : AppColors.textSecondary,
                              fontSize: 13,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              letterSpacing: 0.2,
                            ),
                          ),
                          if (selected || isCustom) ...[
                            const SizedBox(width: 4),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedInterests.remove(interest);
                                });
                              },
                              child: Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: selected ? Colors.white70 : Colors.white38,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),

                // Add Custom Interest Chip Button
                GestureDetector(
                  onTap: _showAddCustomInterestDialog,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: const Color(0xFF7C3AED),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add_rounded, color: Color(0xFF7C3AED), size: 16),
                        const SizedBox(width: 4),
                        Text(
                          'Add Custom',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF7C3AED),
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ── Continue Button ────────────────────────────────────────────────────────
  Widget _buildContinueButton() {
    return GestureDetector(
      onTap: _isSaving ? null : _onContinue,
      child: Container(
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          gradient: _isSaving
              ? null
              : LinearGradient(
                  colors: [Color(0xFF7C3AED), Color(0xFFB91C1C), Color(0xFFF59E0B)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
          color: _isSaving ? AppColors.divider : null,
          borderRadius: BorderRadius.circular(16),
          boxShadow: _isSaving
              ? null
              : [
                  BoxShadow(
                    color: const Color(0xFF7C3AED).withOpacity(0.4),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: Center(
          child: _isSaving
              ? SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor: AlwaysStoppedAnimation(AppColors.textPrimary),
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Save Profile',
                      style: GoogleFonts.outfit(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                    SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: AppColors.textPrimary,
                      size: 20,
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildGenderDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedGender,
          hint: Text(
            'Select Gender',
            style: GoogleFonts.outfit(
              color: AppColors.textSecondary.withOpacity(0.5),
              fontSize: 14,
            ),
          ),
          dropdownColor: AppColors.inputBg,
          isExpanded: true,
          icon: Icon(Icons.arrow_drop_down_rounded, color: AppColors.textSecondary),
          style: GoogleFonts.outfit(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          items: ['Male', 'Female'].map((String val) {
            return DropdownMenuItem<String>(
              value: val,
              child: Text(val),
            );
          }).toList(),
          onChanged: (val) {
            setState(() => _selectedGender = val);
          },
        ),
      ),
    );
  }

  Widget _buildNakshatraDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: _selectedNakshatra,
          hint: Text(
            'Select Nakshatra',
            style: GoogleFonts.outfit(
              color: AppColors.textSecondary.withOpacity(0.5),
              fontSize: 14,
            ),
          ),
          dropdownColor: AppColors.inputBg,
          isExpanded: true,
          icon: Icon(Icons.arrow_drop_down_rounded, color: AppColors.textSecondary),
          style: GoogleFonts.outfit(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          items: List.generate(_nakshatras.length, (index) {
            return DropdownMenuItem<int>(
              value: index + 1,
              child: Text('${index + 1}. ${_nakshatras[index]}'),
            );
          }),
          onChanged: (val) {
            setState(() => _selectedNakshatra = val);
          },
        ),
      ),
    );
  }

  Widget _buildPadaSegmented() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(4, (index) {
        final padaNum = index + 1;
        final selected = _selectedPada == padaNum;
        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _selectedPada = padaNum);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: (MediaQuery.of(context).size.width - 50) / 4,
            height: 48,
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: selected ? null : AppColors.inputBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? Colors.transparent : AppColors.border,
                width: 1,
              ),
            ),
            child: Center(
              child: Text(
                'Pada $padaNum',
                style: GoogleFonts.outfit(
                  color: selected ? AppColors.textPrimary : AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  void _showBirthDetailsCalculator() {
    HapticFeedback.mediumImpact();
    
    DateTime? selectedDate;
    TimeOfDay? selectedTime;
    final cityController = TextEditingController();
    List<dynamic> suggestions = [];
    Map<String, dynamic>? selectedCityData;
    bool isLoading = false;
    String? errorMessage;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: EdgeInsets.only(
                top: 24,
                left: 24,
                right: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 40,
              ),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(
                  top: BorderSide(color: AppColors.border, width: 1.5),
                ),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    SizedBox(height: 24),
                    
                    Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.accentAmber,
                          size: 24,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Calculate Birth Star',
                          style: GoogleFonts.outfit(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Enter your exact birth details to automatically retrieve your Vedic Moon Star (Nakshatra) and Quarter (Pada).',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    SizedBox(height: 24),

                    if (errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.accentRed.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.accentRed.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline_rounded, color: AppColors.accentRedLight, size: 20),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                errorMessage!,
                                style: GoogleFonts.outfit(
                                  color: AppColors.accentRedLight,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 20),
                    ],

                    _buildSectionLabel('Date of Birth'),
                    SizedBox(height: 8),
                    GestureDetector(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate ?? DateTime(2000, 1, 1),
                          firstDate: DateTime(1940),
                          lastDate: DateTime.now(),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: ColorScheme.dark(
                                  primary: AppColors.accentPurple,
                                  onPrimary: AppColors.textPrimary,
                                  surface: AppColors.surface,
                                  onSurface: AppColors.textPrimary,
                                ),
                                dialogBackgroundColor: AppColors.surface,
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null) {
                          setModalState(() => selectedDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        decoration: BoxDecoration(
                          color: AppColors.inputBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border, width: 1),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              selectedDate == null
                                  ? 'Select Date'
                                  : '${selectedDate!.day.toString().padLeft(2, '0')}/${selectedDate!.month.toString().padLeft(2, '0')}/${selectedDate!.year}',
                              style: GoogleFonts.outfit(
                                color: selectedDate == null
                                    ? AppColors.textSecondary.withOpacity(0.5)
                                    : AppColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Icon(Icons.calendar_today_rounded, color: AppColors.textSecondary, size: 18),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 20),

                    _buildSectionLabel('Time of Birth (Exact)'),
                    SizedBox(height: 8),
                    GestureDetector(
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: selectedTime ?? const TimeOfDay(hour: 12, minute: 0),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: ColorScheme.dark(
                                  primary: AppColors.accentPurple,
                                  onPrimary: AppColors.textPrimary,
                                  surface: AppColors.surface,
                                  onSurface: AppColors.textPrimary,
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null) {
                          setModalState(() => selectedTime = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        decoration: BoxDecoration(
                          color: AppColors.inputBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border, width: 1),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              selectedTime == null
                                  ? 'Select Time'
                                  : selectedTime!.format(context),
                              style: GoogleFonts.outfit(
                                color: selectedTime == null
                                    ? AppColors.textSecondary.withOpacity(0.5)
                                    : AppColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Icon(Icons.access_time_rounded, color: AppColors.textSecondary, size: 18),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 20),

                    _buildSectionLabel('City of Birth'),
                    SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.inputBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border, width: 1),
                      ),
                      child: TextField(
                        controller: cityController,
                        onChanged: (val) async {
                          if (val.trim().length > 2) {
                            final results = await ApiService().searchCities(val);
                            setModalState(() {
                              suggestions = results;
                            });
                          } else {
                            setModalState(() {
                              suggestions = [];
                            });
                          }
                        },
                        style: GoogleFonts.outfit(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search city (e.g. Delhi)',
                          hintStyle: GoogleFonts.outfit(
                            color: AppColors.textSecondary.withOpacity(0.5),
                            fontSize: 14,
                          ),
                          prefixIcon: Icon(Icons.location_city_rounded, color: AppColors.textSecondary, size: 20),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        ),
                      ),
                    ),
                    if (suggestions.isNotEmpty) ...[
                      SizedBox(height: 8),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 180),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border, width: 1),
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: suggestions.length,
                          itemBuilder: (context, index) {
                            final item = suggestions[index];
                            final cityName = item['name'] ?? '';
                            final admin1 = item['admin1'] ?? '';
                            final country = item['country'] ?? '';
                            final displayText = '$cityName${admin1.isNotEmpty ? ", $admin1" : ""}, $country';
                            return ListTile(
                              dense: true,
                              title: Text(
                                displayText,
                                style: GoogleFonts.outfit(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              onTap: () {
                                setModalState(() {
                                  cityController.text = displayText;
                                  selectedCityData = item;
                                  suggestions = [];
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ],
                    SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(
                        'Please select your city from the suggestion list for correct coordinates.',
                        style: GoogleFonts.outfit(
                          color: AppColors.accentAmber.withOpacity(0.8),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    SizedBox(height: 32),

                    GestureDetector(
                      onTap: isLoading
                          ? null
                          : () async {
                              if (selectedDate == null ||
                                  selectedTime == null ||
                                  cityController.text.trim().isEmpty) {
                                setModalState(() {
                                  errorMessage = 'Please fill out all fields.';
                                });
                                return;
                              }

                              setModalState(() {
                                isLoading = true;
                                errorMessage = null;
                              });

                              final name = _nameController.text.trim().isNotEmpty
                                  ? _nameController.text.trim()
                                  : 'User';

                              if (selectedCityData == null) {
                                setModalState(() {
                                  errorMessage = 'Please search and select a city from the list.';
                                  isLoading = false;
                                });
                                return;
                              }

                              final result = await ApiService().getBirthDetails(
                                name: name,
                                year: selectedDate!.year,
                                month: selectedDate!.month,
                                day: selectedDate!.day,
                                hour: selectedTime!.hour,
                                minute: selectedTime!.minute,
                                city: selectedCityData!['name'],
                                countryCode: selectedCityData!['country_code'] ?? 'IN',
                                latitude: (selectedCityData!['latitude'] as num?)?.toDouble(),
                                longitude: (selectedCityData!['longitude'] as num?)?.toDouble(),
                                timezone: selectedCityData!['timezone'] ?? 'Asia/Kolkata',
                              );

                              if (result != null &&
                                  result['nakshatra'] != null &&
                                  result['pada'] != null) {
                                Navigator.pop(context);

                                setState(() {
                                  _selectedNakshatra = result['nakshatra'] as int;
                                  _selectedPada = result['pada'] as int;
                                });

                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Astro calculation complete! Set to: ${result['nakshatra_name']} (Pada ${result['pada']})',
                                      style: GoogleFonts.outfit(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    backgroundColor: AppColors.accentPurple,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                );
                              } else {
                                setModalState(() {
                                  isLoading = false;
                                  errorMessage = 'Failed to calculate. Please check inputs and try again.';
                                });
                              }
                            },
                      child: Container(
                        width: double.infinity,
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: isLoading
                              ? null
                              : LinearGradient(
                                  colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                          color: isLoading ? AppColors.divider : null,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: isLoading
                              ? SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: AppColors.textPrimary,
                                  ),
                                )
                              : Text(
                                  'Calculate Nakshatra',
                                  style: GoogleFonts.outfit(
                                    color: AppColors.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
