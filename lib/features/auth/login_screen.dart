import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/services/api_service.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../core/services/biometric_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _isBiometricAvailable = false;
  String _biometricLabel = 'Fingerprint';
  final BiometricService _biometricService = BiometricService();

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    // This must match ApiService._googleClientId — single source of truth
    clientId: '244935281495-0mq302ug1hj1b9af2cokn7iqaovkqreo.apps.googleusercontent.com',
    serverClientId: '244935281495-0mq302ug1hj1b9af2cokn7iqaovkqreo.apps.googleusercontent.com',
    scopes: ['email'],
  );

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));

    // Check biometric availability on startup (not on web)
    if (!kIsWeb) {
      _checkBiometrics();
    } else {
      _showWebInstallNotification();
    }
  }

  Future<void> _checkBiometrics() async {
    // Correctly check PERSISTENT secure storage (not just in-memory _token)
    final isLoggedInBefore = await ApiService().hasStoredToken();
    final available = await _biometricService.isAvailable();
    final label = await _biometricService.getBiometricLabel();
    if (mounted) {
      setState(() {
        _isBiometricAvailable = available && isLoggedInBefore;
        _biometricLabel = label;
      });
    }
  }

  Future<void> _handleBiometricLogin() async {
    final success = await _biometricService.authenticate(
      reason: 'Cerebr00 me login karne ke liye apni identity verify karein',
    );
    if (!success) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Biometric authentication failed. Please try again.',
                style: GoogleFonts.outfit()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }
    // Biometric success — restore session from secure storage
    final restored = await ApiService().restoreSession();
    if (mounted) {
      if (restored) {
        Navigator.pushReplacementNamed(context, '/home');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Session expired. Please login with your password.',
                style: GoogleFonts.outfit()),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    try {
      setState(() => _isGoogleLoading = true);

      // Sign out first so the user always sees the account picker
      await _googleSignIn.signOut();
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        // User cancelled the picker
        setState(() => _isGoogleLoading = false);
        return;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final String? idToken = googleAuth.idToken;
      final String? accessToken = googleAuth.accessToken;

      // On Flutter Web, google_sign_in_web returns accessToken (not idToken)
      // On Android/iOS, idToken is returned
      if (idToken == null && accessToken == null) {
        setState(() => _isGoogleLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to get Google token. Please try again.',
                  style: GoogleFonts.outfit()),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }

      final error = await ApiService().loginWithGoogle(
        idToken: idToken,
        accessToken: accessToken,
      );


      if (mounted) {
        setState(() => _isGoogleLoading = false);
        if (error == null) {
          final currentUser = ApiService().currentUser;
          if (currentUser != null && (currentUser.gender == null || currentUser.nakshatra == null)) {
            Navigator.pushReplacementNamed(context, '/profile-setup');
          } else {
            Navigator.pushReplacementNamed(context, '/home');
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(error, style: GoogleFonts.outfit()),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Google Sign-In error: $e',
                style: GoogleFonts.outfit()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _handleSignIn() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);
    
    final errorMessage = await ApiService().login(
      _emailController.text.trim(),
      _passwordController.text.trim(),
    );

    if (mounted) {
      setState(() => _isLoading = false);
      if (errorMessage == null) {
        final currentUser = ApiService().currentUser;
        if (currentUser != null && (currentUser.gender == null || currentUser.nakshatra == null)) {
          Navigator.pushReplacementNamed(context, '/profile-setup');
        } else {
          Navigator.pushReplacementNamed(context, '/home');
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              errorMessage,
              style: GoogleFonts.outfit(color: AppColors.textPrimary, fontWeight: FontWeight.w500),
            ),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            action: errorMessage.toLowerCase().contains('register')
                ? SnackBarAction(
                    label: 'Register',
                    textColor: AppColors.textPrimary,
                    onPressed: () {
                      Navigator.pushNamed(context, '/register');
                    },
                  )
                : null,
          ),
        );
      }
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      // ── Web-only download banner at top ──────────────────────────────────
      bottomNavigationBar: kIsWeb ? _buildWebDownloadBanner() : null,
      body: Stack(
        children: [
          // ── Subtle red top glow ──────────────────────────────────────────
          Positioned(
            top: -80,
            left: -60,
            right: -60,
            child: Container(
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFB91C1C).withOpacity(0.18),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // ── Purple glow – bottom right ───────────────────────────────────
          Positioned(
            bottom: -100,
            right: -80,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF7C3AED).withOpacity(0.10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // ── Main scrollable content ──────────────────────────────────────
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(height: 20),

                        // ── Small header ─────────────────────────────────
                        _buildSmallHeader(),

                        SizedBox(height: 40),

                        // ── Welcome heading ──────────────────────────────
                        Text(
                          'Welcome Back',
                          style: GoogleFonts.outfit(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            height: 1.2,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Sign in to continue finding your matches',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w400,
                          ),
                        ),

                        SizedBox(height: 40),

                        // ── Email field ──────────────────────────────────
                        _buildLabel('Email Address'),
                        SizedBox(height: 8),
                        _buildEmailField(),

                        SizedBox(height: 20),

                        // ── Password field ───────────────────────────────
                        _buildLabel('Password'),
                        SizedBox(height: 8),
                        _buildPasswordField(),

                        SizedBox(height: 12),

                        // ── Forgot password ──────────────────────────────
                        Align(
                          alignment: Alignment.centerRight,
                          child: GestureDetector(
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (ctx) {
                                  final resetEmailController = TextEditingController(text: _emailController.text);
                                  return AlertDialog(
                                    backgroundColor: AppColors.surface,
                                    title: Text('Reset Password', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Enter your email address and we will send you a link to reset your password.', style: GoogleFonts.outfit(color: AppColors.textSecondary, fontSize: 14)),
                                        SizedBox(height: 16),
                                        TextField(
                                          controller: resetEmailController,
                                          style: TextStyle(color: AppColors.textPrimary),
                                          decoration: InputDecoration(
                                            hintText: 'you@example.com',
                                            hintStyle: TextStyle(color: AppColors.textMuted),
                                            filled: true,
                                            fillColor: AppColors.surfaceLight,
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12),
                                              borderSide: BorderSide.none,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(ctx),
                                        child: Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF7C3AED),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                        onPressed: () async {
                                          final email = resetEmailController.text.trim();
                                          if (email.isEmpty) return;
                                          Navigator.pop(ctx);
                                          // Show loading while sending
                                          final error = await ApiService().sendPasswordResetEmail(email);
                                          if (!mounted) return;
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                error == null
                                                    ? 'OTP sent to $email. Use it to verify and set a new password.'
                                                    : error,
                                                style: GoogleFonts.outfit(),
                                              ),
                                              backgroundColor: error == null
                                                  ? const Color(0xFF059669)
                                                  : Colors.redAccent,
                                            ),
                                          );
                                        },
                                        child: Text('Send Link', style: TextStyle(color: AppColors.textPrimary)),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                            child: Text(
                              'Forgot Password?',
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: 36),

                        // ── Sign In button ───────────────────────────────
                        _buildSignInButton(),

                        SizedBox(height: 28),

                        // ── Divider ──────────────────────────────────────
                        _buildDivider(),

                        SizedBox(height: 28),

                        // ── Google button ────────────────────────────────
                        _buildGoogleButton(),

                        // ── Fingerprint button (shows only if biometrics available) ──
                        if (_isBiometricAvailable) ...[
                          SizedBox(height: 16),
                          _buildBiometricButton(),
                        ],

                        SizedBox(height: 40),

                        // ── Register link ────────────────────────────────
                        _buildRegisterLink(),

                        SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Small header with logo ─────────────────────────────────────────────────
  Widget _buildSmallHeader() {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)],
            ),
          ),
          child: Center(
            child: Text(
              'AC',
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
        SizedBox(width: 10),
        Text(
          'Cerebr00',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  // ── Field label ───────────────────────────────────────────────────────────
  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.outfit(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
        letterSpacing: 0.2,
      ),
    );
  }

  // ── Email field ───────────────────────────────────────────────────────────
  Widget _buildEmailField() {
    return TextFormField(
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
      style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 15),
      cursorColor: const Color(0xFF7C3AED),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Please enter your email';
        if (!v.contains('@')) return 'Enter a valid email';
        return null;
      },
      decoration: _inputDecoration(
        hint: 'you@example.com',
        icon: Icons.email_outlined,
      ),
    );
  }

  // ── Password field ────────────────────────────────────────────────────────
  Widget _buildPasswordField() {
    return TextFormField(
      controller: _passwordController,
      obscureText: _obscurePassword,
      style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 15),
      cursorColor: const Color(0xFF7C3AED),
      validator: (v) {
        if (v == null || v.isEmpty) return 'Please enter your password';
        if (v.length < 6) return 'Password must be at least 6 characters';
        return null;
      },
      decoration: _inputDecoration(
        hint: '••••••••',
        icon: Icons.lock_outline,
        suffix: IconButton(
          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
          icon: Icon(
            _obscurePassword
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            color: AppColors.textSecondary,
            size: 20,
          ),
        ),
      ),
    );
  }

  // ── Shared input decoration ───────────────────────────────────────────────
  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.outfit(
        color: AppColors.textSecondary.withOpacity(0.5),
        fontSize: 14,
      ),
      prefixIcon: Icon(icon, color: AppColors.textSecondary, size: 20),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.surface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Color(0xFF7C3AED), width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Color(0xFFB91C1C)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Color(0xFFB91C1C), width: 1.8),
      ),
      errorStyle: GoogleFonts.outfit(
        fontSize: 12,
        color: const Color(0xFFB91C1C),
      ),
    );
  }

  // ── Sign In button ────────────────────────────────────────────────────────
  Widget _buildSignInButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _handleSignIn,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7C3AED).withOpacity(0.35),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Center(
          child: _isLoading
              ? SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor: AlwaysStoppedAnimation(AppColors.textPrimary),
                  ),
                )
              : Text(
                  'Sign In',
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
        ),
      ),
    );
  }

  // ── 'or continue with' divider ────────────────────────────────────────────
  Widget _buildDivider() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, AppColors.divider],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'or continue with',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.divider, Colors.transparent],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Google sign-in button ─────────────────────────────────────────────────
  Widget _buildGoogleButton() {
    return GestureDetector(
      onTap: _isGoogleLoading ? null : _handleGoogleSignIn,
      child: Container(
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border, width: 1.2),
        ),
        child: _isGoogleLoading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Google 'G' icon approximation
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.textPrimary,
              ),
              child: Center(
                child: Text(
                  'G',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4285F4),
                  ),
                ),
              ),
            ),
            SizedBox(width: 12),
            Text(
              'Continue with Google',
              style: GoogleFonts.outfit(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }


  // ── Register link ─────────────────────────────────────────────────────────
  Widget _buildRegisterLink() {
    return Center(
      child: GestureDetector(
        onTap: () => Navigator.pushNamed(context, '/register'),
        child: RichText(
          text: TextSpan(
            style: GoogleFonts.outfit(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
            children: [
              const TextSpan(text: "Don't have an account? "),
              TextSpan(
                text: 'Register',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF7C3AED),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Biometric / Fingerprint button ────────────────────────────────────────
  Widget _buildBiometricButton() {
    return GestureDetector(
      onTap: _handleBiometricLogin,
      child: Container(
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF7C3AED), Color(0xFF5B21B6)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7C3AED).withOpacity(0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.fingerprint, color: Colors.white, size: 26),
            const SizedBox(width: 12),
            Text(
              'Login with $_biometricLabel',
              style: GoogleFonts.outfit(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Web Download Banner ───────────────────────────────────────────────────
  void _showWebInstallNotification() {
    if (!kIsWeb) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.android_rounded, color: Color(0xFF10B981), size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Android mobile par aap app download karke install kar sakte hain!',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: 'Install Now',
            textColor: const Color(0xFFF59E0B),
            onPressed: () async {
              final uri = Uri.parse(
                'https://github.com/hardikbansal07/app/releases/latest/download/app-release.apk',
              );
              if (await canLaunchUrl(uri)) launchUrl(uri);
            },
          ),
          duration: const Duration(seconds: 8),
          backgroundColor: const Color(0xFF1A1A24),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Colors.white10),
          ),
        ),
      );
    });
  }

  // ── Web Download Banner ───────────────────────────────────────────────────
  Widget _buildWebDownloadBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F13),
        border: Border(
          top: BorderSide(color: Colors.white.withOpacity(0.08), width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // App icon
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
              ),
            ),
            child: const Center(
              child: Text('C', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Android mobile par aap app download karke install kar sakte hain.',
              style: GoogleFonts.outfit(
                fontSize: 13,
                color: Colors.white70,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Android Download button
          GestureDetector(
            onTap: () async {
              final uri = Uri.parse(
                'https://github.com/hardikbansal07/app/releases/latest/download/app-release.apk',
              );
              if (await canLaunchUrl(uri)) launchUrl(uri);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF7C3AED), Color(0xFF5B21B6)],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  const Icon(Icons.android, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Install Now',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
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
