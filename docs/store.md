# Store page assets

Everything the Steam store page and the library need, made from the game itself by scripts,
so a changed level or creature is a re-run, not a redraw. Uploading them, the page text and
the release date are owner steps (Steamworks account).

## Capsules and backgrounds

`tools\store_art.cmd` renders the raw pictures in the game and lays the logo over them:

1. `tools/store_art.gd` (Godot, a real window) opens each composition of
   `tools/store/compositions.json` in its level, stops the rules, poses creatures (kind,
   place, facing, clip, warm wind-up eyes), paints live wards and renders the scene from a
   free camera into a viewport of every size the composition is used at, without HUD and
   without the hands. Raw pictures go to `out/store/raw/`.
2. `tools/store_art.py` lays the logo (the sun ward motif from the ornament atlas over the
   word mark in Grenze Gotisch, limewash on a soft night halo) and writes `store/`.

| File in `store/` | Size | Use on Steam | Layout |
|---|---|---|---|
| `header_capsule_920x430.png` | 920 x 430 | Header capsule (top of the page, recommendations) | logo left on a darkened side |
| `small_capsule_462x174.png` | 462 x 174 | Small capsule (lists, search) | logo as large as the height allows |
| `main_capsule_1232x706.png` | 1232 x 706 | Main capsule (front page carousel) | logo left |
| `vertical_capsule_748x896.png` | 748 x 896 | Vertical capsule (seasonal sales) | logo at the bottom |
| `page_background_1438x810.png` | 1438 x 810 | Page background | blurred, darkened, no text |
| `library_capsule_600x900.png` | 600 x 900 | Library capsule | logo at the bottom |
| `library_hero_3840x1240.png` | 3840 x 1240 | Library hero | no text, no logo (Steam lays the library logo over it) |
| `library_logo_1280x720.png` | 1280 x 720 | Library logo | the logo alone on transparency |

Readability check: `store/checks/small_capsule_120.png` is the small capsule shrunk to 120 px
wide, the smallest size Steam shows it at, and `small_capsule_120_x4.png` the same blown up
four times without smoothing for looking at. The name must still read there.

## Screenshots

Five 1920 x 1080 frames of real play with the HUD, `store/screenshots/screenshot_<n>.png`,
cut from the trailer recordings by `tools/trailer.py` at the moments named in the cut list's
`stills` (for example the first wolf burning in a sun ward). They are frames of the game as
played by the bot, never staged.

## Trailer

1. `tools\trailer_record.cmd res://content/levels/<level>.json [seconds]` records a level
   played by the bot with Godot's movie maker at 1920 x 1080 and a fixed 60 fps, with the
   game's own sound, to `out/trailer/<level>.avi`, and writes every moment worth cutting
   (kills, wards going live and burning, howls, leaps, staggers, checkpoints, shots) with the
   movie frame it was drawn on to `out/trailer/<level>_events.json`. The run uses a fixed
   seed and captions off.
2. `python tools/trailer.py` (ffmpeg: `FFMPEG_BIN` or on PATH) cuts
   `out/trailer/wardpaint_trailer.mp4` from `tools/trailer/cut.json`: each shot names a
   moment (clip, kind, detail, index) and how many seconds before and after it to keep, so
   a new recording of a changed level is cut the same way; text cards and the end card are
   drawn with the game's fonts; the game's music runs under it with the game sound kept.
   The script fails when the trailer is not 60 to 90 s long or the end card is longer than
   4 s.

The trailer shows only real play of the current build. Its music is the game's own score
(assets/audio).
