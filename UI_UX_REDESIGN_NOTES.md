# Patti Circle UI/UX redesign notes

## Applied in this pass
- Replaced the legacy forest-green / gold visual palette with a modern purple-and-ink gaming palette.
- Updated the shared Material theme: Material 3, typography hierarchy, rounded cards, inputs, buttons, chips, dividers, and floating snackbars.
- Refined shared widgets (avatar, coin pill, section marker, buttons, and card edges) so changes propagate across the app's existing screens.
- Added a light-theme design foundation in `AppTheme.lightTheme`.

## Important implementation note
The current screens contain many direct `AppTheme` color references and several explicitly dark surfaces. Therefore the light theme is defined as a design foundation but is not yet exposed as a user-facing toggle; doing so safely requires converting those screen-level colors to theme-aware colors screen by screen.

## Scope
This pass is visual-only. It does not change API calls, authentication, multiplayer events, wallet/transfer behavior, game rules, or navigation.

## Validation
The source ZIP was inspected and the shared theme/widget files were updated. Flutter/Dart SDK is not available in this execution environment, so an APK build and `dart format` could not be run here. Please run `flutter analyze` and build on your Flutter setup before release.
