# Photos

- `presentation/photos_screen.dart`: the gallery, albums and favorites.
- `presentation/photo_viewer_screen.dart`: one photo, full screen.
- `presentation/photo_editor_screen.dart`: the editor. It never changes the original.
- `domain/photo_edit.dart`: filters, adjustments, Auto and smart crops as plain calculations.
- `domain/photo_extras.dart`: blur, lines, words, light leaks and frames.
- `presentation/photo_layers.dart` draws those. The same code makes the preview and the PNG layers that `PhotoEditor.kt` lays on the full-size photo.
- `shaders/photo_tone.frag` and `PhotoTone.kt` do highlights, shadows, vibrance, sharpness and single colours. Both are tested with `test/fixtures/tone_cases.csv`.
- `presentation/photo_painter.dart` shows an edit; `PhotoEditor.kt` in `android/native/storage` saves it in full size. Both must draw in the same order with the same numbers.
