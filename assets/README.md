# Binary assets

The Muse GitHub connector can only push UTF-8 text files, so the binary
assets added in Phase 4 (launcher icons, Amiri font TTFs) exist in the
local workspace and in the built APK, but could not be pushed to GitHub
through the connector. To restore them in a fresh clone:

## Urdu PDF font (Amiri, SIL OFL 1.1)
Download into `assets/fonts/`:
- https://raw.githubusercontent.com/google/fonts/main/ofl/amiri/Amiri-Regular.ttf
- https://raw.githubusercontent.com/google/fonts/main/ofl/amiri/Amiri-Bold.ttf
(`Amiri-OFL.txt` license is already in that folder.)

## Launcher icons
Regenerate all icon PNGs (Android mipmaps/adaptive, web, iOS,
`assets/icon/app_icon_512.png`) with:
```
python3 tool/generate_app_icon.py
```
(requires Pillow and the Amiri-Bold.ttf above.)
