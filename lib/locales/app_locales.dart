// lib/locales/app_locales.dart

/// Centralized, namespaced translation keys matching rexone-web AppLocales.
/// Use with `'key'.tr` or `'key'.trParams({'email': ...})`.
class AppLocales {
  const AppLocales._();

  static const auth = _AuthLocales();
  static const common = _CommonLocales();
  static const setting = _SettingLocales();
  static const feedback = _FeedbackLocales();
  static const ai = _AiLocales();
  static const payment = _PaymentLocales();
  static const user = _UserLocales();
  static const notification = _NotificationLocales();
  static const update = _UpdateLocales();
  static const audio = _AudioLocales();
  static const video = _VideoLocales();
  static const media = _MediaLocales();
}

class _AuthLocales {
  const _AuthLocales();

  final shared = const _AuthSharedLocales();
  final initial = const _AuthInitialLocales();
  final signInPasscode = const _AuthSignInPasscodeLocales();
  final signUpPasscodeCreate = const _AuthSignUpPasscodeCreateLocales();
  final signUpPasscodeConfirm = const _AuthSignUpPasscodeConfirmLocales();
  final signUpInfo = const _AuthSignUpInfoLocales();
  final confirmEmail = const _AuthConfirmEmailLocales();
  final forgotPasscode = const _AuthForgotPasscodeLocales();
}

class _AuthSharedLocales {
  const _AuthSharedLocales();

  final emailLabel = 'auth.shared.email_label';
  final emailHint = 'auth.shared.email_placeholder';
  final continueButton = 'auth.shared.continue';
  final useDifferentEmail = 'auth.shared.use_different_email';
  final passcodeLength = 'auth.shared.validation.passcode_length';
  final sessionExpired = 'auth.shared.session_expired';
  final sessionReplaced = 'auth.shared.session_replaced';
}

class _AuthInitialLocales {
  const _AuthInitialLocales();

  final title = 'auth.initial.title';
  final subtitle = 'auth.initial.description';
  final continueWithGoogle = 'auth.initial.continue_with_google';
  final or = 'auth.initial.or';
  final emailHelper = 'auth.initial.email_helper';
  final invalidEmail = 'auth.initial.validation.invalid_email';
  final checking = 'auth.initial.actions.checking';
  final googleFailure = 'auth.initial.errors.google_signin_failed';
  final googleTooManyAttempts = 'auth.initial.errors.google_too_many_attempts';
  final connectionFailed = 'auth.initial.errors.connection_failed';
  final goBack = 'auth.initial.actions.go_back';
}

class _AuthSignInPasscodeLocales {
  const _AuthSignInPasscodeLocales();

  final title = 'auth.signin_passcode.title';
  final heading = 'auth.signin_passcode.prompt';
  final subtitle = 'auth.signin_passcode.description';
  final passcodeLabel = 'auth.signin_passcode.field.label';
  final signingIn = 'auth.signin_passcode.actions.signing_in';
  final forgotPasscodeLink = 'auth.signin_passcode.links.forgot_passcode';
  final passcode6Digits = 'auth.signin_passcode.validation.passcode_6_digits';
  final attemptsRemaining = 'auth.signin_passcode.helper.attempts_remaining';
  final cooldownMessage = 'auth.signin_passcode.errors.too_many_attempts';
  final tryAgainIn = 'auth.signin_passcode.actions.try_again_in';
  final signInFailed = 'auth.signin_passcode.errors.signin_failed';
}

class _AuthSignUpPasscodeCreateLocales {
  const _AuthSignUpPasscodeCreateLocales();

  final title = 'auth.signup_passcode_create.title.signup';
  final heading = 'auth.signup_passcode_create.prompt.signup';
  final subtitle = 'auth.signup_passcode_create.description.signup';
  final googleHeading = 'auth.signup_passcode_create.google.heading';
  final googleSubtitle = 'auth.signup_passcode_create.google.subtitle';
  final instruction = 'auth.signup_passcode_create.instruction';
}

class _AuthSignUpPasscodeConfirmLocales {
  const _AuthSignUpPasscodeConfirmLocales();

