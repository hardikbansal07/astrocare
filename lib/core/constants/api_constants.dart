import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

class ApiConstants {
  ApiConstants._();

  // Toggle this to true to use the deployed production server
  static const bool useProduction = true;
  // Replace this with your actual Azure URL domain once deployed
  static const String productionDomain = 'astrocare-backend-aza4a6hab4hpgtfx.centralindia-01.azurewebsites.net';

  static String get baseUrl {
    if (useProduction) {
      return 'https://$productionDomain/api/v1';
    }
    if (kIsWeb) return 'http://localhost:5000/api/v1';
    try {
      if (Platform.isAndroid) return 'http://10.0.2.2:5000/api/v1';
    } catch (_) {}
    return 'http://localhost:5000/api/v1';
  }

  // Auth endpoints
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String refreshToken = '/auth/refresh';
  static const String sendOtp = '/auth/send-otp';
  static const String verifyOtp = '/auth/verify-otp';
  static const String appConfig = '/app/config';


  // User endpoints
  static const String userProfile = '/profiles/me';
  static const String updateProfile = '/profiles/update';
  static const String uploadAvatar = '/profiles/avatar';

  // Matching endpoints
  static const String findMatches = '/match/find';
  static const String matchDetails = '/match/details';
  static const String calculateCompatibility = '/match/compatibility';
  static const String calculateBirthDetails = '/astrology/birth-details';

  // Chat endpoints
  static const String chatList = '/chats/conversations';
  static const String chatMessages = '/chats/conversations';
  static const String sendMessage = '/chats/send';

  // Community endpoints
  static const String communities = '/communities';
  static const String communityChannels = '/communities'; // Will append /{id}/channels
  static const String communityDetails = '/community/details';
  static const String joinCommunity = '/community/join';

  // Group endpoints
  static const String groups = '/groups';

  // WebSocket
  static String get wsUrl {
    if (useProduction) {
      return 'wss://$productionDomain/ws';
    }
    if (kIsWeb) return 'ws://localhost:5000/ws';
    try {
      if (Platform.isAndroid) return 'ws://10.0.2.2:5000/ws';
    } catch (_) {}
    return 'ws://localhost:5000/ws';
  }

  // Request timeouts
  static const int connectTimeout = 45000;
  static const int receiveTimeout = 60000;
}

class AppConstants {
  AppConstants._();

  static const String appName = 'Cerebr00';
  static const String appTagline = 'Find your perfect match';
  static const String appVersion = '1.0.0';

  // Pagination
  static const int pageSize = 20;

  // Match thresholds
  static const double highMatchThreshold = 80.0;
  static const double mediumMatchThreshold = 60.0;

  // Story duration
  static const int storyDurationSeconds = 5;

  // Image quality
  static const int imageQuality = 85;
  static const int maxImageSize = 5; // MB

  // Chat
  static const int maxMessageLength = 1000;
  static const int typingDebounceMs = 500;
}
