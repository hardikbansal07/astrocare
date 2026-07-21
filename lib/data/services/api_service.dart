import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';
import 'websocket_service.dart';
import '../../../core/constants/api_constants.dart';
import '../models/models.dart';
import '../../core/utils/crypto_utils.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../main.dart';
import 'package:image_picker/image_picker.dart';

class ApiService extends ChangeNotifier {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  static const _secureStorage = FlutterSecureStorage();

  ApiService._internal() {
    // Base options shared by both Dio instances
    final baseOpts = BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: const Duration(milliseconds: ApiConstants.connectTimeout),
      receiveTimeout: const Duration(milliseconds: ApiConstants.receiveTimeout),
    );

    _dio = Dio(baseOpts);

    // Separate clean Dio for refresh calls — no interceptor to avoid loops.
    _refreshDio = Dio(baseOpts);

    // Add interceptor to send authorization token via Bearer header ONLY.
    // SECURITY: Tokens MUST NOT be sent as URL query parameters (?token=...)
    // because query params are recorded in:
    //   - Server access logs (uvicorn, nginx, Azure App Service)
    //   - Browser history and address bar
    //   - HTTP Referer headers sent to third-party services
    //   - CDN and proxy logs
    // RFC 6750 mandates Bearer token transmission via Authorization header only.
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (_token != null) {
            // ONLY set Authorization header — never set query param token
            options.headers['Authorization'] = 'Bearer $_token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          if (e.response?.statusCode == 401) {
            // Attempt a silent token refresh before giving up and logging out.
            final refreshed = await _tryRefreshToken();
            // Reset completer so next 401 can start a fresh refresh cycle.
            _refreshCompleter = null;
            if (refreshed) {
              // Retry the original request with the new token.
              final opts = e.requestOptions;
              opts.headers['Authorization'] = 'Bearer $_token';
              try {
                final retryResponse = await _dio.fetch(opts);
                return handler.resolve(retryResponse);
              } catch (retryErr) {
                debugPrint('Retry after refresh failed: $retryErr');
              }
            } else {
              debugPrint('Token refresh failed, logging out...');
              await logout();
            }
          }
          // FIX: Do not log full error response — may contain sensitive details
          debugPrint('API Error: ${e.response?.statusCode} ${e.requestOptions.path}');
          return handler.next(e);
        },
      ),
    );
  }

  /// Returns true if the DioException is a network/connectivity error
  /// (timeout, no internet, socket error) — as opposed to a server-side
  /// auth error (401) or business logic error (4xx/5xx).
  /// SECURITY: We ONLY skip logout for network errors. A real 401 (bad/expired
  /// token that refresh couldn't fix) still causes a proper logout.
  bool _isNetworkError(DioException e) {
    return e.type == DioExceptionType.connectionTimeout ||
           e.type == DioExceptionType.receiveTimeout ||
           e.type == DioExceptionType.sendTimeout ||
           e.type == DioExceptionType.connectionError ||
           // DioExceptionType.unknown covers SocketException (no internet)
           (e.type == DioExceptionType.unknown && e.response == null);
  }

  /// Silently refreshes the access token using the stored refresh token.
  /// Uses a Completer lock so that multiple concurrent 401s only trigger ONE
  /// refresh call — all others await the same result.
  /// Returns true if a new token was successfully obtained, false otherwise.
  Future<bool> _tryRefreshToken() async {
    // If a refresh is already in-flight, wait for it instead of starting another.
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    _refreshCompleter = Completer<bool>();
    try {
      // Read the refresh token from memory or secure storage (handles app restarts)
      final storedRefreshToken = _refreshToken ?? await _secureStorage.read(key: 'refresh_token');
      if (storedRefreshToken == null || storedRefreshToken.isEmpty) {
        debugPrint('No refresh token available.');
        _refreshCompleter!.complete(false);
        return false;
      }

      // Use the clean _refreshDio (no auth interceptor) to avoid loops.
      // SECURITY: refresh_token is sent in the JSON body, NOT as a query
      // parameter, to prevent leakage in server access logs and Referer headers.
      final response = await _refreshDio.post(
        '/auth/refresh',
        data: {'refresh_token': storedRefreshToken},
      );

      if (response.statusCode == 200) {
        final data = response.data;
        _token = data['token'];
        final newRefreshToken = data['refresh_token'];

        // Persist the new tokens
        if (_token != null) {
          final encryptedToken = CryptoUtils.encrypt(_token!);
          await _secureStorage.write(key: 'auth_token', value: encryptedToken);
        }
        if (newRefreshToken != null) {
          _refreshToken = newRefreshToken;
          await _secureStorage.write(key: 'refresh_token', value: newRefreshToken);
        }
        debugPrint('Token refreshed successfully.');
        _refreshCompleter!.complete(true);
        return true;
      }
    } catch (e) {
      debugPrint('Token refresh error: $e');
    }

    _refreshCompleter!.complete(false);
    return false;
  }

  late final Dio _dio;
  // Separate Dio instance for token refresh — bypasses the auth interceptor
  // to avoid infinite retry loops when refreshing.
  late final Dio _refreshDio;
  String? _token;
  String? _refreshToken;
  UserModel? _currentUser;

  // Completer-based lock prevents multiple concurrent 401 requests from each
  // triggering a separate refresh call. The first 401 starts the refresh;
  // all others wait for the same Completer to resolve.
  Completer<bool>? _refreshCompleter;

  String? get token => _token;
  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _token != null;

  // The single canonical Google OAuth clientId used across the entire app.
  // Must match the clientId used in login_screen.dart and landing_screen.dart.
  static const String _googleClientId =
      '244935281495-0mq302ug1hj1b9af2cokn7iqaovkqreo.apps.googleusercontent.com';

  /// Returns true if a saved session token exists in PERSISTENT secure storage.
  /// Uses async check so it works even before init() has been called.
  /// Used to decide whether to show the fingerprint/biometric button on login.
  Future<bool> hasStoredToken() async {
    final saved = await _secureStorage.read(key: 'auth_token');
    return saved != null && saved.isNotEmpty;
  }

  /// Restores the existing session (used after biometric auth success).
  /// Returns true if session is valid OR if we have tokens but network is
  /// temporarily unavailable (user stays logged in, app retries later).
  /// Returns false ONLY on real auth failures (token invalid + refresh failed).
  Future<bool> restoreSession() async {
    if (_token == null) {
      final savedToken = await _secureStorage.read(key: 'auth_token');
      if (savedToken == null) return false;
      _token = CryptoUtils.decrypt(savedToken);
      if (_token == '') { _token = null; return false; }
    }
    // Also restore refresh token if not already in memory
    if (_refreshToken == null) {
      final savedRefreshToken = await _secureStorage.read(key: 'refresh_token');
      if (savedRefreshToken != null && savedRefreshToken.isNotEmpty) {
        _refreshToken = savedRefreshToken;
      }
    }
    // Validate the token against the server — but handle errors carefully:
    //   • Network error  → keep user logged in (network is temporary)
    //   • 401 Unauthorized → try refresh → logout only if refresh also fails
    //   • 200 OK         → session is fully valid
    try {
      final response = await _dio.get(ApiConstants.userProfile);
      if (response.statusCode == 200) {
        _currentUser = _parseUserResponse(response.data);
        notifyListeners();
        return true;
      }
    } on DioException catch (e) {
      if (_isNetworkError(e)) {
        // Network is down or slow — token is still stored and may be valid.
        // SECURITY: We do NOT logout here. The interceptor will handle
        // 401s on the next real API call and trigger a proper refresh/logout.
        debugPrint('restoreSession: network error, keeping session alive.');
        return true;
      }
      // Server returned 401 — access token truly invalid, attempt silent refresh
      if (e.response?.statusCode == 401) {
        debugPrint('restoreSession: 401 received, attempting token refresh...');
        _token = null;
        final refreshed = await _tryRefreshToken();
        _refreshCompleter = null;
        if (refreshed) {
          await fetchUserProfile();
          return true;
        }
        // Refresh token is also invalid — this is a real auth failure
        await logout();
        return false;
      }
    } catch (e) {
      // Unknown/unexpected error — do NOT logout, give benefit of the doubt
      debugPrint('restoreSession: unexpected error (not logging out): $e');
      return true;
    }
    return false;
  }

  // Initialize service, check if we have a saved token
  Future<void> init() async {
    // Load both access token and refresh token from secure storage
    final savedToken = await _secureStorage.read(key: 'auth_token');
    final savedRefreshToken = await _secureStorage.read(key: 'refresh_token');

    if (savedToken != null) {
      _token = CryptoUtils.decrypt(savedToken);
      if (_token == '') _token = null;
    }
    if (savedRefreshToken != null && savedRefreshToken.isNotEmpty) {
      _refreshToken = savedRefreshToken;
    }

    if (_token != null) {
      // Try to validate the stored token at startup.
      // Rules:
      //   • 200 OK        → token valid, session restored
      //   • Network error → DO NOT logout; user will be validated on next call
      //   • 401           → try refresh; logout only if refresh also fails
      try {
        final response = await _dio.get(ApiConstants.userProfile);
        if (response.statusCode == 200) {
          _currentUser = _parseUserResponse(response.data);
          notifyListeners();
        }
      } on DioException catch (e) {
        if (_isNetworkError(e)) {
          // No internet at app start — keep token, do not logout.
          // SECURITY: The interceptor guards every subsequent request;
          // any real 401 will still trigger refresh + logout as needed.
          debugPrint('init: network unavailable at startup, keeping stored session.');
          return;
        }
        // 401 at startup — access token expired, attempt silent refresh
        if (e.response?.statusCode == 401) {
          debugPrint('init: access token invalid, attempting silent refresh...');
          _token = null;
          final refreshed = await _tryRefreshToken();
          _refreshCompleter = null;
          if (refreshed) {
            await fetchUserProfile();
          } else {
            await logout();
          }
        }
      } catch (e) {
        // Unexpected error — do NOT logout
        debugPrint('init: unexpected error (not logging out): $e');
      }
    }
  }

  Future<Map<String, dynamic>?> fetchAppConfig() async {
    try {
      final response = await _dio.get(ApiConstants.appConfig);
      if (response.statusCode == 200) {
        return response.data as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('Error fetching app config: $e');
    }
    return null;
  }

  // ----------------- Auth -----------------

  Future<String?> loginWithGoogle({String? idToken, String? accessToken}) async {
    try {
      // Build payload — send whichever token is available
      final Map<String, dynamic> payload = {};
      if (idToken != null) payload['id_token'] = idToken;
      if (accessToken != null) payload['access_token'] = accessToken;

      final response = await _dio.post(
        '/auth/google',
        data: payload,
      );
      if (response.statusCode == 200) {
        final data = response.data;
        _token = data['token'];

        // Save access token to Secure Storage
        final encryptedToken = CryptoUtils.encrypt(_token!);
        await _secureStorage.write(key: 'auth_token', value: encryptedToken);

        // Save refresh token for silent re-authentication
        final refreshToken = data['refresh_token'];
        if (refreshToken != null) {
          _refreshToken = refreshToken;
          await _secureStorage.write(key: 'refresh_token', value: refreshToken);
        }

        final userJson = data['user'];
        _currentUser = _parseUserResponse(userJson);

        await fetchUserProfile();
        notifyListeners();
        return null; // null = success
      }
    } on DioException catch (e) {
      debugPrint('Google login failed: $e');
      if (e.response != null && e.response!.data != null) {
        final data = e.response!.data;
        if (data is Map && data['detail'] != null) {
          return data['detail'].toString();
        }
      }
      return 'Google Sign-In verification failed. Please try again.';
    } catch (e) {
      debugPrint('Google login error: $e');
      return 'An unexpected error occurred. Please try again.';
    }
    return 'Google Sign-In failed.';
  }

  Future<String?> login(String email, String password) async {
    try {
      final response = await _dio.post(
        ApiConstants.login,
        data: {
          'email': email,
          'password': password,
        },
      );

      if (response.statusCode == 200) {
        final data = response.data;
        _token = data['token'];
        
        // Save access token to Secure Storage
        final encryptedToken = CryptoUtils.encrypt(_token!);
        await _secureStorage.write(key: 'auth_token', value: encryptedToken);

        // Save refresh token for silent re-authentication
        final refreshToken = data['refresh_token'];
        if (refreshToken != null) {
          _refreshToken = refreshToken;
          await _secureStorage.write(key: 'refresh_token', value: refreshToken);
        }

        // Parse User
        final userJson = data['user'];
        _currentUser = _parseUserResponse(userJson);

        // Immediately fetch full profile to retrieve display_name, location, etc.
        await fetchUserProfile();

        notifyListeners();
        return null;
      }
    } on DioException catch (e) {
      debugPrint('Login failed: $e');
      if (e.response != null && e.response!.data != null) {
        final data = e.response!.data;
        if (data is Map) {
          // Special case: email not verified — return structured signal
          // so login_screen can redirect to OTP verification screen.
          if (data['code'] == 'EMAIL_NOT_VERIFIED') {
            final unverifiedEmail = data['email']?.toString() ?? email;
            return 'EMAIL_NOT_VERIFIED:$unverifiedEmail';
          }
          if (data['detail'] != null) {
            return data['detail'].toString();
          }
        }
      }
      return 'Login failed. Please check your network connection.';
    } catch (e) {
      debugPrint('Login failed: $e');
      return 'An unexpected error occurred. Please try again.';
    }
    return 'Login failed. Please try again.';
  }

  Future<bool> register(String email, String password, {String acceptedTermsVersion = '1.0'}) async {
    try {
      final response = await _dio.post(
        ApiConstants.register,
        data: {
          'email': email,
          'password': password,
          'accepted_terms_version': acceptedTermsVersion,
        },
      );

      if (response.statusCode == 200) {
        final data = response.data;
        _token = data['token'];
        
        // Save access token to Secure Storage
        final encryptedToken = CryptoUtils.encrypt(_token!);
        await _secureStorage.write(key: 'auth_token', value: encryptedToken);

        // Save refresh token for silent re-authentication
        final refreshToken = data['refresh_token'];
        if (refreshToken != null) {
          _refreshToken = refreshToken;
          await _secureStorage.write(key: 'refresh_token', value: refreshToken);
        }

        final userJson = data['user'];
        _currentUser = _parseUserResponse(userJson);

        // Fetch full profile info to initialize display_name correctly
        await fetchUserProfile();

        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('Registration failed: $e');
    }
    return false;
  }

  /// Fetches legal documents (Terms and Privacy) from the backend.
  /// Returns a Map containing {'terms': '...', 'privacy': '...', 'terms_version': '...', 'privacy_version': '...'} or null on failure.
  Future<Map<String, String>?> fetchLegalDocuments() async {
    try {
      final response = await _dio.get('/legal/documents');
      if (response.statusCode == 200) {
        final data = response.data;
        return {
          'terms': data['terms']['content'] ?? '',
          'terms_version': data['terms']['version'] ?? '1.0',
          'privacy': data['privacy']['content'] ?? '',
          'privacy_version': data['privacy']['version'] ?? '1.0',
        };
      }
    } catch (e) {
      debugPrint('Failed to fetch legal documents: $e');
    }
    return null;
  }

  Future<String?> sendOtp(String email) async {
    try {
      final response = await _dio.post(
        ApiConstants.sendOtp,
        data: {
          'email': email,
        },
      );

      if (response.statusCode == 200) {
        return null;
      }
    } on DioException catch (e) {
      debugPrint('Send OTP failed: $e');
      if (e.response != null && e.response!.data != null) {
        final data = e.response!.data;
        if (data is Map && data['detail'] != null) {
          return data['detail'].toString();
        }
      }
      return 'Failed to send verification code. Please check your network connection.';
    } catch (e) {
      debugPrint('Send OTP failed: $e');
      return 'An unexpected error occurred. Please try again.';
    }
    return 'Failed to send verification code. Please try again.';
  }

  Future<String?> verifyOtp(String email, String otpCode) async {
    try {
      final response = await _dio.post(
        ApiConstants.verifyOtp,
        data: {
          'email': email,
          'otp_code': otpCode,
        },
      );

      if (response.statusCode == 200) {
        final data = response.data;
        _token = data['token'];
        
        // Save access token to Secure Storage
        final encryptedToken = CryptoUtils.encrypt(_token!);
        await _secureStorage.write(key: 'auth_token', value: encryptedToken);

        // Save refresh token for silent re-authentication
        final refreshToken = data['refresh_token'];
        if (refreshToken != null) {
          _refreshToken = refreshToken;
          await _secureStorage.write(key: 'refresh_token', value: refreshToken);
        }

        // Parse User
        final userJson = data['user'];
        _currentUser = _parseUserResponse(userJson);

        // Fetch full profile info to initialize display_name correctly
        await fetchUserProfile();

        notifyListeners();
        return null;
      }
    } on DioException catch (e) {
      debugPrint('Verify OTP failed: $e');
      if (e.response != null && e.response!.data != null) {
        final data = e.response!.data;
        if (data is Map && data['detail'] != null) {
          return data['detail'].toString();
        }
      }
      return 'Verification failed. Please check your network connection.';
    } catch (e) {
      debugPrint('Verify OTP failed: $e');
      return 'An unexpected error occurred. Please try again.';
    }
    return 'Verification failed. Please try again.';
  }


  /// Sends a password reset OTP to the given email address.
  /// Returns null on success, or an error message string on failure.
  Future<String?> sendPasswordResetEmail(String email) async {
    if (email.trim().isEmpty) return 'Please enter your email address.';
    try {
      final response = await _dio.post(
        '/auth/send-otp',
        data: {'email': email.trim(), 'purpose': 'password_reset'},
      );
      if (response.statusCode == 200) return null; // success
      return response.data['detail'] ?? 'Failed to send reset email.';
    } on DioException catch (e) {
      if (e.response?.statusCode == 429) {
        return 'Too many requests. Please wait 2 minutes before trying again.';
      }
      return e.response?.data?['detail'] ?? 'Network error. Please try again.';
    } catch (e) {
      return 'An unexpected error occurred.';
    }
  }

  /// Resets the user's password using the OTP verification code.
  /// Returns null on success, or an error message string on failure.
  Future<String?> resetPassword({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {
    try {
      final response = await _dio.post(
        '/auth/reset-password',
        data: {
          'email': email.trim(),
          'otp_code': otpCode.trim(),
          'new_password': newPassword.trim(),
        },
      );
      if (response.statusCode == 200) return null; // success
      return response.data['detail'] ?? 'Failed to reset password.';
    } on DioException catch (e) {
      return e.response?.data?['detail'] ?? 'Network error. Please try again.';
    } catch (e) {
      return 'An unexpected error occurred.';
    }
  }

  Future<void> logout() async {
    _token = null;
    _refreshToken = null;
    _refreshCompleter = null;
    _currentUser = null;
    WebSocketService().disconnect();
    await _secureStorage.delete(key: 'auth_token');
    await _secureStorage.delete(key: 'refresh_token');
    try {
      final googleSignIn = GoogleSignIn(
        clientId: _googleClientId,
        scopes: ['email'],
      );
      await googleSignIn.signOut();
    } catch (e) {
      debugPrint('Google SignOut failed during logout: $e');
    }
    notifyListeners();
    // Redirect to login screen if there is a navigator context
    AstroCareApp.navigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/login',
      (route) => false,
    );
  }

  // ----------------- User Profile -----------------

  Future<UserModel?> fetchUserProfile() async {
    try {
      final response = await _dio.get(ApiConstants.userProfile);
      if (response.statusCode == 200) {
        _currentUser = _parseUserResponse(response.data);
        notifyListeners();
        return _currentUser;
      }
    } on DioException catch (e) {
      // SECURITY NOTE: 401 errors are handled by the Dio interceptor which
      // automatically attempts a token refresh before reaching here.
      // Network errors return null so callers can handle gracefully.
      debugPrint('Fetch user profile failed: ${e.response?.statusCode} ${e.type}');
    } catch (e) {
      debugPrint('Fetch user profile unexpected error: $e');
    }
    return null;
  }

   Future<UserModel?> updateProfile({
    String? username,
    String? fullName,
    String? bio,
    String? location,
    String? interests,
    String? quote,
    String? avatarUrl,
    String? gender,
    int? nakshatra,
    int? pada,
    bool clearAstro = false,
    bool? matchLifePartner,
    bool? matchBusinessPartner,
    bool? matchFriend,
  }) async {
    try {
      final response = await _dio.put(
        ApiConstants.updateProfile,
        data: {
          if (username != null) 'username': username,
          if (fullName != null) 'display_name': fullName,
          if (bio != null) 'bio': bio,
          if (location != null) 'location': location,
          if (interests != null) 'interests': interests,
          if (quote != null) 'quote': quote,
          if (avatarUrl != null) 'avatar_url': avatarUrl,
          if (gender != null) 'gender': gender,
          if (clearAstro) 'nakshatra': null,
          if (clearAstro) 'pada': null,
          if (!clearAstro && nakshatra != null) 'nakshatra': nakshatra,
          if (!clearAstro && pada != null) 'pada': pada,
          if (matchLifePartner != null) 'match_life_partner': matchLifePartner,
          if (matchBusinessPartner != null) 'match_business_partner': matchBusinessPartner,
          if (matchFriend != null) 'match_friend': matchFriend,
        },
      );

      if (response.statusCode == 200) {
        _currentUser = _parseUserResponse(response.data);
        notifyListeners();
        return _currentUser;
      }
    } catch (e) {
      debugPrint('Update profile failed: $e');
    }
    return null;
  }

  // ----------------- Astrology -----------------

  Future<Map<String, dynamic>?> getBirthDetails({
    required String name,
    required int year,
    required int month,
    required int day,
    required int hour,
    required int minute,
    String? city,
    String countryCode = 'IN',
    double? latitude,
    double? longitude,
    String? timezone,
  }) async {
    try {
      final response = await _dio.post(
        ApiConstants.calculateBirthDetails,
        data: {
          'name': name,
          'year': year,
          'month': month,
          'day': day,
          'hour': hour,
          'minute': minute,
          if (city != null) 'city': city,
          'country_code': countryCode,
          if (latitude != null) 'latitude': latitude,
          if (longitude != null) 'longitude': longitude,
          if (timezone != null) 'timezone': timezone,
        },
      );

      if (response.statusCode == 200) {
        return response.data as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('Get birth details failed: $e');
    }
    return null;
  }

  Future<List<dynamic>> searchCities(String query) async {
    if (query.trim().isEmpty) return [];
    try {
      // Both web and mobile: route through backend proxy at /api/v1/geocoding/search
      // The backend calls open-meteo server-to-server (no CORS issues).
      // This is the correct production approach — no secrets or URLs exposed in client code.
      final response = await _dio.get(
        '/geocoding/search',
        queryParameters: {'query': query},
      );
      if (response.statusCode == 200 && response.data != null) {
        return response.data as List<dynamic>? ?? [];
      }
    } catch (e) {
      debugPrint('Search cities failed: $e');
    }
    return [];
  }

  // ----------------- Matching -----------------

  Future<List<MatchResult>> fetchMatches({String matchType = 'life_partner'}) async {
    try {
      final response = await _dio.get(
        ApiConstants.findMatches,
        queryParameters: {'match_type': matchType},
      );
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data;
        return list.map((item) {
          final user = _parseUserResponse(item);
          final score = (item['compatibility_score'] ?? 0.0).toDouble();
          
          // Find common interests
          final myInterests = _currentUser?.interests ?? [];
          final common = myInterests.where((interest) {
            return user.interests.map((e) => e.toLowerCase()).contains(interest.toLowerCase());
          }).toList();

          return MatchResult(
            user: user,
            compatibilityScore: score,
            commonInterests: common,
            matchReason: common.isNotEmpty
                ? 'You both love ${common.join(", ")}'
                : 'Highly compatible personality profile',
          );
        }).toList();
      }
    } catch (e) {
      debugPrint('Fetch matches failed: $e');
    }
    return [];
  }

  Future<CompatibilityBreakdown?> fetchCompatibility(String otherUserId, {String matchType = 'life_partner'}) async {
    try {
      final response = await _dio.get(
        ApiConstants.calculateCompatibility,
        queryParameters: {
          'other_user_id': otherUserId,
          'match_type': matchType,
        },
      );
      if (response.statusCode == 200) {
        return CompatibilityBreakdown.fromJson(response.data);
      }
    } catch (e) {
      debugPrint('Fetch compatibility failed: $e');
    }
    return null;
  }

  // ----------------- Chat rooms & messages -----------------

  Future<List<ChatRoom>> fetchChatRooms() async {
    try {
      final response = await _dio.get(ApiConstants.chatList);
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data;
        return list.map((item) {
          final otherUser = _parseUserResponse(item['other_user']);
          
          MessageModel? lastMsg;
          if (item['last_message'] != null && item['last_message'] != 'Tap to start chatting') {
            lastMsg = MessageModel(
              id: '',
              senderId: otherUser.id,
              senderName: otherUser.name,
              content: item['last_message'],
              type: MessageType.text,
              timestamp: DateTime.now(), // approximation
            );
          }

          return ChatRoom(
            id: item['id'].toString(),
            name: otherUser.name,
            avatarUrl: otherUser.avatarUrl,
            lastMessage: lastMsg,
            unreadCount: item['unread_count'] ?? 0,
            isOnline: item['is_online'] ?? false,
            participants: [otherUser],
          );
        }).toList();
      }
    } catch (e) {
      debugPrint('Fetch chat rooms failed: $e');
    }
    return [];
  }

  Future<List<MessageModel>> fetchChatHistory(String otherUserId) async {
    try {
      final response = await _dio.get(
        '${ApiConstants.chatMessages}/$otherUserId/messages',
      );
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data;
        return list.map((item) {
          final senderIdStr = item['sender_id'].toString();
          final isMe = senderIdStr == _currentUser?.id;
          return MessageModel(
            id: item['id'].toString(),
            senderId: senderIdStr,
            senderName: isMe ? (_currentUser?.name ?? 'Me') : 'User',
            content: item['content'],
            type: MessageType.text,
            timestamp: item['created_at'] != null ? (DateTime.tryParse(item['created_at'].toString()) ?? DateTime.now()) : DateTime.now(),
          );
        }).toList();
      }
    } catch (e) {
      debugPrint('Fetch chat history failed: $e');
    }
    return [];
  }

  // ----------------- Communities -----------------

  Future<List<CommunityModel>> fetchCommunities() async {
    try {
      final response = await _dio.get(ApiConstants.communities);
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data;
        final communities = list.map((item) {
          return CommunityModel(
            id: item['id'].toString(),
            name: item['name'],
            description: item['description'] ?? '',
            iconUrl: item['icon_url'], // May be null
            category: 'Group',
            memberCount: item['member_count'] ?? 0,
            postCount: 0,
            isJoined: item['is_joined'] ?? false,
            color: '0xFF1E1E1E',
            ownerId: item['owner_id']?.toString() ?? '',
          );
        }).toList();

        return communities;
      }
    } catch (e) {
      debugPrint('Fetch communities failed: $e');
    }
    return [];
  }

  Future<bool> createCommunity(String name, String desc, {bool isPrivate = false}) async {
    try {
      final slug = name.toLowerCase().replaceAll(' ', '-').replaceAll(RegExp(r'[^a-z0-9\-]'), '');
      final response = await _dio.post(
        ApiConstants.communities,
        data: {
          'name': name,
          'slug': slug,
          'description': desc,
          'rules': '',
          'is_private': isPrivate,
        },
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }
    } catch (e) {
      debugPrint('Create community failed: $e');
    }
    return false;
  }

  // ----------------- Groups -----------------

  Future<List<GroupModel>> fetchGroups() async {
    try {
      final response = await _dio.get(ApiConstants.groups);
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data is List
            ? response.data
            : (response.data['groups'] ?? []);
        return list.map((e) => GroupModel.fromJson(e)).toList();
      }
    } catch (e) {
      debugPrint('Fetch groups failed: $e');
    }
    return [];
  }

  Future<GroupModel?> createGroup(String name, List<String> memberIds) async {
    try {
      final response = await _dio.post(ApiConstants.groups, data: {
        'name': name,
        'member_ids': memberIds,
      });
      if (response.statusCode == 200 || response.statusCode == 201) {
        return GroupModel.fromJson(response.data is Map ? response.data : response.data['group']);
      }
    } catch (e) {
      debugPrint('Create group failed: $e');
    }
    return null;
  }

  Future<bool> addGroupMember(String groupId, String userId) async {
    try {
      final response = await _dio.post(
        '${ApiConstants.groups}/$groupId/members',
        data: {'user_id': userId},
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('Add group member failed: $e');
      return false;
    }
  }

  Future<bool> removeGroupMember(String groupId, String userId) async {
    try {
      final response = await _dio.delete(
        '${ApiConstants.groups}/$groupId/members/$userId',
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Remove group member failed: $e');
      return false;
    }
  }

  Future<List<MessageModel>> fetchGroupMessages(String groupId) async {
    try {
      final response = await _dio.get('${ApiConstants.groups}/$groupId/messages');
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data is List
            ? response.data
            : (response.data['messages'] ?? []);
        return list.map((item) {
          final senderIdStr = item['sender_id']?.toString() ?? '';
          final isMe = senderIdStr == _currentUser?.id;
          return MessageModel(
            id: item['id']?.toString() ?? '',
            senderId: senderIdStr,
            receiverId: groupId,
            senderName: isMe ? (_currentUser?.name ?? 'Me') : (item['sender_name'] ?? 'Member'),
            content: item['content'] ?? '',
            type: MessageType.text,
            timestamp: item['created_at'] != null
                ? (DateTime.tryParse(item['created_at'].toString()) ?? DateTime.now())
                : DateTime.now(),
          );
        }).toList();
      }
    } catch (e) {
      debugPrint('Fetch group messages failed: $e');
    }
    return [];
  }

  Future<MessageModel?> sendGroupMessage(String groupId, String content) async {
    try {
      final response = await _dio.post(
        '${ApiConstants.groups}/$groupId/messages',
        data: {'content': content},
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data is Map ? response.data : response.data['message'];
        return MessageModel(
          id: data['id']?.toString() ?? '',
          senderId: _currentUser?.id ?? '',
          receiverId: groupId,
          senderName: _currentUser?.name ?? 'Me',
          content: content,
          type: MessageType.text,
          timestamp: DateTime.now(),
        );
      }
    } catch (e) {
      debugPrint('Send group message failed: $e');
    }
    return null;
  }

  Future<List<UserModel>> fetchGroupMembers(String groupId) async {
    try {
      final response = await _dio.get('${ApiConstants.groups}/$groupId/members');
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data is List
            ? response.data
            : (response.data['members'] ?? []);
        return list.map((e) => _parseUserResponse(e)).toList();
      }
    } catch (e) {
      debugPrint('Fetch group members failed: $e');
    }
    return [];
  }

  Future<bool> leaveGroup(String groupId) async {
    try {
      final response = await _dio.delete('${ApiConstants.groups}/$groupId/leave');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Leave group failed: $e');
      return false;
    }
  }

  Future<bool> deleteGroup(String groupId) async {
    try {
      final response = await _dio.delete('${ApiConstants.groups}/$groupId');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Delete group failed: $e');
      return false;
    }
  }

  Future<CommunityModel?> joinPrivateCommunity(String codeOrLink) async {
    try {
      String code = codeOrLink.trim();
      if (code.contains('code=')) {
        try {
          final uri = Uri.parse(code);
          code = uri.queryParameters['code'] ?? code;
        } catch (_) {}
      }
      
      final response = await _dio.post(
        '/communities/join-private',
        queryParameters: {'invite_code': code},
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return CommunityModel.fromJson(response.data);
      }
    } catch (e) {
      debugPrint('Join private community failed: $e');
    }
    return null;
  }

  Future<bool> deleteCommunity(String communityId) async {
    try {
      final response = await _dio.delete('${ApiConstants.communities}/$communityId');
      if (response.statusCode == 200) {
        return true;
      }
    } catch (e) {
      debugPrint('Delete community failed: $e');
    }
    return false;
  }

  Future<bool> joinCommunity(String communityId) async {
    try {
      final response = await _dio.post(
        '/communities/$communityId/join',
      );
      if (response.statusCode == 200) {
        return true;
      }
    } catch (e) {
      debugPrint('Join community failed: $e');
    }
    return false;
  }

  // --- Community Channels ---

  Future<List<Map<String, dynamic>>> fetchCommunityChannels(String communityId) async {
    try {
      final response = await _dio.get('${ApiConstants.communityChannels}/$communityId/channels');
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(response.data);
      }
    } catch (e) {
      debugPrint('Fetch channels failed: $e');
    }
    return [];
  }

  Future<bool> createCommunityChannel(String communityId, String name, String type) async {
    try {
      final response = await _dio.post(
        '${ApiConstants.communities}/$communityId/channels',
        data: {
          'name': name,
          'channel_type': type,
        },
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }
    } catch (e) {
      debugPrint('Create channel failed: $e');
    }
    return false;
  }

  Future<List<MessageModel>> fetchCommunityMessages(String channelId) async {
    try {
      final response = await _dio.get('/communities/channels/$channelId/messages');
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data;
        return list.map((item) {
          return MessageModel(
            id: item['id']?.toString() ?? '',
            senderId: item['sender_id']?.toString() ?? '',
            senderName: item['sender_name']?.toString() ?? '',
            content: item['content']?.toString() ?? '',
            type: MessageType.text,
            timestamp: DateTime.tryParse(item['created_at'] ?? '') ?? DateTime.now(),
          );
        }).toList();
      }
    } catch (e) {
      debugPrint('Fetch community messages failed: $e');
    }
    return [];
  }

  Future<MessageModel?> sendCommunityMessage(String channelId, String content) async {
    try {
      final response = await _dio.post(
        '/communities/channels/$channelId/messages',
        data: {'content': content},
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final item = response.data;
        return MessageModel(
          id: item['id']?.toString() ?? '',
          senderId: item['sender_id']?.toString() ?? '',
          senderName: item['sender_name']?.toString() ?? '',
          content: item['content']?.toString() ?? '',
          type: MessageType.text,
          timestamp: DateTime.tryParse(item['created_at'] ?? '') ?? DateTime.now(),
        );
      }
    } catch (e) {
      debugPrint('Send community message failed: $e');
    }
    return null;
  }

  Future<bool> deleteCommunityChannel(String channelId) async {
    try {
      final response = await _dio.delete('${ApiConstants.communityChannels}/channels/$channelId');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Delete channel failed: $e');
    }
    return false;
  }

  // Helper to parse User JSON to UserModel
  UserModel _parseUserResponse(Map<String, dynamic> json) {
    final interestsStr = json['interests'] ?? '';
    final interestsList = interestsStr
        .toString()
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final idVal = json['id']?.toString() ?? json['user_id']?.toString() ?? '';
    final usernameVal = json['username']?.toString() ?? '';
    final nameVal = json['full_name'] != null && json['full_name'].toString().isNotEmpty
        ? json['full_name'].toString()
        : (json['display_name'] != null && json['display_name'].toString().isNotEmpty
            ? json['display_name'].toString()
            : (usernameVal.isNotEmpty
                ? usernameVal
                : 'User $idVal'));

    final handleVal = usernameVal.isNotEmpty
        ? '@$usernameVal'
        : '@' + (json['email'] ?? '').toString().split('@')[0];

    return UserModel(
      id: idVal,
      name: nameVal,
      handle: handleVal,
      avatarUrl: json['avatar_url'] ?? json['avatarUrl'],
      bio: json['bio'] ?? '',
      quote: json['quote'] ?? '',
      location: json['location'] ?? '',
      interests: interestsList,
      tags: interestsList,
      followers: json['followers_count'] ?? json['followers'] ?? 120,
      following: json['following_count'] ?? json['following'] ?? 80,
      posts: json['posts_count'] ?? json['posts'] ?? 10,
      gender: json['gender'],
      nakshatra: json['nakshatra'],
      pada: json['pada'],
      isOnline: json['is_online'] ?? json['isOnline'] ?? false,
      isFollowing: json['is_following'] ?? false,
    );
  }

  // --- Follow / Unfollow API ---
  Future<bool> followUser(String userId) async {
    try {
      final response = await _dio.post('/users/$userId/follow');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Follow user failed: $e');
    }
    return false;
  }

  Future<bool> unfollowUser(String userId) async {
    try {
      final response = await _dio.post('/users/$userId/unfollow');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Unfollow user failed: $e');
    }
    return false;
  }

  // --- Search Users API ---
  Future<List<UserModel>> searchUsers(String query) async {
    try {
      final response = await _dio.get('/profiles/search/query', queryParameters: {'query': query});
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data;
        return list.map((item) => _parseUserResponse(item)).toList();
      }
    } catch (e) {
      debugPrint('Search users failed: $e');
    }
    return [];
  }

  // --- Fetch Other User Profile ---
  Future<UserModel?> fetchOtherUserProfile(String username) async {
    try {
      final response = await _dio.get('/profiles/$username');
      if (response.statusCode == 200) {
        return _parseUserResponse(response.data);
      }
    } catch (e) {
      debugPrint('Fetch other profile failed: $e');
    }
    return null;
  }

  // --- Fetch User Profile by ID ---
  Future<UserModel?> fetchUserProfileById(String userId) async {
    try {
      final response = await _dio.get('/profiles/id/$userId');
      if (response.statusCode == 200) {
        return _parseUserResponse(response.data);
      }
    } catch (e) {
      debugPrint('Fetch profile by ID failed: $e');
    }
    return null;
  }

  // --- Fetch Reels API ---
  Future<List<ReelModel>> fetchReels({String? userId}) async {
    try {
      final queryParams = <String, dynamic>{};
      if (userId != null) {
        queryParams['user_id'] = userId;
      }
      final response = await _dio.get('/reels', queryParameters: queryParams);
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data;
        return list.map((item) => ReelModel.fromJson(item)).toList();
      }
    } catch (e) {
      debugPrint('Fetch reels failed: $e');
    }
    return [];
  }

  // --- Upload Reel API ---
  Future<ReelModel?> uploadReel(XFile videoFile, String caption, {XFile? thumbnailFile, void Function(int sent, int total)? onProgress}) async {
    try {
      // 1. Try SAS direct storage upload first
      final directVideoUrl = await uploadFileDirectToStorage(videoFile);
      if (directVideoUrl != null) {
        String? directThumbnailUrl;
        if (thumbnailFile != null) {
          directThumbnailUrl = await uploadFileDirectToStorage(thumbnailFile);
        }
        
        // Send register metadata request with video_url and optional thumbnail_url
        final response = await _dio.post(
          '/reels/upload',
          data: FormData.fromMap({
            'token': token ?? '',
            'caption': caption,
            'video_url': directVideoUrl,
            if (directThumbnailUrl != null) 'thumbnail_url': directThumbnailUrl,
          }),
        );
        if (response.statusCode == 200) {
          return ReelModel.fromJson(response.data);
        }
      }
    } catch (e) {
      debugPrint('Direct storage upload failed for reel, falling back to standard upload: $e');
    }

    // Fallback: Standard upload directly to backend API
    try {
      final fileName = videoFile.name;
      final fileBytes = await videoFile.readAsBytes();
      
      MultipartFile? thumbnailMultipart;
      if (thumbnailFile != null) {
        final thumbBytes = await thumbnailFile.readAsBytes();
        thumbnailMultipart = MultipartFile.fromBytes(
          thumbBytes,
          filename: thumbnailFile.name,
        );
      }

      final formData = FormData.fromMap({
        'token': token ?? '',
        'caption': caption,
        'file': MultipartFile.fromBytes(
          fileBytes,
          filename: fileName,
        ),
        if (thumbnailMultipart != null) 'thumbnail': thumbnailMultipart,
      });

      final response = await _dio.post(
        '/reels/upload',
        data: formData,
        onSendProgress: onProgress,
      );

      if (response.statusCode == 200) {
        return ReelModel.fromJson(response.data);
      }
    } catch (e) {
      debugPrint('Upload reel failed: $e');
    }
    return null;
  }

  // --- Like Reel API ---
  Future<bool> likeReel(String reelId, bool isLiked) async {
    try {
      final response = await _dio.post(
        '/reels/$reelId/like',
      );
      if (response.statusCode == 200) {
        return response.data['is_liked'] ?? isLiked;
      }
    } catch (e) {
      debugPrint('Like reel failed: $e');
    }
    return isLiked;
  }

  // --- Stories API ---
  Future<List<StoryModel>> fetchActiveStories() async {
    try {
      final response = await _dio.get('/stories/feed');
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data;
        return list.map((item) => StoryModel.fromJson(item)).toList();
      }
    } catch (e) {
      debugPrint('Fetch active stories failed: $e');
    }
    return [];
  }

  Future<StoryModel?> uploadStory(String content, {String? mediaUrl}) async {
    try {
      final response = await _dio.post(
        '/stories',
        data: {
          'content': content,
          if (mediaUrl != null) 'media_url': mediaUrl,
        },
      );
      if (response.statusCode == 200) {
        return StoryModel.fromJson(response.data);
      }
    } catch (e) {
      debugPrint('Upload story failed: $e');
    }
    return null;
  }

  Future<bool> deleteStory(String storyId) async {
    try {
      final response = await _dio.delete('/stories/$storyId');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Delete story failed: $e');
    }
    return false;
  }

  /// Fetch any user's active stories (no follow required)
  Future<List<StoryModel>> fetchUserStories(String userId) async {
    try {
      final response = await _dio.get('/stories/user/$userId');
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data;
        return list.map((item) => StoryModel.fromJson(item)).toList();
      }
    } catch (e) {
      debugPrint('Fetch user stories failed: $e');
    }
    return [];
  }

  // --- Highlights API ---

  Future<List<HighlightModel>> fetchHighlights(String userId) async {
    try {
      final response = await _dio.get('/highlights/$userId');
      if (response.statusCode == 200) {
        final List<dynamic> list = response.data;
        return list.map((item) => HighlightModel.fromJson(item)).toList();
      }
    } catch (e) {
      debugPrint('Fetch highlights failed: $e');
    }
    return [];
  }

  Future<HighlightModel?> createHighlight(String title, {String? coverUrl}) async {
    try {
      final response = await _dio.post('/highlights', data: {
        'title': title,
        if (coverUrl != null) 'cover_url': coverUrl,
      });
      if (response.statusCode == 200) {
        return HighlightModel.fromJson(response.data);
      }
    } catch (e) {
      debugPrint('Create highlight failed: $e');
    }
    return null;
  }

  Future<bool> deleteHighlight(String highlightId) async {
    try {
      final response = await _dio.delete('/highlights/$highlightId');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Delete highlight failed: $e');
    }
    return false;
  }

  Future<HighlightModel?> addStoryToHighlight(String highlightId, String storyId) async {
    try {
      final response = await _dio.post('/highlights/$highlightId/stories', data: {
        'story_id': storyId,
      });
      if (response.statusCode == 200) {
        return HighlightModel.fromJson(response.data);
      }
    } catch (e) {
      debugPrint('Add story to highlight failed: $e');
    }
    return null;
  }

  Future<bool> removeStoryFromHighlight(String highlightId, String storyId) async {
    try {
      final response = await _dio.delete('/highlights/$highlightId/stories/$storyId');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Remove story from highlight failed: $e');
    }
    return false;
  }

  // --- Notifications API ---
  Future<List<Map<String, dynamic>>> fetchNotifications() async {
    try {
      final response = await _dio.get('/notifications');
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(response.data);
      }
    } catch (e) {
      debugPrint('Fetch notifications failed: $e');
    }
    return [];
  }

  Future<void> markAllNotificationsRead() async {
    try {
      await _dio.post('/notifications/mark-all-read');
    } catch (e) {
      debugPrint('Mark all notifications read failed: $e');
    }
  }

  Future<int> getUnreadNotificationCount() async {
    try {
      final response = await _dio.get('/notifications/unread-count');
      if (response.statusCode == 200) {
        return response.data['count'] as int? ?? 0;
      }
    } catch (e) {
      debugPrint('Get unread notification count failed: $e');
    }
    return 0;
  }

  // --- Read Receipts ---
  Future<void> markMessagesRead(String otherUserId) async {
    try {
      await _dio.post('/messages/mark-read', queryParameters: {'other_user_id': otherUserId});
    } catch (e) {
      debugPrint('Mark messages read failed: $e');
    }
  }

  // --- Message Reactions ---
  Future<String?> reactToMessage(String messageId, String emoji) async {
    try {
      final response = await _dio.post(
        '/messages/$messageId/react',
        queryParameters: {'emoji': emoji},
      );
      if (response.statusCode == 200) {
        return response.data['reactions'] as String?;
      }
    } catch (e) {
      debugPrint('React to message failed: $e');
    }
    return null;
  }

  // --- Community Members ---
  Future<List<Map<String, dynamic>>> fetchCommunityMembers(String communityId) async {
    try {
      final response = await _dio.get('/communities/$communityId/members');
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(response.data);
      }
    } catch (e) {
      debugPrint('Fetch community members failed: $e');
    }
    return [];
  }

  // --- Avatar Upload ---
  Future<bool> updateAvatarUrl(String avatarUrl) async {
    try {
      final response = await _dio.post('/upload/avatar', data: {'avatar_url': avatarUrl});
      if (response.statusCode == 200) {
        if (_currentUser != null) {
          _currentUser = UserModel(
            id: _currentUser!.id,
            name: _currentUser!.name,
            handle: _currentUser!.handle,
            bio: _currentUser!.bio,
            quote: _currentUser!.quote,
            location: _currentUser!.location,
            avatarUrl: avatarUrl,
            interests: _currentUser!.interests,
            tags: _currentUser!.tags,
            followers: _currentUser!.followers,
            following: _currentUser!.following,
            posts: _currentUser!.posts,
          );
          notifyListeners();
        }
        return true;
      }
    } catch (e) {
      debugPrint('Update avatar failed: $e');
    }
    return false;
  }

  Future<List<PostModel>> fetchUserPosts(String userId) async {
    try {
      final response = await _dio.get('/users/$userId/posts');
      if (response.statusCode == 200) {
        final list = response.data as List;
        return list.map((e) => PostModel.fromJson(e)).toList();
      }
    } catch (e) {
      debugPrint('Fetch user posts failed: $e');
    }
    return [];
  }

  Future<List<PostModel>> fetchAllPosts() async {
    try {
      final response = await _dio.get('/posts');
      if (response.statusCode == 200) {
        final list = response.data as List;
        return list.map((e) => PostModel.fromJson(e)).toList();
      }
    } catch (e) {
      debugPrint('Fetch all posts failed: $e');
    }
    return [];
  }

  // --- Direct Storage Upload (SAS Token Pattern) ---
  Future<String?> uploadFileDirectToStorage(XFile file) async {
    try {
      final fileName = file.name;
      
      // 1. Get SAS token from backend
      final response = await _dio.get(
        '/upload/sas-token',
        queryParameters: {'filename': fileName},
      );
      
      if (response.statusCode != 200 || response.data['status'] != 'success') {
        debugPrint('Failed to get upload SAS token, falling back to direct backend upload.');
        return null;
      }
      
      final uploadUrl = response.data['upload_url'] as String;
      final publicUrl = response.data['public_url'] as String;
      
      // 2. Upload file directly to Azure Blob Storage
      final azureDio = Dio();
      final fileBytes = await file.readAsBytes();
      
      // Detect content type
      String contentType = 'application/octet-stream';
      final fileExtension = fileName.split('.').last.toLowerCase();
      if (fileExtension == 'mp4') {
        contentType = 'video/mp4';
      } else if (fileExtension == 'jpg' || fileExtension == 'jpeg') {
        contentType = 'image/jpeg';
      } else if (fileExtension == 'png') {
        contentType = 'image/png';
      }
      
      final uploadResponse = await azureDio.put(
        uploadUrl,
        data: Stream.fromIterable([fileBytes]),
        options: Options(
          headers: {
            'x-ms-blob-type': 'BlockBlob',
            'Content-Type': contentType,
          },
        ),
      );
      
      if (uploadResponse.statusCode == 201 || uploadResponse.statusCode == 200) {
        debugPrint('File uploaded directly to Azure Storage: $publicUrl');
        return publicUrl;
      }
    } catch (e) {
      debugPrint('Direct storage upload failed: $e');
    }
    return null;
  }

  // --- Upload Generic File API ---
  Future<String?> uploadFile(XFile file) async {
    // Try SAS Direct Upload first
    final directUrl = await uploadFileDirectToStorage(file);
    if (directUrl != null) {
      return directUrl;
    }
    
    // Fallback to uploading to backend
    try {
      final fileName = file.name;
      final fileBytes = await file.readAsBytes();
      final formData = FormData.fromMap({
        'token': token ?? '',
        'file': MultipartFile.fromBytes(
          fileBytes,
          filename: fileName,
        ),
      });

      final response = await _dio.post(
        '/upload/file',
        data: formData,
      );

      if (response.statusCode == 200) {
        return response.data['url'] as String?;
      }
    } catch (e) {
      debugPrint('Upload file failed: $e');
    }
    return null;
  }

  Future<PostModel?> createPost(
    String content, {
    List<String>? mediaUrls,
    String? location,
    List<String>? collaborators,
    String? audioTrackTitle,
    String? audioTrackUrl,
    bool soundEnabled = true,
    bool hideLikesCount = false,
    bool disableComments = false,
    String? filterName,
  }) async {
    try {
      final response = await _dio.post(
        '/posts',
        data: {
          'content': content,
          'media_urls': mediaUrls ?? [],
          'post_type': mediaUrls != null && mediaUrls.isNotEmpty ? 'image' : 'text',
          'location': location,
          'collaborators': collaborators,
          'audio_track_title': audioTrackTitle,
          'audio_track_url': audioTrackUrl,
          'sound_enabled': soundEnabled,
          'hide_likes_count': hideLikesCount,
          'disable_comments': disableComments,
          'filter_name': filterName,
        },
      );
      if (response.statusCode == 200) {
        return PostModel.fromJson(response.data);
      }
    } catch (e) {
      debugPrint('Create post failed: $e');
    }
    return null;
  }

  Future<ReelModel?> createReel({
    required String videoUrl,
    required String thumbnailUrl,
    required String caption,
    String? location,
    String? audioTrackTitle,
    bool soundEnabled = true,
    bool hideLikesCount = false,
    bool disableComments = false,
  }) async {
    try {
      final response = await _dio.post(
        '/reels',
        data: {
          'video_url': videoUrl,
          'thumbnail_url': thumbnailUrl,
          'caption': caption,
          'location': location,
          'audio_track_title': audioTrackTitle,
          'sound_enabled': soundEnabled,
          'hide_likes_count': hideLikesCount,
          'disable_comments': disableComments,
        },
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return ReelModel.fromJson(response.data);
      }
    } catch (e) {
      debugPrint('Create reel failed: $e');
    }
    return null;
  }

  Future<bool> likePost(String postId) async {
    try {
      final response = await _dio.post('/posts/$postId/like');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Like post failed: $e');
    }
    return false;
  }

  Future<bool> deletePost(String postId) async {
    try {
      final response = await _dio.delete('/posts/$postId');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Delete post failed: $e');
    }
    return false;
  }

  Future<bool> incrementReelView(String reelId) async {
    try {
      final response = await _dio.post('/reels/$reelId/view');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Increment reel view failed: $e');
    }
    return false;
  }

  Future<bool> deleteReel(String reelId) async {
    try {
      final response = await _dio.delete('/reels/$reelId');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Delete reel failed: $e');
    }
    return false;
  }

  // Expose dio for direct use
  Dio get dio => _dio;
}

