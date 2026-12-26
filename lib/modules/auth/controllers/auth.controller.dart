// lib/modules/auth/controllers/auth.controller.dart
import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:rexone_mobile/config/config.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/components/components.dart';
import 'package:rexone_mobile/helpers/helpers.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/modules/home/home.dart';
import 'package:rexone_mobile/modules/payment/payment.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import '../../../routes/app.routes.dart';
import '../../../services/services.dart';
import '../auth.dart';

class AuthController extends GetxController {
  final AuthService _auth = Get.find<AuthService>();
  final StorageService _storage = Get.find<StorageService>();
  final AnalyticsService _analytics = Get.find<AnalyticsService>();
  final PushNotificationService _pushNotificationService =
      Get.find<PushNotificationService>();

  static const int maxAttempts = 3;
  // Attempts UI default - server is the source of truth, this is a display fallback.

  // Observables
  var isLoggedIn = false.obs;
  var authToken = ''.obs;
  var currentUser = Rxn<UserModel>();
  bool get skipPremium => _storage.getSkipPremium();

  // Form data
  var email = ''.obs;
  var emailError = RxnString();
  var password = ''.obs;
  var confirmPassword = ''.obs;
  var fullName = ''.obs;
  var username = ''.obs;

  // Password attempt limiting
  var attemptsLeft = maxAttempts.obs;
  var hasFailureHistory = false.obs;
  var cooldownSecondsLeft = 0.obs;

  Timer? _cooldownTimer;

  // Resend countdowns
  var resendSecondsLeft = 0.obs;
  Timer? _resendTimer;

  // Google sign up challenge
  var googleChallengeToken = ''.obs;
  bool get isGooglePasswordSetup => googleChallengeToken.value.isNotEmpty;

  // Pin controllers
  final signinPin = PinInputController();
  final signupPin = PinInputController();
  final signupConfirmPin = PinInputController();
  final confirmPin = PinInputController();

  bool _googleInitialized = false;
  bool _isGoogleSigningIn = false;

  @visibleForTesting
  bool get isGoogleSigningIn => _isGoogleSigningIn;

  @visibleForTesting
  Future<GoogleSignInAccount> Function()? authenticateWithGoogle;

  @override
  void onInit() {
    super.onInit();
    checkAuthStatus();
  }

  @override
  void onClose() {
    _cooldownTimer?.cancel();
    _resendTimer?.cancel();
    super.onClose();
  }

  // ---------------------------------------------------------------------
  // Auth Status
  // ---------------------------------------------------------------------

  Future<void> checkAuthStatus() async {
    final token = _storage.getToken();
    if (token != null && token.isNotEmpty) {
      authToken.value = token;
      if (Get.isRegistered<SocketService>()) {
        Get.find<SocketService>().connect(token);
      }
      final storedUser = _storage.getUserData();
      if (storedUser != null) {
        currentUser.value = storedUser;
        isLoggedIn.value = true;
      }
      if (storedUser != null && !isDeviceOnline()) {
        return;
      }
      // Validate session with backend
      await getCurrentUser();
    } else {
      isLoggedIn.value = false;
    }
  }

  // ---------------------------------------------------------------------
  // Passcode Retry State
  // ---------------------------------------------------------------------

  void loadRetryState() {
    attemptsLeft.value = maxAttempts;
    hasFailureHistory.value = false;
    cooldownSecondsLeft.value = 0;
    _cooldownTimer?.cancel();
  }

  void _resetRetryState() {
    attemptsLeft.value = maxAttempts;
    hasFailureHistory.value = false;
    cooldownSecondsLeft.value = 0;
    _cooldownTimer?.cancel();
  }

  void _applySignInFailure({
    required int remainingAttempts,
    required int cooldownRemaining,
  }) {
    hasFailureHistory.value = true;

    // Use server values directly
    attemptsLeft.value = remainingAttempts;

    if (cooldownRemaining > 0) {
      attemptsLeft.value = 0;
      final until =
          DateTime.now().millisecondsSinceEpoch + cooldownRemaining * 1000;
      _startCooldownUntil(until);
    }
  }

