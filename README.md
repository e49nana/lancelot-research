# Lancelot — testing a discretionary trading method on MetaTrader 5

Lancelot is a MetaTrader 5 Expert Advisor that encodes a discretionary price-action method, and this repository is the research log that tests it. The question is simple: **once the method is written down as rules, does it have an edge after costs?**

The rules come from a discretionary trader who is not named here. His published trades served twice: to calibrate the rules (zone sizes, stop distances, entry timeframes) and as a control set.

## Status (9 November 2026)

**EURUSD: no edge.** The validation protocol was fixed before the optimisation ran, and no parameter set passes it:

| | Result | Pass condition |
|---|---|---|
| Walk-forward efficiency, top 25 settings | −0.8 to −5.9 | ≥ 0.5 |
| Probability of backtest overfitting (CSCV) | 43 % | < 20 % |
| Top 100 in-sample settings profitable out of sample | 0 | — |
| Rank correlation, in-sample vs forward | 0.14 | — |
| Top 25, expectancy before commission | +0.15 R in-sample, −0.06 R forward | — |

3,014 optimisation passes (2,949 distinct settings), all replayed by MT5 on 22 months of unseen data, in 234 hours of wall-clock time on 8 local agents. The in-sample gains came mostly from 2022 and 2023.

![EURUSD verdict: each point is one setting, in-sample against forward; the best in-sample settings all lose out of sample](docs/images/charts/verdict-eurusd.png)

**Next**: a diagnostic before any new rule. All settings share most of their good and bad months (one factor explains 41 % of the variance of monthly results), so the problem sits in what the optimisation did not touch: the daily direction, the zone detection, the entry itself. The diagnostic asks whether the direction predicts the market, and whether entries in zones beat random entries with the same stop. Gold has not been optimised yet. The reserve period (May–October 2026) is still sealed.

## What is published

This is a **public version**. Everything needed to recode the trading method is withheld; everything needed to judge the research is here.

| Published | Withheld |
|---|---|
| The EA's source for the final build (27c): architecture, daily plan, risk and safeguards, broker checks, order management, the optimisation judge and its export, display and simulator | The strategy core: pattern definitions and zone boxes, significance and impulse rules, the direction algorithm, zone selection, entry and stop placement, and every value of these rules. In the code, these functions keep their signature and an empty body |
| The specification, the validation protocol and the nine dated analyses | The same definitions and values, wherever they appeared in the documents |
| Tester reports, the optimisation export, replay journals and plans, files from the live chart | The input values in the reports and `.ini` files; the raw candle exports (they belong to the broker and can be downloaded again) |
| Charts of the optimisation, and screenshots of Lancelot in MT5 | The reference trader's material, the questionnaire on his method, and the 56 build archives (summarised in the [CHANGELOG](CHANGELOG.md)) |

**The published code does not trade**: with the core removed, it finds no zone and places no order.

## The method being tested

- **Direction**: trendlines on the higher timeframes, held until a break of structure.
- **Zones**: candlestick patterns (engulfing, double engulfing, harami); only significant zones are kept on D1 and H4.
- **Entry**: a fresh zone on M5 to H1 in the direction of the trend, with a limit order and a stop set by the zone.
- **Management**: break-even, a trailing stop behind each new zone, a partial close, a full exit at the opposite zone, and positions closed before the weekend on markets that close.
- **Risk**: 1 % per entry, 2 open ideas at most, and a daily stop.

## Validation protocol

Fixed on 26 October 2026, before the run. Summary below; the full version is in [docs/protocol.md](docs/protocol.md).

| Period | Dates | Use |
|---|---|---|
| In-sample | Jan 2019 → Jun 2024 | Genetic optimisation of 11 settings |
| Forward | Jul 2024 → Apr 2026 | Every pass replayed |
| Reserve | May 2026 → Oct 2026 | Never optimised; final check only |