  final title = 'auth.signup_passcode_confirm.title.signup';
  final heading = 'auth.signup_passcode_confirm.prompt.signup';
  final subtitle = 'auth.signup_passcode_confirm.description.signup';
  final confirm = 'auth.signup_passcode_confirm.actions.confirm';
  final changePasscode = 'auth.signup_passcode_confirm.actions.change_passcode';
  final passcodesMismatch =
      'auth.signup_passcode_confirm.validation.passcodes_mismatch';
  final sendingCode = 'auth.signup_passcode_confirm.actions.sending_code';
}

class _AuthSignUpInfoLocales {
  const _AuthSignUpInfoLocales();

  final title = 'auth.signup_info.title';
  final heading = 'auth.signup_info.prompt';
  final fullNameLabel = 'auth.signup_info.full_name.label';
  final fullNameHint = 'auth.signup_info.full_name.placeholder';
  final usernameLabel = 'auth.signup_info.username.label';
  final usernameHint = 'auth.signup_info.username.placeholder';
  final createAccountButton = 'auth.signup_info.actions.create_account';
  final creatingAccount = 'auth.signup_info.actions.creating_account';
  final enterFullName = 'auth.signup_info.validation.full_name_required';
  final fullNameMaxLength = 'auth.signup_info.validation.full_name_max_length';
  final fullNameForbiddenChars =
      'auth.signup_info.validation.full_name_forbidden';
  final usernameMinLength = 'auth.signup_info.validation.username_length';
  final usernameMaxLength = 'auth.signup_info.validation.username_max_length';
  final usernameCharset = 'auth.signup_info.validation.username_format';
  final registrationFailed = 'auth.signup_info.errors.registration_failed';
}

class _AuthConfirmEmailLocales {
  const _AuthConfirmEmailLocales();

  final title = 'auth.confirm_email.title';
  final heading = 'auth.confirm_email.prompt';
  final subtitle = 'auth.confirm_email.sent_to';
  final confirmCodeButton = 'auth.confirm_email.actions.verify_email';
  final verifying = 'auth.confirm_email.actions.verifying';
  final resendCode = 'auth.confirm_email.actions.resend';
  final resendCodeIn = 'auth.confirm_email.actions.resend_in';
  final enter6DigitCode = 'auth.confirm_email.validation.enter_6_digit_code';
  final verificationFailed = 'auth.confirm_email.errors.verification_failed';
  final sendCodeFailed = 'auth.confirm_email.errors.send_code_failed';
}

class _AuthForgotPasscodeLocales {
  const _AuthForgotPasscodeLocales();

  final title = 'auth.forgot_passcode.title';
  final subtitle = 'auth.forgot_passcode.description';
  final sendResetLink = 'auth.forgot_passcode.actions.send_reset_link';
  final sending = 'auth.forgot_passcode.actions.sending';
  final backToSignIn = 'auth.forgot_passcode.links.back_to_signin';
  final resetFailed = 'auth.forgot_passcode.errors.reset_failed';
}

class _CommonLocales {
  const _CommonLocales();

  final home = 'common.home';
  final welcomeHome = 'common.welcome_home';
  final loading = 'common.loading';
  final signOut = 'common.sign_out';
  final goBack = 'common.go_back';
  final submit = 'common.submit';
  final save = 'common.save';
  final cancel = 'common.cancel';
  final delete = 'common.delete';
  final confirm = 'common.confirm';
  final error = 'common.error';
  final success = 'common.success';
  final warning = 'common.warning';
  final info = 'common.info';
  final exit = 'common.exit';
  final exitTitle = 'common.exit_title';
  final exitConfirm = 'common.exit_confirm';
  final connectionLost = 'common.connection_lost';
  final connectionRestored = 'common.connection_restored';
  final noInternet = 'common.no_internet';
  final offlineFeatureAlert = 'common.offline_feature_alert';
  final connectionInterrupted = 'common.connection_interrupted';
  final vpnHint = 'common.vpn_hint';
  final today = 'common.today';
  final yesterday = 'common.yesterday';
  final tomorrow = 'common.tomorrow';
  final inDays = 'common.in_days';
  final imageLoadFailed = 'common.image_load_failed';
  final tapToRetry = 'common.tap_to_retry';
}

class _SettingLocales {
  const _SettingLocales();

