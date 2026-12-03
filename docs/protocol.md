# Validation protocol

Fixed on 26 October 2026, before the first optimisation was launched ([specification 1.4, section 14](journal/2026-10-27-specification-1.4.md#14-optimisation-14)). The scoring function was corrected twice on 27 October, after control replays and before the run (builds 27b and 27c). One counting rule was added on 4 November, during the run: passes with identical results count once. All three changes are recorded in the journal.

## Data and tester

| | |
|---|---|
| Engine | MetaTrader 5 Strategy Tester, MetaQuotes-Demo history, M5 chart, "1 minute OHLC" model |
| Search | Genetic optimisation, custom criterion ("Custom max") = the judge below |
| In-sample | 1 Jan 2019 → 30 Jun 2024 |
| Forward | 1 Jul 2024 → 30 Apr 2026 |
| Reserve | 1 May 2026 → 23 Oct 2026, never used in any optimisation |
| Markets | One run per market: EURUSD first, then gold (XAUUSD) |
| Confirmation | Finalists re-run with "Every tick based on real ticks" |

## The judge (`OnTester`)

- **R** of a closed position = net result (profit + commission + swap) ÷ target risk (1 % of initial capital).
- **Score** = mean(R) ÷ sd(R) × √N, the t-statistic of the expectancy per trade.
- Fewer than 12 trades per year: score = −100 + 10 × N ÷ minimum. It always ranks below a real score and still gives the genetic algorithm a slope. (A first version returned 0, which the algorithm preferred to any negative score.)
- Drawdown is not in the score. A cut-off at 10 R made almost every pass score 0 and flattened the search. Drawdown is exported and judged at the end.
- **Costs**: the demo server charges no commission, so the judge charges FTMO's: $5 per lot round turn on currency pairs, 0.0014 % of volume round turn on other markets (tariff of 25 Sep 2025). The EURUSD spread is 0 in this history and is not counted.

## Optimised settings (11)

| Setting | Input | Range |
|---|---|---|
| Maximum age of an entry zone | `InpZoneMaxAgeH` | 12–168 h, step 12 |
| Zones that block the path to target | `InpRoute` | D1 / D1 and H4 / none |
| Target ratio | `InpTargetR` | 1.5–5 R, step 0.5 |
| Funnel | `InpFunnel` | on / off |
| Market order when price is already in the zone | `InpMarketInZone` | yes / no |
| Entry timeframes | `InpEntryUnits` | M5–H1 / M15–H1 / M15 and M30 |
| Stop margin multiplier | `InpMarginMult` | 0.5–2, step 0.25 |
| Break-even trigger | `InpBeAtR` | 0 (none) to 2 R, step 0.5 |
| Trailing stop | `InpTrail` | entry timeframe / H1 / none |
| Half position closed at | `InpPartialAtR` | 0 (none) to 4 R, step 1 |
| Full exit at the opposite zone | `InpExitOpposite` | yes / no |

**Fixed**: the candlestick patterns and the impulse rule (measured on the reference trades), the direction rule, zone and stop bounds per market, risk per trade and the safeguards. Their definitions and default values are not published.

## Export

Each pass sends its statistics to the terminal through MT5 frames: N, sum of R, expectancy, standard deviation, profit factor, drawdown in R, costs in R, share of positive months, score, first and last dates, and R month by month. The terminal writes one CSV line per pass with its settings. This is what the verdict is computed from.

## Verdict: four tests, all required

| # | Test | Pass condition |
|---|---|---|
| 1 | **Forward** | Walk-forward efficiency ≥ 0.5: mean(R) ÷ sd(R) in the forward period keeps at least half of its in-sample value, on each market |
| 2 | **Plateau** | Every neighbour (one step on one setting) keeps ≥ 70 % of the candidate's score |
| 3 | **PBO** | Probability of backtest overfitting < 20 %, by combinatorially symmetric cross-validation (CSCV) on the monthly R of all passes |
| 4 | **Reserve** | Positive expectancy on each market in the sealed reserve; same test on GBPUSD with the EURUSD bounds; count how many reference trades are reproduced |

Passes with identical results count once, for the plateau, the PBO and the number of sets tested. With `InpRoute` = none, `InpTargetR` changes no trade, which gives 54 such groups (rule added on 4 November, during the run).

## Outcome

- **All four pass**: risk per trade is set so that the largest drawdown in R (in-sample, forward, reserve) fits the prop-firm limit, then one month of signals on a demo account, then automatic trading on demo.
- **Otherwise**: this family of rules has no edge on these markets. Change the family, not the settings.

## Applied to EURUSD (9 Nov 2026)

Failed tests 1 and 3; tests 2 and 4 were not reached. Details in [the verdict](journal/2026-11-09-verdict-optimisation-eurusd.md).