- **Score**: the t-statistic of the expectancy per trade in R, after commission at the FTMO tariff.
- **Verdict**: four tests, all required: walk-forward efficiency ≥ 0.5, a plateau where neighbours keep 70 % of the score, PBO < 20 %, and a positive reserve.
- **If any test fails**: change the family of rules, not the settings.

## Journal

Dated analyses, in French. Each file says at the top what was anonymised or withheld.

| Date | Document | What it found |
|---|---|---|
| 19 Oct | [Code audit](docs/journal/2026-10-19-audit-code.md) | 25 findings on build 19b: orders deleted at start-up, position sizes capped at the broker maximum, blocking network calls |
| 21 Oct | [Decision-logic audit](docs/journal/2026-10-21-audit-decision.md) | The direction was never held (an array that was never assigned), zone breaks were missed during long contacts |
| 21 Oct | [Reference trades](docs/journal/2026-10-21-trades-de-reference.md) | 40 published trades measured: no take-profit on any of the 40, exits by a moved stop, two entries on the same zone in 8 cases |
| 22 Oct | [System analysis](docs/journal/2026-10-22-analyse-systeme.md) | 9,135 lines and 150 inputs; 22 problems, 6 of them blocking; 15 decision changes never replayed |
| 26 Oct | [First replay](docs/journal/2026-10-26-rejeu.md) | 0 of 8 reference trades found; old pending orders blocked new entries 110 of 114 days on EURUSD; gold positions about 10× too large |
| 27 Oct | [Specification 1.4](docs/journal/2026-10-27-specification-1.4.md) | Redesign: a daily plan, values derived from the reference trades, 11 optimisable settings, a judge, a verdict fixed in advance |
| 27 Oct | [Control replay 1](docs/journal/2026-10-27-rejeu-controle-1.md) | Blocking fixed (108 positions instead of 14); default settings lose 28.9 R; a flaw in the score |
| 27 Oct | [Control replay 2](docs/journal/2026-10-27-rejeu-controle-2.md) | Three tester artefacts found and fixed before the optimisation (below) |
| 9 Nov | [EURUSD verdict](docs/journal/2026-11-09-verdict-optimisation-eurusd.md) | Fails the forward and PBO tests |

### Tester artefacts caught before the optimisation

On gold, the default settings first showed +57.2 R in four months. Three artefacts were behind a large part of it:

1. **The re-open candle.** The first M5 candle after gold's daily pause is abnormal 44 times in 104, with a long lower wick and a spread about 5× normal. With one spread per candle, the tester filled buy limits there that a real account would not get: 14 fills, +24.1 R.
2. **No commission.** The demo server charges none. At the FTMO tariff, EURUSD goes from −28.9 R to −40.6 R.
3. **A lost position key.** After a partial close the tester drops the position's comment, so the trailing stop fell back to H1. The 21 gold positions affected made +90.5 R.

After the fix (build 27c), gold made +34.4 R with t = 1.64: not significant over a single four-month rise. All three would have steered the optimisation towards gains a real account would never see.

## Lancelot in MT5

