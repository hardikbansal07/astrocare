import 'package:flutter/material.dart';
import 'core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/auth/profile_setup_screen.dart';
import 'features/home/home_screen.dart';
import 'features/discover/discover_screen.dart';
import 'features/chat/chat_screen.dart';
import 'features/chat/incoming_call_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/communities/communities_screen.dart';
import 'features/communities/create_community_screen.dart';
import 'features/home/search_screen.dart';
import 'features/home/reels_viewer_screen.dart';
import 'features/home/upload_reel_screen.dart';
import 'features/home/create_post_screen.dart';
import 'features/home/landing_screen.dart';
import 'data/models/models.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'data/services/api_service.dart';
import 'package:google_fonts/google_fonts.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  
  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
      child: const AstroCareApp(),
    ),
  );
}

class AstroCareApp extends StatelessWidget {
  static final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  const AstroCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: themeProvider.isDarkMode ? Brightness.light : Brightness.dark,
        statusBarBrightness: themeProvider.isDarkMode ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: themeProvider.isDarkMode ? AppColors.background : const Color(0xFFFAFAFA),
        systemNavigationBarIconBrightness: themeProvider.isDarkMode ? Brightness.light : Brightness.dark,
      ),
    );

    return MaterialApp(
      scaffoldMessengerKey: messengerKey,
      navigatorKey: navigatorKey,
      title: 'Cerebr00',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeProvider.themeMode,
      initialRoute: '/',
      routes: {
        '/': (context) => const AuthGate(),
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/profile-setup': (context) => const ProfileSetupScreen(),
        '/home': (context) => const HomeScreen(),
        '/discover': (context) => const DiscoverScreen(),
        '/chat': (context) => const ChatScreen(),
        '/incoming-call': (context) => const IncomingCallScreen(),
        '/profile': (context) => const ProfileScreen(),
        '/communities': (context) => const CommunitiesScreen(),
        '/create_community': (context) => const CreateCommunityScreen(),
        '/search': (context) => const SearchScreen(),
        '/reels-viewer': (context) {
          final args = ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
          return ReelsViewerScreen(
            reels: args['reels'] as List<ReelModel>,
            initialIndex: args['initialIndex'] as int,
          );
        },
        '/upload-reel': (context) => const UploadReelScreen(),
        '/create-post': (context) => const CreatePostScreen(),
        '/landing': (context) => const LandingScreen(),
      },
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    // 1. Handshake with /api/v1/app/config to check forced updates/maintenance
    final config = await ApiService().fetchAppConfig();
    if (config != null) {
      final forceUpdate = config['force_update'] as bool? ?? false;
      final maintenanceMode = config['maintenance_mode'] as bool? ?? false;
      
      if (maintenanceMode && mounted) {
        _showBlockingDialog(
          title: 'Under Maintenance',
          message: 'Cerebr00 is currently undergoing maintenance. Please try again later.',
        );
        return;
      }
      
      if (forceUpdate && mounted) {
        _showBlockingDialog(
          title: 'Update Required',
          message: 'A new version of Cerebr00 is available. Please update to continue.',
        );
        return;
      }
    }

    await ApiService().init();
    if (mounted) {
      if (ApiService().isAuthenticated) {
        final currentUser = ApiService().currentUser;
        if (currentUser != null && (currentUser.gender == null || currentUser.nakshatra == null)) {
          Navigator.pushReplacementNamed(context, '/profile-setup');
        } else {
          Navigator.pushReplacementNamed(context, '/home');
        }
      } else {
        Navigator.pushReplacementNamed(context, '/login');
      }
    }
  }

  void _showBlockingDialog({required String title, required String message}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          backgroundColor: const Color(0xFF16161D),
          title: Text(
            title, 
            style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: Text(
            message, 
            style: GoogleFonts.outfit(color: Colors.white70),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: isDark ? const Color(0xFF080808) : Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
                ),
              ),
              child: Center(
                child: Text(
                  'AC',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            SizedBox(height: 24),
            CircularProgressIndicator(
              color: isDark ? Colors.white70 : const Color(0xFF7C3AED),
              strokeWidth: 2.5,
            ),
          ],
        ),
      ),
    );
  }
}
