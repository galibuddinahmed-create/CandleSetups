# CandleSetups – price-action setup arrows for MetaTrader 5

A rebuilt, reverse-engineered version of a third-party MT5 candle-pattern indicator
(the one with inputs like `ParameterFile`, `___OUTSIDE_BARS___`, `EB_CloseWithinXpct`,
`Combo1Text = P/EB`). It marks outside bars, engulfing bodies, pin bars, hanging men,
rail tracks, Kong bars, dojis, inside bars and double tops/bottoms with coloured
arrows, plus multi-bar combos such as **P/EB** (pin bar followed by an engulfing bar).

The original had four problems this version fixes:

| Problem in the original | Fix in CandleSetups |
|---|---|
| Laggy: redrew hundreds of chart objects every minute (`RefreshEveryXMins`) | Incremental calculation: only new bars are evaluated; each arrow image is created once and never rebuilt. |
| Left objects behind from templates | Every object/resource uses the prefix `CSP_`, and all of them are deleted when the indicator loads or unloads. |
| Arrows too close on some timeframes, too far on others (offset was in price) | Arrows are self-drawn bitmaps pinned to the wick tip; the gap is in **screen pixels** (`ArrowGapPx`), identical on every timeframe, symbol and zoom. |
| Dated hollow Wingdings arrows | Anti-aliased filled (or outline) arrows, a colour legend, hover tooltips. |

## Files

| File | What it is |
|---|---|
| `CandleSetups.mq5` | Source code (the only file you edit). |
| `CandleSetups.ex5` | Compiled indicator, ready to drop into `MQL5\Indicators`. |
| `tools/deploy.ps1` | Compiles with MetaEditor and installs into every MT5 terminal on the PC (+ Documents). |
| `docs/DEVELOPMENT.md` | Architecture, MT5 gotchas, how the original was reverse-engineered, ideas for later. |
| `CHANGELOG.md` | Version history and why each change was made. |

## Install

**Quick:** copy `CandleSetups.ex5` into the terminal's `MQL5\Indicators` folder
(MT5: *File → Open Data Folder*), then *Navigator → Indicators → Refresh*.

**All terminals at once (recommended):**

```powershell
powershell -ExecutionPolicy Bypass -File tools\deploy.ps1
```

This compiles the source, copies `.mq5` + `.ex5` into every MT5 terminal's
`MQL5\Indicators` folder and into Documents, and verifies each copy.
Use `-NoDocuments` to skip Documents, `-CompileOnly` to just compile.

> **Important after any update:** MT5 keeps the input values saved on each chart and in
> templates. Remove the indicator from the chart and add it again (and re-save templates),
> otherwise old values stay in effect. See *Saved inputs* in `docs/DEVELOPMENT.md`.

## What you see on the chart

* **Arrows** below the bar = bullish setup, above the bar = bearish setup.
  Several setups on one bar stack outward from the wick (max 4).
* **Colour** = pattern (legend bottom-left). **Size** = level 1–5 (see *Levels*).
* **Combo label** (e.g. `P/EB`) in bold white, right of the arrow of the pattern that
  completed the combo.
* **Hover** an arrow for a tooltip: direction, pattern names, level, combo.
* Signals are only evaluated on **closed bars** (no repainting) unless
  `ShowOnCurrentBar = true`.

## Patterns and exact rules

Notation: *range* = high − low, *body* = |close − open|, *body %* = body / range.
"Close in top X %" means `high − close ≤ X % × range` (bottom: `close − low ≤ X % × range`).
*Pip* = 10 × point on 3/5-digit symbols, otherwise 1 point (so 0.01 on 2-digit indices like US2000, JPN225).

