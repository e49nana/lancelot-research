# Changelog

Build history of the Lancelot Expert Advisor, from the history kept in its manual. Every build was delivered as a separate archive (56 archives, from 3 to 27 October 2026). Only the last one, 27c, is published, with its strategy core removed (see the [README](README.md#what-is-published)). The entries below describe what changed, without the rule values.

Builds 19a, 19b, 20a, 20b, 20f and 20i have no entry in the history.

## 27 October 2026 (specification 1.4)

- **27c**: the test matches a real account. Pending orders are withdrawn before each session close and not placed in the first minutes after the re-open (the gold re-open candle artefact). The FTMO commission is charged in the judge and the export. The position key is read from the opening deal, so the trailing stop survives a partial close. Friday close follows the observed end of quotes.
- **27b**: judge corrected after the control replay. Below the minimum number of trades the score is very low instead of 0, and drawdown no longer cuts the score (it is exported and judged at the verdict). Tester settings move from `.set` to `.ini` files, one per test. Same day: the leverage was written in a format the tester read as 1:1, which gave a run with zero trades; fixed.
- **27a**: after the 26 October replay. Position size computed from the symbol's real profit (`OrderCalcProfit`); gold positions had been about 10× too large. Entry zones expire after a maximum age. Eleven settings become optimisable, with a custom judge (`OnTester`) and an export of every pass through MT5 frames. Tester: no timer without visual mode, no files during an optimisation, globals reset at every pass.

## 23 October 2026 (specifications 1.1 to 1.3)

- **23b**: rule values calibrated on the reference trades (zone boxes per pattern, impulse window, stop margin and bounds per market, entry timeframes). Funnel becomes a setting. Several charts can run Lancelot, each trading its own market, with hand-over after 15 seconds. Simulator: two-click confirmation when a safeguard blocks. The last trade is drawn like the reference captures.
- **23a**: complete redesign. A daily plan (direction, long-term and intermediate zones, opposite levels, targeted imbalances, news), saved to a file and reloaded on restart; direction can be corrected from the PLAN panel. Significant zones only, impulse required for an entry. Orders, management and limits rewritten; the same management in SIGNAL and AUTO. ANALYSIS view behind a button. Settings reminder at start-up; inputs with no effect removed. One replay per market in the tester.

## 22 October 2026

- **22f**: the simulator becomes the decision centre (verdict, first missing rule, the trade, risk, actions). Trades drawn like the reference captures. "Hide" button for all panels. Red warning when inputs from an older build stay on the chart.
- **22e**: essential view as a funnel, from the highest timeframe down (display only). Simulator buttons for limit and market orders, managed like Lancelot's own.
- **22d, 22c, 22b, 22a**: lighter chart: imbalances labelled, filled when fresh, two per side and timeframe; broken trendlines and touched levels hidden by default; one past trade by default.

## 21 October 2026

- **21z, 21y**: simulator target always respects the minimum ratio; past trades drawn from zone formation to exit.
- **21x**: the simulator's eight checks follow the rules in force.
- **21w, 21v, 21u, 21t**: past trades drawn at every scan; one panel stack under the table; new ZONES panel and `zones_<symbol>.csv`; DERNIER button shows the last possible trade; the simulator places itself on the most likely entry zone.
- **21s**: trendlines on major pivots; only timeframes at or above the chart's are drawn.
- **21r, 21q, 21p, 21o**: adjacent-candle rule for patterns, checked against annotated reference charts; third code review (logic and appearance).
- **21n, 21m, 21l**: pattern levels and boxes re-read from the reference drawings; zones drawn as levels as in the earlier indicator.
- **21k**: orders placed like the reference trades: limit at the zone edge, untouched zone, no take-profit, exit by the moved stop, second entry on the same zone.
- **21j**: double independent code review: dead buttons, lost trendlines, a possible array-out-of-range crash, orders judged on an incomplete scan.
- **21i**: essential view (useful zones only); dark and light themes.
- **21h**: back to the zone geometry of the earlier indicator.
- **21g**: changes from the 40 measured reference trades: stop, structure trailing stop, two entries per zone.
- **21f**: trendlines persist while intact; fundamentals shown only.
- **21e, 21d**: direction from trendlines only and held during a trade; a pending order stays while its zone is valid; zones recognised by price, not by name.
- **21c**: stop behind the widest confluence zone; stop floor removed.
- **21b**: fixes from the decision-logic audit in one batch (direction holding, zone breaks, order keeping, nested zones).
- **21a**: target at the opposite zone of higher timeframes, otherwise a fixed ratio.

## 20 October 2026

- **20n, 20m, 20l, 20k, 20j**: after the first replay: pending orders kept, optimisation criterion, direction hysteresis, tester in AUTO, common files folder.
- **20h, 20g, 20e**: on-screen SETTINGS panel; every timeframe scanned whatever the chart; TRACK RECORD panel; panel stack; long labels split over two objects.
- **20c, 20d**: rules from the 20 October session; fundamental confirmation of the direction; `plan.csv` before and review after; Telegram queue emptied by the timer.

## 19 October 2026

- **19c**: fixes from the code audit (broker checks, per-symbol counters, incomplete scan at start-up, spaced retries, incremental rendering, silent tester); movable panels; fundamental module F1 to F4; correlation guard.

## 18 October 2026

- **18d**: session filter per symbol; Telegram.
- **18c, 18b, 18a**: version named Z01; position simulator with its own window.

## 15 October 2026

- **15d, 15c, 15b, 15a**: rules from the questionnaire; decision, risk, orders, management, journal and alerts; news filter; M5; measurement against random zones; separate display module.

## 3 October 2026

- **03a**: zone engine taken from the earlier indicator, multi-symbol, theme.
