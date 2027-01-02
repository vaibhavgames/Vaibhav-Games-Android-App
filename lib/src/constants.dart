/// App-wide constants modeled after `lichess-org/mobile/lib/src/constants.dart`.
library;

const kAppName = 'Vaibhav Games';
const kAppVersion = '1.2.0';
const kAppTagline = 'Offline Chess & Strategy Games';

const kStorageKey = 'vaibhav_games_data_v1';
const kUiThemeKey = 'vaibhav_games_ui_theme_v1';
const kBoardThemeKey = 'vaibhav_games_board_theme_v1';
const kSoundPackKey = 'vaibhav_games_sound_pack_v1';
const kPieceThemesKey = 'vaibhav_games_piece_themes_v1';
const kSoundEnabledKey = 'vaibhav_android_sound_enabled_v1';
const kHapticsEnabledKey = 'vaibhav_android_haptics_v1';
const kKeepScreenOnKey = 'vaibhav_android_keep_screen_on_v1';
const kCompactChromeKey = 'vaibhav_android_compact_chrome_v1';
const kThemeModeKey = 'vaibhav_android_theme_mode_v1';
const kPureBlackDarkKey = 'vaibhav_android_pure_black_v1';
const kHomeLayoutKey = 'vaibhav_android_home_layout_v1';
const kGamesGridViewKey = 'vaibhav_android_games_grid_v1';
const kQuickPairGameKey = 'vaibhav_android_quick_pair_game_v1';

const kWebsiteUrl = 'https://vaibhavgames.github.io/';
const kWebsiteRepoUrl = 'https://github.com/vaibhavgames/vaibhavgames.github.io';
const kAndroidRepoUrl = 'https://github.com/vaibhavgames/Vaibhav-Games-Android-App';
const kProfileUrl = 'https://github.com/vaibhavgames';

// Glicko-2 defaults matching vaibhavgames.github.io/glicko2.js
const double kDefaultRating = 1500;
const double kDefaultRd = 500;
const double kDefaultEngineRd = 150;
const double kDefaultVolatility = 0.09;
const double kProvisionalRd = 110;
const int kMaxHistoryPerGame = 100;
const int kMaxRatingHistory = 100;

const List<String> kDifficultyLevels = ['1', '2', '3', '4', '5', '6', '7', '8'];

const Map<String, String> kDifficultyLabels = {
  '1': 'Beginner',
  '2': 'Novice',
  '3': 'Casual',
  '4': 'Club',
  '5': 'Intermediate',
  '6': 'Strong',
  '7': 'Master',
  '8': 'Max Engine',
};

const List<String> kTimeControls = ['off', '3+2', '5+0', '10+5'];

const Map<String, String> kTimeControlLabels = {
  'off': 'Unlimited',
  '3+2': '3+2 Blitz',
  '5+0': '5+0 Blitz',
  '10+5': '10+5 Rapid',
};

const double kBottomBarHeight = 64.0;
const double kCardRadius = 12.0;
const double kTileRadius = 10.0;
const double kButtonRadius = 10.0;
const double kSheetRadius = 20.0;
