# Market research - two new Steam games

Date of data: 2026-12-22. Shared by `sunstead` and `wardpaint`; the per-game choice is in each
repository's `docs/decision.md`.

## Question

Which two games can a very small team (one developer with AI help, no art outsourcing budget)
build to a premium standard and sell on Steam with a real chance of earning money? Excluded up
front: genres the same owner already has in production (maze and incremental tower defence,
incremental growth, cable-mining roguelite, ant automation, online co-op rowing, fireworks craft
sim, airport baggage automation, item autobattler, two-player co-op puzzle).

## Method

1. **Breakouts per tag.** For 64 Steam tags the public store search was read twice: the tag's
   top sellers (200) and its popular new releases (150). From those, the games released in 2025
   or 2026 were counted by review count (300+, 1,000+, 5,000+). The tag's total game count comes
   from the same search. "Hit rate" below is recent 1,000+ review games divided by all games with
   the tag. It is a proxy: the total counts all years, and big tags are capped by the sample size.
2. **Comparables** come from SteamSpy's `appdetails` API (full price, owner range, all-language
   reviews) and from the Steam search for games SteamSpy does not know yet.
3. **Sales estimate** uses the review multiplier (Boxleiter method): 30 sales per review as the
   central value, 20-60 as the range (VG Insights: median 31 for 2020 releases; Gamalytic: about
   30 above 90 % positive, close to 60 around 70 %; GameDiscoverCo: about 20 under 1,000 units).
   Every estimate is an order of magnitude.
