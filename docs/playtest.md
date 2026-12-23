# Playtest kit (milestone 3)

The outside playtest of the demo is an owner gate (plan.md, milestone 3): it needs ten real
players and is never replaced by bot runs. This page is everything needed to run it: the
build, how a session goes, the survey, and what is measured against which bar. Bots prove
that the levels can be finished and how long a perfect-information player needs; they do
not prove that a person enjoys it or finds the way.

## The bar

From plan.md (our own bar, higher than the kill criteria in decision.md):

| Measure | Bar | Where it comes from |
|---|---|---|
| Median real play time of the demo | at least 25 minutes | session logs, `tools/playtest_report.py` |
| Testers who finish level 1 | at least 60 % | session logs |
| First-minute notes | written down for every tester and acted on | observer sheet below |
| Would wishlist (survey 1 to 5) | report the median; no bar yet | survey |

Kill criteria in decision.md use 15 minutes and 40 %. Below those the plan is reviewed
before chapter 2 starts.

## The build

1. `tools\export.cmd demo` exports the Windows and Linux demo builds into `build\`.
2. Testers start it with the playtest flag, which writes the local session log:
   `Wardpaint.exe -- --playtest` (Windows), `./Wardpaint.x86_64 -- --playtest` (Linux), or
   on Steam the launch option `-- --playtest`. Without the flag nothing is written.
3. The log goes to the game's user data folder, `playtest/session_<date>.jsonl`
   (Windows: `%APPDATA%\Godot\app_userdata\Wardpaint\playtest`, or the custom folder named in
   project.godot when one is set). Nothing is sent anywhere; the tester sends the files by
   hand after the session. Each line is one event: session start (version, demo, OS, screen
   size, quality preset), level start, checkpoint, death (level, checkpoint, position),
   secret, level finish (play time, deaths, kills, secrets), quit and session end.
4. Every tester plays the same build; write its version (`application/config/version`) and
   the commit hash into the results table.

Distribution through Steam (a Playtest app or the demo app with a beta branch) needs the
owner's Steamworks account; until then the zip of the export is sent directly.

## A session

- Ten testers who have not seen the game; at least three who rarely play shooters and at
  least three who know DUSK, ULTRAKILL or CULTIC. Record which group each is in.
- Their own machine and their own mouse or pad; note the hardware. One tester on a Steam
  Deck if possible.
- No help and no explanation before or during play. The observer only watches (in person
  or by screen share) and writes. If a tester is stuck for more than 3 minutes, note it,
  then they may ask.
- They play as long as they want, up to 60 minutes. Stopping early is data, not failure.
- Difficulty: they choose; note the choice and any change.

### Observer sheet (one per tester)

| Time | What happened | What the tester said or did |
|---|---|---|
| 0:00 to 1:00 | First minute: did they look around, find the axe, read the prompt, jump the fence? | |
| | First ward: did they paint without being told after the keeper's sun? | |
| | First wolf pack: deaths, did they use a ward on the pack? | |
| | Every moment of confusion (where to go, what killed them, what a creature is) | |
| | Every moment of delight (a laugh, "oh!", a replay of a fight) | |
| End | Where and why they stopped | |

## Survey (after play, 5 minutes)

1. How much did you enjoy it? (1 to 5)
2. How did the shotgun feel? (1 weak to 5 great) And the movement?
3. Did you understand what the white painted ward does? In your own words, what does it do?
4. Which creature was the most memorable, and which was hard to see or to understand?
5. Was there a moment you did not know where to go? Where?
6. Did anything look unfinished, wrong or ugly? What?
7. How likely would you wishlist or buy it at 14.99 USD? (1 to 5)
8. Which game does it remind you of?
9. Anything else?

## After the playtest

1. Collect every tester's `playtest/` folder into `<root>/<tester>/` and run
   `python tools/playtest_report.py <root>`. Copy its output into the results table below
   with the date, build and tester groups.
2. Read the observer sheets; list every first-minute note and every place more than two
   testers were confused; each becomes an issue that is fixed or answered in writing.
3. If the bar is not met, the demo is not ready for Next Fest; plan.md says what changes.

## Results

None yet. This table is filled only from real sessions with people; it is never filled
from bot runs.

| Date | Build | Testers | Median minutes | Finished level 1 | Bar |
|---|---|---|---|---|---|

## Steam Next Fest

The date is the owner's decision (plan.md). Valve's conditions for taking part (deadlines,
store page and demo state) are published on the Steamworks Next Fest page and change per
festival; read them when the date is chosen. Registering, publishing the store page and
uploading the demo need the owner's Steamworks account and are owner steps. What the game
provides is ready: the demo build (`tools\export.cmd demo`), the store art and the trailer
(docs/store.md), and this kit for the playtest before it.