  final settings = 'settings.title';
  final theme = 'settings.theme';
  final language = 'settings.language';
  final account = 'settings.account';
  final logoutConfirmation = 'settings.logout_confirmation';
  final appInfo = 'settings.app_info';
  final confirmDelete = 'settings.confirm_delete';
  final confirmClear = 'settings.confirm_clear';
  final clearHistoryTitle = 'settings.clear_history_title';
  final clearHistoryConfirmMsg = 'settings.clear_history_confirm_msg';
  final deleteRoomTitle = 'settings.delete_room_title';
  final deleteRoomConfirmMsg = 'settings.delete_room_confirm_msg';
  final cancelSubTitle = 'settings.cancel_sub_title';
  final cancelSubConfirmMsg = 'settings.cancel_sub_confirm_msg';
}

class _FeedbackLocales {
  const _FeedbackLocales();

  final title = 'feedback.title';
  final description = 'feedback.description';
  final rateExperience = 'feedback.rate_experience';
  final tellUsMore = 'feedback.tell_us_more';
  final placeholder = 'feedback.placeholder';
  final submit = 'feedback.submit';
  final submitting = 'feedback.submitting';
  final successMessage = 'feedback.success_message';
}

class _AiLocales {
  const _AiLocales();

  final title = 'ai.title';
  final rooms = 'ai.rooms';
  final newChat = 'ai.new_chat';
  final defaultGreeting = 'ai.default_greeting';
  final messagesCount = 'ai.messages_count';
  final listen = 'ai.listen';
  final thinking = 'ai.thinking';
  final cancelListening = 'ai.cancel_listening';
  final typeMessage = 'ai.type_message';
  final send = 'ai.send';
  final processing = 'ai.processing';
  final clearHistory = 'ai.clear_history';

  // Voice / microphone
  final micPermissionTitle = 'ai.mic_permission_title';
  final micPermissionMessage = 'ai.mic_permission_message';
  final openSettings = 'ai.open_settings';

  // AI chat
  final aiSendMessageFailed = 'ai.ai_send_message_failed';
  final aiResponseFailed = 'ai.ai_response_failed';
  final aiHistoryCleared = 'ai.ai_history_cleared';
  final aiClearHistoryFailed = 'ai.ai_clear_history_failed';
  final aiStartRecordingFailed = 'ai.ai_start_recording_failed';
  final aiTranscriptionFailed = 'ai.ai_transcription_failed';
  final aiTtsFailed = 'ai.ai_tts_failed';
  final aiTtsEmpty = 'ai.ai_tts_empty';

  // Composer, rooms, and message actions
  final attachFile = 'ai.attach_file';
  final takePhoto = 'ai.take_photo';
  final photoLibrary = 'ai.photo_library';
  final browseFiles = 'ai.browse_files';
  final browseFilesHint = 'ai.browse_files_hint';
  final uploading = 'ai.uploading';
  final copy = 'ai.copy';
  final retry = 'ai.retry';
  final stop = 'ai.stop';
  final stopped = 'ai.stopped';
  final rename = 'ai.rename';
  final renameChat = 'ai.rename_chat';
  final chatTitle = 'ai.chat_title';
  final searchChats = 'ai.search_chats';
  final startNewChatHint = 'ai.start_new_chat_hint';
  final thinkingShort = 'ai.thinking_short';
}

class _PaymentLocales {
  const _PaymentLocales();

  final title = 'payment.title';
  final subscriptions = 'payment.subscriptions';
  final purchases = 'payment.purchases';
  final upgradePlan = 'payment.upgrade_plan';
  final active = 'payment.active';
  final canceled = 'payment.canceled';
  final cancelSubscription = 'payment.cancel_subscription';
  final resumeSubscription = 'payment.resume_subscription';
  final subscribeNow = 'payment.subscribe_now';
  final successTitle = 'payment.success_title';
  final successDesc = 'payment.success_desc';
  final cancelTitle = 'payment.cancel_title';
  final cancelDesc = 'payment.cancel_desc';
  final promoCode = 'payment.promo_code';
  final promoCodeHint = 'payment.promo_code_hint';
  final apply = 'payment.apply';
  final remove = 'payment.remove';
  final couponApplied = 'payment.coupon_applied';
  final discount = 'payment.discount';
  final totalDue = 'payment.total_due';
  final claimFreeAccess = 'payment.claim_free_access';
  final proceedToCheckout = 'payment.proceed_to_checkout';
  final free = 'payment.free';
  final orderSummary = 'payment.order_summary';
  final discountApplied = 'payment.discount_applied';
  final accessGranted = 'payment.access_granted';
  final checkout = 'payment.checkout';
  final invalidCheckout = 'payment.invalid_checkout';
  final checkoutFailed = 'payment.checkout_failed';
  final retryCheckout = 'payment.retry_checkout';
  final openInBrowser = 'payment.open_in_browser';
  final cancelFailed = 'payment.cancel_failed';
  final resumeFailed = 'payment.resume_failed';
  final couponValidationFailed = 'payment.coupon_validation_failed';
  final manageAppStoreRenewal = 'payment.manage_app_store_renewal';
  final manageGooglePlayRenewal = 'payment.manage_google_play_renewal';
  final activePlanTitle = 'payment.active_plan_title';
  final subscribedViaWeb = 'payment.subscribed_via_web';
  final includedInActivePlan = 'payment.included_in_active_plan';
  final unlocked = 'payment.unlocked';
  final expiring = 'payment.expiring';
  final renewsOn = 'payment.renews_on';
  final accessUntil = 'payment.access_until';
  final endOfPeriod = 'payment.end_of_period';
  final cancelAutoRenewal = 'payment.cancel_auto_renewal';
  final buyNow = 'payment.buy_now';

