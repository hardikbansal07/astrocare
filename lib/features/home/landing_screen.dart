import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../core/constants/api_constants.dart';

class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  TextStyle _outfit(double size, FontWeight weight, Color color) {
    return GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);
  }

  Future<void> _downloadApk(BuildContext context) async {
    // Get server base URL dynamically by removing "/api/v1" suffix
    final apiBase = ApiConstants.baseUrl;
    final serverBase = apiBase.endsWith('/api/v1') 
        ? apiBase.substring(0, apiBase.length - 7)
        : apiBase;
        
    final apkUrl = Uri.parse('$serverBase/api/v1/uploads/app/app-release.apk');
    
    try {
      if (await canLaunchUrl(apkUrl)) {
        await launchUrl(apkUrl, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $apkUrl';
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Download failed: Please ensure server is active.', style: GoogleFonts.outfit()),
          backgroundColor: AppColors.accentRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isMobileWidth = size.width < 600;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF7C3AED).withOpacity(0.4),
                          blurRadius: 30,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        'AC',
                        style: GoogleFonts.outfit(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Title
                  Text(
                    'AstroCare',
                    style: _outfit(38, FontWeight.w900, AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),

                  // Tagline
                  Text(
                    'Find your perfect match in the stars',
                    style: _outfit(16, FontWeight.w400, AppColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 48),

                  // Web App Action Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border, width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'AstroCare Web Application',
                          style: _outfit(20, FontWeight.w700, AppColors.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Access chat rooms, matching services, and video calls directly from your browser.',
                          style: _outfit(13, FontWeight.w400, AppColors.textMuted),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(context, '/login'),
                          child: Container(
                            height: 52,
                            width: 240,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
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
                                'Launch Web App ðŸš€',
                                style: _outfit(15, FontWeight.w700, AppColors.textPrimary),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Mobile Download Section Header
                  Text(
                    'Download Mobile Applications',
                    style: _outfit(15, FontWeight.w700, AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),

                  // Buttons Row
                  isMobileWidth
                      ? Column(
                          children: [
                            _buildAndroidButton(context),
                            const SizedBox(height: 12),
                            _buildIosButton(),
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(child: _buildAndroidButton(context)),
                            const SizedBox(width: 16),
                            Expanded(child: _buildIosButton()),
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

  Widget _buildAndroidButton(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: AppColors.border, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        backgroundColor: AppColors.surface,
      ),
      onPressed: () => _downloadApk(context),
      icon: const Icon(Icons.android_rounded, color: Colors.green, size: 24),
      label: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'GET IT FOR',
            style: GoogleFonts.outfit(fontSize: 9, fontWeight: FontWeight.w600, color: AppColors.textMuted),
          ),
          Text(
            'Android APK',
            style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildIosButton() {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: AppColors.border.withOpacity(0.5), width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        backgroundColor: AppColors.surface.withOpacity(0.5),
      ),
      onPressed: null, // Disabled placeholder
      icon: Icon(Icons.apple_rounded, color: AppColors.textMuted, size: 24),
      label: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COMING SOON ON',
            style: GoogleFonts.outfit(fontSize: 9, fontWeight: FontWeight.w600, color: AppColors.textMuted),
          ),
          Text(
            'Apple iOS',
            style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
