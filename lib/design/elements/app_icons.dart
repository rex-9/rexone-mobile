// lib/design/elements/app_icons.dart
import 'package:flutter/material.dart';

/// Central icon registry. Every icon used anywhere in the app MUST be
/// declared here and accessed via [Design.icons]. Never reference [Icons]
/// directly outside of this file.
class AppIcons {
  const AppIcons();

  // ── Feedback ───────────────────────────────────────────────────
  IconData get error => Icons.error_outline_rounded;
  IconData get warning => Icons.warning_amber_rounded;
  IconData get success => Icons.check_circle_outline_rounded;
  IconData get info => Icons.info_outline_rounded;
  IconData get check => Icons.check_circle_outline_rounded;

  // ── Theme ──────────────────────────────────────────────────────
  IconData get lightMode => Icons.light_mode_rounded;
  IconData get darkMode => Icons.dark_mode_rounded;
  IconData get brightness => Icons.brightness_auto_rounded;

  // ── Navigation / Actions ───────────────────────────────────────
  IconData get backArrow => Icons.arrow_back_rounded;
  IconData get rightArrow => Icons.chevron_right_rounded;
  IconData get downArrow => Icons.arrow_drop_down_rounded;
  IconData get close => Icons.close_rounded;
  IconData get send => Icons.send_rounded;
  IconData get feedback => Icons.feedback_outlined;
  IconData get delete => Icons.delete_outline;
  IconData get deleteSweep => Icons.delete_sweep_outlined;
  IconData get refresh => Icons.refresh_rounded;

  // ── User / Auth ────────────────────────────────────────────────
  IconData get logout => Icons.logout_rounded;
  IconData get person => Icons.person_rounded;
  IconData get lock => Icons.lock_rounded;
  IconData get edit => Icons.edit_rounded;
  IconData get camera => Icons.photo_camera_rounded;
  IconData get gallery => Icons.photo_library_rounded;

  // ── Settings / UI ─────────────────────────────────────────────
  IconData get settings => Icons.settings_outlined;
  IconData get language => Icons.language_rounded;
  IconData get bell => Icons.notifications_outlined;
  IconData get bellActive => Icons.notifications_rounded;
  IconData get checkAll => Icons.done_all_rounded;
  IconData get filter => Icons.filter_list_rounded;
  IconData get openLink => Icons.open_in_new_rounded;
  IconData get shield => Icons.shield_outlined;
  IconData get shieldFilled => Icons.shield_rounded;

  // ── Chat / AI ─────────────────────────────────────────────────
  IconData get forum => Icons.forum_outlined;
  IconData get chat => Icons.chat_bubble_outline;
  IconData get mic => Icons.mic_rounded;
  IconData get stop => Icons.stop_rounded;
  IconData get play => Icons.play_arrow_rounded;
  IconData get speaker => Icons.volume_up_rounded;
  IconData get volumeOff => Icons.volume_off_rounded;
  IconData get volumeDown => Icons.volume_down_rounded;
  IconData get listCheck => Icons.check_rounded;
  IconData get sparkles => Icons.auto_awesome_rounded;
  IconData get audioTrack => Icons.audiotrack_outlined;
  IconData get document => Icons.description_outlined;
  IconData get copy => Icons.copy_rounded;
  IconData get addChat => Icons.add_comment_outlined;
  IconData get moreVert => Icons.more_vert_rounded;

  // ── Audio ─────────────────────────────────────────────────────
 
  IconData get pause => Icons.pause_rounded;
  IconData get skipNext => Icons.skip_next_rounded;
  IconData get skipPrevious => Icons.skip_previous_rounded;
  IconData get musicNote => Icons.music_note_rounded;
  IconData get playlist => Icons.queue_music_rounded;
  IconData get chevronDown => Icons.expand_more_rounded;
  IconData get videoLibrary => Icons.video_library_rounded;
  IconData get captions => Icons.closed_caption_outlined;
  IconData get captionsActive => Icons.closed_caption;
  IconData get lyrics => Icons.lyrics_outlined;
  IconData get lyricsActive => Icons.lyrics;
  IconData get download => Icons.download_rounded;
  IconData get downloadDone => Icons.download_done_rounded;
  IconData get downloadCancel => Icons.cancel_outlined;
  IconData get downloadResume => Icons.play_arrow_rounded;
  IconData get image => Icons.image_outlined;
  IconData get brokenImage => Icons.broken_image_outlined;
  IconData get attachment => Icons.attach_file_rounded;

  // ── Payment / Subscription ────────────────────────────────────
  IconData get activeSubscription => Icons.check_circle_outline;
  IconData get scheduledCancel => Icons.access_time;
  IconData get canceledSubscription => Icons.cancel_outlined;
  IconData get coupon => Icons.local_offer_outlined;
  IconData get discount => Icons.percent_rounded;

  // ── Network / Connectivity ─────────────────────────────────────
  IconData get wifi => Icons.wifi_rounded;
  IconData get wifiOff => Icons.wifi_off_rounded;

  // ── Dev / Debug ───────────────────────────────────────────────
  IconData get bug => Icons.bug_report_outlined;
}