| Code | Pattern (default colour) | Bullish rule (bearish is the mirror image) |
|---|---|---|
| **OB** | Outside bar (white) | High ≥ prev high **and** low ≤ prev low, not both equal. Rule set by `OutsideRule`: **Original** (default) = body % within `OB_MinBodyPct…OB_MaxBodyPct` and close in top `OB_CloseWithinXpct` %; **Scanner** = direction from candle colour only; **Either** = union. |
| **EB** | Engulfing body (yellow) | Rule set by `EngulfRule`. **Original** (default): bullish candle, body ≥ `EB_SizeRatioPct` % of prev body, body top ≥ prev body top − tol and body bottom ≤ prev body bottom + tol (tol = `EB_TolerancePips`), close in top `EB_CloseWithinXpct` %, optional `EB_MustBreak` (close above prev high) and `EB_PrevOppColor`. **Close beyond previous open** (= EngulfingOutsideScanner default): prev candle bearish and close > prev open. **Strict** (= scanner strict): prev bearish, open ≤ prev close, close ≥ prev open. **Either** = Close OR Original. With `EB_SkipIfOutside` (default on) a bar already marked as an outside bar gets no EB arrow — the original never doubles them up. |
| **PB** | Pin bar (cornflower blue) | Lower (outer) wick ≥ `PB_MinOuterWickPct` % of range, close in top `PB_CloseWithinXpct` %, low at least `PB_ClearPips` pips below the lowest low of the previous `PB_ClearBars` bars; `PB_CheckColor` = body must not be bearish. |
| **HM** | Hanging man (orange-red) | Bottom of a down-trend: upper (inner) wick ≥ `HM_MinInnerWickPct` %, close in bottom `HM_CloseWithinXpct` %, low ≤ lowest low of previous `HM_MinTrendBars` bars + `HM_TolerancePips`, and close[1] < close[`HM_MinTrendBars`]. (Bearish = classic hanging man at the top of an up-trend.) |
| **RT** | Rail tracks (blue-violet) | Prev bar bearish, this bar bullish, both bodies ≥ `RT_MinBodyPct` % of their range, body sizes differ ≤ `RT_MaxBodyDiffPct` % of the larger, \|open − prev close\| ≤ `RT_TolerancePips`. |
| **KB** | Kong bar (forest green, off by default) | Body (or range if `KB_CompareBody=false`) ≥ `KB_SizeRatioPct` % of the average (or largest, `KB_UseAveHeights=false`) of the previous `KB_LookbackBars` bars; bullish candle; close in top `KB_CloseWithinXpct` %. |
| **DS** | Doji (dark goldenrod, off) | Body ≤ `DojiMaxBodyPct` % of range, body midpoint within the central `DojiCentralPct` % of the range. Direction from the previous candle (after a bearish candle = bullish). |
| **IB** | Inside bar (hot pink, off) | High ≤ prev high and low ≥ prev low. Direction = candle colour. |
| **DT** | Double top/bottom (gray, off) | Within `DoubleTBLookback` bars (skipping the nearest `DoubleTBBarsGap`), a low within `DoubleTB_TolerancePips` of this low with no lower low in between; `DoubleTBWiderClose` = close above that bar's close. |

### Filters applied to every pattern

* `ShowBullishSetups` / `ShowBearishSetups`.
* `StartHour`–`EndHour` (bar open time, server time; wraps past midnight if start > end).
* `MinBarHeightPips` / `MaxBarHeightPips` – **0 = off (default)**. The original used 5 / 100000;
  on indices 100000 pips is only ~1000 points, which hid every big candle (see `CHANGELOG.md`).
* `ShowFollowSameColor` / `ShowFollowOppColor` – setup bar same/opposite colour to the previous bar (ignored if either is a doji).
* `*_MustFollow` (per pattern and direction) – comma list of codes, e.g. `PB,IB`: the previous bar must have one of those setups (any direction).
* `ShowMinLevelArrows` / `ShowMaxLevelArrows` – level filter.

### Levels (arrow size)

