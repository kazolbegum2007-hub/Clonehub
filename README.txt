Modern Three-Card UI Preview Patch

Apply:
1. Open your Flutter repository root.
2. Extract this ZIP into that root and allow the existing board_selection_screen.dart to be replaced.
3. Run: flutter pub get
4. Run: flutter analyze
5. Open Teen Patti > Board Selection, then tap the Preview icon in the top bar.

This patch adds a visual-only, non-wagering three-card table preview. It does not modify
multiplayer_room_screen.dart, API calls, socket code, wallet code, or existing game actions.
The preview uses local sample labels and has no backend or coin/stake functionality.
