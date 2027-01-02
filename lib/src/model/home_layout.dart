import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Customizable Home screen sections modeled after `lichess-org/mobile` v2.
enum HomeSectionId {
  ongoing(
    id: 'ongoing',
    title: 'Ongoing games',
    subtitle: 'Quickly resume games in progress',
  ),
  quickPairing(
    id: 'quickPairing',
    title: 'Quick pairing',
    subtitle: 'Instant time-control & AI presets',
  ),
  games(
    id: 'games',
    title: 'All games',
    subtitle: 'Browse all 8 offline strategy games',
  ),
  recentActivity(
    id: 'recentActivity',
    title: 'Recent games',
    subtitle: 'Latest results with one-tap replay',
  ),
  boardTheme(
    id: 'boardTheme',
    title: 'Board theme',
    subtitle: 'Quick swatch preview & switcher',
  );

  const HomeSectionId({
    required this.id,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final String title;
  final String subtitle;

  static HomeSectionId? fromId(String? raw) {
    for (final section in values) {
      if (section.id == raw) return section;
    }
    return null;
  }
}

@immutable
class HomeSectionPref {
  const HomeSectionPref({required this.id, required this.enabled});

  final HomeSectionId id;
  final bool enabled;

  HomeSectionPref copyWith({bool? enabled}) {
    return HomeSectionPref(id: id, enabled: enabled ?? this.enabled);
  }

  Map<String, Object> toJson() => {'id': id.id, 'enabled': enabled};

  static const List<HomeSectionPref> defaults = [
    HomeSectionPref(id: HomeSectionId.ongoing, enabled: true),
    HomeSectionPref(id: HomeSectionId.quickPairing, enabled: true),
    HomeSectionPref(id: HomeSectionId.games, enabled: true),
    HomeSectionPref(id: HomeSectionId.recentActivity, enabled: true),
    HomeSectionPref(id: HomeSectionId.boardTheme, enabled: true),
  ];

  static String encodeList(List<HomeSectionPref> list) {
    return jsonEncode([for (final item in list) item.toJson()]);
  }

  static List<HomeSectionPref> decodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return defaults;
      final seen = <HomeSectionId>{};
      final result = <HomeSectionPref>[];
      for (final entry in decoded) {
        if (entry is Map) {
          final id = HomeSectionId.fromId(entry['id']?.toString());
          if (id != null && seen.add(id)) {
            result.add(
              HomeSectionPref(
                id: id,
                enabled: entry['enabled'] is bool
                    ? entry['enabled'] as bool
                    : true,
              ),
            );
          }
        }
      }
      // Ensure any newly introduced section appears at the end.
      for (final def in defaults) {
        if (seen.add(def.id)) {
          result.add(def);
        }
      }
      return List.unmodifiable(result);
    } catch (_) {
      return defaults;
    }
  }
}
