# Photos

- `presentation/photos_screen.dart`: the gallery, albums and favorites.
- `presentation/photo_viewer_screen.dart`: one photo, full screen.
- `presentation/photo_editor_screen.dart`: the editor. It never changes the original.
- `domain/photo_edit.dart`: filters, adjustments, Auto and smart crops as plain calculations.
- `presentation/photo_painter.dart` shows an edit; `PhotoEditor.kt` in `android/native/storage` saves it in full size. Both must draw in the same order with the same numbers.
