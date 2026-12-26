// lib/locales/app_translations.dart
import 'package:get/get.dart';
import 'package:rexone_mobile/config/config.dart';
import 'app_locales.dart';

/// Mirrors the web client's locales (en / my in `src/locales/*.json`).
/// Use with `'key'.tr` or `'key'.trParams({'email': ...})`.
class AppTranslations extends Translations {
  static const supportedLocales = {'en_US': 'English', 'my_MM': 'မြန်မာ'};

  static Map<String, Map<String, String>>? _cachedKeys;
  static String? _cachedAppName;

  static String translate(
    String key, {
    String? localeCode,
    Map<String, String> params = const {},
  }) {
    final appName = AppConfig.appName;
    if (_cachedAppName != appName || _cachedKeys == null) {
      _cachedKeys = _buildKeys(appName);
      _cachedAppName = appName;
    }
    final map = _cachedKeys!;
    final normalized = (localeCode ?? Get.locale?.languageCode ?? 'en')
        .trim()
        .toLowerCase();
    final localeKey = map.keys.firstWhere(
      (k) => k.toLowerCase().startsWith(normalized),
      orElse: () => 'en_US',
    );
    var text = map[localeKey]?[key] ?? map['en_US']?[key] ?? key;
    params.forEach((k, v) {
      text = text.replaceAll('@$k', v);
    });
    return text;
  }

  @override
  Map<String, Map<String, String>> get keys => _buildKeys(AppConfig.appName);