  void _startCooldownUntil(int untilMs) {
    _cooldownTimer?.cancel();
    void tick() {
      final left = ((untilMs - DateTime.now().millisecondsSinceEpoch) / 1000)
          .ceil();
      if (left <= 0) {
        cooldownSecondsLeft.value = 0;
        _cooldownTimer?.cancel();
        attemptsLeft.value = maxAttempts;
        password.value = '';
        signinPin.clear();
      } else {
        cooldownSecondsLeft.value = left;
      }
    }

    tick();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  void _startResendCountdown(int seconds) {
    _resendTimer?.cancel();
    resendSecondsLeft.value = seconds;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (resendSecondsLeft.value <= 1) {
        resendSecondsLeft.value = 0;
        _resendTimer?.cancel();
      } else {
        resendSecondsLeft.value -= 1;
      }
    });
  }

  // ---------------------------------------------------------------------
  // Auth Flow
  // ---------------------------------------------------------------------

  bool validateEmail() {
    final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    if (!emailRegex.hasMatch(email.value.trim())) {
      emailError.value = AppLocales.auth.initial.invalidEmail.tr;
      return false;
    }
    emailError.value = null;
    return true;
  }

  // Handle continue from auth page
  Future<void> handleContinue() async {
    if (!validateEmail()) return;
    if (!requireOnline()) return;

    final status = await peekUser(email.value);

    switch (status) {
      case EPeekedUserStatus.error:
        AppSnackbar.error(AppLocales.auth.initial.connectionFailed.tr);
        break;

      case EPeekedUserStatus.exists:
        password.value = '';
        signinPin.clear();
        loadRetryState();
        AppRoutes.toSignInPassword();
        break;

      case EPeekedUserStatus.existsUnconfirmed:
        password.value = '';
        signupPin.clear();
        signupConfirmPin.clear();
        confirmPin.clear();
        await sendConfirmationOTPCode();
        AppRoutes.toConfirmEmail(email: email.value);
        break;

      case EPeekedUserStatus.notExists:
        password.value = '';
        confirmPassword.value = '';
        signupPin.clear();
        signupConfirmPin.clear();
        AppRoutes.toSignUpPasswordCreate();
        break;
    }
  }

  // Handle confirm password
  Future<void> handleConfirmPassword() async {
    if (confirmPassword.value.length != 6) {
      signupConfirmPin.triggerError();
      AppSnackbar.error(AppLocales.auth.signInPasscode.passcode6Digits.tr);
      return;
    }

    if (password.value != confirmPassword.value) {
      signupConfirmPin.triggerError();
      AppSnackbar.error(
        AppLocales.auth.signUpPasscodeConfirm.passcodesMismatch.tr,
      );
      return;
    }

    if (isGooglePasswordSetup) {
      await completeGoogleSignIn();
      return;
    }

    AppRoutes.toSignUpInfo(
      email: email.value,
      password: password.value,
      confirmPassword: confirmPassword.value,
    );
  }

  // Step 1: Check if user exists
  Future<EPeekedUserStatus> peekUser(String emailAddress) async {
    try {
      final response = await _auth.peekUser(emailAddress);
      if (!response.success || response.data == null) {
        return EPeekedUserStatus.error;
      }
      final data = response.data!;
      if (!data.userExists) return EPeekedUserStatus.notExists;
      return data.confirmed
          ? EPeekedUserStatus.exists
          : EPeekedUserStatus.existsUnconfirmed;
    } catch (_) {
      return EPeekedUserStatus.error;
    }
  }

  void _storeSession({required UserModel user, required String token}) {
    authToken.value = token;
    _storage.setToken(token);
    _storage.setUserEmail(user.email);
    currentUser.value = user;
    _storage.setUserData(user);
    isLoggedIn.value = true;

    if (Get.isRegistered<SocketService>()) {
      Get.find<SocketService>().connect(token);
    }
    if (Get.isRegistered<PushNotificationService>()) {
      // Sync user data with OneSignal
      _pushNotificationService.syncUser(user);
    }
    if (Get.isRegistered<AnalyticsService>()) {
      // Set user ID and properties
      _analytics.setUserId(user.id);
      _analytics.setUserProperty(
        'provider',
        user.provider ?? EAuthProvider.email.name,
      );
    }
  }

  // Step 2a: Sign in with email and password (existing user)
  Future<void> signIn() async {
    if (cooldownSecondsLeft.value > 0) return;
    if (password.value.length != 6) {
      signinPin.triggerError();
      AppSnackbar.error(AppLocales.auth.signInPasscode.passcode6Digits.tr);
      return;
    }
    if (!requireOnline()) return;

    try {
      final response = await _auth.signIn(
        SignInRequest(signinKey: email.value, password: password.value),
      );

      final token = response.meta?[AuthKeys.token]?.toString();
      final otpSent = response.meta?[AuthKeys.otpSent] as bool? ?? false;

      if (response.success && response.data != null && token != null) {
        _resetRetryState();
        _analytics.logSignIn(method: EAuthProvider.email.name);
        await _handleSuccessfulAuth(user: response.data!, token: token);
      } else if (otpSent) {
        AppSnackbar.success(response.message);
        _startResendCountdown(30);
        AppRoutes.toConfirmEmail(email: email.value);
      } else if (response.isNetworkError) {
        AppSnackbar.error(response.message);
      } else {
        signinPin.triggerError();

        final remainingAttempts =
            response.meta?[AuthKeys.remainingAttempts] as int? ?? 0;
        final cooldownRemaining =
            response.meta?[AuthKeys.cooldownRemaining] as int? ?? 0;

        _applySignInFailure(
          remainingAttempts: remainingAttempts,
          cooldownRemaining: cooldownRemaining,
        );

        AppSnackbar.error(response.error ?? response.message);
      }
    } catch (e, stk) {
      AppSnackbar.error(
        friendlyNetworkError(
          e,
          fallback: AppLocales.auth.signInPasscode.signInFailed.tr,
        ),
        e: e,
        stk: stk,
      );
    }
  }

  // Step 2b: Send confirmation code (for new user registration)
  Future<void> sendConfirmationOTPCode() async {
    if (!requireOnline()) return;
    try {
      final response = await _auth.sendConfirmationOTPCode(
        SendConfirmationOtpRequest(signinKey: email.value),
      );
      if (response.success) {
        _startResendCountdown(30);
        if (Get.currentRoute != AppRoutes.confirmEmail) {
          AppRoutes.toConfirmEmail(email: email.value);
        }
      } else {
        AppSnackbar.error(response.error ?? response.message);
      }
    } catch (e, stk) {
      AppSnackbar.error(
        AppLocales.auth.confirmEmail.sendCodeFailed.tr,
        e: e,
        stk: stk,
      );
    }
  }

  // Step 3: Confirm code (for new user)
  Future<void> confirmOTPCode(String code) async {
    if (!requireOnline()) return;
    try {
      final response = await _auth.confirmOTPCode(
        ConfirmOtpRequest(signinKey: email.value, confirmationCode: code),
      );
      final token = response.meta?[AuthKeys.token]?.toString() ?? '';
      if (response.success && response.data != null) {
        _analytics.logCompleteOnboarding();
        // Sync noti user & Request permission after Email signup
        await _handleSuccessfulAuth(user: response.data!, token: token);
      } else {
        confirmPin.triggerError();
        AppSnackbar.error(response.error ?? response.message);
      }
    } catch (e, stk) {
      AppSnackbar.error(
        AppLocales.auth.confirmEmail.verificationFailed.tr,
        e: e,
        stk: stk,
      );
    }
  }

  // Register new user with full details
  Future<void> signUp() async {
    if (!requireOnline()) return;
    final nameError = FullnameValidator.error(fullName.value);
    if (nameError != null) {
      AppSnackbar.error(nameError);
      return;
    }
    final usernameError = UsernameValidator.error(username.value);
    if (usernameError != null) {
      AppSnackbar.error(usernameError);
      return;
    }

    try {
      final response = await _auth.signUp(
        SignUpRequest(
          username: username.value,
          name: fullName.value,
          email: email.value,
          password: password.value,
          passwordConfirmation: confirmPassword.value,
        ),
      );

      if (response.success) {
        _startResendCountdown(30);
        _analytics.logSignUp(method: EAuthProvider.email.name);
        _analytics.logBeginOnboarding();
        AppRoutes.toConfirmEmail(email: email.value);
      } else {
        AppSnackbar.error(response.error ?? response.message);
      }
    } catch (e, stk) {
      AppSnackbar.error(
        AppLocales.auth.signUpInfo.registrationFailed.tr,
        e: e,
        stk: stk,
      );
    }
  }

  static final RegExp _googleBracketedStatusCode = RegExp(r'\[(\d+)\]');

  static const List<String> _googleUserCancelPhrases = <String>[
    'cancelled by user',
    'canceled by user',
    'cancelled by the user',
    'canceled by the user',
    'user canceled',
    'user cancelled',
    'sign-in was canceled',
    'sign in was canceled',
    'sign-in was cancelled',
    'sign in was cancelled',
  ];

  static const List<String> _googleCancelErrorIndicators = <String>[
    'reauth',
    'developer',
    'blocked',
    'config',
    'missing',
    'failed',
    'error',
    'denied',
    'invalid',
    'network',
    'timeout',
    'unavailable',
    'play services',
    'no credential',
    'matching credential',
    'sha',
    'token',
    'client',
  ];

  // Google Sign In (existing account signs straight in; a new account
  // gets a challenge token and must set a password to finish sign up).
  static bool isTrueUserGoogleCancel(GoogleSignInException error) {
    if (error.code != GoogleSignInExceptionCode.canceled) return false;
    final desc = (error.description ?? '').trim().toLowerCase();
    if (desc.isEmpty) return true;

    final hasNonCancelStatusCode = _googleBracketedStatusCode
        .allMatches(desc)
        .any((match) => match.group(1) != '16');
    if (hasNonCancelStatusCode) return false;

    if (_googleUserCancelPhrases.any(desc.contains)) return true;

    return !_googleCancelErrorIndicators.any(desc.contains);
  }

  Future<void> signInWithGoogle() async {
    if (_isGoogleSigningIn) return;
    if (!requireOnline()) return;
    _isGoogleSigningIn = true;
    try {
      final GoogleSignInAccount user;
      if (authenticateWithGoogle != null) {
        user = await authenticateWithGoogle!();
      } else {
        final signIn = GoogleSignIn.instance;
        if (!_googleInitialized) {
          final serverClientId = AppConfig.googleServerClientId;
          await signIn.initialize(
            serverClientId: serverClientId.isEmpty ? null : serverClientId,
          );
          _googleInitialized = true;
        }
        user = await signIn.authenticate();
      }
      String? googleToken = user.authentication.idToken;
      if (googleToken == null || googleToken.isEmpty) {
        const scopes = <String>['email', 'profile'];
        final auth = await user.authorizationClient.authorizeScopes(scopes);
        googleToken = auth.accessToken;
      }

      final response = await _auth.signInWithGoogle(
        SignInGoogleRequest(idToken: googleToken),
      );

      final passwordRequired =
          response.meta?[AuthKeys.passwordRequired] as bool? ?? false;
      final challengeToken = response.meta?[AuthKeys.challengeToken] as String?;
      final token = response.meta?[AuthKeys.token]?.toString();

      if (response.success) {
        // New Google account: set a password to complete account creation.
        if (passwordRequired &&
            challengeToken != null &&
            challengeToken.isNotEmpty) {
          googleChallengeToken.value = challengeToken;
          email.value = user.email;
          password.value = '';
          confirmPassword.value = '';
          signupPin.clear();
          signupConfirmPin.clear();
          _analytics.logBeginOnboarding();
          AppRoutes.toSignUpPasswordCreate();
        } else if (response.data != null &&
            token != null &&
            token.isNotEmpty) {
          email.value = user.email;
          _analytics.logSignIn(method: EAuthProvider.google.name);
          // Sync noti user & Request permission after Google signin
          await _handleSuccessfulAuth(user: response.data!, token: token);
        } else {
          LogService.reportPlatformError(
            StateError(
              'Google sign-in returned incomplete payload '
              '(passwordRequired=$passwordRequired, hasToken=${token?.isNotEmpty == true})',
            ),
            StackTrace.current,
          );
          AppSnackbar.error(AppLocales.auth.initial.googleFailure.tr);
        }
      } else {
        AppSnackbar.error(response.error ?? response.message);
      }
    } on GoogleSignInException catch (e, stk) {
      if (isTrueUserGoogleCancel(e)) return;
      LogService.reportPlatformError(e, stk);
      AppSnackbar.error(
        AppLocales.auth.initial.googleFailure.tr,
        e: e,
        stk: stk,
      );
    } catch (e, stk) {
      LogService.reportPlatformError(e, stk);
      AppSnackbar.error(
        AppLocales.auth.initial.googleFailure.tr,
        e: e,
        stk: stk,
      );
    } finally {
      _isGoogleSigningIn = false;
    }
  }

  // Complete Google sign up with the newly created password.
  Future<void> completeGoogleSignIn() async {
    if (password.value.length != 6) {
      signupPin.triggerError();
      AppSnackbar.error(AppLocales.auth.signInPasscode.passcode6Digits.tr);
      return;
    }
    if (password.value != confirmPassword.value) {
      signupConfirmPin.triggerError();
      AppSnackbar.error(
        AppLocales.auth.signUpPasscodeConfirm.passcodesMismatch.tr,
      );
      return;
    }

    try {
      final response = await _auth.googleSignInComplete(
        GoogleSignInCompleteRequest(
          password: password.value,
          challengeToken: googleChallengeToken.value,
        ),
      );

      final token = response.meta?[AuthKeys.token]?.toString() ?? '';

      if (response.success && response.data != null) {
        googleChallengeToken.value = '';
        _analytics.logSignUp(method: EAuthProvider.google.name);
        _analytics.logCompleteOnboarding();
        await _handleSuccessfulAuth(user: response.data!, token: token);
      } else if (response.statusCode == 429) {
        AppSnackbar.error(AppLocales.auth.initial.googleTooManyAttempts.tr);
      } else {
        AppSnackbar.error(response.error ?? response.message);
        if (response.statusCode == 401) {
          googleChallengeToken.value = '';
          AppRoutes.toAuth();
        }
      }
    } catch (e, stk) {
      LogService.reportPlatformError(e, stk);
      AppSnackbar.error(
        AppLocales.auth.initial.googleFailure.tr,
        e: e,
        stk: stk,
      );
    }
  }

  // Get current user
  Future<void> getCurrentUser() async {
    if (!isDeviceOnline()) return;
    try {
      final response = await _auth.getCurrentUser();
      if (response.success && response.data != null) {
        _cacheUser(response.data!);
      }
    } catch (e, stack) {
      LogService.reportPlatformError(e, stack);
    }
  }

  void _cacheUser(UserModel user) {
    currentUser.value = user;
    _storage.setUserData(user);
  }

  // ============================================================
  // Product Entitlement & Access
  // ============================================================

  bool hasAccess(String productIdOrCode) {
    final list = currentUser.value?.accesses ?? const [];
    return list.any(
      (a) =>
          (a.productId == productIdOrCode ||
              a.productCode == productIdOrCode) &&
          a.isCurrentlyActive,
    );
  }

  AccessModel? getAccess(String productIdOrCode) {
    final list = currentUser.value?.accesses ?? const [];
    try {
      return list.firstWhere(
        (a) =>
            (a.productId == productIdOrCode ||
                a.productCode == productIdOrCode) &&
            a.isCurrentlyActive,
      );
    } catch (_) {
      return null;
    }
  }

  List<AccessModel> get activeAccesses {
    final list = currentUser.value?.accesses ?? const [];
    return list.where((a) => a.isCurrentlyActive).toList();
  }

  // Forgot password: email a reset link (60s resend countdown).
  Future<void> forgotPassword() async {
    if (!validateEmail()) return;
    if (!requireOnline()) return;
    try {
      final response = await _auth.forgotPassword(
        ForgotPasswordRequest(email: email.value),
      );
      if (response.success) {
        _startResendCountdown(60);
        AppSnackbar.success(response.message);
      } else {
        if (response.statusCode == 429) {
          final remaining = response.meta?[AuthKeys.cooldownRemaining];
          final seconds = remaining is int
              ? remaining
              : (int.tryParse(remaining?.toString() ?? '') ?? 60);
          _startResendCountdown(seconds);
        }
        AppSnackbar.error(response.error ?? response.message);
      }
    } catch (e, stk) {
      AppSnackbar.error(
        AppLocales.auth.forgotPasscode.resetFailed.tr,
        e: e,
        stk: stk,
      );
    }
  }

  /// TODO: Called by the API layer when the active session was replaced by a
  /// newer sign in on this platform (or session validation fails).
  void handleSessionExpired({bool replaced = false}) {
    if (!isLoggedIn.value) return;
    unawaited(_clearLocalSession());
    AppRoutes.toAuth();
    if (replaced) {
      AppSnackbar.error(AppLocales.auth.shared.sessionReplaced.tr);
    }
  }

  Future<void> _clearLocalSession() async {
    if (Get.isRegistered<SocketService>()) {
      Get.find<SocketService>().disconnect();
    }
    _storage.clearSession();
    authToken.value = '';
    isLoggedIn.value = false;
    currentUser.value = null;
    email.value = '';
    emailError.value = null;
    password.value = '';
    confirmPassword.value = '';
    fullName.value = '';
    username.value = '';
    googleChallengeToken.value = '';
    signinPin.clear();
    signupPin.clear();
    signupConfirmPin.clear();
    confirmPin.clear();
    _cooldownTimer?.cancel();
    _resendTimer?.cancel();
    cooldownSecondsLeft.value = 0;
    resendSecondsLeft.value = 0;
    attemptsLeft.value = maxAttempts;
    hasFailureHistory.value = false;
    // Clear OneSignal user data
    if (Get.isRegistered<PushNotificationService>()) {
      _pushNotificationService.clearUser();
    }
    if (Get.isRegistered<HomeController>()) {
      Get.delete<HomeController>(force: true);
    }
    await _clearOfflineMediaOnLogout();
  }

  Future<void> _clearOfflineMediaOnLogout() async {
    if (!Get.isRegistered<MediaDownloadService>()) return;
    try {
      await Get.find<MediaDownloadService>().clearAllDownloads();
    } catch (_) {}
  }

  // Sign out
  Future<void> signOut() async {
    final provider = currentUser.value?.provider;

    // Immediately clear local session, route stack, and navigate to auth
    await _clearLocalSession();
    _storage.clearRouteStack();

    // Background server/google sign out and analytics
    try {
      await _auth.signOut();
    } catch (e, stack) {
      LogService.reportPlatformError(e, stack);
    }

    if (provider == EAuthProvider.google.name) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (e, stack) {
        LogService.reportPlatformError(e, stack);
      }
    }

    if (Get.isRegistered<AnalyticsService>()) {
      _analytics.logSignOut();
      _analytics.clearUserId();
    }
    AppRoutes.toAuth();
  }

  // handle push noti and redirect after successful auth
  Future<void> _handleSuccessfulAuth({
    required UserModel user,
    required String token,
  }) async {
    // 1. Store session + sync user
    _storeSession(user: user, token: token);

    // 2. Request push permission then re-sync external_id (non-blocking)
    unawaited(
      _pushNotificationService.requestPermission().then(
        (_) => _pushNotificationService.syncUser(user),
      ),
    );

    // 3. Navigate to continue route or fallback to home
    AppRoutes.navigateContinueURL(_storage);
  }
}