![Daily plan and the simulator's decision panel on EURUSD M5; the rule checklist is blurred](docs/images/screenshots/2026-10-23-daily-plan-simulator.png)

More screenshots in [docs/images/screenshots](docs/images/screenshots): zones on M5, the direction line on D1, the last trade drawn on the chart, the tester graph and the optimisation results.

## Code

`mql5/` mirrors the terminal's `MQL5` folder.

| File | Lines | Role |
|---|---|---|
| `Experts/Lancelot.mq5` | 1,386 | Inputs, events, the optimisation judge (`OnTester`) and the export of every pass through MT5 frames |
| `Include/Lancelot/LCT_Trade.mqh` | 2,854 | Decision, risk, broker checks, orders, management, journal, Telegram |
| `Include/Lancelot/LCT_ZoneEngine.mqh` | 1,560 | Multi-timeframe scan, zone states, calendar, measurement against random zones |
| `Include/Lancelot/LCT_Display.mqh` | 1,944 | Chart drawing and panels |
| `Include/Lancelot/LCT_Plan.mqh` | 918 | Daily plan: file, reload, opposite levels, fundamental filter |
| `Include/Lancelot/LCT_Simulator.mqh` | 833 | Position simulator with the same checks as the EA |
| `Include/Lancelot/LCT_Fundamental.mqh` | 575 | Economic calendar, currency scores, correlations |
| `Include/Lancelot/LCT_Theme.mqh` | 163 | Colours |
| `Scripts/Lancelot/` | | Candle exports used to measure the reference zones and for the diagnostic |
| `Profiles/Tester/` | | The six tester configurations: two control replays, the measurement pass, the two optimisations, the diagnostic |

The 30 withheld functions are marked `[corps retire de la version publique]`. MetaEditor is Windows-only, so compilation is not automated.

## Data

| Folder | Content |
|---|---|
| `data/optimisation-eurusd/` | `opti_EURUSD_20261027_0930.csv`: one line per pass (in-sample and forward), with its settings, statistics and R month by month; the three MT5 result tables exported during the run |
| `data/tester-reports/` | 17 MT5 tester reports, named `symbol_period_result_trades_funnel`; the inputs block is removed |
| `data/replays/` | Journals, plans and daily plans written by Lancelot in the tester, by market; file names start with the build |
| `data/live-chart/` | Plan states, daily plans and the journal of the live demo chart, 27 October to 5 November |

## Reading the journal

- **R**: one unit of risk, the loss at the initial stop. 1 R = 1 % of initial capital.
- **BE**: break-even. **SIGNAL / AUTO**: alert-only and automatic modes.
- **Trader de référence**: the discretionary trader whose method is being tested. **[R-obs]**: a value measured on his trades.
- **Sola**: the author. **[C]**: an inference, to be confirmed.
- Codes such as (C1), (R6), (S2) and (n° 11) refer to the questionnaire and decisions behind the specification; the questionnaire itself is not published.

## Authorship

Built with Claude (Anthropic) as a coding and analysis assistant: the EA's code, the code reviews, the replay analyses and the verdict were drafted with it. The trading rules, the decisions, the test runs and the choice of pass criteria are the author's.

## Related repositories

- [e49nana/lokus-research](https://github.com/e49nana/lokus-research): the same discipline (frozen parameters, sealed holdout, walk-forward) applied to intraday CME micro futures, in Python.
- [e49nana/Algorithmic-trading](https://github.com/e49nana/Algorithmic-trading): open-source MetaTrader 5 and NinjaTrader 8 tools.

## Disclaimer

Trading involves significant risk of loss. This is research, not a trading product. Backtest results describe the past and do not guarantee future results.

## Author and license

**Emmanuel Nana Nana** · B.Sc. Applied Mathematics & Physics, TH Nürnberg · [GitHub](https://github.com/e49nana)

[MIT](LICENSE).

## Repository map

```
lancelot-research/
├── README.md                                                           this page
├── CHANGELOG.md                                                        the 56 builds, 3–27 Oct 2026
├── LICENSE                                                             MIT
├── mql5/                                                               EA source, strategy core removed
│   ├── Experts/
│   │   └── Lancelot.mq5                                                inputs, events, optimisation judge and export
│   ├── Include/
│   │   └── Lancelot/
│   │       ├── LCT_Display.mqh                                         chart drawing and panels
│   │       ├── LCT_Fundamental.mqh                                     calendar, currency scores, correlations
│   │       ├── LCT_Plan.mqh                                            daily plan, file and reload
│   │       ├── LCT_Simulator.mqh                                       position simulator
│   │       ├── LCT_Theme.mqh                                           colours
│   │       ├── LCT_Trade.mqh                                           decision, risk, orders, management, journal
│   │       └── LCT_ZoneEngine.mqh                                      multi-timeframe scan, zone states, measurement
│   ├── Profiles/
│   │   └── Tester/
│   │       ├── Lancelot_1_controle_EURUSD.ini                          control replay, EURUSD
│   │       ├── Lancelot_1_controle_XAUUSD.ini                          control replay, gold
│   │       ├── Lancelot_2_mesure_EURUSD_2025.ini                       measurement pass, 2025
│   │       ├── Lancelot_3_optimisation_EURUSD.ini                      optimisation, EURUSD
│   │       ├── Lancelot_3_optimisation_XAUUSD.ini                      optimisation, gold
│   │       └── Lancelot_4_diagnostic_EURUSD.ini                        diagnostic replay 2019–2026
│   └── Scripts/
│       └── Lancelot/
│           ├── Lancelot_ExportBougies.mq5                              candle export, reference-zone measurement
│           └── Lancelot_ExportBougies_Diag.mq5                         candle export for the diagnostic
├── data/
│   ├── live-chart/                                                     9 files: plans and journal of the live demo chart
│   ├── optimisation-eurusd/
│   │   ├── ReportOptimizer_EURUSD_M5_2019-2026_export_2026-10-28.xml   MT5 result table exported during the run
│   │   ├── ReportOptimizer_EURUSD_M5_2019-2026_export_2026-11-01.xml   MT5 result table exported during the run
│   │   ├── ReportOptimizer_EURUSD_M5_2019-2026_export_2026-11-04.xml   MT5 result table exported during the run
│   │   └── opti_EURUSD_20261027_0930.csv                               one line per pass, in-sample and forward
│   ├── replays/
│   │   ├── EURUSD/                                                     15 replay journals and plans (.csv)
│   │   │   └── before-build-23.10/                                     12 journals and plans, builds 18–22 Oct
│   │   └── XAUUSD/                                                     12 replay journals and plans (.csv)
│   └── tester-reports/                                                 17 files: MT5 tester reports, inputs removed
└── docs/
    ├── images/
    │   ├── charts/
    │   │   ├── optimisation-passes-linked.png                          passes in calculation order
    │   │   ├── optimisation-progress-2026-11-01.png                    optimisation progress, 1 Nov
    │   │   ├── optimisation-progress-2026-11-04.png                    optimisation progress, 4 Nov
    │   │   ├── simulator-preview.png                                   simulator panel, first version
    │   │   └── verdict-eurusd.png                                      EURUSD verdict: in-sample against forward, gains by year
    │   └── screenshots/
    │       ├── 2026-10-22-simulator-trade.png                          simulator and a planned trade
    │       ├── 2026-10-22-zones-m5.png                                 zones on EURUSD M5
    │       ├── 2026-10-23-daily-plan-simulator.png                     daily plan and decision panel
    │       ├── 2026-10-23-weekly-plan.png                              daily plan on a weekly chart
    │       ├── 2026-10-26-direction-d1.png                             direction line on D1
    │       ├── 2026-10-26-last-trade.png                               last trade drawn on the chart
    │       ├── 2026-10-27-tester-graph.png                             tester graph
    │       ├── 2026-10-28-optimisation-passes.png                      MT5 optimisation graph
    │       └── 2026-10-28-optimisation-results.png                     MT5 optimisation results
    ├── journal/
    │   ├── 2026-10-19-audit-code.md                                    code audit of build 19b: 25 findings
    │   ├── 2026-10-21-audit-decision.md                                decision-logic audit of build 21a
    │   ├── 2026-10-21-trades-de-reference.md                           40 reference trades, aggregate measures
    │   ├── 2026-10-22-analyse-systeme.md                               full system analysis before the redesign
    │   ├── 2026-10-26-rejeu.md                                         first replay, Jul–Oct 2026
    │   ├── 2026-10-27-rejeu-controle-1.md                              control replay, EURUSD
    │   ├── 2026-10-27-rejeu-controle-2.md                              control replays; tester artefacts
    │   ├── 2026-10-27-specification-1.4.md                             specification, public version
    │   └── 2026-11-09-verdict-optimisation-eurusd.md                   EURUSD optimisation verdict
    └── protocol.md                                                     validation protocol, fixed 26 Oct 2026
```
