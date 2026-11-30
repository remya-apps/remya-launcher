# README Showcase

From the Launcher checkout, regenerate the PNGs with the pinned FVM toolchain and the Inter system font installed.

```bash
fvm flutter test --update-goldens showcase/launcher_test.dart
```

The renderer opens Launcher's built-in Flutter previews for combined search and the file preview. The app supplies example data, so the images contain no local browser history, file paths, or clipboard contents. Review both PNGs after regeneration.