  final iap = const _PaymentIapLocales();
}

class _PaymentIapLocales {
  const _PaymentIapLocales();

  final failed = 'payment.iap.failed';
  final verifySuccess = 'payment.iap.verify_success';
  final verifyFailed = 'payment.iap.verify_failed';
  final disabled = 'payment.iap.disabled';
  final storeUnavailable = 'payment.iap.store_unavailable';
  final productNotFound = 'payment.iap.product_not_found';
  final initiateFailed = 'payment.iap.initiate_failed';
  final restoringPurchases = 'payment.iap.restoring_purchases';
  final restoreFailed = 'payment.iap.restore_failed';
  final serviceUnavailable = 'payment.iap.service_unavailable';
  final restorePurchases = 'payment.iap.restore_purchases';
  final payWithAppStore = 'payment.iap.pay_with_app_store';
  final payWithGooglePlay = 'payment.iap.pay_with_google_play';
  final payWithCardOrWeb = 'payment.iap.pay_with_card_or_web';
  final manageInAppStore = 'payment.iap.manage_in_app_store';
  final manageInGooglePlay = 'payment.iap.manage_in_google_play';
  final activeSubscriptionExists = 'payment.iap.active_subscription_exists';
  final accountSubscriptionSynced = 'payment.iap.account_subscription_synced';
}

class _UserLocales {
  const _UserLocales();

  final profile = 'user.profile';
  final changeAvatar = 'user.change_avatar';
  final avatarHint = 'user.avatar_hint';
  final selectImage = 'user.select_image';
  final uploadAvatar = 'user.upload_avatar';
  final takePhoto = 'user.take_photo';
  final chooseFromGallery = 'user.choose_from_gallery';
  final cameraPermissionTitle = 'user.camera_permission_title';
  final cameraPermissionMessage = 'user.camera_permission_message';
  final photosPermissionTitle = 'user.photos_permission_title';
  final photosPermissionMessage = 'user.photos_permission_message';
  final uploadAvatarFailed = 'user.upload_avatar_failed';
  final updateSuccess = 'user.update_success';
  final updateFailed = 'user.update_failed';
  final accountInfo = 'user.account_info';
  final roles = 'user.roles';
  final permissions = 'user.permissions';
  final deleteAccount = 'user.delete_account';
  final deleteConfirmTitle = 'user.delete_confirm_title';
  final deleteConfirmMessage = 'user.delete_confirm_message';
  final deleteSuccess = 'user.delete_success';
  final deleteFailed = 'user.delete_failed';
}

class _UpdateLocales {
  const _UpdateLocales();

  final title = 'update.title';
  final message = 'update.message';
  final prompt = 'update.prompt';
  final update = 'update.update';
  final later = 'update.later';
}

class _NotificationLocales {
  const _NotificationLocales();

  final title = 'notification.title';
  final all = 'notification.all';
  final unread = 'notification.unread';
  final read = 'notification.read';
  final markAllAsRead = 'notification.mark_all_as_read';
  final markAsRead = 'notification.mark_as_read';
  final empty = 'notification.empty';
  final loadMore = 'notification.load_more';
  final deleted = 'notification.deleted';
  final deleteTitle = 'notification.delete_title';
  final deleteConfirm = 'notification.delete_confirm';
  final failedToLoad = 'notification.failed_to_load';
  final webOnlyTitle = 'notification.web_only_title';
  final webOnlyMessage = 'notification.web_only_message';
  final webOnlyConfirm = 'notification.web_only_confirm';
  final externalTitle = 'notification.external_title';
  final externalMessage = 'notification.external_message';
  final externalConfirm = 'notification.external_confirm';
  final openLink = 'notification.open_link';
  final readMore = 'notification.read_more';
}

