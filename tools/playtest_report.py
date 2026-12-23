"""Sums up the session logs of an outside playtest (docs/playtest.md).

Each tester sends the files from their user data folder, playtest/session_*.jsonl (written
when the game was started with "-- --playtest"). Put each tester's files in their own
folder under one root and run:

    python tools/playtest_report.py <root>

It prints, per tester and in total: real play time (first to last event of all their
sessions), whether and how fast level 1 and level 2 were finished, deaths per level and
checkpoint, where they quit, secrets found, and checks the bar of plan.md milestone 3:
median play time at least 25 minutes and at least 60 % of testers finishing level 1.
"""

from __future__ import annotations

import json
import statistics
import sys
from collections import Counter
from pathlib import Path

BAR_MEDIAN_MINUTES = 25.0
BAR_FINISH_SHARE = 0.6
FIRST_LEVEL = "last_lantern"


def read_events(folder: Path) -> list[list[dict]]:
    sessions = []
    for path in sorted(folder.glob("session_*.jsonl")):
        events = []
        for number, text in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if not text.strip():
                continue
            try:
                events.append(json.loads(text))
            except json.JSONDecodeError as error:
                print(f"playtest_report: {path}:{number}: {error}", file=sys.stderr)
        sessions.append(events)
    return sessions


def tester_summary(name: str, sessions: list[list[dict]]) -> dict:
    minutes = sum((s[-1]["t"] - s[0]["t"]) / 60.0 for s in sessions if s)
    finished = {}
    deaths = Counter()
    quits = []
    secrets = 0
    for events in sessions:
        for event in events:
            kind = event.get("event")
            if kind == "level_finish":
                finished.setdefault(event["level"], event.get("run_s", 0.0))
            elif kind == "death":
                deaths[(event.get("level", "?"), event.get("checkpoint", "?"))] += 1
            elif kind == "level_quit":
                quits.append(f"{event.get('level')} at {event.get('checkpoint')} ({event.get('how')})")
            elif kind == "secret":
                secrets += 1
    return {
        "name": name,
        "minutes": minutes,
        "finished": finished,
        "deaths": deaths,
        "quits": quits,
        "secrets": secrets,
    }


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    root = Path(sys.argv[1])
    testers = [p for p in sorted(root.iterdir()) if p.is_dir()]
    if not testers:
        print(f"playtest_report: no tester folders in {root}", file=sys.stderr)
        return 1
    summaries = [tester_summary(p.name, read_events(p)) for p in testers]
    all_deaths = Counter()
    for s in summaries:
        levels = ", ".join(f"{k} {v / 60:.1f} min" for k, v in s["finished"].items()) or "none"
        print(f"{s['name']}: played {s['minutes']:.1f} min, finished: {levels}, "
              f"deaths {sum(s['deaths'].values())}, secrets {s['secrets']}")
        for quit_at in s["quits"]:
            print(f"    left {quit_at}")
        all_deaths.update(s["deaths"])
    median = statistics.median(s["minutes"] for s in summaries)
    share = sum(1 for s in summaries if FIRST_LEVEL in s["finished"]) / len(summaries)
    print(f"\ntesters {len(summaries)}, median play time {median:.1f} min, "
          f"finished level 1: {share:.0%}")
    print("deaths by level and checkpoint:")
    for (level, checkpoint), count in all_deaths.most_common():
        print(f"    {level} / {checkpoint}: {count}")
    ok = median >= BAR_MEDIAN_MINUTES and share >= BAR_FINISH_SHARE
    print(f"bar (median >= {BAR_MEDIAN_MINUTES:.0f} min and >= {BAR_FINISH_SHARE:.0%} finish "
          f"level 1): {'MET' if ok else 'NOT MET'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
