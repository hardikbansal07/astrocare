import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/models.dart';
import '../../data/services/websocket_service.dart';
import '../../data/services/api_service.dart';

class IncomingCallScreen extends StatefulWidget {
  const IncomingCallScreen({super.key});

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  Timer? _vibrateTimer;
  Timer? _timeoutTimer;
  StreamSubscription? _rawSubscription;
  UserModel? _caller;
  String _callType = 'voice';
  bool _responded = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    // Start ringing vibration loop
    _vibrateTimer = Timer.periodic(const Duration(milliseconds: 1500), (timer) {
      if (!_responded) {
        HapticFeedback.vibrate();
      }
    });

    // Listen to call cancellation events (hangup) from the caller
    _rawSubscription = WebSocketService().rawStream.listen((parsed) {
      if (parsed['call_event'] == 'hangup' || parsed['call_event'] == 'decline') {
        final senderId = parsed['sender_id']?.toString();
        if (_caller != null && senderId == _caller!.id) {
          _responded = true;
          _vibrateTimer?.cancel();
          _timeoutTimer?.cancel();
          if (mounted) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Call cancelled by caller.'),
                backgroundColor: AppColors.surface,
              ),
            );
          }
        }
      }
    });

    // 30 seconds auto-decline timeout
    _timeoutTimer = Timer(const Duration(seconds: 30), () {
      _declineCall();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_caller == null) {
      final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      if (args != null) {
        _caller = args['caller'] as UserModel?;
        _callType = args['callType'] as String? ?? 'voice';
        _fetchFullCallerProfile();
      }
    }
  }

  Future<void> _fetchFullCallerProfile() async {
    if (_caller == null) return;
    try {
      final fullProfile = await ApiService().fetchUserProfileById(_caller!.id);
      if (fullProfile != null && mounted) {
        setState(() {
          _caller = fullProfile;
        });
      }
    } catch (e) {
      debugPrint('Error fetching caller profile: $e');
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _vibrateTimer?.cancel();
    _timeoutTimer?.cancel();
    _rawSubscription?.cancel();
    super.dispose();
  }

  void _declineCall() {
    if (_responded || _caller == null) return;
    _responded = true;

    // Send decline event to caller
    WebSocketService().sendRaw({
      'call_event': 'decline',
      'sender_id': ApiService().currentUser?.id ?? '0',
      'receiver_id': _caller!.id,
    });

    Navigator.pop(context);
  }

  void _acceptCall() {
    if (_responded || _caller == null) return;
    _responded = true;

    // Send accept event to caller
    WebSocketService().sendRaw({
      'call_event': 'accept',
      'sender_id': ApiService().currentUser?.id ?? '0',
      'receiver_id': _caller!.id,
    });

    // Replace current screen with the Chat view and trigger WebRTC call
    Navigator.pushReplacementNamed(
      context,
      '/chat',
      arguments: {
        'user': _caller!,
        'joinCall': _callType,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_caller == null) {
      return Scaffold(
        drawerEnableOpenDragGesture: false,
        endDrawerEnableOpenDragGesture: false,
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.accentPurple),
        ),
      );
    }

    final isVideo = _callType == 'video';
    final initials = _caller!.name.isNotEmpty
        ? _caller!.name.split(' ').map((w) => w[0]).take(2).join().toUpperCase()
        : 'U';

    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Stack(
          children: [
            // Ambient glowing backdrops
            Positioned(
              top: MediaQuery.of(context).size.height * 0.15,
              left: MediaQuery.of(context).size.width * 0.15,
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isVideo ? const Color(0x1510B981) : const Color(0x157C3AED),
                  backgroundBlendMode: BlendMode.screen,
                ),
              ),
            ),

            Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top Header info
                Padding(
                  padding: const EdgeInsets.only(top: 40.0),
                  child: Column(
                    children: [
                      Text(
                        'CEREBR00 CALL',
                        style: TextStyle(
                          color: AppColors.textHint,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 2,
                        ),
                      ),
                      SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isVideo ? Icons.videocam_rounded : Icons.phone_callback_rounded,
                            color: isVideo ? const Color(0xFF10B981) : const Color(0xFF7C3AED),
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Text(
                            isVideo ? 'Incoming Video Call...' : 'Incoming Voice Call...',
                            style: GoogleFonts.outfit(
                              color: isVideo ? const Color(0xFF10B981) : const Color(0xFF7C3AED),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Center Pulsing Avatar & Profile Info
                Column(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        // Pulsing Rings
                        ...List.generate(3, (index) {
                          return AnimatedBuilder(
                            animation: _pulseController,
                            builder: (context, child) {
                              final delay = index * 0.33;
                              double progress = _pulseController.value - delay;
                              if (progress < 0) progress += 1.0;
                              return Container(
                                width: 110 + (progress * 130),
                                height: 110 + (progress * 130),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isVideo
                                        ? const Color(0xFF10B981).withOpacity(1.0 - progress)
                                        : const Color(0xFF7C3AED).withOpacity(1.0 - progress),
                                    width: 1.5,
                                  ),
                                ),
                              );
                            },
                          );
                        }),

                        // Avatar Circle
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: isVideo
                                  ? [const Color(0xFF10B981), const Color(0xFF047857)]
                                  : [const Color(0xFF7C3AED), const Color(0xFFB91C1C)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: isVideo
                                    ? const Color(0xFF10B981).withOpacity(0.4)
                                    : const Color(0xFF7C3AED).withOpacity(0.4),
                                blurRadius: 20,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              initials,
                              style: GoogleFonts.outfit(
                                fontSize: 36,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 30),
                    Text(
                      _caller!.name,
                      style: GoogleFonts.outfit(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      _caller!.handle,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),

                // Bottom Action Buttons
                Padding(
                  padding: const EdgeInsets.only(bottom: 60.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Decline Button
                      Column(
                        children: [
                          GestureDetector(
                            onTap: _declineCall,
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFFB91C1C),
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x66B91C1C),
                                    blurRadius: 16,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Icon(
                                Icons.call_end_rounded,
                                color: AppColors.textPrimary,
                                size: 30,
                              ),
                            ),
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Decline',
                            style: GoogleFonts.outfit(
                              color: AppColors.textMuted,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),

                      // Accept Button
                      Column(
                        children: [
                          GestureDetector(
                            onTap: _acceptCall,
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isVideo ? const Color(0xFF10B981) : const Color(0xFF7C3AED),
                                boxShadow: [
                                  BoxShadow(
                                    color: isVideo
                                        ? const Color(0x6610B981)
                                        : const Color(0x667C3AED),
                                    blurRadius: 16,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Icon(
                                isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                                color: AppColors.textPrimary,
                                size: 30,
                              ),
                            ),
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Accept',
                            style: GoogleFonts.outfit(
                              color: AppColors.textMuted,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
