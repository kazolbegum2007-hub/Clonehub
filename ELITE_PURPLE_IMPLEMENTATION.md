# Elite Purple UI update

This update keeps the existing Flutter application and its API/socket/game logic.

## Updated UI files
- `lib/theme.dart`: deep violet app palette, Material 3 dark theme and purple controls.
- `lib/widgets.dart`: purple card backs, violet poker chips/avatar accents, purple action buttons and coin pill.
- `lib/screens/teenpatti_screen.dart`: richer layered neon-purple oval table styling.
- `lib/screens/andar_bahar_screen.dart`: richer purple live-game background.
- `lib/screens/dragon_tiger_screen.dart`: richer purple live-game background.

## Important validation note
Flutter/Dart SDK was not available in the editing environment. `flutter analyze` and an APK build were therefore not run. The ZIP is source-code only; verify by building it in the user's Flutter environment. The UI is drawn with Flutter widgets and does not rely on a static screenshot as the game board.
