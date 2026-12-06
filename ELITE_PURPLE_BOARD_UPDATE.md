# Elite Purple Board UI Update

Updated in this pass:
- Teen Patti keeps the oval Elite Purple table and now uses the unified purple theme palette.
- Andar Bahar now has a framed Elite Purple table shell around the two side panels.
- Dragon Tiger now has a framed Elite Purple arena shell around Dragon / Tie / Tiger panels.
- Shared theme colors now use the dark purple, violet and lavender palette.

Only presentation code and theme colors were changed. Existing API, socket, state, and game action methods were left intact.

Build verification:
- Flutter and Dart SDK were not available in the editing environment, so `flutter analyze` and APK build could not be run.
- Please run `flutter pub get` and `flutter build apk` in your Flutter environment to verify the build.
