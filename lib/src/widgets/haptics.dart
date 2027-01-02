import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';

/// Shared haptic helper that honors the user's haptic feedback preference.
abstract final class AppHaptics {
  static void selection(WidgetRef ref) {
    if (ref.read(appSettingsProvider).hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  static void light(WidgetRef ref) {
    if (ref.read(appSettingsProvider).hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
  }

  static void medium(WidgetRef ref) {
    if (ref.read(appSettingsProvider).hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
  }
}