class _MediaLocales {
  const _MediaLocales();

  final playlistTitle = 'media.playlist_title';
  final playlistSubtitle = 'media.playlist_subtitle';
  final playlistEmpty = 'media.playlist_empty';
  final playAll = 'media.play_all';
  final downloadAll = 'media.download_all';
  final downloadAllStarted = 'media.download_all_started';
  final downloadAllNone = 'media.download_all_none';
  final typeAudio = 'media.type_audio';
  final typeVideo = 'media.type_video';
  final typeImage = 'media.type_image';
  final typeAttachment = 'media.type_attachment';
  final noPlayableMedia = 'media.no_playable_media';
  final openUnsupported = 'media.open_unsupported';
  final openFailed = 'media.open_failed';
  final openNoViewer = 'media.open_no_viewer';
  final download = 'media.download';
  final downloading = 'media.downloading';
  final downloadProgress = 'media.download_progress';
  final downloadQueued = 'media.download_queued';
  final downloadPaused = 'media.download_paused';
  final pauseDownload = 'media.pause_download';
  final resumeDownload = 'media.resume_download';
  final processing = 'media.processing';
  final downloaded = 'media.downloaded';
  final downloadFailed = 'media.download_failed';
  final removeDownload = 'media.remove_download';
  final removeDownloadTitle = 'media.remove_download_title';
  final removeDownloadConfirm = 'media.remove_download_confirm';
  final cancelDownload = 'media.cancel_download';
  final cancelDownloadTitle = 'media.cancel_download_title';
  final cancelDownloadConfirm = 'media.cancel_download_confirm';
  final downloadTooMany = 'media.download_too_many';
  final downloadComplete = 'media.download_complete';
  final downloadCompleteNamed = 'media.download_complete_named';
  final notificationChannelName = 'media.notification_channel_name';
  final notificationChannelDescription =
      'media.notification_channel_description';
  final offlineEmptyTitle = 'media.offline_empty_title';
  final offlineEmptyMessage = 'media.offline_empty_message';
  final removeDownloadStorageConfirm = 'media.remove_download_storage_confirm';
  final removeDownloadWithSize = 'media.remove_download_with_size';
  final freedStorage = 'media.freed_storage';
  final downloadWithSize = 'media.download_with_size';
  final downloadedWithSize = 'media.downloaded_with_size';
}

class _AudioLocales {
  const _AudioLocales();

  final title = 'audio.title';
  final playAll = 'audio.play_all';
  final nowPlaying = 'audio.now_playing';
  final play = 'audio.play';
  final pause = 'audio.pause';
  final next = 'audio.next';
  final previous = 'audio.previous';
  final playlistSubtitle = 'audio.playlist_subtitle';
  final playbackFailed = 'audio.playback_failed';
  final close = 'audio.close';
  final empty = 'audio.empty';
  final lyrics = 'audio.lyrics';
  final lyricsLoading = 'audio.lyrics_loading';
  final lyricsUnavailable = 'audio.lyrics_unavailable';
  final lyricsLoadFailed = 'audio.lyrics_load_failed';
  final lyricsTrack = 'audio.lyrics_track';
}

class _VideoLocales {
  const _VideoLocales();

  final title = 'video.title';
  final playAll = 'video.play_all';
  final nowPlaying = 'video.now_playing';
  final play = 'video.play';
  final pause = 'video.pause';
  final next = 'video.next';
  final previous = 'video.previous';
  final playlistSubtitle = 'video.playlist_subtitle';
  final playbackFailed = 'video.playback_failed';
  final close = 'video.close';
  final empty = 'video.empty';
  final settings = 'video.settings';
  final playbackSpeed = 'video.playback_speed';
  final speedNormal = 'video.speed_normal';
  final volume = 'video.volume';
  final subtitles = 'video.subtitles';
  final subtitlesOff = 'video.subtitles_off';
  final subtitlesUnavailable = 'video.subtitles_unavailable';
  final captions = 'video.captions';
}