  static Map<String, Map<String, String>> _buildKeys(String appName) => {
    'en_US': {
      // Common
      AppLocales.common.home: 'Home',
      AppLocales.common.welcomeHome: 'Welcome to $appName!',
      AppLocales.common.loading: 'Loading...',
      AppLocales.common.signOut: 'Sign Out',
      AppLocales.common.goBack: 'Go Back',
      AppLocales.common.submit: 'Submit',
      AppLocales.common.save: 'Save',
      AppLocales.common.cancel: 'Cancel',
      AppLocales.common.delete: 'Delete',
      AppLocales.common.confirm: 'Confirm',
      AppLocales.common.error: 'Error',
      AppLocales.common.success: 'Success',
      AppLocales.common.warning: 'Warning',
      AppLocales.common.info: 'Info',
      AppLocales.common.exit: 'Exit',
      AppLocales.common.exitTitle: 'Exit App',
      AppLocales.common.exitConfirm: 'Are you sure you want to exit the app?',
      AppLocales.common.connectionLost: 'Offline mode',
      AppLocales.common.connectionRestored: 'Connection is safe and sound',
      AppLocales.common.noInternet: 'No internet connection',
      AppLocales.common.offlineFeatureAlert:
          'You are offline. Check your internet connection or VPN and try again.',
      AppLocales.common.connectionInterrupted:
          'Could not reach the server. Check your internet connection or VPN and try again.',
      AppLocales.common.vpnHint:
          'Having trouble connecting? Depending on your network or country, try toggling your VPN on or off.',
      AppLocales.common.today: 'Today',
      AppLocales.common.yesterday: 'Yesterday',
      AppLocales.common.tomorrow: 'Tomorrow',
      AppLocales.common.inDays: 'in @count days',
      AppLocales.common.imageLoadFailed: 'Image unavailable',
      AppLocales.common.tapToRetry: 'Tap to retry',

      // Auth Shared
      AppLocales.auth.shared.emailLabel: 'Email',
      AppLocales.auth.shared.emailHint: 'your@email.com',
      AppLocales.auth.shared.continueButton: 'Continue',
      AppLocales.auth.shared.useDifferentEmail: 'Use different email',
      AppLocales.auth.shared.passcodeLength: 'Passcode must be 6 digits',
      AppLocales.auth.shared.sessionExpired:
          'Your session has expired. Please sign in again.',
      AppLocales.auth.shared.sessionReplaced:
          'Your session was replaced by a newer sign in on this platform.',

      // Auth Initial
      AppLocales.auth.initial.title: '✨ Welcome to $appName ✨',
      AppLocales.auth.initial.subtitle:
          'Support dreams or make yours come true',
      AppLocales.auth.initial.continueWithGoogle: 'Continue with Google',
      AppLocales.auth.initial.or: 'or',
      AppLocales.auth.initial.emailHelper:
          'Enter your email to sign in or create an account',
      AppLocales.auth.initial.invalidEmail:
          'Please enter a valid email address. (e.g. example@domain.com)',
      AppLocales.auth.initial.checking: 'Checking...',
      AppLocales.auth.initial.googleFailure: 'Google authentication failed!',
      AppLocales.auth.initial.googleTooManyAttempts:
          'Too many attempts. Please wait @seconds seconds and try again.',
      AppLocales.auth.initial.connectionFailed:
          'Could not connect. Check your internet connection or VPN and try again.',
      AppLocales.auth.initial.goBack: 'Go Back',

      // Auth SignIn Passcode
      AppLocales.auth.signInPasscode.title: 'Sign In',
      AppLocales.auth.signInPasscode.heading: 'Enter your passcode',
      AppLocales.auth.signInPasscode.subtitle:
          'Enter your 6-digit passcode for @email',
      AppLocales.auth.signInPasscode.passcodeLabel: 'Passcode',
      AppLocales.auth.signInPasscode.signingIn: 'Signing in...',
      AppLocales.auth.signInPasscode.forgotPasscodeLink:
          'Forgot your passcode?',
      AppLocales.auth.signInPasscode.passcode6Digits:
          'Please enter 6-digit passcode',
      AppLocales.auth.signInPasscode.attemptsRemaining:
          'Attempts remaining before cooldown: @left/@total',
      AppLocales.auth.signInPasscode.cooldownMessage:
          'Too many incorrect passcode attempts. Please wait @seconds seconds.',
      AppLocales.auth.signInPasscode.tryAgainIn: 'Try again in @seconds⁠s',
      AppLocales.auth.signInPasscode.signInFailed:
          'Sign in failed. Please try again.',

      // Auth SignUp Passcode Create
      AppLocales.auth.signUpPasscodeCreate.title: 'Create Account',
      AppLocales.auth.signUpPasscodeCreate.heading: 'Create a passcode',
      AppLocales.auth.signUpPasscodeCreate.subtitle:
          "You'll use this 6-digit passcode to sign in",
      AppLocales.auth.signUpPasscodeCreate.googleHeading: 'One last step',
      AppLocales.auth.signUpPasscodeCreate.googleSubtitle:
          'Create and confirm a passcode to finish Google sign up',
      AppLocales.auth.signUpPasscodeCreate.instruction:
          'This will be used to quickly sign in to your account.',

      // Auth SignUp Passcode Confirm
      AppLocales.auth.signUpPasscodeConfirm.title: 'Confirm Passcode',
      AppLocales.auth.signUpPasscodeConfirm.heading: 'Confirm Passcode',
      AppLocales.auth.signUpPasscodeConfirm.subtitle:
          'Please confirm your passcode.',
      AppLocales.auth.signUpPasscodeConfirm.confirm: 'Confirm',
      AppLocales.auth.signUpPasscodeConfirm.changePasscode: 'Change Passcode',
      AppLocales.auth.signUpPasscodeConfirm.passcodesMismatch:
          'Passcodes do not match',
      AppLocales.auth.signUpPasscodeConfirm.sendingCode: 'Sending code...',

      // Auth SignUp Info
      AppLocales.auth.signUpInfo.title: 'Complete Profile',
      AppLocales.auth.signUpInfo.heading: 'Tell us about yourself',
      AppLocales.auth.signUpInfo.fullNameLabel: 'Full Name',
      AppLocales.auth.signUpInfo.fullNameHint: 'John Doe',
      AppLocales.auth.signUpInfo.usernameLabel: 'Username',
      AppLocales.auth.signUpInfo.usernameHint: 'john_doe',
      AppLocales.auth.signUpInfo.createAccountButton: 'Create Account',
      AppLocales.auth.signUpInfo.creatingAccount: 'Creating account...',
      AppLocales.auth.signUpInfo.enterFullName: 'Please enter your full name',
      AppLocales.auth.signUpInfo.fullNameMaxLength:
          'Full name cannot exceed 50 characters',
      AppLocales.auth.signUpInfo.fullNameForbiddenChars:
          'Full name cannot contain special characters (<, >, :, ;, ?)',
      AppLocales.auth.signUpInfo.usernameMinLength:
          'Username must be at least 3 characters',
      AppLocales.auth.signUpInfo.usernameMaxLength:
          'Username cannot exceed 30 characters',
      AppLocales.auth.signUpInfo.usernameCharset:
          'Username can only contain letters, numbers, and underscores',
      AppLocales.auth.signUpInfo.registrationFailed: 'Registration failed',

      // Auth Confirm Email
      AppLocales.auth.confirmEmail.title: 'Verify Email',
      AppLocales.auth.confirmEmail.heading: 'Verify your email',
      AppLocales.auth.confirmEmail.subtitle: 'We sent a 6-digit code to @email',
      AppLocales.auth.confirmEmail.confirmCodeButton: 'Verify Code',
      AppLocales.auth.confirmEmail.verifying: 'Verifying...',
      AppLocales.auth.confirmEmail.resendCode: 'Resend Code',
      AppLocales.auth.confirmEmail.resendCodeIn: 'Resend code in @seconds⁠s',
      AppLocales.auth.confirmEmail.enter6DigitCode: 'Please enter 6-digit code',
      AppLocales.auth.confirmEmail.verificationFailed: 'Verification failed',
      AppLocales.auth.confirmEmail.sendCodeFailed:
          'Failed to send verification code',

      // Auth Forgot Passcode
      AppLocales.auth.forgotPasscode.title: 'Forgot Passcode',
      AppLocales.auth.forgotPasscode.subtitle:
          'Enter your email and we will send you a link to reset your passcode.',
      AppLocales.auth.forgotPasscode.sendResetLink: 'Send Passcode Reset Link',
      AppLocales.auth.forgotPasscode.sending: 'Sending...',
      AppLocales.auth.forgotPasscode.backToSignIn: 'Back to Sign In',
      AppLocales.auth.forgotPasscode.resetFailed:
          'Failed to send reset instructions',

      // Settings
      AppLocales.setting.settings: 'Settings',
      AppLocales.setting.theme: 'Theme',
      AppLocales.setting.language: 'Language',
      AppLocales.setting.account: 'Account',
      AppLocales.setting.logoutConfirmation:
          'Are you sure you want to sign out?',
      AppLocales.setting.appInfo: 'App Info',
      AppLocales.setting.confirmDelete: 'Delete',
      AppLocales.setting.confirmClear: 'Clear',
      AppLocales.setting.clearHistoryTitle: 'Clear History',
      AppLocales.setting.clearHistoryConfirmMsg:
          'All messages in this conversation will be permanently deleted.',
      AppLocales.setting.deleteRoomTitle: 'Delete Room',
      AppLocales.setting.deleteRoomConfirmMsg:
          'This room and all its messages will be permanently deleted.',
      AppLocales.setting.cancelSubTitle: 'Cancel Subscription',
      AppLocales.setting.cancelSubConfirmMsg:
          'Your subscription will remain active until the end of the billing period.',

      // AI
      AppLocales.ai.title: 'AI Assistant',
      AppLocales.ai.rooms: 'Chat Rooms',
      AppLocales.ai.newChat: 'New Conversation',
      AppLocales.ai.defaultGreeting:
          "Hello! I'm your AI assistant. How can I help you today?",
      AppLocales.ai.messagesCount: '@count messages',
      AppLocales.ai.listen: 'Listen',
      AppLocales.ai.thinking: 'AI is thinking',
      AppLocales.ai.cancelListening: 'Cancel listening',
      AppLocales.ai.typeMessage: 'Type your message...',
      AppLocales.ai.send: 'Send',
      AppLocales.ai.processing: 'AI is thinking...',
      AppLocales.ai.clearHistory: 'Clear History',
      AppLocales.ai.micPermissionTitle: 'Microphone access required',
      AppLocales.ai.micPermissionMessage:
          'Voice input needs microphone access. Open Settings to enable it for this app.',
      AppLocales.ai.openSettings: 'Open Settings',
      AppLocales.ai.aiSendMessageFailed: 'Failed to send message',
      AppLocales.ai.aiResponseFailed: 'Failed to get AI response',
      AppLocales.ai.aiHistoryCleared: 'Chat history cleared',
      AppLocales.ai.aiClearHistoryFailed: 'Failed to clear history',
      AppLocales.ai.aiStartRecordingFailed: 'Failed to start recording',
      AppLocales.ai.aiTranscriptionFailed: 'Failed to transcribe audio',
      AppLocales.ai.aiTtsFailed: 'Failed to play speech',
      AppLocales.ai.aiTtsEmpty: 'Nothing to speak',
      AppLocales.ai.attachFile: 'Attach file',
      AppLocales.ai.takePhoto: 'Take photo',
      AppLocales.ai.photoLibrary: 'Photo library',
      AppLocales.ai.browseFiles: 'Browse files',
      AppLocales.ai.browseFilesHint: 'PDF, Office docs, text, images, audio',
      AppLocales.ai.uploading: 'Uploading...',
      AppLocales.ai.copy: 'Copy',
      AppLocales.ai.retry: 'Retry',
      AppLocales.ai.stop: 'Stop',
      AppLocales.ai.stopped: 'Stopped',
      AppLocales.ai.rename: 'Rename',
      AppLocales.ai.renameChat: 'Rename chat',
      AppLocales.ai.chatTitle: 'Chat title',
      AppLocales.ai.searchChats: 'Search chats...',
      AppLocales.ai.startNewChatHint: 'Start a new chat or type / for commands...',
      AppLocales.ai.thinkingShort: 'Thinking...',

      // Feedback
      AppLocales.feedback.title: 'Share Your Feedback',
      AppLocales.feedback.description:
          'We value your thoughts and ideas to help improve $appName.',
      AppLocales.feedback.rateExperience: 'Rate your experience (1 - 10)',
      AppLocales.feedback.tellUsMore: "What's on your mind?",
      AppLocales.feedback.placeholder:
          'Tell us anything - bugs, suggestions, questions, or ideas. We triage automatically!',
      AppLocales.feedback.submit: 'Send Feedback',
      AppLocales.feedback.submitting: 'Submitting...',
      AppLocales.feedback.successMessage: 'Thank you for your feedback!',

      // Payment
      AppLocales.payment.title: 'Billing & Subscriptions',
      AppLocales.payment.subscriptions: 'Subscriptions',
      AppLocales.payment.purchases: 'Purchases',
      AppLocales.payment.upgradePlan: 'Upgrade Plan',
      AppLocales.payment.active: 'Active',
      AppLocales.payment.canceled: 'Canceled',
      AppLocales.payment.cancelSubscription: 'Cancel Subscription',
      AppLocales.payment.resumeSubscription: 'Resume Subscription',
      AppLocales.payment.subscribeNow: 'Subscribe Now',
      AppLocales.payment.successTitle: 'Payment Successful!',
      AppLocales.payment.successDesc:
          'Your payment has been processed and your features are active.',
      AppLocales.payment.cancelTitle: 'Payment Canceled',
      AppLocales.payment.cancelDesc:
          'Your payment was canceled. No charges were made.',
      AppLocales.payment.promoCode: 'Promo Code',
      AppLocales.payment.promoCodeHint: 'e.g. SAVE20',
      AppLocales.payment.apply: 'Apply',
      AppLocales.payment.remove: 'Remove',
      AppLocales.payment.couponApplied: 'Coupon applied',
      AppLocales.payment.discount: 'Discount',
      AppLocales.payment.totalDue: 'Total Due',
      AppLocales.payment.claimFreeAccess: 'Claim Free Access',
      AppLocales.payment.proceedToCheckout: 'Proceed to Checkout',
      AppLocales.payment.free: 'FREE',
      AppLocales.payment.orderSummary: 'Order Summary',
      AppLocales.payment.discountApplied: '@discount discount applied',
      AppLocales.payment.accessGranted: 'Access granted successfully!',
      AppLocales.payment.checkout: 'Checkout',
      AppLocales.payment.invalidCheckout: 'Invalid checkout response',
      AppLocales.payment.checkoutFailed: 'Checkout failed: @error',
      AppLocales.payment.retryCheckout: 'Retry Checkout',
      AppLocales.payment.openInBrowser: 'Open in Browser',
      AppLocales.payment.cancelFailed: 'Failed to cancel subscription',
      AppLocales.payment.resumeFailed: 'Failed to resume subscription',
      AppLocales.payment.couponValidationFailed:
          'Failed to validate coupon: @error',
      AppLocales.payment.manageAppStoreRenewal:
          'Manage renewal in App Store settings.',
      AppLocales.payment.manageGooglePlayRenewal:
          'Manage renewal in Google Play settings.',
      AppLocales.payment.activePlanTitle: 'Active Plan',
      AppLocales.payment.subscribedViaWeb: 'Subscribed via Web',
      AppLocales.payment.includedInActivePlan: 'Included in your active plan',
      AppLocales.payment.unlocked: 'Unlocked',
      AppLocales.payment.expiring: 'Expiring',
      AppLocales.payment.renewsOn: 'Renews on @date',
      AppLocales.payment.accessUntil: 'Access remains active until @date',
      AppLocales.payment.endOfPeriod: 'end of period',
      AppLocales.payment.cancelAutoRenewal: 'Cancel auto-renewal',
      AppLocales.payment.buyNow: 'Buy Now',

      // Payment - IAP
      AppLocales.payment.iap.failed: 'In-app purchase failed',
      AppLocales.payment.iap.verifySuccess: 'Purchase verified successfully!',
      AppLocales.payment.iap.verifyFailed:
          'Failed to verify in-app purchase with server',
      AppLocales.payment.iap.disabled:
          'In-app purchases are currently disabled.',
      AppLocales.payment.iap.storeUnavailable:
          'App Store / Google Play is not available on this device.',
      AppLocales.payment.iap.productNotFound:
          'Product "@id" not found in store.',
      AppLocales.payment.iap.initiateFailed:
          'Failed to initiate purchase: @error',
      AppLocales.payment.iap.restoringPurchases:
          'Restoring purchases... Please wait.',
      AppLocales.payment.iap.restoreFailed:
          'Failed to restore purchases: @error',
      AppLocales.payment.iap.serviceUnavailable:
          'In-app purchases service is not available',
      AppLocales.payment.iap.restorePurchases: 'Restore Purchases',
      AppLocales.payment.iap.payWithAppStore: 'Pay with App Store',
      AppLocales.payment.iap.payWithGooglePlay: 'Pay with Google Play',
      AppLocales.payment.iap.payWithCardOrWeb: 'Pay with Card / Web Checkout',
      AppLocales.payment.iap.manageInAppStore: 'Manage in App Store',
      AppLocales.payment.iap.manageInGooglePlay: 'Manage in Google Play',
      AppLocales.payment.iap.activeSubscriptionExists:
          'Your account already has an active subscription.',
      AppLocales.payment.iap.accountSubscriptionSynced:
          'Your active subscription is synced with your account.',

      // User
      AppLocales.user.profile: 'User Profile',
      AppLocales.user.changeAvatar: 'Change Avatar',
      AppLocales.user.avatarHint:
          'Upload a new profile picture (PNG, JPG, WebP supported)',
      AppLocales.user.selectImage: 'Choose Image',
      AppLocales.user.uploadAvatar: 'Upload Avatar',
      AppLocales.user.takePhoto: 'Take photo',
      AppLocales.user.chooseFromGallery: 'Choose from gallery',
      AppLocales.user.cameraPermissionTitle: 'Camera access required',
      AppLocales.user.cameraPermissionMessage:
          'Taking a profile photo needs camera access. Open Settings to enable it for this app.',
      AppLocales.user.photosPermissionTitle: 'Photo library access required',
      AppLocales.user.photosPermissionMessage:
          'Choosing a profile photo needs photo library access. Open Settings to enable it for this app.',
      AppLocales.user.uploadAvatarFailed: 'Could not upload profile photo',
      AppLocales.user.updateSuccess: 'Profile saved successfully',
      AppLocales.user.updateFailed: 'Could not update profile',
      AppLocales.user.accountInfo: 'Account Information',
      AppLocales.user.roles: 'Roles',
      AppLocales.user.permissions: 'Permissions',
      AppLocales.user.deleteAccount: 'Delete Account',
      AppLocales.user.deleteConfirmTitle: 'Delete Account',
      AppLocales.user.deleteConfirmMessage:
          'Are you sure you want to delete your account? You cannot create a new account with the same email again. If you need assistance or wish to restore your account, contact @email.',
      AppLocales.user.deleteSuccess: 'Account deleted successfully',
      AppLocales.user.deleteFailed: 'Could not delete account',

      // Notification
      AppLocales.notification.title: 'Notifications',
      AppLocales.notification.all: 'All',
      AppLocales.notification.unread: 'Unread',
      AppLocales.notification.read: 'Read',
      AppLocales.notification.markAllAsRead: 'Mark all as read',
      AppLocales.notification.markAsRead: 'Mark as read',
      AppLocales.notification.empty: 'No notifications yet',
      AppLocales.notification.loadMore: 'Load more',
      AppLocales.notification.deleted: 'Notification deleted',
      AppLocales.notification.deleteTitle: 'Delete Notification?',
      AppLocales.notification.deleteConfirm:
          'Are you sure you want to delete this notification? This action cannot be undone.',
      AppLocales.notification.failedToLoad: 'Failed to load notifications',
      AppLocales.notification.webOnlyTitle: 'Available on $appName Web',
      AppLocales.notification.webOnlyMessage:
          'This change is managed in the $appName Web admin portal. View it there for full details.',
      AppLocales.notification.webOnlyConfirm: 'Understood',
      AppLocales.notification.externalTitle: 'Open external website?',
      AppLocales.notification.externalMessage:
          'This link will leave $appName and open in your browser.',
      AppLocales.notification.externalConfirm: 'Open website',
      AppLocales.notification.openLink: 'Open Link',
      AppLocales.notification.readMore: 'Read more',

      // Update
      AppLocales.update.title: 'Update App?',
      AppLocales.update.message: 'A new version of the app is available.',
      AppLocales.update.prompt: 'Would you like to update it now?',
      AppLocales.update.update: 'UPDATE NOW',
      AppLocales.update.later: 'LATER',

      // Media
      AppLocales.media.playlistTitle: 'Playlist',
      AppLocales.media.playlistSubtitle: 'Audio, video, images & files',
      AppLocales.media.playlistEmpty: 'No media yet',
      AppLocales.media.playAll: 'Play All',
      AppLocales.media.downloadAll: 'Download all',
      AppLocales.media.downloadAllStarted: 'Started @count download(s)',
      AppLocales.media.downloadAllNone: 'Nothing new to download',
      AppLocales.media.typeAudio: 'Audio',
      AppLocales.media.typeVideo: 'Video',
      AppLocales.media.typeImage: 'Image',
      AppLocales.media.typeAttachment: 'Attachment',
      AppLocales.media.noPlayableMedia: 'No audio or video to play',
      AppLocales.media.openUnsupported: 'This file type cannot be opened here',
      AppLocales.media.openFailed: 'Unable to open this file',
      AppLocales.media.openNoViewer:
          'No app on this device can open this file type',
      AppLocales.media.download: 'Download',
      AppLocales.media.downloading: 'Downloading…',
      AppLocales.media.downloadProgress: 'Downloading… @percent%',
      AppLocales.media.downloadQueued: 'Queued',
      AppLocales.media.downloadPaused: 'Paused · @percent%',
      AppLocales.media.pauseDownload: 'Pause download',
      AppLocales.media.resumeDownload: 'Resume download',
      AppLocales.media.processing: 'Processing…',
      AppLocales.media.downloaded: 'Downloaded',
      AppLocales.media.downloadFailed: 'Download failed',
      AppLocales.media.removeDownload: 'Remove download',
      AppLocales.media.removeDownloadTitle: 'Remove download?',
      AppLocales.media.removeDownloadConfirm:
          'This removes the offline copy from this device. You can download it again later.',
      AppLocales.media.cancelDownload: 'Cancel download',
      AppLocales.media.cancelDownloadTitle: 'Cancel download?',
      AppLocales.media.cancelDownloadConfirm:
          'Progress for this download will be discarded.',
      AppLocales.media.downloadTooMany: 'Too many downloads in progress',
      AppLocales.media.downloadComplete: 'Download complete',
      AppLocales.media.downloadCompleteNamed: '@title downloaded',
      AppLocales.media.notificationChannelName: 'Media downloads',
      AppLocales.media.notificationChannelDescription:
          'Offline media download status',
      AppLocales.media.offlineEmptyTitle: 'No downloaded videos',
      AppLocales.media.offlineEmptyMessage:
          'No downloaded videos to view in offline mode. Connect to the internet to stream or download videos to enjoy offline.',
      AppLocales.media.removeDownloadStorageConfirm:
          'Remove "@title" from downloaded videos? This will free up @size of device storage.',
      AppLocales.media.removeDownloadWithSize: 'Remove (@size)',
      AppLocales.media.freedStorage: 'Removed "@title" and freed @size.',
      AppLocales.media.downloadWithSize: 'Download (@size)',
      AppLocales.media.downloadedWithSize: 'Downloaded · @size',

      // Audio
      AppLocales.audio.title: 'Audio Playlist',
      AppLocales.audio.playAll: 'Play All',
      AppLocales.audio.nowPlaying: 'Now Playing',
      AppLocales.audio.play: 'Play',
      AppLocales.audio.pause: 'Pause',
      AppLocales.audio.next: 'Next',
      AppLocales.audio.previous: 'Previous',
      AppLocales.audio.playlistSubtitle: 'Sample Mix',
      AppLocales.audio.playbackFailed: 'Could not play this track. Try again.',
      AppLocales.audio.close: 'Close',
      AppLocales.audio.empty: 'No audio tracks yet',
      AppLocales.audio.lyrics: 'Lyrics',
      AppLocales.audio.lyricsLoading: 'Loading lyrics…',
      AppLocales.audio.lyricsUnavailable:
          'Lyrics aren\'t available for this track',
      AppLocales.audio.lyricsLoadFailed: 'Could not load lyrics. Try again.',
      AppLocales.audio.lyricsTrack: 'Lyrics track',
      AppLocales.video.title: 'Video Playlist',
      AppLocales.video.playAll: 'Play All',
      AppLocales.video.nowPlaying: 'Now Playing',
      AppLocales.video.play: 'Play',
      AppLocales.video.pause: 'Pause',
      AppLocales.video.next: 'Next',
      AppLocales.video.previous: 'Previous',
      AppLocales.video.playlistSubtitle: 'Stream videos',
      AppLocales.video.playbackFailed: 'Could not play this video. Try again.',
      AppLocales.video.close: 'Close',
      AppLocales.video.empty: 'No videos yet',
      AppLocales.video.settings: 'Settings',
      AppLocales.video.playbackSpeed: 'Playback speed',
      AppLocales.video.speedNormal: 'Normal',
      AppLocales.video.volume: 'Volume',
      AppLocales.video.subtitles: 'Subtitles',
      AppLocales.video.subtitlesOff: 'Off',
      AppLocales.video.subtitlesUnavailable:
          'No subtitle tracks are available for this video',
      AppLocales.video.captions: 'Captions',
    },
    'my_MM': {
      // Common
      AppLocales.common.home: 'ပင်မ',
      AppLocales.common.welcomeHome: '$appName မှ ကြိုဆိုပါတယ်!',
      AppLocales.common.loading: 'လုပ်ဆောင်နေဆဲ...',
      AppLocales.common.signOut: 'ထွက်မည်',
      AppLocales.common.goBack: 'နောက်သို့',
      AppLocales.common.submit: 'တင်မည်',
      AppLocales.common.save: 'သိမ်းမည်',
      AppLocales.common.cancel: 'ပယ်ဖျက်',
      AppLocales.common.delete: 'ဖျက်မည်',
      AppLocales.common.confirm: 'အတည်ပြု',
      AppLocales.common.error: 'အမှား',
      AppLocales.common.success: 'အောင်မြင်သည်',
      AppLocales.common.warning: 'သတိပေးချက်',
      AppLocales.common.info: 'အချက်အလက်',
      AppLocales.common.exit: 'ထွက်မည်',
      AppLocales.common.exitTitle: 'အက်ပ်မှ ထွက်မည်',
      AppLocales.common.exitConfirm: 'ထွက်ရန် သေချာပါသလား?',
      AppLocales.common.connectionLost: 'အော့ဖ်လိုင်း မုဒ်',
      AppLocales.common.connectionRestored:
          'အင်တာနက်လိုင်း ပြန်လည်ကောင်းမွန်သွားပါပြီ',
      AppLocales.common.noInternet: 'အင်တာနက်လိုင်း မရှိပါ',
      AppLocales.common.offlineFeatureAlert:
          'အင်တာနက် မရှိပါ။ အင်တာနက်လိုင်း သို့မဟုတ် VPN ကို စစ်ဆေးပြီး ထပ်စမ်းပါ။',
      AppLocales.common.connectionInterrupted:
          'ဆာဗာနှင့် ချိတ်ဆက်မရပါ။ အင်တာနက်လိုင်း သို့မဟုတ် VPN ကို စစ်ဆေးပြီး ထပ်စမ်းပါ။',
      AppLocales.common.vpnHint:
          'ချိတ်ဆက်မရပါက အင်တာနက်လိုင်းပေါ်မူတည်၍ VPN ဖွင့် သို့မဟုတ် ပိတ်ကြည့်ပါ။',
      AppLocales.common.today: 'ယနေ့',
      AppLocales.common.yesterday: 'မနေ့က',
      AppLocales.common.tomorrow: 'မနက်ဖြန်',
      AppLocales.common.inDays: '@count ရက်အတွင်း',
      AppLocales.common.imageLoadFailed: 'ပုံကို ဖွင့်၍မရပါ',
      AppLocales.common.tapToRetry: 'ထပ်မံကြိုးစားရန်',

      // Auth Shared
      AppLocales.auth.shared.emailLabel: 'အီးမေးလ်',
      AppLocales.auth.shared.emailHint: 'your@email.com',
      AppLocales.auth.shared.continueButton: 'ဆက်လုပ်မည်',
      AppLocales.auth.shared.useDifferentEmail: 'အခြားအီးမေးလ် သုံးမည်',
      AppLocales.auth.shared.passcodeLength:
          'စကားဝှက်သည် ဂဏန်း ၆ လုံး ဖြစ်ရမည်',
      AppLocales.auth.shared.sessionExpired:
          'အသုံးပြုချိန် ကုန်ဆုံးသွားပါပြီ။ ပြန်ဝင်ပါ။',
      AppLocales.auth.shared.sessionReplaced:
          'ဤစက်ပေါ်တွင် အသစ်ဝင်ရောက်မှုကြောင့် session အစားထိုးခံရပါသည်။',

      // Auth Initial
      AppLocales.auth.initial.title: '✨ $appName မှ ကြိုဆိုပါသည် ✨',
      AppLocales.auth.initial.subtitle: 'အိပ်မက်များကို အကောင်အထည်ဖော်လိုက်ပါ',
      AppLocales.auth.initial.continueWithGoogle: 'Google ဖြင့် ဆက်ရန်',
      AppLocales.auth.initial.or: 'သို့မဟုတ်',
      AppLocales.auth.initial.emailHelper:
          'အကောင့်ဝင်ရန် သို့မဟုတ် အသစ်ဖွင့်ရန် အီးမေးလ် ထည့်ပါ',
      AppLocales.auth.initial.invalidEmail:
          'မှန်ကန်သော အီးမေးလ် ထည့်ပါ (ဥပမာ example@domain.com)',
      AppLocales.auth.initial.checking: 'စစ်ဆေးနေဆဲ...',
      AppLocales.auth.initial.googleFailure: 'Google ဖြင့် အတည်ပြု၍ မရပါ!',
      AppLocales.auth.initial.googleTooManyAttempts:
          'အကြိမ်များလွန်းပါသည်။ @seconds စက္ကန့် စောင့်ပြီး ထပ်စမ်းပါ။',
      AppLocales.auth.initial.connectionFailed:
          'ချိတ်ဆက်မရပါ။ အင်တာနက်လိုင်း သို့မဟုတ် VPN ကို စစ်ဆေးပြီး ထပ်စမ်းပါ။',
      AppLocales.auth.initial.goBack: 'နောက်သို့',

      // Auth SignIn Passcode
      AppLocales.auth.signInPasscode.title: 'လော့ဂ်အင်',
      AppLocales.auth.signInPasscode.heading: 'စကားဝှက် ထည့်ပါ',
      AppLocales.auth.signInPasscode.subtitle:
          '@email အတွက် ဂဏန်း ၆ လုံး စကားဝှက် ထည့်ပါ',
      AppLocales.auth.signInPasscode.passcodeLabel: 'စကားဝှက်',
      AppLocales.auth.signInPasscode.signingIn: 'ဝင်နေဆဲ...',
      AppLocales.auth.signInPasscode.forgotPasscodeLink:
          'စကားဝှက် မေ့နေပါသလား?',
      AppLocales.auth.signInPasscode.passcode6Digits:
          'ဂဏန်း ၆ လုံး စကားဝှက် ထည့်ပါ',
      AppLocales.auth.signInPasscode.attemptsRemaining:
          'ကျန်ကြိုးစားခွင့်: @left/@total',
      AppLocales.auth.signInPasscode.cooldownMessage:
          'စကားဝှက် မှားလွန်းပါသည်။ @seconds စက္ကန့် စောင့်ပါ။',
      AppLocales.auth.signInPasscode.tryAgainIn:
          '@seconds⁠s အကြာတွင် ထပ်စမ်းပါ',
      AppLocales.auth.signInPasscode.signInFailed:
          'လော့ဂ်အင် မအောင်မြင်ပါ။ ထပ်စမ်းပါ။',

      // Auth SignUp Passcode Create
      AppLocales.auth.signUpPasscodeCreate.title: 'အကောင့်ဖွင့်မည်',
      AppLocales.auth.signUpPasscodeCreate.heading: 'စကားဝှက် သတ်မှတ်ပါ',
      AppLocales.auth.signUpPasscodeCreate.subtitle:
          'လော့ဂ်အင်ဝင်ရန် ဤဂဏန်း ၆ လုံး စကားဝှက်ကို သုံးပါမည်',
      AppLocales.auth.signUpPasscodeCreate.googleHeading: 'နောက်ဆုံးအဆင့်',
      AppLocales.auth.signUpPasscodeCreate.googleSubtitle:
          'Google အကောင့်ဖွင့်ရန် စကားဝှက် သတ်မှတ်အတည်ပြုပါ',
      AppLocales.auth.signUpPasscodeCreate.instruction:
          'အကောင့်သို့ အမြန်ဝင်ရန် ဤကုဒ်ကို သုံးပါမည်။',

      // Auth SignUp Passcode Confirm
      AppLocales.auth.signUpPasscodeConfirm.title: 'စကားဝှက် အတည်ပြုပါ',
      AppLocales.auth.signUpPasscodeConfirm.heading: 'စကားဝှက် အတည်ပြုပါ',
      AppLocales.auth.signUpPasscodeConfirm.subtitle: 'စကားဝှက်ကို အတည်ပြုပါ။',
      AppLocales.auth.signUpPasscodeConfirm.confirm: 'အတည်ပြု',
      AppLocales.auth.signUpPasscodeConfirm.changePasscode:
          'စကားဝှက် ပြောင်းမည်',
      AppLocales.auth.signUpPasscodeConfirm.passcodesMismatch:
          'စကားဝှက်များ မကိုက်ညီပါ',
      AppLocales.auth.signUpPasscodeConfirm.sendingCode: 'ကုဒ် ပို့နေဆဲ...',

      // Auth SignUp Info
      AppLocales.auth.signUpInfo.title: 'ပရိုဖိုင် ဖြည့်ပါ',
      AppLocales.auth.signUpInfo.heading: 'သင့်အကြောင်း ပြောပြပါ',
      AppLocales.auth.signUpInfo.fullNameLabel: 'အမည်',
      AppLocales.auth.signUpInfo.fullNameHint: 'မောင်မောင်',
      AppLocales.auth.signUpInfo.usernameLabel: 'အသုံးပြုသူအမည်',
      AppLocales.auth.signUpInfo.usernameHint: 'maung_maung',
      AppLocales.auth.signUpInfo.createAccountButton: 'အကောင့်ဖွင့်မည်',
      AppLocales.auth.signUpInfo.creatingAccount: 'အကောင့် ဖွင့်နေဆဲ...',
      AppLocales.auth.signUpInfo.enterFullName: 'အမည် ထည့်ပါ',
      AppLocales.auth.signUpInfo.fullNameMaxLength:
          'နာမည် အများဆုံး အလုံး ၅၀ သာ ဖြစ်ရပါမည်',
      AppLocales.auth.signUpInfo.fullNameForbiddenChars:
          'နာမည်တွင် ခွင့်မပြုသော စာလုံးများ (<, >, :, ;, ?) မပါဝင်ရပါ',
      AppLocales.auth.signUpInfo.usernameMinLength:
          'Username အနည်းဆုံး ၃ လုံး ရှိရမည်',
      AppLocales.auth.signUpInfo.usernameMaxLength:
          'Username အများဆုံး အလုံး ၃၀ သာ ဖြစ်ရမည်',
      AppLocales.auth.signUpInfo.usernameCharset:
          'Username တွင် စာလုံး၊ ဂဏန်းနှင့် _ သာ ရပါမည်',
      AppLocales.auth.signUpInfo.registrationFailed: 'အကောင့်ဖွင့်၍ မရပါ',

      // Auth Confirm Email
      AppLocales.auth.confirmEmail.title: 'အီးမေးလ် အတည်ပြုပါ',
      AppLocales.auth.confirmEmail.heading: 'အီးမေးလ်ကို အတည်ပြုပါ',
      AppLocales.auth.confirmEmail.subtitle:
          '@email သို့ ဂဏန်း ၆ လုံး ကုဒ် ပို့ထားပါသည်',
      AppLocales.auth.confirmEmail.confirmCodeButton: 'ကုဒ် အတည်ပြုမည်',
      AppLocales.auth.confirmEmail.verifying: 'အတည်ပြုနေဆဲ...',
      AppLocales.auth.confirmEmail.resendCode: 'ကုဒ် ပြန်ပို့မည်',
      AppLocales.auth.confirmEmail.resendCodeIn:
          '@seconds⁠s အတွင်း ပြန်ပို့နိုင်သည်',
      AppLocales.auth.confirmEmail.enter6DigitCode: 'ဂဏန်း ၆ လုံး ကုဒ် ထည့်ပါ',
      AppLocales.auth.confirmEmail.verificationFailed:
          'အတည်ပြုမှု မအောင်မြင်ပါ',
      AppLocales.auth.confirmEmail.sendCodeFailed: 'အတည်ပြုကုဒ် ပို့၍မရပါ',

      // Auth Forgot Passcode
      AppLocales.auth.forgotPasscode.title: 'စကားဝှက် မေ့နေပါသလား',
      AppLocales.auth.forgotPasscode.subtitle:
          'အီးမေးလ်ထည့်ပါ။ စကားဝှက် လင့်ခ် ပို့ပေးပါမည်။',
      AppLocales.auth.forgotPasscode.sendResetLink: 'လင့်ခ် ပို့မည်',
      AppLocales.auth.forgotPasscode.sending: 'ပို့နေဆဲ...',
      AppLocales.auth.forgotPasscode.backToSignIn: 'လော့ဂ်အင်သို့ ပြန်သွားမည်',
      AppLocales.auth.forgotPasscode.resetFailed: 'လမ်းညွှန်ချက် ပို့၍မရပါ',

      // Settings
      AppLocales.setting.settings: 'ဆက်တင်များ',
      AppLocales.setting.theme: 'အပြင်အဆင်',
      AppLocales.setting.language: 'ဘာသာစကား',
      AppLocales.setting.account: 'အကောင့်',
      AppLocales.setting.logoutConfirmation: 'ထွက်ရန် သေချာပါသလား?',
      AppLocales.setting.appInfo: 'အက်ပ် အချက်အလက်',
      AppLocales.setting.confirmDelete: 'ဖျက်မည်',
      AppLocales.setting.confirmClear: 'ရှင်းမည်',
      AppLocales.setting.clearHistoryTitle: 'မှတ်တမ်းရှင်းမည်',
      AppLocales.setting.clearHistoryConfirmMsg:
          'ဤစကားဝိုင်းရှိ မက်ဆေ့ဂျ်များ အားလုံး အပြီးဖျက်ပါမည်။',
      AppLocales.setting.deleteRoomTitle: 'အခန်းဖျက်မည်',
      AppLocales.setting.deleteRoomConfirmMsg:
          'ဤအခန်းနှင့် မက်ဆေ့ဂျ်များ အားလုံး အပြီးဖျက်ပါမည်။',
      AppLocales.setting.cancelSubTitle: 'စာရင်းသွင်းမှု ပယ်ဖျက်မည်',
      AppLocales.setting.cancelSubConfirmMsg:
          'ကာလကုန်သည်အထိ စာရင်းသွင်းမှု ဆက်လက်သုံးနိုင်ပါမည်။',

      // AI
      AppLocales.ai.title: 'AI လက်ထောက်',
      AppLocales.ai.rooms: 'စကားပြောခန်းများ',
      AppLocales.ai.newChat: 'စကားဝိုင်းသစ်',
      AppLocales.ai.defaultGreeting:
          'မင်္ဂလာပါ! ကျွန်တော်သည် AI လက်ထောက် ဖြစ်ပါသည်။ ဘာများ ကူညီပေးရမလဲ?',
      AppLocales.ai.messagesCount: 'မက်ဆေ့ဂျ် @count စောင်',
      AppLocales.ai.listen: 'နားထောင်မည်',
      AppLocales.ai.thinking: 'AI စဉ်းစားနေသည်',
      AppLocales.ai.cancelListening: 'နားထောင်ခြင်း ရပ်မည်',
      AppLocales.ai.typeMessage: 'မက်ဆေ့ဂျ် ရေးပါ...',
      AppLocales.ai.send: 'ပို့မည်',
      AppLocales.ai.processing: 'AI စဉ်းစားနေဆဲ...',
      AppLocales.ai.clearHistory: 'မှတ်တမ်းရှင်းမည်',
      AppLocales.ai.micPermissionTitle: 'မိုက်ခရိုဖုန်း ခွင့်ပြုချက် လိုအပ်သည်',
      AppLocales.ai.micPermissionMessage:
          'အသံဖြင့် ရိုက်ထည့်ရန် မိုက်ခရိုဖုန်း ခွင့်ပြုချက် လိုအပ်ပါသည်။ Settings မှ ဖွင့်ပေးပါ။',
      AppLocales.ai.openSettings: 'Settings ဖွင့်မည်',
      AppLocales.ai.aiSendMessageFailed: 'မက်ဆေ့ဂျ် ပို့၍မရပါ',
      AppLocales.ai.aiResponseFailed: 'AI အဖြေ မရပါ',
      AppLocales.ai.aiHistoryCleared: 'မှတ်တမ်း ရှင်းပြီးပါပြီ',
      AppLocales.ai.aiClearHistoryFailed: 'မှတ်တမ်း ရှင်း၍မရပါ',
      AppLocales.ai.aiStartRecordingFailed: 'အသံဖမ်း၍ မရပါ',
      AppLocales.ai.aiTranscriptionFailed: 'အသံကို စာသားပြောင်း၍ မရပါ',
      AppLocales.ai.aiTtsFailed: 'အသံဖွင့်၍ မရပါ',
      AppLocales.ai.aiTtsEmpty: 'ဖွင့်ရန် စာသားမရှိပါ',
      AppLocales.ai.attachFile: 'ဖိုင်တွဲမည်',
      AppLocales.ai.takePhoto: 'ဓာတ်ပုံရိုက်မည်',
      AppLocales.ai.photoLibrary: 'ဓာတ်ပုံစာကြည့်တိုက်',
      AppLocales.ai.browseFiles: 'ဖိုင်များ ရွေးမည်',
      AppLocales.ai.browseFilesHint: 'PDF, Office ဖိုင်, စာသား, ပုံ, အသံ',
      AppLocales.ai.uploading: 'တင်နေသည်...',
      AppLocales.ai.copy: 'ကူးယူမည်',
      AppLocales.ai.retry: 'ထပ်စမ်းမည်',
      AppLocales.ai.stop: 'ရပ်မည်',
      AppLocales.ai.stopped: 'ရပ်ထားသည်',
      AppLocales.ai.rename: 'အမည်ပြောင်းမည်',
      AppLocales.ai.renameChat: 'စကားဝိုင်း အမည်ပြောင်းမည်',
      AppLocales.ai.chatTitle: 'စကားဝိုင်း အမည်',
      AppLocales.ai.searchChats: 'စကားဝိုင်းများ ရှာမည်...',
      AppLocales.ai.startNewChatHint: 'စကားဝိုင်းသစ် စပါ သို့မဟုတ် / ရိုက်ပါ...',
      AppLocales.ai.thinkingShort: 'စဉ်းစားနေသည်...',

      // Feedback
      AppLocales.feedback.title: 'အကြံပြုချက်',
      AppLocales.feedback.description:
          '$appName ပိုမိုကောင်းမွန်စေရန် သင့်အကြံပြုချက်ကို ကြိုဆိုပါသည်။',
      AppLocales.feedback.rateExperience: 'အဆင့်သတ်မှတ်ပါ (၁ - ၁၀)',
      AppLocales.feedback.tellUsMore: 'သင့်အကြံပြုချက် ရေးပါ',
      AppLocales.feedback.placeholder:
          'ချို့ယွင်းချက်၊ အကြံပြုချက် သို့မဟုတ် စိတ်ကူးသစ်များ ရေးသားနိုင်ပါသည်။',
      AppLocales.feedback.submit: 'အကြံပြုချက် ပို့မည်',
      AppLocales.feedback.submitting: 'ပို့နေဆဲ...',
      AppLocales.feedback.successMessage: 'အကြံပြုချက်အတွက် ကျေးဇူးတင်ပါသည်!',

      // Payment
      AppLocales.payment.title: 'ငွေပေးချေမှုနှင့် စာရင်းသွင်းမှု',
      AppLocales.payment.subscriptions: 'စာရင်းသွင်းမှုများ',
      AppLocales.payment.purchases: 'ဝယ်ယူမှုမှတ်တမ်း',
      AppLocales.payment.upgradePlan: 'အဆင့်မြှင့်မည်',
      AppLocales.payment.active: 'အသုံးပြုဆဲ',
      AppLocales.payment.canceled: 'ပယ်ဖျက်ပြီး',
      AppLocales.payment.cancelSubscription: 'စာရင်းသွင်းမှု ပယ်ဖျက်မည်',
      AppLocales.payment.resumeSubscription: 'စာရင်းသွင်းမှု ပြန်စမည်',
      AppLocales.payment.subscribeNow: 'ယခု စာရင်းသွင်းမည်',
      AppLocales.payment.successTitle: 'ငွေပေးချေမှု အောင်မြင်သည်!',
      AppLocales.payment.successDesc:
          'ငွေပေးချေမှု ပြီးမြောက်ပြီး ဝန်ဆောင်မှု စတင်သုံးနိုင်ပါပြီ။',
      AppLocales.payment.cancelTitle: 'ငွေပေးချေမှု ပယ်ဖျက်ပြီး',
      AppLocales.payment.cancelDesc:
          'ငွေပေးချေမှု ပယ်ဖျက်လိုက်ပြီး မည်သည့်ငွေမှ မဖြတ်တောက်ပါ။',
      AppLocales.payment.promoCode: 'ပရိုမိုကုဒ်',
      AppLocales.payment.promoCodeHint: 'ဥပမာ - SAVE20',
      AppLocales.payment.apply: 'အသုံးပြုမည်',
      AppLocales.payment.remove: 'ဖယ်ရှားမည်',
      AppLocales.payment.couponApplied: 'ကူပွန် ထည့်သွင်းပြီးပါပြီ',
      AppLocales.payment.discount: 'လျှော့စျေး',
      AppLocales.payment.totalDue: 'ကျသင့်ငွေ',
      AppLocales.payment.claimFreeAccess: 'အခမဲ့ ရယူမည်',
      AppLocales.payment.proceedToCheckout: 'ငွေပေးချေမှုသို့ ဆက်သွားမည်',
      AppLocales.payment.free: 'အခမဲ့',
      AppLocales.payment.orderSummary: 'အော်ဒါ အကျဉ်းချုပ်',
      AppLocales.payment.discountApplied:
          '@discount လျှော့စျေး ထည့်သွင်းပြီးပါပြီ',
      AppLocales.payment.accessGranted:
          'အသုံးပြုခွင့် အောင်မြင်စွာ ပေးအပ်ပြီးပါပြီ!',
      AppLocales.payment.checkout: 'ငွေပေးချေမှု',
      AppLocales.payment.invalidCheckout:
          'ငွေပေးချေမှု တုံ့ပြန်ချက် မမှန်ကန်ပါ',
      AppLocales.payment.checkoutFailed: 'ငွေပေးချေမှု မအောင်မြင်ပါ: @error',
      AppLocales.payment.retryCheckout: 'ထပ်မံကြိုးစားမည်',
      AppLocales.payment.openInBrowser: 'ဘရောက်ဇာတွင် ဖွင့်မည်',
      AppLocales.payment.cancelFailed: 'စာရင်းသွင်းမှု ပယ်ဖျက်ရန် မအောင်မြင်ပါ',
      AppLocales.payment.resumeFailed: 'စာရင်းသွင်းမှု ပြန်စရန် မအောင်မြင်ပါ',
      AppLocales.payment.couponValidationFailed:
          'ကူပွန် စစ်ဆေးရန် မအောင်မြင်ပါ: @error',
      AppLocales.payment.manageAppStoreRenewal:
          'သက်တမ်းတိုးခြင်းကို App Store ဆက်တင်များတွင် စီမံပါ။',
      AppLocales.payment.manageGooglePlayRenewal:
          'သက်တမ်းတိုးခြင်းကို Google Play ဆက်တင်များတွင် စီမံပါ။',
      AppLocales.payment.activePlanTitle: 'လက်ရှိအစီအစဉ်',
      AppLocales.payment.subscribedViaWeb: 'ဝဘ်မှ စာရင်းသွင်းထားသည်',
      AppLocales.payment.includedInActivePlan:
          'သင့်လက်ရှိအစီအစဉ်တွင် ပါဝင်ပြီးဖြစ်သည်',
      AppLocales.payment.unlocked: 'ဖွင့်ထားပြီး',
      AppLocales.payment.expiring: 'သက်တမ်းကုန်တော့မည်',
      AppLocales.payment.renewsOn: '@date တွင် သက်တမ်းတိုးမည်',
      AppLocales.payment.accessUntil: '@date အထိ ဆက်လက်အသုံးပြုနိုင်ပါသည်',
      AppLocales.payment.endOfPeriod: 'ကာလအကုန်',
      AppLocales.payment.cancelAutoRenewal:
          'အလိုအလျောက် သက်တမ်းတိုး ပယ်ဖျက်မည်',
      AppLocales.payment.buyNow: 'ယခု ဝယ်ယူမည်',

      // Payment - IAP
      AppLocales.payment.iap.failed: 'အက်ပ်တွင်း ဝယ်ယူမှု မအောင်မြင်ပါ',
      AppLocales.payment.iap.verifySuccess:
          'ဝယ်ယူမှု အတည်ပြုခြင်း အောင်မြင်ပါသည်!',
      AppLocales.payment.iap.verifyFailed:
          'ဆာဗာဖြင့် ဝယ်ယူမှု အတည်ပြုရန် မအောင်မြင်ပါ',
      AppLocales.payment.iap.disabled:
          'အက်ပ်တွင်း ဝယ်ယူမှုများကို လက်ရှိတွင် ပိတ်ထားပါသည်',
      AppLocales.payment.iap.storeUnavailable:
          'ဤစက်တွင် App Store / Google Play အသုံးပြု၍ မရပါ',
      AppLocales.payment.iap.productNotFound:
          'ထုတ်ကုန် "@id" အား စတိုးတွင် ရှာမတွေ့ပါ',
      AppLocales.payment.iap.initiateFailed:
          'ဝယ်ယူမှု စတင်ရန် မအောင်မြင်ပါ: @error',
      AppLocales.payment.iap.restoringPurchases:
          'ယခင် ဝယ်ယူမှုများကို ပြန်လည်ရယူနေပါသည်... ကျေးဇူးပြု၍ စောင့်ပါ',
      AppLocales.payment.iap.restoreFailed:
          'ဝယ်ယူမှုများ ပြန်လည်ရယူရန် မအောင်မြင်ပါ: @error',
      AppLocales.payment.iap.serviceUnavailable:
          'အက်ပ်တွင်း ဝယ်ယူမှု ဝန်ဆောင်မှုကို အသုံးပြု၍ မရပါ',
      AppLocales.payment.iap.restorePurchases:
          'ဝယ်ယူမှုများ ပြန်လည်ရယူမည်',
      AppLocales.payment.iap.payWithAppStore: 'App Store ဖြင့် ငွေပေးချေမည်',
      AppLocales.payment.iap.payWithGooglePlay:
          'Google Play ဖြင့် ငွေပေးချေမည်',
      AppLocales.payment.iap.payWithCardOrWeb:
          'ကတ် သို့မဟုတ် ဝဘ်ဖြင့် ငွေပေးချေမည်',
      AppLocales.payment.iap.manageInAppStore: 'App Store တွင် စီမံမည်',
      AppLocales.payment.iap.manageInGooglePlay: 'Google Play တွင် စီမံမည်',
      AppLocales.payment.iap.activeSubscriptionExists:
          'သင့်အကောင့်တွင် အသုံးပြုဆဲ စာရင်းသွင်းမှု ရှိပြီးသားဖြစ်ပါသည်။',
      AppLocales.payment.iap.accountSubscriptionSynced:
          'သင့်အသုံးပြုဆဲ စာရင်းသွင်းမှုကို အကောင့်နှင့် ချိတ်ဆက်ပြီးပါပြီ။',

      // User
      AppLocales.user.profile: 'ပရိုဖိုင်',
      AppLocales.user.changeAvatar: 'ပုံပြောင်းမည်',
      AppLocales.user.avatarHint: 'ပရိုဖိုင်ပုံ အသစ်တင်ပါ (PNG, JPG, WebP)',
      AppLocales.user.selectImage: 'ပုံရွေးပါ',
      AppLocales.user.uploadAvatar: 'ပုံတင်မည်',
      AppLocales.user.takePhoto: 'ကင်မရာ',
      AppLocales.user.chooseFromGallery: 'ပြခန်းမှ ရွေးရန်',
      AppLocales.user.cameraPermissionTitle: 'ကင်မရာ ခွင့်ပြုချက် လိုအပ်သည်',
      AppLocales.user.cameraPermissionMessage:
          'ပရိုဖိုင်ပုံ ရိုက်ရန် ကင်မရာ ခွင့်ပြုချက် လိုအပ်သည်။ Settings တွင် ဤအက်ပ်အတွက် ဖွင့်ပါ။',
      AppLocales.user.photosPermissionTitle:
          'ဓာတ်ပုံပြခန်း ခွင့်ပြုချက် လိုအပ်သည်',
      AppLocales.user.photosPermissionMessage:
          'ပရိုဖိုင်ပုံ ရွေးရန် ဓာတ်ပုံပြခန်း ခွင့်ပြုချက် လိုအပ်သည်။ Settings တွင် ဤအက်ပ်အတွက် ဖွင့်ပါ။',
      AppLocales.user.uploadAvatarFailed: 'ပရိုဖိုင်ပုံ တင်၍ မရပါ',
      AppLocales.user.updateSuccess: 'ပရိုဖိုင် သိမ်းပြီးပါပြီ',
      AppLocales.user.updateFailed: 'ပရိုဖိုင် ပြင်၍ မရပါ',
      AppLocales.user.accountInfo: 'အကောင့် အချက်အလက်',
      AppLocales.user.roles: 'ရာထူးများ',
      AppLocales.user.permissions: 'ခွင့်ပြုချက်များ',
      AppLocales.user.deleteAccount: 'အကောင့်ဖျက်မည်',
      AppLocales.user.deleteConfirmTitle: 'အကောင့်ဖျက်ရန် အတည်ပြုပါ',
      AppLocales.user.deleteConfirmMessage:
          'သင့်အကောင့်ကို ဖျက်ရန် သေချာပါသလား? ဤအီးမေးလ်ဖြင့် အကောင့်အသစ် ပြန်လည်ဖွင့်၍ ရတော့မည် မဟုတ်ပါ။ အကူအညီ လိုအပ်ပါက သို့မဟုတ် အကောင့်ပြန်ဖွင့်လိုပါက @email သို့ ဆက်သွယ်ပါ။',
      AppLocales.user.deleteSuccess: 'အကောင့်ကို အောင်မြင်စွာ ဖျက်ပြီးပါပြီ',
      AppLocales.user.deleteFailed: 'အကောင့်ဖျက်ရန် မအောင်မြင်ပါ',

      // Notification
      AppLocales.notification.title: 'အသိပေးချက်များ',
      AppLocales.notification.all: 'အားလုံး',
      AppLocales.notification.unread: 'မဖတ်ရသေးသော',
      AppLocales.notification.read: 'ဖတ်ပြီးသော',
      AppLocales.notification.markAllAsRead: 'အားလုံးဖတ်ပြီးမှတ်သားရန်',
      AppLocales.notification.markAsRead: 'ဖတ်ပြီးမှတ်သားရန်',
      AppLocales.notification.empty: 'အသိပေးချက် မရှိသေးပါ',
      AppLocales.notification.loadMore: 'ထပ်မံကြည့်ရှုရန်',
      AppLocales.notification.deleted: 'အသိပေးချက် ဖျက်ပြီးပါပြီ',
      AppLocales.notification.deleteTitle: 'အသိပေးချက် ဖျက်မလား?',
      AppLocales.notification.deleteConfirm:
          'ဤအသိပေးချက်ကို ဖျက်ရန် သေချာပါသလား? ဤလုပ်ဆောင်ချက်ကို ပြန်ပြင်၍မရပါ။',
      AppLocales.notification.failedToLoad: 'အသိပေးချက်များ ရယူ၍မရပါ',
      AppLocales.notification.webOnlyTitle: '$appName Web တွင် ရနိုင်သည်',
      AppLocales.notification.webOnlyMessage:
          'ဤအပြောင်းအလဲကို $appName Web admin portal တွင် စီမံထားသည်။ အသေးစိတ်ကို ထိုနေရာတွင် ကြည့်ပါ။',
      AppLocales.notification.webOnlyConfirm: 'နားလည်ပါပြီ',
      AppLocales.notification.externalTitle: 'ပြင်ပ ဝဘ်ဆိုက်ကို ဖွင့်မလား?',
      AppLocales.notification.externalMessage:
          'ဤလင့်ခ်သည် $appName မှထွက်ပြီး browser တွင် ဖွင့်ပါမည်။',
      AppLocales.notification.externalConfirm: 'ဝဘ်ဆိုက် ဖွင့်မည်',
      AppLocales.notification.openLink: 'လင့်ခ်ဖွင့်ရန်',
      AppLocales.notification.readMore: 'ပိုမိုဖတ်ရှုရန်',

      // Update
      AppLocales.update.title: 'အက်ပ်ကို အပ်ဒိတ်လုပ်မလား?',
      AppLocales.update.message: 'အက်ပ်ဗားရှင်း အသစ် ရရှိပါသည်။',
      AppLocales.update.prompt: 'ယခု အပ်ဒိတ်လုပ်လိုပါသလား?',
      AppLocales.update.update: 'ယခု အပ်ဒိတ်',
      AppLocales.update.later: 'နောက်မှ',

      // Media
      AppLocales.media.playlistTitle: 'စာရင်း',
      AppLocales.media.playlistSubtitle: 'အသံ၊ ဗီဒီယို၊ ပုံနှင့် ဖိုင်များ',
      AppLocales.media.playlistEmpty: 'မီဒီယာ မရှိသေးပါ',
      AppLocales.media.playAll: 'အားလုံးဖွင့်မည်',
      AppLocales.media.downloadAll: 'မရှိသေးသည်များကို ဒေါင်းလုဒ်',
      AppLocales.media.downloadAllStarted: 'ဒေါင်းလုဒ် @count ခု စတင်ပြီး',
      AppLocales.media.downloadAllNone: 'ဒေါင်းလုဒ်လုပ်ရန် အသစ်မရှိပါ',
      AppLocales.media.typeAudio: 'အသံ',
      AppLocales.media.typeVideo: 'ဗီဒီယို',
      AppLocales.media.typeImage: 'ပုံ',
      AppLocales.media.typeAttachment: 'ပူးတွဲဖိုင်',
      AppLocales.media.noPlayableMedia: 'ဖွင့်ရန် အသံ/ဗီဒီယို မရှိပါ',
      AppLocales.media.openUnsupported:
          'ဤဖိုင်အမျိုးအစားကို ဤနေရာတွင် ဖွင့်မရပါ',
      AppLocales.media.openFailed: 'ဖိုင်ကို ဖွင့်မရပါ',
      AppLocales.media.openNoViewer:
          'ဤဖိုင်အမျိုးအစားကို ဖွင့်မည့် အက်ပ် မရှိပါ',
      AppLocales.media.download: 'ဒေါင်းလုဒ်',
      AppLocales.media.downloading: 'ဒေါင်းလုဒ်လုပ်နေသည်…',
      AppLocales.media.downloadProgress: 'ဒေါင်းလုဒ်လုပ်နေသည်… @percent%',
      AppLocales.media.downloadQueued: 'စောင့်ဆိုင်းနေသည်',
      AppLocales.media.downloadPaused: 'ရပ်ထားသည် · @percent%',
      AppLocales.media.pauseDownload: 'ဒေါင်းလုဒ် ခေတ္တရပ်မည်',
      AppLocales.media.resumeDownload: 'ဒေါင်းလုဒ် ပြန်စမည်',
      AppLocales.media.processing: 'ပြင်ဆင်နေသည်…',
      AppLocales.media.downloaded: 'ဒေါင်းလုဒ်ပြီးပါပြီ',
      AppLocales.media.downloadFailed: 'ဒေါင်းလုဒ်မအောင်မြင်ပါ',
      AppLocales.media.removeDownload: 'ဒေါင်းလုဒ်ဖယ်ရှားမည်',
      AppLocales.media.removeDownloadTitle: 'ဒေါင်းလုဒ်ဖယ်ရှားမည်?',
      AppLocales.media.removeDownloadConfirm:
          'ဤစက်မှ offline မိတ္တူကို ဖယ်ရှားပါမည်။ နောက်မှ ပြန်ဒေါင်းလုဒ်လုပ်နိုင်ပါသည်။',
      AppLocales.media.cancelDownload: 'ဒေါင်းလုဒ်ပယ်ဖျက်မည်',
      AppLocales.media.cancelDownloadTitle: 'ဒေါင်းလုဒ်ပယ်ဖျက်မည်?',
      AppLocales.media.cancelDownloadConfirm:
          'ဤဒေါင်းလုဒ်၏ တိုးတက်မှုကို ပယ်ဖျက်ပါမည်။',
      AppLocales.media.downloadTooMany: 'ဒေါင်းလုဒ်များလွန်းနေသည်',
      AppLocales.media.downloadComplete: 'ဒေါင်းလုဒ်ပြီးပါပြီ',
      AppLocales.media.downloadCompleteNamed: '@title ဒေါင်းလုဒ်ပြီးပါပြီ',
      AppLocales.media.notificationChannelName: 'မီဒီယာ ဒေါင်းလုဒ်များ',
      AppLocales.media.notificationChannelDescription:
          'Offline မီဒီယာ ဒေါင်းလုဒ်အခြေအနေ',
      AppLocales.media.offlineEmptyTitle: 'ဒေါင်းလုဒ်လုပ်ထားသော ဗီဒီယို မရှိပါ',
      AppLocales.media.offlineEmptyMessage:
          'အင်တာနက်မရှိချိန်တွင် ကြည့်ရှုရန် ဒေါင်းလုဒ်လုပ်ထားသော ဗီဒီယို မရှိသေးပါ။ အင်တာနက်ဖွင့်၍ တိုက်ရိုက်ကြည့်ရှုပါ သို့မဟုတ် အော့ဖ်လိုင်းကြည့်ရှုရန် ဒေါင်းလုဒ်လုပ်ပါ။',
      AppLocales.media.removeDownloadStorageConfirm:
          '"@title" ကို ဒေါင်းလုဒ်စာရင်းမှ ဖယ်ရှားမည်လား? စက်တွင်းနေရာ @size လွတ်သွားပါမည်။',
      AppLocales.media.removeDownloadWithSize: 'ဖယ်ရှားမည် (@size)',
      AppLocales.media.freedStorage:
          '"@title" ကို ဖယ်ရှားပြီး @size နေရာလွတ်ရရှိခဲ့သည်။',
      AppLocales.media.downloadWithSize: 'ဒေါင်းလုဒ် (@size)',
      AppLocales.media.downloadedWithSize: 'ဒေါင်းလုဒ်ပြီးပါပြီ · @size',

      // Audio
      AppLocales.audio.title: 'အသံစာရင်း',
      AppLocales.audio.playAll: 'အားလုံးဖွင့်မည်',
      AppLocales.audio.nowPlaying: 'ယခုဖွင့်နေသည်',
      AppLocales.audio.play: 'ဖွင့်မည်',
      AppLocales.audio.pause: 'ရပ်မည်',
      AppLocales.audio.next: 'ရှေ့သို့',
      AppLocales.audio.previous: 'နောက်သို့',
      AppLocales.audio.playlistSubtitle: 'နမူနာ သီချင်းများ',
      AppLocales.audio.playbackFailed: 'ဤသီချင်းကို ဖွင့်၍မရပါ။ ထပ်ကြိုးစားပါ။',
      AppLocales.audio.close: 'ပိတ်မည်',
      AppLocales.audio.empty: 'အသံဖိုင်များ မရှိသေးပါ',
      AppLocales.audio.lyrics: 'သီချင်းစာသား',
      AppLocales.audio.lyricsLoading: 'သီချင်းစာသား ဖွင့်နေသည်…',
      AppLocales.audio.lyricsUnavailable: 'ဤသီချင်းအတွက် သီချင်းစာသား မရှိပါ',
      AppLocales.audio.lyricsLoadFailed:
          'သီချင်းစာသား ဖွင့်၍မရပါ။ ထပ်ကြိုးစားပါ။',
      AppLocales.audio.lyricsTrack: 'သီချင်းစာသား ခေါင်းစဉ်',
      AppLocales.video.title: 'ဗီဒီယိုစာရင်း',
      AppLocales.video.playAll: 'အားလုံးဖွင့်မည်',
      AppLocales.video.nowPlaying: 'ယခုဖွင့်နေသည်',
      AppLocales.video.play: 'ဖွင့်မည်',
      AppLocales.video.pause: 'ရပ်မည်',
      AppLocales.video.next: 'ရှေ့သို့',
      AppLocales.video.previous: 'နောက်သို့',
      AppLocales.video.playlistSubtitle: 'ဗီဒီယိုများ',
      AppLocales.video.playbackFailed:
          'ဤဗီဒီယိုကို ဖွင့်၍မရပါ။ ထပ်စမ်းကြည့်ပါ။',
      AppLocales.video.close: 'ပိတ်မည်',
      AppLocales.video.empty: 'ဗီဒီယိုများ မရှိသေးပါ',
      AppLocales.video.settings: 'ဆက်တင်များ',
      AppLocales.video.playbackSpeed: 'ဖွင့်နှုန်း',
      AppLocales.video.speedNormal: 'ပုံမှန်',
      AppLocales.video.volume: 'အသံအတိုး',
      AppLocales.video.subtitles: 'စာတန်းထိုး',
      AppLocales.video.subtitlesOff: 'ပိတ်မည်',
      AppLocales.video.subtitlesUnavailable: 'ဤဗီဒီယိုအတွက် စာတန်းထိုး မရှိပါ',
      AppLocales.video.captions: 'စာတန်းထိုး',
    },
  };
}
