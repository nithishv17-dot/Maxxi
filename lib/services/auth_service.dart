import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../models/auth_user.dart';
import 'api_client.dart';
import 'cloud_sync_service.dart';
import 'database_service.dart';
import 'streak_service.dart';

class AuthService extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  final CloudSyncService _sync = CloudSyncService();

  static Future<void>? _googleInitFuture;
  static String? _initializedGoogleClientId;
  Future<String?> Function()? _googleTokenFetcherForTests;

  AuthUser? _currentUser;
  String? _token;
  bool _isInitialized = false;
  bool _isSyncing = false;
  String? _lastSyncMessage;

  AuthUser? get currentUser => _currentUser;
  String? get token => _token;
  bool get isAuthenticated => _currentUser != null && _token != null && _token!.isNotEmpty;
  bool get isInitialized => _isInitialized;
  bool get isSyncing => _isSyncing;
  String? get lastSyncMessage => _lastSyncMessage;

  /// Restores persisted JWT session and refreshes cloud state when reachable.
  Future<void> init({StreakService? streakService}) async {
    if (_isInitialized) return;

    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(AppConstants.keyAuthToken);
    final savedUserRaw = prefs.getString(AppConstants.keyAuthUserJson);

    if (savedToken != null &&
        savedToken.isNotEmpty &&
        savedUserRaw != null &&
        savedUserRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(savedUserRaw) as Map<String, dynamic>;
        _currentUser = AuthUser.fromMap(decoded);
        _token = savedToken;
        await DatabaseService().setActiveUserId(_currentUser!.id);
      } catch (_) {
        await prefs.remove(AppConstants.keyAuthToken);
        await prefs.remove(AppConstants.keyAuthUserJson);
        await DatabaseService().setActiveUserId('guest');
      }
    } else {
      await DatabaseService().setActiveUserId('guest');
    }

    _isInitialized = true;
    notifyListeners();

    // Non-blocking background state refresh if we have an active session
    if (isAuthenticated && streakService != null) {
      await syncNow(streakService: streakService, silentOnNetworkError: true);
    }
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
    required StreakService streakService,
  }) async {
    final res = await _api.request(
      'POST',
      '/api/auth/signup',
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
      },
    );

    await _applyAuthResponse(res, streakService: streakService);
  }

  Future<void> login({
    required String email,
    required String password,
    required StreakService streakService,
  }) async {
    final res = await _api.request(
      'POST',
      '/api/auth/login',
      body: {
        'email': email.trim(),
        'password': password,
      },
    );

    await _applyAuthResponse(res, streakService: streakService);
  }

  bool get supportsNativeGoogleSignIn {
    if (_googleTokenFetcherForTests != null) return true;
    try {
      return GoogleSignIn.instance.supportsAuthenticate();
    } catch (_) {
      return false;
    }
  }

  /// Injects a mock Google ID token provider for unit/widget tests.
  void setGoogleTokenFetcherForTests(Future<String?> Function()? fetcher) {
    _googleTokenFetcherForTests = fetcher;
  }

  Future<void> _ensureGoogleInitialized() async {
    final googleClientId = AppConstants.googleServerClientId.trim();
    if (googleClientId.isEmpty) {
      throw const ApiException(
        'Google Sign-In Client ID is not configured (--dart-define=GOOGLE_CLIENT_ID).',
      );
    }

    if (_googleInitFuture != null &&
        _initializedGoogleClientId == googleClientId) {
      return _googleInitFuture!;
    }

    _initializedGoogleClientId = googleClientId;
    _googleInitFuture = GoogleSignIn.instance.initialize(
      clientId: kIsWeb ? googleClientId : null,
      serverClientId: kIsWeb ? null : googleClientId,
    );
    try {
      await _googleInitFuture!;
    } catch (e) {
      _googleInitFuture = null;
      _initializedGoogleClientId = null;
      rethrow;
    }
  }

  /// Opens the native Google account picker, gets an ID token, and exchanges it for a Maxxi JWT.
  Future<void> signInWithGoogle({
    required StreakService streakService,
  }) async {
    if (_googleTokenFetcherForTests != null) {
      final token = await _googleTokenFetcherForTests!();
      if (token == null || token.trim().isEmpty) {
        throw const ApiException('Google sign-in was cancelled.');
      }
      await signInWithGoogleToken(
        idToken: token.trim(),
        streakService: streakService,
      );
      return;
    }

    await _ensureGoogleInitialized();

    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw const ApiException(
        'Native Google Sign-In is unavailable on this platform.',
      );
    }

    try {
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.trim().isEmpty) {
        throw const ApiException(
          'Google sign-in did not return an ID token. Verify GOOGLE_CLIENT_ID and Android SHA-1.',
        );
      }
      await signInWithGoogleToken(
        idToken: idToken.trim(),
        streakService: streakService,
      );
    } on GoogleSignInException catch (e) {
      switch (e.code) {
        case GoogleSignInExceptionCode.canceled:
          throw const ApiException('Google sign-in was cancelled.');
        case GoogleSignInExceptionCode.interrupted:
          throw const ApiException('Google sign-in was interrupted. Please try again.');
        default:
          final desc = (e.description ?? '').trim();
          throw ApiException(
            desc.isNotEmpty
                ? 'Google sign-in failed: $desc'
                : 'Google sign-in failed (${e.code.name}).',
          );
      }
    }
  }

  Future<void> signInWithGoogleToken({
    required String idToken,
    required StreakService streakService,
  }) async {
    final res = await _api.request(
      'POST',
      '/api/auth/google',
      body: {'idToken': idToken},
    );

    await _applyAuthResponse(res, streakService: streakService);
  }

  Future<String> requestPasswordReset(String email) async {
    final res = await _api.request(
      'POST',
      '/api/auth/forgot-password',
      body: {'email': email.trim()},
    );
    return (res['message'] ?? 'If an account exists for that email, a reset code was issued.')
        .toString();
  }

  Future<String> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    final res = await _api.request(
      'POST',
      '/api/auth/reset-password',
      body: {
        'email': email.trim(),
        'code': code.trim(),
        'newPassword': newPassword,
      },
    );
    return (res['message'] ?? 'Password updated successfully.').toString();
  }

  Future<bool> syncNow({
    required StreakService streakService,
    bool silentOnNetworkError = false,
  }) async {
    if (!isAuthenticated) return false;
    _isSyncing = true;
    notifyListeners();

    try {
      final statePayload = await _api.request('GET', '/api/state', token: _token);
      final userMap = statePayload['user'];
      if (userMap is Map<String, dynamic>) {
        _currentUser = AuthUser.fromMap(userMap);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          AppConstants.keyAuthUserJson,
          jsonEncode(_currentUser!.toMap()),
        );
      }
      await _sync.hydrateLocalFromCloud(
        statePayload,
        userId: _currentUser!.id,
      );
      await streakService.reloadFromStorage();
      _lastSyncMessage = 'Synced with MongoDB Atlas';
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await logout(streakService: streakService);
        _lastSyncMessage = e.message;
        return false;
      }
      _lastSyncMessage = e.message;
      if (!silentOnNetworkError) rethrow;
      return false;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> logout({required StreakService streakService}) async {
    final previousUserId = _currentUser?.id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.keyAuthToken);
    await prefs.remove(AppConstants.keyAuthUserJson);

    if (!kIsWeb && _googleInitFuture != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }

    _currentUser = null;
    _token = null;
    _lastSyncMessage = null;

    await _sync.clearLocalUserCache(userId: previousUserId);
    await DatabaseService().setActiveUserId('guest');
    await streakService.reloadFromStorage();
    notifyListeners();
  }

  Future<void> _applyAuthResponse(
    Map<String, dynamic> res, {
    required StreakService streakService,
  }) async {
    final token = (res['token'] ?? '').toString();
    final userRaw = res['user'];
    if (token.isEmpty || userRaw is! Map<String, dynamic>) {
      throw const ApiException('Invalid authentication response from server.');
    }

    final previousUserId = _currentUser?.id;
    final user = AuthUser.fromMap(userRaw);
    await _sync.clearLocalUserCache(userId: previousUserId);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyAuthToken, token);
    await prefs.setString(AppConstants.keyAuthUserJson, jsonEncode(user.toMap()));
    await DatabaseService().setActiveUserId(user.id);

    _token = token;
    _currentUser = user;

    final statePayload = res['state'];
    if (statePayload is Map<String, dynamic>) {
      await _sync.hydrateLocalFromCloud(statePayload, userId: user.id);
    } else {
      await _sync.clearLocalUserCache(userId: user.id);
    }

    await streakService.reloadFromStorage();
    _lastSyncMessage = 'Synced with MongoDB Atlas';
    notifyListeners();
  }
}
