import 'package:flutter/material.dart';
import 'core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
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

import 'data/services/api_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await ApiService().init();
  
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
      title: 'AstroCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeProvider.themeMode,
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