4. **Net revenue to the developer** = copies x full price x 0.40 (discounts, regional prices,
   refunds, VAT and Valve's 30 %).
5. Release growth per niche and Next Fest data come from public GameDiscoverCo and Steam Page
   Analyzer posts (secondary sources, marked).

## Market context

- The median Steam release earns very little (Gamalytic estimate for 2025 releases: about
  249 USD gross; two thirds under 1,000 USD). It is a hit market: the goal is the top tenth.
- Release growth from January 1 to September 27, 2026, against the same weeks of 2025 (Steam
  Page Analyzer): Shop Keeper +634 %, Bullet Heaven +406 %, Automation +170 %, Idler +150 %,
  Cozy +143 %, Roguelike Deckbuilder +93 %, all of Steam +45 %. The management-sim and cozy
  family is where the flood is.
- Better odds with calmer growth (same source, share of the 2024-mid 2025 cohort reaching 1,000
  reviews and release growth): Open World Survival Craft 28.3 % (+39 %), City Builder 10.5 %
  (+27 %), Souls-like 8.9 % (+18 %), Farming Sim 8 % (+37 %), Boomer Shooter (+28 %). All of
  Steam: 4.2 %.
- October 2026 Next Fest (GameDiscoverCo): no single genre trend; co-op "friendslop" strong;
  Lovecraftian and crafting tags among the leaders; over 7,300 demos (+67 % on June); the median
  festival game gained 60 wishlists in a week and the top 10 gained 44 % less than in June.
  Visibility is getting harder; a clear hook and months of wishlists before the festival matter
  more than ever.
- Steam Deck (GameDiscoverCo, September 2026): genres with the highest share of reviews written
  after mostly Deck play include 2D Platformer 2.3 %, Roguelike Deckbuilder and Metroidvania 2 %,
  Boomer Shooter 1.7 %; the all-tag median is 0.55 %.

## Breakouts per tag (own measurement)

Recent = released 2025 or 2026. Sorted by hit rate.

| Tag | Games with tag | Recent 1k+ | Recent 5k+ | Median reviews of recent 300+ | Hit rate |
|---|---|---|---|---|---|
| Extraction Shooter | 435 | 18 | 12 | 3,534 | 4.1 % |
| Open World Survival Craft | 1,295 | 37 | 15 | 1,894 | 2.9 % |
| Cleaning | 1,063 | 30 | 2 | 1,062 | 2.8 % |
| Decorating | 808 | 22 | 1 | 1,137 | 2.7 % |
| Organizing | 1,147 | 27 | 1 | 855 | 2.4 % |
| Colony Sim | 2,698 | 46 | 8 | 1,330 | 1.7 % |
| Souls-like | 3,426 | 58 | 23 | 1,679 | 1.7 % |
| Automobile Sim | 2,495 | 42 | 14 | 1,486 | 1.7 % |
| Boomer Shooter | 1,447 | 24 | 3 | 1,222 | 1.7 % |
| Fishing | 1,976 | 30 | 5 | 1,301 | 1.5 % |
| Job Simulator | 3,253 | 48 | 5 | 1,104 | 1.5 % |
| Shop Keeper | 2,584 | 35 | 6 | 1,068 | 1.4 % |
| Sailing | 905 | 12 | 4 | 1,435 | 1.3 % |
| City Builder | 4,423 | 56 | 12 | 1,482 | 1.3 % |
| Life Sim | 8,155 | 84 | 21 | 1,629 | 1.0 % |
| Cozy | 9,095 | 89 | 11 | 1,346 | 1.0 % |
| Base Building | 8,974 | 86 | 36 | 2,841 | 1.0 % |
| Tower Defense | 5,973 | 32 | 2 | 1,072 | 0.5 % |
| Roguelite | 18,219 | 96 | 27 | 1,767 | 0.5 % |
| Idler | 8,658 | 42 | 10 | 1,090 | 0.5 % |
| Action Roguelike | 12,723 | 52 | 9 | 1,069 | 0.4 % |
| Horror | 24,557 | 71 | 41 | 6,554 | 0.3 % |
| Puzzle | 36,456 | 63 | 16 | 1,929 | 0.2 % |

The full list of 64 tags is kept with the query scripts outside the repository.

## Concepts considered

Scores 1 (bad) to 5 (good). Demand: reviews of comparables. Competition: higher when less
crowded. Feasibility: how well a tiny team reaches a premium look and a finished 1.0.

| # | Concept | Hook in one sentence | Demand | Competition | Feasibility | Risk | Price | Net estimate (good execution) | Verdict |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Sun-and-shadow island builder (Sunstead) | Every house you place throws a real shadow, and the sun decides your score. | 4 | 4 | 5 | medium | 9.99 | 40k-400k USD | **chosen** |
| 2 | Folk-horror boomer shooter with ward painting (Wardpaint) | Shoot your way through a haunted Carpathian village and paint white folk wards that burn what crosses them. | 4 | 3 | 4 | medium | 14.99 | 60k-700k USD | **chosen** |
| 3 | Tidy-up organizing puzzle | Sort a cluttered room until it clicks. | 4 | 2 | 2 | high | 5.99 | 20k-150k USD | rejected: flood of 4-6 USD series, hundreds of hand-made props needed |
| 4 | "Clean X with a vehicle" sim | Sweep, blow or skim a mess away. | 4 | 2 | 4 | high | 6.99 | 15k-100k USD | rejected: many near-copies in 2026, low price ceiling |
| 5 | Road trip with a car you keep alive | Your car is your home on a long road. | 4 | 3 | 2 | high | 14.99 | 0-300k USD | rejected: vehicle feel and road scope are expensive to polish |
| 6 | Lovecraftian fishing | Fish by day, fear the night. | 4 | 2 | 3 | high | 14.99 | 0-200k USD | rejected: DREDGE owns it; DREADMOOR was #5 in Next Fest wishlists and launched to 1,197 reviews at 82 % |
| 7 | Tidal / polder city builder | Build behind a dike while the sea rises. | 3 | 1 | 4 | high | 14.99 | under 50k USD | rejected: POLDERS, Dear Polder and Hold The Levee all announced for 2027 |
| 8 | Online co-op "friendslop" | Friends fail together on voice chat. | 5 | 2 | 1 | very high | 7.99 | 0 or millions | rejected: online services and moderation; the owner already has a co-op game |
| 9 | Cozy farming / life sim | A small farm and a town of friends. | 5 | 2 | 1 | high | 19.99 | 0-500k USD | rejected: content volume of 40+ hours expected; Stardew-likes crowd every festival |
| 10 | Shop keeper sim | Run a shop of something odd. | 4 | 1 | 4 | high | 11.99 | 0-200k USD | rejected: +634 % release growth in 2026 |

## Comparable games

Data from 2026-12-22. "Est. copies" = reviews x 30.

### Concept 1: compact building and builder puzzles

| Game | Released | Reviews | Positive | Full price | SteamSpy owners | Est. copies |
|---|---|---|---|---|---|---|
| Timberborn | 2026-03 (1.0) | 40,662 | 96 % | 34.99 | 1M-2M | 1.22M |
| Kingdoms and Castles | 2017-07 | 30,637 | 93 % | 19.99 | 1M-2M | 919k |
| Dorfromantik | 2022-04 | 27,643 | 96 % | 13.99 | 1M-2M | 829k |
| Tiny Glade | 2024-09 | 23,384 | 97 % | 14.99 | 500k-1M | 702k |
| Townscaper | 2021-08 | 20,160 | 95 % | 5.99 | 1M-2M | 605k |
| ISLANDERS | 2019-04 | 16,148 | 94 % | 4.99 | 500k-1M | 484k |
| Stacklands | 2022-04 | 12,116 | 95 % | 3.99 (sale) | - | 363k |
| ISLANDERS: New Shores | 2025-07 | 1,283 | 96 % | 4.99 (sale) | - | 38k |
| Laysara: Summit Kingdom | 2026-02 (1.0) | 896 | 83 % | 24.99 | 50k-100k | 27k |

A builder where sunlight and shadow are the scoring rule was not found on Steam (searched
"sunlight builder", "shadow city builder", "sun dial puzzle", "village builder score"). Compact
score builders reach thousands of reviews at low prices; New Shores shows that a sequel to the
genre's best known game does not own the space.

### Concept 2: boomer shooters and Central European settings

| Game | Released | Reviews | Positive | Full price | SteamSpy owners | Est. copies |
|---|---|---|---|---|---|---|
| ULTRAKILL | 2020-09 | 223,286 | 97 % | 29.99 | 5M-10M | 6.7M |
| DUSK | 2018-12 | 22,307 | 97 % | 19.99 | 1M-2M | 669k |
| Warhammer 40,000: Boltgun | 2023-05 | 16,266 | 90 % | 21.99 | 500k-1M | 488k |
| CULTIC | 2022-10 | 8,188 | 97 % | 9.99 | 200k-500k | 246k |
| MULLET MADJACK | 2024-05 | 7,532 | 97 % | 19.99 | 200k-500k | 226k |
| Fallen Aces | 2024-06 (EA) | 6,706 | 96 % | 14.99 | 200k-500k | 201k |
| Turbo Overkill | 2023-08 | 6,531 | 94 % | 19.99 | 500k-1M | 196k |
| HROT | 2023-05 | 5,400 | 96 % | 19.99 | 200k-500k | 162k |
| Felvidek (RPG, medieval Slovakia) | 2024-03 | 3,766 | 98 % | 6.59 (sale) | - | 113k |
| One-Eyed Likho (Slavic folk horror) | 2025-07 | 1,308 | 93 % | 4.99 (sale) | - | 39k |

DUSK, CULTIC and HROT were each made by one developer. HROT (communist-era Czechoslovakia) and
Felvidek (medieval Slovakia) show that a Central European setting with its own identity sells
internationally. No shooter uses Carpathian folk ornament as its visual identity or as a mechanic
(searched "folk horror shooter", "slavic shooter", "slavic folklore").

## Selection criteria and result

A concept had to (1) have comparables reaching thousands of reviews at 90 %+, (2) have a hook no
established game owns, (3) show the hook in a 5-second clip, (4) reach a premium look with
stylised art made by code and real lighting rather than hundreds of hand-made assets, (5) play
well with a controller on Steam Deck, (6) be finishable to 100 % at a fixed, small scope, (7) not
overlap the owner's games in production. Concepts 1 and 2 pass all seven.

## Names

"Sunstead" and "Wardpaint" had no exact match in the Steam store search on 2026-12-22.
Trademarks are not checked; that is open before the store page goes live.

## Sources

- VG Insights, review-to-sales ratio study: https://wp.vginsights.com/?p=468
- Game Developer, using Steam reviews to estimate sales: https://www.gamedeveloper.com/business/using-steam-reviews-to-estimate-sales
- Gamalytic, how to accurately estimate Steam sales: https://gamalytic.com/blog/how-to-accurately-estimate-steam-sales
- Game World Observer, review multiplier 2022: https://gameworldobserver.com/2022/11/15/how-to-count-game-sales-steam-2022-review-multiplier
- Steam Page Analyzer, indie revenue data 2026: https://www.steampageanalyzer.com/blog/indie-game-revenue-data
- Steam Page Analyzer, Steam niches filling fastest 2026 (secondary): https://www.steampageanalyzer.com/blog/steam-niches-2026-filling-fastest
- GameDiscoverCo, who won October 2026's Steam Next Fest: https://newsletter.gamediscover.co/p/who-won-october-2026s-steam-next
- GameDev Reports, GameDiscoverCo results of the October 2026 Next Fest: https://gamedevreports.substack.com/p/gamediscoverco-results-of-the-october
- GameDiscoverCo, Steam Deck's biggest 2026 hits and top genres: https://newsletter.gamediscover.co/p/what-are-steam-decks-biggest-2026
- GameDiscoverCo, how have the genres of hit PC games changed: https://newsletter.gamediscover.co/p/how-have-the-genres-of-hit-pc-games
- Steam store search, tag data and app pages: https://store.steampowered.com
- SteamSpy API: https://steamspy.com/api.php
