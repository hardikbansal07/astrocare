import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:astrocare_app/core/theme/app_colors.dart';
import 'package:astrocare_app/data/services/api_service.dart';
import 'package:astrocare_app/data/models/models.dart';

// ---------------------------------------------------------------------------
// Inline match data model (no external import needed)
// ---------------------------------------------------------------------------
class _MatchUser {
  final UserModel rawUser;
  final String name;
  final String handle;
  final String location;
  final double score;
  final List<String> interests;
  final List<Color> avatarGradient;

  const _MatchUser({
    required this.rawUser,
    required this.name,
    required this.handle,
    required this.location,
    required this.score,
    required this.interests,
    required this.avatarGradient,
  });
}



// ---------------------------------------------------------------------------
// DiscoverScreen
// ---------------------------------------------------------------------------
class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen>
    with TickerProviderStateMixin {
  bool _isLoading = false;
  List<_MatchUser> _matchesList = [];
  String _selectedMatchType = 'life_partner';

  // Shimmer / pulsing animation
  late final AnimationController _shimmerController;
  late final Animation<double> _shimmerAnim;

  // Preferences state
  final Set<String> _selectedInterests = {};
  RangeValues _ageRange = const RangeValues(22, 35);
  final TextEditingController _locationController =
      TextEditingController(text: 'Mumbai');

  final List<String> _allInterests = [
    'Design',
    'Photography',
    'Travel',
    'Art',
    'Tech',
    'Music',
    'Fitness',
    'Business',
  ];

  String? _selectedGender;
  int? _selectedNakshatra;
  int? _selectedPada = 1;

  final List<String> _nakshatras = [
    "Ashwini", "Bharani", "Krittika", "Rohini", "Mrigshira", "Ardra", "Punarvasu", "Pushya", "Ashlesha",
    "Magha", "Purva Phalguni", "Uttara Phalguni", "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha", "Jyestha",
    "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana", "Dhanishta", "Satabhisha", "Purva Bhadrapada", "Uttara Bhadrapada", "Revati"
  ];

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _shimmerAnim = Tween<double>(begin: 0.3, end: 0.85).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.easeInOut),
    );

    final currentUser = ApiService().currentUser;
    if (currentUser != null) {
      _selectedGender = currentUser.gender;
      _selectedNakshatra = currentUser.nakshatra;
      _selectedPada = currentUser.pada ?? 1;
      if (currentUser.interests.isNotEmpty) {
        _selectedInterests.addAll(currentUser.interests);
      }
    }
    
    // Load matching users from backend
    _loadMatches();
  }

  Future<void> _loadMatches() async {
    final currentUser = ApiService().currentUser;
    if (currentUser != null) {
      if (_selectedGender == null) _selectedGender = currentUser.gender;
      if (_selectedNakshatra == null) _selectedNakshatra = currentUser.nakshatra;
      if (_selectedPada == null || _selectedPada == 1) _selectedPada = currentUser.pada ?? 1;
    }

    setState(() => _isLoading = true);
    final results = await ApiService().fetchMatches(matchType: _selectedMatchType);
    
    final gradients = [
      [const Color(0xFF7C3AED), const Color(0xFFEC4899)],
      [const Color(0xFF0EA5E9), const Color(0xFF7C3AED)],
      [const Color(0xFF10B981), const Color(0xFF0EA5E9)],
      [const Color(0xFFF59E0B), const Color(0xFFEF4444)],
      [const Color(0xFF3B82F6), const Color(0xFF1D4ED8)],
      [const Color(0xFFF97316), const Color(0xFFB91C1C)],
    ];

    if (mounted) {
      setState(() {
        _matchesList = results.map((m) {
          final idVal = int.tryParse(m.user.id) ?? 0;
          final gradIndex = idVal % gradients.length;
          return _MatchUser(
            rawUser: m.user,
            name: m.user.name,
            handle: m.user.handle,
            location: m.user.location,
            score: m.compatibilityScore,
            interests: m.user.interests,
            avatarGradient: gradients[gradIndex],
          );
        }).toList();
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  String _matchLabel(double score) {
    if (score >= 90) return 'Perfect Match \u2728';
    if (score >= 80) return 'Excellent Match';
    if (score >= 70) return 'Great Match';
    if (score >= 60) return 'Good Match';
    return 'Fair Match';
  }

  LinearGradient _matchGradient(double score) {
    if (score >= 80) {
      return LinearGradient(
        colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    } else if (score >= 60) {
      return LinearGradient(
        colors: [Color(0xFF3B82F6), Color(0xFF7C3AED)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    } else {
      return LinearGradient(
        colors: [Color(0xFFF59E0B), Color(0xFFEF4444)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, min(2, name.length)).toUpperCase();
  }

  // -------------------------------------------------------------------------
  // Astrological UI Helpers & Calculations
  // -------------------------------------------------------------------------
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

  Future<void> _saveAstroDetails() async {
    HapticFeedback.mediumImpact();
    if (_selectedGender == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        _snackBar('Please select your Gender'),
      );
      return;
    }
    if (_selectedNakshatra == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        _snackBar('Please calculate your Nakshatra from Birth Info first.'),
      );
      return;
    }
    setState(() => _isLoading = true);
    final updated = await ApiService().updateProfile(
      gender: _selectedGender,
      nakshatra: _selectedNakshatra,
      pada: _selectedPada,
    );
    if (updated != null) {
      setState(() {
        _selectedGender = updated.gender;
        _selectedNakshatra = updated.nakshatra;
        _selectedPada = updated.pada ?? 1;
      });
      await _loadMatches();
      ScaffoldMessenger.of(context).showSnackBar(
        _snackBar('Celestial profile saved successfully!'),
      );
    } else {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        _snackBar('Failed to save details. Please try again.'),
      );
    }
  }

  void _showBirthDetailsCalculator(UserModel currentUser) {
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

                              final name = currentUser.name.isNotEmpty
                                  ? currentUser.name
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

  Widget _buildAstroSetupView(UserModel currentUser) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 10),
            // Celestial Placeholder / Icon
            Center(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.accentPurple.withOpacity(0.06),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.accentPurple.withOpacity(0.2),
                    width: 2,
                  ),
                ),
                child: ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ).createShader(bounds),
                  child: Icon(
                    Icons.auto_awesome_outlined,
                    color: AppColors.textPrimary,
                    size: 64,
                  ),
                ),
              ),
            ),
            SizedBox(height: 24),
            Center(
              child: Text(
                'Unlock Cosmic Matches \u2728',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            SizedBox(height: 10),
            Center(
              child: Text(
                'Enter your birth details to automatically retrieve your Vedic Moon Star (Nakshatra) and Quarter (Pada) for compatibility matching.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
            SizedBox(height: 30),

            // Gender Input
            _buildSectionLabel('Gender'),
            SizedBox(height: 8),
            _buildGenderDropdown(),
            SizedBox(height: 24),

            // Button to open calculator modal
            GestureDetector(
              onTap: () => _showBirthDetailsCalculator(currentUser),
              child: Container(
                width: double.infinity,
                height: 54,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7C3AED).withOpacity(0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.calculate_rounded, color: AppColors.textPrimary, size: 20),
                    SizedBox(width: 10),
                    Text(
                      _selectedNakshatra == null ? 'Calculate from Birth Info' : 'Recalculate Birth Info',
                      style: GoogleFonts.outfit(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (_selectedNakshatra != null) ...[
              SizedBox(height: 24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFF7C3AED).withOpacity(0.15),
                      Color(0xFFF59E0B).withOpacity(0.05),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Color(0xFF7C3AED).withOpacity(0.3),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0xFF7C3AED).withOpacity(0.05),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.auto_awesome_rounded, color: AppColors.accentAmber, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'Calculated Celestial Profile',
                          style: GoogleFonts.outfit(
                            color: AppColors.accentAmber,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Nakshatra:',
                          style: GoogleFonts.outfit(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          '$_selectedNakshatra. ${_nakshatras[_selectedNakshatra! - 1]}',
                          style: GoogleFonts.outfit(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pada (Quarter):',
                          style: GoogleFonts.outfit(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          'Pada $_selectedPada',
                          style: GoogleFonts.outfit(
                            color: AppColors.accentPurpleLight,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            SizedBox(height: 36),

            // Save & Discover matches button
            GestureDetector(
              onTap: _saveAstroDetails,
              child: Container(
                width: double.infinity,
                height: 56,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFFB91C1C), Color(0xFFF59E0B)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7C3AED).withOpacity(0.4),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    'Save & Discover Matches',
                    style: GoogleFonts.outfit(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: 50),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Bottom Sheet – Preferences
  // -------------------------------------------------------------------------
  void _showPreferencesSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PreferencesSheet(
        selectedInterests: Set.from(_selectedInterests),
        allInterests: _allInterests,
        ageRange: _ageRange,
        locationController: _locationController,
        onAgeRangeChanged: (v) => setState(() => _ageRange = v),
        onInterestToggled: (interest) {
          setState(() {
            if (_selectedInterests.contains(interest)) {
              _selectedInterests.remove(interest);
            } else {
              _selectedInterests.add(interest);
            }
          });
        },
        onFindMatches: () async {
          Navigator.pop(context);
          setState(() => _isLoading = true);
          await ApiService().updateProfile(
            interests: _selectedInterests.join(', '),
            location: _locationController.text.trim(),
          );
          await _loadMatches();
        },
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Own Celestial Banner
  // -------------------------------------------------------------------------
  Widget _buildOwnCelestialBanner(UserModel user) {
    final nakName = user.nakshatra != null && user.nakshatra! >= 1 && user.nakshatra! <= 27
        ? _nakshatras[user.nakshatra! - 1]
        : 'Unknown';
    final pada = user.pada ?? 1;
    final gender = user.gender ?? 'Not Specified';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF7C3AED).withOpacity(0.12),
              const Color(0xFFF59E0B).withOpacity(0.04),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF7C3AED).withOpacity(0.2),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C3AED).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Color(0xFFF59E0B),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Moon Star (Nakshatra)',
                        style: GoogleFonts.outfit(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$nakName (Pada $pada) • $gender',
                        style: GoogleFonts.outfit(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                // Button to recalculate / change
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () async {
                    // Clear locally saved and show setup view to change birth info
                    setState(() {
                      _selectedNakshatra = null;
                    });
                    await ApiService().updateProfile(clearAstro: true);
                    _loadMatches();
                  },
                  child: Text(
                    'Edit Birth Info',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF7C3AED),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(color: Color(0x227C3AED), height: 1, thickness: 1),
            const SizedBox(height: 12),
            Text(
              'Show my profile in compatibility matching for:',
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildMatchPrefChip('Life Partner', user.matchLifePartner, (val) async {
                  await ApiService().updateProfile(matchLifePartner: val);
                  _loadMatches();
                }),
                _buildMatchPrefChip('Business Partner', user.matchBusinessPartner, (val) async {
                  await ApiService().updateProfile(matchBusinessPartner: val);
                  _loadMatches();
                }),
                _buildMatchPrefChip('Friend', user.matchFriend, (val) async {
                  await ApiService().updateProfile(matchFriend: val);
                  _loadMatches();
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchPrefChip(String label, bool isSelected, Function(bool) onChanged) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(!isSelected);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF7C3AED).withOpacity(0.15) : AppColors.inputBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? const Color(0xFF7C3AED).withOpacity(0.4) : AppColors.border,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final currentUser = ApiService().currentUser;
    final hasAstroDetails = currentUser != null &&
        currentUser.nakshatra != null &&
        currentUser.pada != null;

    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: _loadMatches,
        color: const Color(0xFF7C3AED),
        backgroundColor: const Color(0xFF191932),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          // ── APP BAR ──────────────────────────────────────────────────────
          _buildSliverAppBar(hasAstroDetails),

          if (!hasAstroDetails)
            _buildAstroSetupView(currentUser ?? const UserModel(
              id: '', name: '', handle: '', bio: '', quote: '', location: '',
              interests: [], tags: [], followers: 0, following: 0, posts: 0,
            ))
          else ...[
            if (currentUser != null)
              SliverToBoxAdapter(
                child: _buildOwnCelestialBanner(currentUser),
              ),

            // ── MATCH TYPE TOGGLE ─────────────────────────────────────────────
            SliverToBoxAdapter(
              child: _buildMatchTypeToggle(),
            ),



            // ── SECTION HEADER ────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
                child: Row(
                  children: [
                    Text(
                      'Top Matches',
                      style: GoogleFonts.outfit(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                    SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        gradient: AppColors.followGradient,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${_matchesList.length}',
                        style: GoogleFonts.outfit(
                          color: AppColors.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Sorted by compatibility',
                      style: GoogleFonts.outfit(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── MATCH LIST ────────────────────────────────────────────────────
            if (_isLoading)
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    child: _ShimmerCard(animation: _shimmerAnim),
                  ),
                  childCount: 4,
                ),
              )
            else if (_matchesList.isEmpty)
              SliverToBoxAdapter(
                child: _buildEmptyMatchesState(),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final user = _matchesList[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: _MatchCard(
                        user: user,
                        rank: index + 1,
                        matchLabel: _matchLabel(user.score),
                        matchGradient: _matchGradient(user.score),
                        initials: _initials(user.name),
                        onTap: () => Navigator.pushNamed(
                          context,
                          '/profile',
                          arguments: {
                            'user': user.rawUser,
                            'compatibilityScore': user.score,
                            'matchType': _selectedMatchType,
                          },
                        ),
                        onChat: () =>
                            Navigator.pushNamed(context, '/chat', arguments: user.rawUser),
                        onFollow: () {
                          if (user.score >= 85) {
                            showDialog(
                              context: context,
                              barrierColor: Colors.black.withOpacity(0.8),
                              builder: (ctx) => AlertDialog(
                                backgroundColor: Colors.transparent,
                                contentPadding: EdgeInsets.zero,
                                content: Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(24),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFB91C1C).withOpacity(0.5),
                                        blurRadius: 30,
                                        spreadRadius: 5,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                       Icon(Icons.favorite, color: AppColors.textPrimary, size: 64),
                                      const SizedBox(height: 16),
                                      Text(
                                        "It's a Match!",
                                        style: GoogleFonts.outfit(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'You and ${user.name} have liked each other.',
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.outfit(fontSize: 16, color: AppColors.textSecondary),
                                      ),
                                      const SizedBox(height: 24),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.textPrimary,
                                          foregroundColor: const Color(0xFF7C3AED),
                                          minimumSize: const Size(double.infinity, 48),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                        ),
                                        onPressed: () {
                                          Navigator.pop(ctx);
                                          Navigator.pushNamed(context, '/chat', arguments: user.rawUser);
                                        },
                                        child: Text('Send a Message', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              _snackBar('Following ${user.name}!'),
                            );
                          }
                        },
                      ),
                    );
                  },
                  childCount: _matchesList.length,
                ),
              ),

            // Bottom padding
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ],
        ),
      ),
    );
  }  // end build()

  Widget _buildEmptyMatchesState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7C3AED).withOpacity(0.08),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF7C3AED).withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFF7C3AED),
                size: 44,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'No Compatible Matches Found',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try adjusting your age or location filters in settings to explore more candidate profiles.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(
                'Reset Filters & Refresh',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              onPressed: () async {
                _locationController.clear();
                _ageRange = const RangeValues(18, 60);
                setState(() => _isLoading = true);
                await _loadMatches();
              },
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // App Bar
  // -------------------------------------------------------------------------
  SliverAppBar _buildSliverAppBar(bool hasAstroDetails) {
    return SliverAppBar(
      pinned: true,
      backgroundColor: AppColors.background,
      elevation: 0,
      expandedHeight: 80,
      collapsedHeight: 70,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.divider, width: 0.5),
            ),
          ),
          padding: const EdgeInsets.only(left: 20, right: 8, bottom: 12),
          alignment: Alignment.bottomLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ShaderMask(
                          shaderCallback: (b) =>
                              AppColors.followGradient.createShader(b),
                          child: Icon(
                            Icons.auto_awesome,
                            color: AppColors.textPrimary,
                            size: 18,
                          ),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Discover',
                          style: GoogleFonts.outfit(
                            color: AppColors.textPrimary,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 2),
                    Text(
                      hasAstroDetails
                          ? '${_matchesList.length} matches found near you'
                          : 'Configure your Birth Star',
                      style: GoogleFonts.outfit(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              // Filter button
              if (hasAstroDetails)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: IconButton(
                    icon: Icon(
                      Icons.tune_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                    onPressed: _showPreferencesSheet,
                    tooltip: 'Filters',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Preferences Card
  // -------------------------------------------------------------------------
  Widget _buildPreferencesCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: AppColors.accentPurple.withOpacity(0.06),
            blurRadius: 20,
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.manage_search_rounded,
                  color: AppColors.accentPurple, size: 16),
              SizedBox(width: 6),
              Text(
                'Your Matching Criteria',
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _showPreferencesSheet,
                child: Text(
                  'Update Preferences',
                  style: GoogleFonts.outfit(
                    color: AppColors.accentPurple,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _selectedInterests
                .map((interest) =>
                    _InterestChip(label: interest, isSelected: true))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMatchTypeToggle() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      child: Row(
        children: [
          _buildToggleItem('Life Partner', 'life_partner'),
          _buildToggleItem('Business', 'business_partner'),
          _buildToggleItem('Friend', 'friend'),
        ],
      ),
    );
  }

  Widget _buildToggleItem(String label, String value) {
    final isSelected = _selectedMatchType == value;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_selectedMatchType != value) {
            setState(() {
              _selectedMatchType = value;
            });
            _loadMatches();
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: isSelected ? AppColors.followGradient : null,
            color: isSelected ? null : Colors.transparent,
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.outfit(
                color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }

  SnackBar _snackBar(String msg) => SnackBar(
        content: Text(
          msg,
          style: GoogleFonts.outfit(color: AppColors.textPrimary),
        ),
        backgroundColor: AppColors.surfaceLight,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(12),
        duration: const Duration(seconds: 2),
      );
}

// =============================================================================
// _MatchCard
// =============================================================================
class _MatchCard extends StatefulWidget {
  final _MatchUser user;
  final int rank;
  final String matchLabel;
  final LinearGradient matchGradient;
  final String initials;
  final VoidCallback onTap;
  final VoidCallback onChat;
  final VoidCallback onFollow;

  const _MatchCard({
    required this.user,
    required this.rank,
    required this.matchLabel,
    required this.matchGradient,
    required this.initials,
    required this.onTap,
    required this.onChat,
    required this.onFollow,
  });

  @override
  State<_MatchCard> createState() => _MatchCardState();
}

class _MatchCardState extends State<_MatchCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressController;
  late final Animation<double> _scaleAnim;
  bool _isFollowing = false;

  static const List<String> _nakshatrasList = [
    "Ashwini", "Bharani", "Krittika", "Rohini", "Mrigshira", "Ardra", "Punarvasu", "Pushya", "Ashlesha",
    "Magha", "Purva Phalguni", "Uttara Phalguni", "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha", "Jyestha",
    "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana", "Dhanishta", "Satabhisha", "Purva Bhadrapada", "Uttara Bhadrapada", "Revati"
  ];

  String _getAstroText() {
    final nak = widget.user.rawUser.nakshatra;
    final pad = widget.user.rawUser.pada;
    if (nak != null && nak >= 1 && nak <= 27) {
      final name = _nakshatrasList[nak - 1];
      final padaStr = pad != null ? " (Pada $pad)" : "";
      return "$name$padaStr";
    }
    return "Not Calculated";
  }

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _pressController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scaleAnim,
      builder: (context, child) =>
          Transform.scale(scale: _scaleAnim.value, child: child),
      child: GestureDetector(
        onTapDown: (_) => _pressController.forward(),
        onTapUp: (_) {
          _pressController.reverse();
          widget.onTap();
        },
        onTapCancel: () => _pressController.reverse(),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border, width: 0.8),
            boxShadow: [
              BoxShadow(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.black.withOpacity(0.4)
                    : Colors.black.withOpacity(0.06),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── LEFT: Avatar ──────────────────────────────────────────
              _buildAvatar(),

              // ── RIGHT: Info ───────────────────────────────────────────
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Name + Score badge row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.user.name,
                                  style: GoogleFonts.outfit(
                                    color: AppColors.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  widget.user.handle,
                                  style: GoogleFonts.outfit(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Score badge
                          _buildScoreBadge(),
                        ],
                      ),

                      SizedBox(height: 8),

                      // Location
                      Row(
                        children: [
                          Text('\u{1F4CD}',
                              style: TextStyle(fontSize: 11)),
                          SizedBox(width: 4),
                          Text(
                            widget.user.location,
                            style: GoogleFonts.outfit(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: 6),

                      // Moon Star Info
                      Row(
                        children: [
                          ShaderMask(
                            shaderCallback: (bounds) => LinearGradient(
                              colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                            ).createShader(bounds),
                            child: Icon(
                              Icons.auto_awesome,
                              color: Colors.white,
                              size: 11,
                            ),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Moon Star: ${_getAstroText()}',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFFF59E0B),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: 6),

                      // Gender Badge — clearly shows Male/Female
                      Builder(builder: (context) {
                        final rawGender = widget.user.rawUser.gender ?? '';
                        final genderLower = rawGender.toLowerCase();
                        final isMale = genderLower == 'male';
                        final isFemale = genderLower == 'female';
                        final genderColor = isMale
                            ? const Color(0xFF3B82F6)   // blue for male
                            : isFemale
                                ? const Color(0xFFEC4899) // pink for female
                                : AppColors.textSecondary;
                        final genderIcon = isMale
                            ? '♂'
                            : isFemale
                                ? '♀'
                                : '⚧';
                        final genderLabel = rawGender.isEmpty
                            ? 'Not Specified'
                            : rawGender;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: genderColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: genderColor.withOpacity(0.35),
                                width: 0.8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                genderIcon,
                                style: TextStyle(
                                    fontSize: 11, color: genderColor),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                genderLabel,
                                style: GoogleFonts.outfit(
                                  color: genderColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),

                      SizedBox(height: 6),

                      // Match label
                      Text(
                        widget.matchLabel,
                        style: GoogleFonts.outfit(
                          color: widget.user.score >= 80
                              ? AppColors.onlineGreen
                              : widget.user.score >= 60
                                  ? AppColors.accentPurple
                                  : AppColors.accentAmber,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      SizedBox(height: 10),

                      // Common interests chips
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: widget.user.interests
                            .take(3)
                            .map((i) => _InterestChip(
                                label: i,
                                isSelected: false,
                                small: true))
                            .toList(),
                      ),

                      SizedBox(height: 12),

                      // Divider
                      Divider(
                        color: AppColors.divider,
                        height: 1,
                        thickness: 0.5,
                      ),

                      SizedBox(height: 10),

                      // Action row
                      Row(
                        children: [
                          // Chat button
                          _ActionButton(
                            icon: Icons.chat_bubble_outline_rounded,
                            label: 'Chat',
                            onTap: widget.onChat,
                            color: AppColors.accentPurple,
                          ),
                          SizedBox(width: 10),
                          // Follow button
                          GestureDetector(
                            onTap: () {
                              setState(() =>
                                  _isFollowing = !_isFollowing);
                              widget.onFollow();
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(
                                gradient: _isFollowing
                                    ? null
                                    : AppColors.followGradient,
                                color: _isFollowing
                                    ? AppColors.divider
                                    : null,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _isFollowing
                                        ? Icons.check_rounded
                                        : Icons.person_add_rounded,
                                    color: AppColors.textPrimary,
                                    size: 14,
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    _isFollowing
                                        ? 'Following'
                                        : 'Follow',
                                    style: GoogleFonts.outfit(
                                      color: AppColors.textPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Spacer(),
                          // Rank badge (top 3 only)
                          if (widget.rank <= 3)
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: widget.rank == 1
                                      ? [
                                          Color(0xFFFFD700),
                                          Color(0xFFF59E0B)
                                        ]
                                      : widget.rank == 2
                                          ? [
                                              Color(0xFFC0C0C0),
                                              AppColors.textSecondary
                                            ]
                                          : [
                                              Color(0xFFCD7F32),
                                              Color(0xFF92400E)
                                            ],
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  '#${widget.rank}',
                                  style: GoogleFonts.outfit(
                                    color: AppColors.textPrimary,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(20),
        bottomLeft: Radius.circular(20),
      ),
      child: Container(
        width: 130,
        height: 210,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: widget.user.avatarGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            // Subtle dot pattern overlay
            Positioned.fill(child: CustomPaint(painter: _PatternPainter())),
            // Initials
            Center(
              child: Text(
                widget.initials,
                style: GoogleFonts.outfit(
                  color: AppColors.textPrimary.withOpacity(0.9),
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
            ),
            // Online indicator
            if (widget.user.rawUser.isOnline)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppColors.onlineGreen,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: AppColors.cardBg, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        gradient: widget.matchGradient,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: widget.matchGradient.colors.first.withOpacity(0.4),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        '${widget.user.score.toStringAsFixed(1)}%',
        style: GoogleFonts.outfit(
          color: AppColors.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}

// =============================================================================
// _ShimmerCard – loading placeholder with AnimatedOpacity pulsing
// =============================================================================
class _ShimmerCard extends StatelessWidget {
  final Animation<double> animation;
  const _ShimmerCard({required this.animation});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => Opacity(
        opacity: animation.value,
        child: Container(
          height: 210,
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border, width: 0.8),
          ),
          child: Row(
            children: [
              // Left avatar placeholder
              Container(
                width: 130,
                decoration: BoxDecoration(
                  color: Color(0xFF252525),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(20),
                    bottomLeft: Radius.circular(20),
                  ),
                ),
              ),
              // Right content placeholder
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _shimmerBox(130, 16),
                      SizedBox(height: 8),
                      _shimmerBox(90, 12),
                      SizedBox(height: 12),
                      _shimmerBox(65, 10),
                      SizedBox(height: 12),
                      _shimmerBox(110, 10),
                      SizedBox(height: 16),
                      Row(children: [
                        _shimmerBox(55, 28, radius: 8),
                        SizedBox(width: 8),
                        _shimmerBox(75, 28, radius: 8),
                      ]),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _shimmerBox(double w, double h, {double radius = 6}) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: AppColors.divider,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
}

// =============================================================================
// _ActionButton
// =============================================================================
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.3), width: 0.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 14),
            SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.outfit(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// _InterestChip
// =============================================================================
class _InterestChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final bool small;

  const _InterestChip({
    required this.label,
    required this.isSelected,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 8 : 10,
        vertical: small ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.accentPurple.withOpacity(0.15)
            : AppColors.divider,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSelected
              ? AppColors.accentPurple.withOpacity(0.5)
              : const Color(0xFF3A3A3A),
          width: 0.8,
        ),
      ),
      child: Text(
        label,
        style: GoogleFonts.outfit(
          color: isSelected
              ? const Color(0xFFBFA7F8)
              : AppColors.textSecondary,
          fontSize: small ? 10 : 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

// =============================================================================
// _PreferencesSheet
// =============================================================================
class _PreferencesSheet extends StatefulWidget {
  final Set<String> selectedInterests;
  final List<String> allInterests;
  final RangeValues ageRange;
  final TextEditingController locationController;
  final ValueChanged<String> onInterestToggled;
  final ValueChanged<RangeValues> onAgeRangeChanged;
  final VoidCallback onFindMatches;

  const _PreferencesSheet({
    required this.selectedInterests,
    required this.allInterests,
    required this.ageRange,
    required this.locationController,
    required this.onInterestToggled,
    required this.onAgeRangeChanged,
    required this.onFindMatches,
  });

  @override
  State<_PreferencesSheet> createState() => _PreferencesSheetState();
}

class _PreferencesSheetState extends State<_PreferencesSheet> {
  late Set<String> _localInterests;
  late RangeValues _localAge;

  @override
  void initState() {
    super.initState();
    _localInterests = Set.from(widget.selectedInterests);
    _localAge = widget.ageRange;
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: Column(
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF3A3A3A),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 16),
                child: Row(
                  children: [
                    ShaderMask(
                      shaderCallback: (b) =>
                          AppColors.followGradient.createShader(b),
                      child: Icon(Icons.tune_rounded,
                          color: AppColors.textPrimary, size: 22),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Match Preferences',
                      style: GoogleFonts.outfit(
                        color: AppColors.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.close,
                            color: AppColors.textSecondary, size: 18),
                      ),
                    ),
                  ],
                ),
              ),

              Divider(
                  color: AppColors.divider, height: 1, thickness: 0.5),

              // Scrollable body
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [


                      // ── Age Range ─────────────────────────────────────
                      _sectionTitle(
                          'Age Range', Icons.calendar_today_rounded),
                      SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${_localAge.start.round()} yrs',
                            style: GoogleFonts.outfit(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${_localAge.end.round()} yrs',
                            style: GoogleFonts.outfit(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      SliderTheme(
                        data: SliderThemeData(
                          activeTrackColor: AppColors.accentPurple,
                          inactiveTrackColor: AppColors.divider,
                          thumbColor: AppColors.accentAmber,
                          overlayColor:
                              AppColors.accentPurple.withOpacity(0.2),
                          thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 8),
                          overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 18),
                          trackHeight: 4,
                          rangeThumbShape:
                              const RoundRangeSliderThumbShape(
                                  enabledThumbRadius: 9),
                        ),
                        child: RangeSlider(
                          values: _localAge,
                          min: 18,
                          max: 60,
                          divisions: 42,
                          onChanged: (v) {
                            setState(() => _localAge = v);
                            widget.onAgeRangeChanged(v);
                          },
                        ),
                      ),

                      SizedBox(height: 24),

                      // ── Location ──────────────────────────────────────
                      _sectionTitle(
                          'Preferred Location', Icons.location_on_rounded),
                      SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.inputBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: AppColors.border, width: 0.8),
                        ),
                        child: TextField(
                          controller: widget.locationController,
                          style: GoogleFonts.outfit(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Enter city or region',
                            hintStyle: GoogleFonts.outfit(
                              color: AppColors.textMuted,
                              fontSize: 14,
                            ),
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: AppColors.textMuted,
                              size: 20,
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                          ),
                        ),
                      ),

                      SizedBox(height: 32),

                      // ── Find Matches Button ───────────────────────────
                      GestureDetector(
                        onTap: widget.onFindMatches,
                        child: Container(
                          width: double.infinity,
                          padding:
                              const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            gradient: AppColors.followGradient,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.accentPurple
                                    .withOpacity(0.4),
                                blurRadius: 20,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.auto_awesome,
                                  color: AppColors.textPrimary, size: 18),
                              SizedBox(width: 10),
                              Text(
                                'Find Matches',
                                style: GoogleFonts.outfit(
                                  color: AppColors.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppColors.accentPurple, size: 16),
        SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.outfit(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// _PatternPainter – subtle decorative dot pattern for avatar background
// =============================================================================
class _PatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.textPrimary.withOpacity(0.06)
      ..style = PaintingStyle.fill;

    const spacing = 18.0;
    const radius = 2.5;

    for (double x = 0; x < size.width; x += spacing) {
      for (double y = 0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
