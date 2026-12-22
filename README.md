# Wardpaint

A fast single-player folk-horror shooter. On the longest night of winter the creatures of
old stories come down into a snowed-in mountain village, and the village painter fights them
with a shotgun and with white limewash ornaments that burn, bind and repel what crosses them.

Steam only (Windows, Linux, Steam Deck). Godot 4.7.2, typed GDScript, Forward+.

## State

Design and skeleton (2026-12-22). There is no gameplay yet: the project is the shared
template stripped to what a single-player Steam game needs (menus, settings, saves, Steam
adapter, tests, CI). Production starts with the vertical slice in [docs/plan.md](docs/plan.md).

## Documents

| Document | What it says |
|---|---|
| [docs/research.md](docs/research.md), [docs/decision.md](docs/decision.md) | Why this game, market data, kill criteria |
| [docs/gdd.md](docs/gdd.md) | The game: pillars, movement, weapons, wards, creatures, levels, UX, accessibility |
| [docs/architecture.md](docs/architecture.md) | Modules, sim and view, AI, data, saves, determinism, performance budgets |
| [docs/art-bible.md](docs/art-bible.md) | Palette, the ornament system, shapes, light, VFX, type, HUD, audio, references |
| [docs/plan.md](docs/plan.md) | Milestones to 1.0 with definitions of done |
| [docs/testing.md](docs/testing.md) | How it is tested |
| [docs/steam-integration.md](docs/steam-integration.md), [docs/release.md](docs/release.md) | Steam adapter and the release path |

## Commands (Windows, from the repository root)

```
tools\fetch_godotsteam.cmd           download the GodotSteam binaries (once per clone)
tools\lint.cmd                       gdformat --check, gdlint, compile all scripts
tools\run_tests.cmd --headless       all tests, exit 0 = green (what CI runs)
tools\coverage_report.cmd            every non-view class is named in a test
tools\autoplay.cmd [WxH]             scripted playtest, screenshots in out\autoplay
tools\screenshots.cmd                the same at 1920x1080, 1280x800 and 2560x1080
tools\bench.cmd [count]              performance bench
tools\export.cmd [demo]              release builds in build\
tools\steam_check.cmd                check the Steam adapter against the running Steam client
```

`GODOT_BIN` overrides the Godot executable. Lint needs `pip install "gdtoolkit==4.5.0"`.

## License

All rights reserved; see [LICENSE](LICENSE). Third party parts keep their own licenses.
