import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import '../../core/theme/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/services/api_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  bool _acceptedTerms = false;

  String _fetchedTerms = '';
  String _fetchedPrivacy = '';
  String _termsVersion = '1.0';

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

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

    _termsRecognizer = TapGestureRecognizer()..onTap = () => _showDocumentDialog(context, 'Terms of Service', _fetchedTerms.isNotEmpty ? _fetchedTerms : _termsText);
    _privacyRecognizer = TapGestureRecognizer()..onTap = () => _showDocumentDialog(context, 'Privacy Policy', _fetchedPrivacy.isNotEmpty ? _fetchedPrivacy : _privacyText);
    
    _loadLegalDocuments();
  }

  void _loadLegalDocuments() async {
    final docs = await ApiService().fetchLegalDocuments();
    if (docs != null && mounted) {
      setState(() {
        _fetchedTerms = docs['terms'] ?? '';
        _fetchedPrivacy = docs['privacy'] ?? '';
        _termsVersion = docs['terms_version'] ?? '1.0';
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _fadeController.dispose();
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  void _handleCreateAccount() async {
    if (!_acceptedTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please accept the Terms of Service and Privacy Policy to continue.',
            style: GoogleFonts.outfit(),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);
    
    final success = await ApiService().register(
      _emailController.text.trim(),
      _passwordController.text.trim(),
      acceptedTermsVersion: _termsVersion,
    );

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        if (_nameController.text.trim().isNotEmpty) {
          await ApiService().updateProfile(fullName: _nameController.text.trim());
        }
        Navigator.pushReplacementNamed(context, '/profile-setup');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Registration failed. Email might already exist.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // ── Top purple glow ──────────────────────────────────────────────
          Positioned(
            top: -100,
            right: -60,
            child: Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF7C3AED).withOpacity(0.14),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // ── Bottom red glow ──────────────────────────────────────────────
          Positioned(
            bottom: -80,
            left: -60,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFB91C1C).withOpacity(0.10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // ── Main content ─────────────────────────────────────────────────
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

                        // ── Heading ──────────────────────────────────────
                        Text(
                          'Create Account',
                          style: GoogleFonts.outfit(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            height: 1.2,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Join and discover your perfect matches',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w400,
                          ),
                        ),

                        SizedBox(height: 40),

                        // ── Name field ───────────────────────────────────
                        _buildLabel('Full Name'),
                        SizedBox(height: 8),
                        _buildNameField(),

                        SizedBox(height: 20),

                        // ── Email field ──────────────────────────────────
                        _buildLabel('Email Address'),
                        SizedBox(height: 8),
                        _buildEmailField(),

                        SizedBox(height: 20),

                        // ── Password field ───────────────────────────────
                        _buildLabel('Password'),
                        SizedBox(height: 8),
                        _buildPasswordField(),
                        SizedBox(height: 8),
                        _buildPasswordStrengthMeter(),

                        SizedBox(height: 20),

                        // ── Confirm password field ───────────────────────
                        _buildLabel('Confirm Password'),
                        SizedBox(height: 8),
                        _buildConfirmPasswordField(),
                        SizedBox(height: 8),
                        _buildPasswordMatchIndicator(),

                        SizedBox(height: 28),

                        // ── Terms notice ─────────────────────────────────
                        _buildTermsNotice(),

                        SizedBox(height: 24),

                        // ── Create Account button ─────────────────────────
                        _buildCreateAccountButton(),

                        SizedBox(height: 36),

                        // ── Sign In link ──────────────────────────────────
                        _buildSignInLink(),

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

  // ── Small header ──────────────────────────────────────────────────────────
  Widget _buildSmallHeader() {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.maybePop(context),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary,
              size: 16,
            ),
          ),
        ),
        SizedBox(width: 14),
        Container(
          width: 34,
          height: 34,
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
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
        SizedBox(width: 8),
        Text(
          'Cerebr00',
          style: GoogleFonts.outfit(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  // ── Label ─────────────────────────────────────────────────────────────────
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

  // ── Name field ────────────────────────────────────────────────────────────
  Widget _buildNameField() {
    return TextFormField(
      controller: _nameController,
      keyboardType: TextInputType.name,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 15),
      cursorColor: const Color(0xFF7C3AED),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Please enter your name';
        final val = v.trim();
        if (val.length < 3) return 'Name must be at least 3 characters';
        if (val.length > 50) return 'Name must be under 50 characters';
        if (!RegExp(r'^[a-zA-Z\s\-]+$').hasMatch(val)) {
          return 'Name can only contain letters, spaces, and hyphens';
        }
        return null;
      },
      decoration: _inputDecoration(
        hint: 'John Doe',
        icon: Icons.person_outline_rounded,
      ),
    );
  }

  // ── Email field ───────────────────────────────────────────────────────────
  Widget _buildEmailField() {
    return TextFormField(
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 15),
      cursorColor: const Color(0xFF7C3AED),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Please enter your email';
        if (!v.contains('@')) return 'Enter a valid email address';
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
      textInputAction: TextInputAction.next,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onChanged: (_) => setState(() {}),
      style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 15),
      cursorColor: const Color(0xFF7C3AED),
      validator: (v) {
        if (v == null || v.isEmpty) return 'Please enter a password';
        if (v.length < 10) return 'Password must be at least 10 characters';
        if (!v.contains(RegExp(r'[A-Z]'))) return 'Must contain at least one uppercase letter';
        if (!v.contains(RegExp(r'[a-z]'))) return 'Must contain at least one lowercase letter';
        if (!v.contains(RegExp(r'[0-9]'))) return 'Must contain at least one digit';
        if (!v.contains(RegExp(r'[@#$!%*?&]'))) return r'Must contain at least one special character (@#$!%*?&)';
        return null;
      },
      decoration: _inputDecoration(
        hint: '••••••••',
        icon: Icons.lock_outline_rounded,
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

  // ── Confirm password field ────────────────────────────────────────────────
  Widget _buildConfirmPasswordField() {
    return TextFormField(
      controller: _confirmPasswordController,
      obscureText: _obscureConfirmPassword,
      textInputAction: TextInputAction.done,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onChanged: (_) => setState(() {}),
      style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 15),
      cursorColor: const Color(0xFF7C3AED),
      validator: (v) {
        if (v == null || v.isEmpty) return 'Please confirm your password';
        if (v != _passwordController.text) return 'Passwords do not match';
        return null;
      },
      decoration: _inputDecoration(
        hint: '••••••••',
        icon: Icons.lock_outline_rounded,
        suffix: IconButton(
          onPressed: () => setState(
              () => _obscureConfirmPassword = !_obscureConfirmPassword),
          icon: Icon(
            _obscureConfirmPassword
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

  // ── Password strength hint & meter ────────────────────────────────────────
  double _calculatePasswordStrength(String pwd) {
    if (pwd.isEmpty) return 0.0;
    double score = 0.0;
    if (pwd.length >= 10) score += 0.2;
    if (pwd.contains(RegExp(r'[A-Z]'))) score += 0.2;
    if (pwd.contains(RegExp(r'[a-z]'))) score += 0.2;
    if (pwd.contains(RegExp(r'[0-9]'))) score += 0.2;
    if (pwd.contains(RegExp(r'[@#$!%*?&]'))) score += 0.2;
    return score;
  }

  Widget _buildPasswordStrengthMeter() {
    final pwd = _passwordController.text;
    if (pwd.isEmpty) return const SizedBox.shrink();
    
    final strength = _calculatePasswordStrength(pwd);
    Color color;
    String label;
    if (strength <= 0.4) {
      color = const Color(0xFFEF4444); // Red
      label = 'Weak';
    } else if (strength <= 0.8) {
      color = const Color(0xFFF59E0B); // Orange
      label = 'Medium';
    } else {
      color = const Color(0xFF10B981); // Green
      label = 'Strong';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: strength,
                  backgroundColor: Colors.white12,
                  color: color,
                  minHeight: 5,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          r'Password must be at least 10 characters long and contain uppercase, lowercase, digit, and special symbol (@#$!%*?&).',
          style: GoogleFonts.outfit(
            fontSize: 11,
            color: AppColors.textSecondary.withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordMatchIndicator() {
    final pwd = _passwordController.text;
    final confirm = _confirmPasswordController.text;
    if (confirm.isEmpty) return const SizedBox.shrink();

    final matches = pwd == confirm;
    final color = matches ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    final icon = matches ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded;
    final text = matches ? 'Passwords match' : 'Passwords do not match';

    return Row(
      children: [
        Icon(icon, color: color, size: 14),
        const SizedBox(width: 6),
        Text(
          text,
          style: GoogleFonts.outfit(
            fontSize: 11,
            color: color,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildTermsNotice() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Theme(
            data: Theme.of(context).copyWith(
              unselectedWidgetColor: AppColors.textSecondary.withOpacity(0.5),
            ),
            child: Checkbox(
              value: _acceptedTerms,
              activeColor: const Color(0xFF7C3AED),
              checkColor: Colors.white,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onChanged: (val) {
                setState(() {
                  _acceptedTerms = val ?? false;
                });
              },
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
                children: [
                  const TextSpan(
                      text: 'By creating an account, you agree to our '),
                  TextSpan(
                    text: 'Terms of Service',
                    recognizer: _termsRecognizer,
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: const Color(0xFF7C3AED),
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                  const TextSpan(text: ' and '),
                  TextSpan(
                    text: 'Privacy Policy',
                    recognizer: _privacyRecognizer,
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: const Color(0xFF7C3AED),
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                  const TextSpan(text: '.'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDocumentDialog(BuildContext context, String title, String content) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF0F0F13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white54, size: 20),
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
          content: Container(
            width: double.maxFinite,
            constraints: const BoxConstraints(maxHeight: 400),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Text(
                content,
                style: GoogleFonts.outfit(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Close',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF7C3AED),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static const String _termsText = '''
Welcome to Cerebr00 (also referred to as "AstroCare"). By accessing or using our mobile application and web services (collectively, the "Service"), you agree to be bound by these Terms of Service ("Terms"). Please read them carefully.

1. Acceptance of Terms
By creating an account, registering, or using Cerebr00, you agree to comply with and be bound by these Terms, our Privacy Policy, and any additional guidelines provided. If you do not agree, you must not use the Service.

2. User Accounts & Verification
- To access certain features, you must register by providing a valid email address and verified OTP.
- You are responsible for maintaining the confidentiality of your account credentials (passwords and authentication tokens).
- You agree to provide accurate and complete registration info, including birth details (Date, Time, and Location) which are necessary for chart calculation.

3. Nature of Astrological Services & Disclaimers
- Astrological calculations, matchmaking compatibilities, and charts are generated based on astronomical algorithms and parameters.
- These calculations and insights are provided for personal self-reflection, awareness, and entertainment purposes. We make no guarantees regarding the absolute accuracy, future predictions, or outcomes of compatibilities.
- The Service does not constitute professional psychological, relationship, financial, or medical advice.

4. User Conduct & Community Rules
- You agree not to post harmful, abusive, harassing, defamatory, or obscene content in communities or messages.
- You will not attempt to bypass security, reverse engineer the application, or scrape user profiles.
- Any violation of these guidelines may result in immediate suspension or termination of your account.

5. Modifications to the Service
We reserve the right to modify, suspend, or terminate the Service or any part of it at any time without notice. We are not liable to you or any third party for such modifications.

6. Governing Law
These Terms shall be governed by and construed in accordance with the laws applicable to the jurisdiction where Cerebr00 operates, without regard to conflict of law principles.
''';

  static const String _privacyText = '''
At Cerebr00, your privacy is our top priority. This Privacy Policy describes how we collect, use, store, and protect your personal information when you use our web and mobile applications.

1. Information We Collect
To provide accurate astrological charts and compatibility matching, we collect the following:
- Account Data: Email address and authentication credentials.
- Astrological Details: Date of Birth, Time of Birth, and Gender.
- Location Coordinates: City and geographical coordinates (Latitude and Longitude) to identify exact local birth time zones and nakshatra calculations.
- Profile Details: Name, biography, avatar picture, and optional user posts.

2. How We Use Your Information
We use the collected data to:
- Perform precise chart calculations, nakshatra, and pada evaluations.
- Match profiles based on astrological criteria and compatibility algorithms.
- Deliver secure authentication via OTP and session tokens.
- Securely retrieve city matching and geocoding details using our backend proxy.

3. Privacy Controls & Data Sharing
- Privacy Settings: You have full control over your profile visibility. You can toggle your account to "Private" in Settings to require follow approval before others can view your profile details.
- Public Sharing: Public posts and details inside communities are visible to other members.
- We do not sell, rent, or trade your personal birth data or private credentials to third-party advertisers.

4. Security of Data
- We implement industry-standard encryption, including SSL/HTTPS transport and secure password hashing algorithms (Bcrypt).
- User authentication tokens are stored securely using device-level secure storage (Keychain/Keystore) on mobile or browser secure storage.

5. Data Retention & Account Deletion
We retain your personal data only as long as your account is active. You may request complete account deletion at any time through the profile settings, which will permanently purge your email, credentials, and astrological coordinates from our databases.
''';

  // ── Create Account button ─────────────────────────────────────────────────
  Widget _buildCreateAccountButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _handleCreateAccount,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: _acceptedTerms ? 1.0 : 0.5,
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
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Create Account',
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  // ── Sign In link ──────────────────────────────────────────────────────────
  Widget _buildSignInLink() {
    return Center(
      child: GestureDetector(
        onTap: () => Navigator.maybePop(context),
        child: RichText(
          text: TextSpan(
            style: GoogleFonts.outfit(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
            children: [
              const TextSpan(text: 'Already have an account? '),
              TextSpan(
                text: 'Sign In',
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
}