Level 1–5 measures how significant the setup's extreme is. For a bullish setup, take the
lower low of this bar and the previous bar, then count consecutive earlier bars whose lows
are all higher. `LevelThresholds = "3,6,12,24"`: ≥ 3 bars → level 2, ≥ 6 → 3, ≥ 12 → 4, ≥ 24 → 5.
Only bars to the left are used, so levels never repaint. Arrow height scales from
`ArrowMinPx` (level 1) to `ArrowMaxPx` (level 5); `ArrowSizeByLevel = false` makes all arrows the same size.
*(The original's exact level algorithm is unknown; this is an approximation.)*

### Combos

`Combo1Text`…`Combo3Text` define both the rule and the label:

* `/` separates **consecutive bars**, oldest first: `P/EB` = pin bar, then an engulfing bar on the next candle (same direction). This matches how the original places `P/EB`.
* `+` joins patterns on the **same bar**: `PB+EB`.
* Codes: `OB`(`O`), `EB`(`E`), `PB`(`P`), `HM`(`H`), `RT`(`R`), `KB`(`K`), `DS`(`D`,`DJ`), `IB`(`I`), `DT`(`DB`,`DTB`). Up to 4 steps.

Label style: `ComboTextFont` (Arial Black), `ComboFontSize` (10), `ComboTextColor` (white).
`ComboAlertsOnly = true` alerts only when a combo completes.

## Inputs reference (defaults)

| Group | Inputs |
|---|---|
| General | `LookbackBars=500` (0 = all), `ShowOnCurrentBar=false`, `ShowBullishSetups`, `ShowBearishSetups`, `ShowFollowSameColor`, `ShowFollowOppColor`, `StartHour=0`, `EndHour=23`, `MinBarHeightPips=0`, `MaxBarHeightPips=0` |
| Arrows & layout | `ShowMinLevelArrows=1`, `ShowMaxLevelArrows=5`, `LevelThresholds="3,6,12,24"`, `ArrowStyle=Filled`, `ArrowSizeByLevel=true`, `ArrowMinPx=11`, `ArrowMaxPx=21`, `ArrowGapPx=4`, `ArrowStackGapPx=2`, `ShowLegend=true`, `ShowCandleHeight=false` |
| Alerts | `ChartAlerts=true`, `PushAlerts=false`, `EmailAlerts=false`, `EmailSubject`, `OutputFile=""` (CSV in `MQL5\Files`) |
| Outside bars | `OB_Show`, `OutsideRule=Original`, `OutsideBarColor`, `OB_CloseWithinXpct=40`, `OB_MinBodyPct=0`, `OB_MaxBodyPct=100`, `Bull/BearOB_MustFollow` |
| Engulfing | `EB_Show`, `EB_SkipIfOutside=true`, `EngulfRule=Original`, `EngulfBodyColor`, `EB_CloseWithinXpct=40`, `EB_MinBodyPct=0`, `EB_MaxBodyPct=100`, `EB_SizeRatioPct=100`, `EB_TolerancePips=2`, `EB_MustBreak=false`, `EB_PrevOppColor=false`, `Bull/BearEB_MustFollow` |
| Pin bars | `PB_Show`, `PinBarColor`, `PB_CloseWithinXpct=50`, `PB_MinOuterWickPct=50`, `PB_ClearBars=5`, `PB_ClearPips=10`, `PB_CheckColor=false`, `Bull/BearPB_MustFollow` |
| Hanging men | `HM_Show`, `HangManColor`, `HM_CloseWithinXpct=50`, `HM_MinInnerWickPct=50`, `HM_MinTrendBars=5`, `HM_TolerancePips=2`, `Bull/BearHM_MustFollow` |
| Rail tracks | `RT_Show`, `RailTrackColor`, `RT_MinBodyPct=60`, `RT_MaxBodyDiffPct=20`, `RT_TolerancePips=2`, `Bull/BearRT_MustFollow` |
| Kong bars | `KB_Show=false`, `KongBarColor`, `KB_CloseWithinXpct=40`, `KB_MinBodyPct`, `KB_MaxBodyPct`, `KB_SizeRatioPct=125`, `KB_LookbackBars=25`, `KB_UseAveHeights=true`, `KB_CompareBody=true`, `Bull/BearKB_MustFollow` |
| Dojis | `DS_Show=false`, `DojiColor`, `DojiMaxBodyPct=5`, `DojiCentralPct=100`, `Bull/BearDS_MustFollow` |
| Inside bars | `IB_Show=false`, `InsideBarColor`, `Bull/BearIB_MustFollow` |
| Double tops/bottoms | `DT_Show=false`, `DoubleTBColor`, `DoubleTB_TolerancePips=2`, `DoubleTBLookback=5`, `DoubleTBBarsGap=0`, `DoubleTBWiderClose=false` |
| Combos | `ShowCombos=true`, `ComboAlertsOnly=false`, `ComboTextFont="Arial Black"`, `ComboFontSize=10`, `ComboTextColor=White`, `Combo1Text="P/EB"`, `Combo2Text`, `Combo3Text` |

Inputs of the original that were dropped: `ParameterFile`, `RefreshEveryXMins` (not needed),
`VerticalSpacing`, `ArrowSymbolBelow/Above/Width` and `DoubleTBSymbol*` (replaced by the pixel-exact arrow inputs).

## Alerts

Fired once when a bar closes with a setup (never on the initial history load):
`US2000 M12 BULLISH: EB (level 3)  [P/EB]` via popup / push / e-mail.
`OutputFile` appends CSV rows: time, symbol, timeframe, BULL/BEAR, codes, level, combo.

## Relationship to EngulfingOutsideScanner

`EngulfingOutsideScanner.mq5` (separate tool, not in this repo) scans all Market Watch symbols for
engulfing/outside bars. Its rules are available here as `EngulfRule = Close beyond previous open / Strict`
and `OutsideRule = Scanner`; `Either` = scanner rule OR original rule. Defaults follow the original indicator,
which is stricter than the scanner.

## Troubleshooting

* **A setting change or update has no effect** → remove and re-add the indicator; re-save templates.
* **A bar isn't marked** → check, in order: the bar is closed; `MinBarHeightPips`/`MaxBarHeightPips`; the
  rule mode (`EngulfRule`/`OutsideRule`); tolerances are in pips (on 2-digit indices 2 pips = 0.02);
  `EB_SkipIfOutside` (the bar may carry a white outside-bar arrow instead).
* **Arrow images fail to draw** → the reason is printed in the *Experts* tab (`could not create arrow image`).
