"""Cuts the store trailer from recordings of real play (docs/store.md).

Input: the recordings of tools\\trailer_record.cmd (out/trailer/<level>.avi with the game's
sound, and out/trailer/<level>_events.json: every kill, ward and creature move with the movie
frame it was drawn on) and the cut list tools/trailer/cut.json. A shot of the cut names a
moment ("the second kill of a wolf in last_lantern") instead of a time, so a new recording
of a changed level is cut the same way. Text cards and the end card are drawn here with the
game's fonts. The game's music runs under the whole trailer; the game sound stays in.

Output: out/trailer/wardpaint_trailer.mp4 (H.264 1920x1080 60 fps, AAC 48 kHz stereo), and
the store screenshots store/screenshots/screenshot_<n>.png: single frames of the same
recordings at the moments the cut list's "stills" name.
The script fails when the trailer is not 60 to 90 s long or the end card is over 4 s.

Needs ffmpeg: FFMPEG_BIN, or ffmpeg on PATH.
Run: python tools/trailer.py
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
CUT = ROOT / "tools" / "trailer" / "cut.json"
REC = ROOT / "out" / "trailer"
WORK = REC / "parts"
OUTPUT = REC / "wardpaint_trailer.mp4"
TITLE_FONT = ROOT / "assets" / "fonts" / "GrenzeGotisch-Variable.ttf"
BODY_FONT = ROOT / "assets" / "fonts" / "Outfit-Variable.ttf"
LOGO = ROOT / "store" / "library_logo_1280x720.png"
SIZE = (1920, 1080)
FPS = 60
LIMEWASH = (242, 238, 227)
NIGHT = (11, 15, 26)
MIN_SECONDS = 60.0
MAX_SECONDS = 90.0
MAX_END_CARD = 4.0
FADE = 0.2


def ffmpeg() -> str:
    found = os.environ.get("FFMPEG_BIN") or shutil.which("ffmpeg")
    if not found:
        sys.exit("trailer: ffmpeg not found (set FFMPEG_BIN)")
    return found


def run(arguments: list[str]) -> None:
    result = subprocess.run(arguments, capture_output=True, text=True)
    if result.returncode != 0:
        sys.stderr.write(result.stderr[-3000:])
        sys.exit(f"trailer: ffmpeg failed: {' '.join(arguments[:6])} ...")


def probe_seconds(path: Path) -> float:
    probe = Path(ffmpeg()).with_name("ffprobe" + Path(ffmpeg()).suffix)
    result = subprocess.run(
        [str(probe), "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        sys.exit(f"trailer: cannot read the length of {path}")
    return float(result.stdout.strip())


def moment(clip: str, kind: str, detail: str, index: int) -> int:
    """The movie frame of the index-th event of a kind (and detail, when given) in a clip."""
    events_path = REC / f"{clip}_events.json"
    if not events_path.exists():
        sys.exit(f"trailer: no recording events {events_path} (run tools\\trailer_record.cmd)")
    events = json.loads(events_path.read_text(encoding="utf-8"))["events"]
    matching = [
        e for e in events if e["kind"] == kind and (not detail or e["detail"] == detail)
    ]
    if index >= len(matching):
        sys.exit(f"trailer: {clip} has {len(matching)} '{kind} {detail}' moments, cut wants #{index}")
    return int(matching[index]["frame"])


def encode_args() -> list[str]:
    return [
        "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p",
        "-r", str(FPS), "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2",
    ]


def cut_shot(index: int, shot: dict) -> tuple[Path, float]:
    clip = shot["clip"]
    source = REC / f"{clip}.avi"
    if not source.exists():
        sys.exit(f"trailer: no recording {source}")
    frame = moment(clip, shot["at"], shot.get("detail", ""), int(shot.get("index", 0)))
    start = max(0.0, frame / FPS - float(shot["before"]))
    length = float(shot["before"]) + float(shot["after"])
    out = WORK / f"{index:02d}_{clip}.mp4"
    fade_out = max(0.0, length - FADE)
    run([
        ffmpeg(), "-y", "-ss", f"{start:.3f}", "-i", str(source), "-t", f"{length:.3f}",
        "-vf", f"scale={SIZE[0]}:{SIZE[1]},fade=t=in:st=0:d={FADE},fade=t=out:st={fade_out:.3f}:d={FADE}",
        "-af", f"afade=t=in:st=0:d={FADE},afade=t=out:st={fade_out:.3f}:d={FADE}",
        *encode_args(), str(out),
    ])
    return out, length


def draw_card(lines: list[str], path: Path, logo: bool) -> None:
    image = Image.new("RGB", SIZE, NIGHT)
    draw = ImageDraw.Draw(image)
    if logo:
        mark = Image.open(LOGO).convert("RGBA")
        image.paste(mark, ((SIZE[0] - mark.width) // 2, 120), mark)
        font = ImageFont.truetype(str(BODY_FONT), 56)
        font.set_variation_by_axes([600])
        y = 120 + mark.height + 10
    else:
        font = ImageFont.truetype(str(TITLE_FONT), 112)
        font.set_variation_by_axes([700])
        total = len(lines) * 140
        y = (SIZE[1] - total) // 2
    for line in lines:
        left, top, right, bottom = draw.textbbox((0, 0), line, font=font)
        draw.text(((SIZE[0] - (right - left)) // 2 - left, y), line, font=font, fill=LIMEWASH)
        y += (bottom - top) + 40
    image.save(path)


def card(index: int, entry: dict) -> tuple[Path, float]:
    seconds = float(entry["seconds"])
    picture = WORK / f"{index:02d}_card.png"
    draw_card(entry["lines"], picture, bool(entry.get("logo", False)))
    out = WORK / f"{index:02d}_card.mp4"
    fade_out = max(0.0, seconds - FADE * 2)
    run([
        ffmpeg(), "-y", "-loop", "1", "-framerate", str(FPS), "-i", str(picture),
        "-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=48000",
        "-t", f"{seconds:.3f}",
        "-vf", f"fade=t=in:st=0:d={FADE * 2},fade=t=out:st={fade_out:.3f}:d={FADE * 2}",
        *encode_args(), "-shortest", str(out),
    ])
    return out, seconds


def stills(plan: dict) -> None:
    """The store screenshots: single frames of the recordings at named moments, 1920x1080."""
    folder = ROOT / "store" / "screenshots"
    folder.mkdir(parents=True, exist_ok=True)
    for number, still in enumerate(plan.get("stills", []), 1):
        clip = still["clip"]
        frame = moment(clip, still["at"], still.get("detail", ""), int(still.get("index", 0)))
        at = max(0.0, (frame + int(still.get("offset_frames", 0))) / FPS)
        out = folder / f"screenshot_{number}.png"
        run([
            ffmpeg(), "-y", "-ss", f"{at:.3f}", "-i", str(REC / f"{clip}.avi"), "-frames:v", "1",
            "-vf", f"scale={SIZE[0]}:{SIZE[1]}", str(out),
        ])
        print(f"trailer: still {out}")


def main() -> int:
    plan = json.loads(CUT.read_text(encoding="utf-8"))
    WORK.mkdir(parents=True, exist_ok=True)
    stills(plan)
    parts: list[Path] = []
    total = 0.0
    entries = plan["sequence"]
    for index, entry in enumerate(entries):
        if "lines" in entry:
            part, seconds = card(index, entry)
            last = index == len(entries) - 1
            if last and seconds > MAX_END_CARD:
                sys.exit(f"trailer: the end card is {seconds} s, at most {MAX_END_CARD}")
        else:
            part, seconds = cut_shot(index, entry)
        parts.append(part)
        total += seconds
    if not MIN_SECONDS <= total <= MAX_SECONDS:
        sys.exit(f"trailer: the cut is {total:.1f} s, it must be {MIN_SECONDS} to {MAX_SECONDS}")
    listing = WORK / "parts.txt"
    listing.write_text("".join(f"file '{p.as_posix()}'\n" for p in parts), encoding="utf-8")
    joined = WORK / "joined.mp4"
    run([ffmpeg(), "-y", "-f", "concat", "-safe", "0", "-i", str(listing), "-c", "copy", str(joined)])
    music = ROOT / plan["music"]
    game_gain = float(plan.get("game_gain_db", -3.0))
    music_gain = float(plan.get("music_gain_db", -8.0))
    fade_at = max(0.0, total - 2.5)
    run([
        ffmpeg(), "-y", "-i", str(joined), "-stream_loop", "-1", "-i", str(music),
        "-filter_complex",
        f"[0:a]volume={game_gain}dB[g];"
        f"[1:a]volume={music_gain}dB,afade=t=in:st=0:d=1.5,afade=t=out:st={fade_at:.3f}:d=2.5[m];"
        "[g][m]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.89[a]",
        "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k",
        "-ar", "48000", "-movflags", "+faststart", str(OUTPUT),
    ])
    length = probe_seconds(OUTPUT)
    print(f"trailer: {OUTPUT} ({length:.1f} s, {len(parts)} parts)")
    if not MIN_SECONDS <= length <= MAX_SECONDS + 0.5:
        sys.exit(f"trailer: the file is {length:.1f} s long")
    return 0


if __name__ == "__main__":
    sys.exit(main())
