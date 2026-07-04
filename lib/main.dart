import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/splash_screen.dart';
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
import 'data/models/models.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_background/flutter_background.dart';
import 'data/services/api_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF080808),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    const androidConfig = FlutterBackgroundAndroidConfig(
      notificationTitle: "AstroCare Screen Sharing",
      notificationText: "AstroCare is sharing your screen in the background",
      notificationImportance: AndroidNotificationImportance.normal,
      notificationIcon: AndroidResource(name: 'ic_launcher', defType: 'mipmap'),
    );
    await FlutterBackground.initialize(androidConfig: androidConfig);
  }

  await ApiService().init();
  
  runApp(const AstroCareApp());
}

class AstroCareApp extends StatelessWidget {
  static final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  const AstroCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scaffoldMessengerKey: messengerKey,
      navigatorKey: navigatorKey,
      title: 'AstroCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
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
      },
    );
  }
}
