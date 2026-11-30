# dmg installer window

The dmg opens as a drag-to-Applications window: `NachoCombo.app` on the left, an arrow, an `Applications` shortcut on the
right, on the Nacho orange of `design/tokens.json`. Made by `scripts/package.sh` (dmgbuild, `scripts/dmg/`), checked by
`scripts/verify-dmg.sh <dmg>`.

**Redraw the picture:** edit `background.html` (or `layout.json`), then
`PLAYWRIGHT_CORE=<path to playwright-core> node design/dmg/render.mjs` (add `--preview` for light/dark mock-ups with stand-in
Finder icons in `build/dmg-preview/`) and commit the new `background.png` (660×400) and `background@2x.png` (1320×800).

- `layout.json` — the one place for window size, icon size, label size and the two icon centres. The picture and
  `scripts/dmg/settings.py` (the Finder window in `.DS_Store`) both read it; `scripts/package.sh` refuses PNGs of the wrong size.
- `background.html` — the source. Colours come from `design/tokens.json` through `../web/tokens.css`, type from
  `Resources/Fonts` (Anton for the English line, IBM Plex Sans for "Applications"), and the Korean line from
  `fonts/NachoDmgKR-Bold-subset.otf`, a 4.6 KB subset of Noto Sans CJK KR Bold (SIL OFL, notice beside it; `fonts/make-subset.py`
  recreates it when the Korean text changes) because `Resources/Fonts` has no Hangul and the PNG must not depend on the render machine.
- `render.mjs` — headless Chromium render (same setup as `scripts/capture-design.mjs`). It also measures the picture under
  the two icon labels and fails unless the relative luminance stays in 0.10–0.30. Finder draws the label black in light mode and
  white in dark mode and it cannot be changed, so this band keeps both at 3:1 or more.
- The retina picture: `package.sh` joins the two PNGs into one multi-resolution TIFF (`tiffutil -cathidpicheck`, built into
  `build/dmg/`, not committed). dmgbuild stores it as a hidden `.background.tiff` on the volume.
- Window height: Finder's window bounds include the title bar (28 pt on macOS 11–15, 32 pt on macOS 26+ per AppKit), so
  `layout.json` adds `window.titleBar` = 28 to the content height. A newer macOS crops the bottom 4 pt of the picture, which
  is empty on purpose.
