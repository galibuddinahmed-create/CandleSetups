# Development notes

Everything needed to change CandleSetups safely later: architecture, the MT5 pitfalls
that already caused bugs, and how the original indicator was reverse-engineered.

## Build & deploy

```powershell
powershell -ExecutionPolicy Bypass -File tools\deploy.ps1            # compile + install everywhere + Documents
powershell -ExecutionPolicy Bypass -File tools\deploy.ps1 -CompileOnly
```

The script auto-detects `MetaEditor64.exe` under `C:\Program Files\*\` (any broker's MT5 works,
they share the compiler). Manual equivalent:

```powershell
& "C:\Program Files\<Broker> MT5 Terminal\MetaEditor64.exe" /compile:"<repo>\CandleSetups.mq5" /log:"$env:TEMP\c.log"
Get-Content "$env:TEMP\c.log" -Encoding Unicode   # look for "Result: 0 errors, 0 warnings"
```

Terminals found on this PC (data folders under `%APPDATA%\MetaQuotes\Terminal\<hash>\MQL5\Indicators`):
LiteFinance, Ultima Markets, FTMO Global Markets, Fusion Markets, City Traders Imperium.
MT4 terminals (Exness, IC Markets, JustMarkets) are skipped – MQL5 only.

Keep the source compiling with **0 errors, 0 warnings**, and bump `#property version` on every release
(and add a `CHANGELOG.md` entry).

## Architecture (CandleSetups.mq5)

```
OnInit        parse inputs (pattern on/off, colours, MustFollow masks, combos, level thresholds),
              purge CSP_ objects (template leftovers), draw legend
OnCalculate   ArraySetAsSeries(false) on all price arrays (index 0 = oldest)
              prev_calculated == 0 -> full recalc of the last LookbackBars bars
              else                 -> re-evaluate from prev_calculated-1 (the bar that just closed + new ones)
              per bar: ProcessBar(i) unless it is the forming bar (ShowOnCurrentBar=false)
              new bar -> FireAlerts(last-1)
ProcessBar    Detect() raw pattern bitmasks -> global filters -> MustFollow -> level -> PutStack()
Detect        all pattern rules, returns bull/bear bitmasks (bit = EPat)
PutStack      one OBJ_BITMAP per bar+direction, anchored ANCHOR_UPPER at the low (bull)
              or ANCHOR_LOWER at the high (bear); image comes from StackResource()
StackResource renders the arrow stack (+ combo label) into an ARGB array once per unique
              (direction, level, mask, combo) and caches it with ResourceCreate("::CSP_R...")
RenderArrow   7-point arrow polygon, 4x4 supersampled anti-aliasing, filled or outline
ComboString   combos = sequences over consecutive bars, checked against g_fin[] (final masks)
```

State arrays per bar: `g_raw[][2]` (raw masks, used by MustFollow), `g_fin[][2]` (displayed masks,
used by combos/alerts), `g_lev[][2]` (level). Object names: `CSP_A<dir>_<bartime>` (arrows),
`CSP_H_<bartime>` (candle height), `CSP_L<n>` (legend). Resources: `::CSP_R<dir>_<lev>_<mask>_<comboHash>`.

## MT5 pitfalls (each one bit us – keep these)

1. **Saved inputs override new defaults.** MT5 stores input values per chart and in templates.
   Changing a default in code does NOT reach charts that already have the indicator.
   When a default or the meaning of an input changes, **rename the input**
   (done for `*_TolerancePips`, `EngulfRule`, `OutsideRule`, `ComboFontSize`, `Min/MaxBarHeightPips`).
   Users must remove + re-add the indicator and re-save templates.
2. **OnCalculate array direction is not guaranteed.** MetaQuotes docs: call `ArraySetAsSeries()`
   unconditionally. The code sets all price arrays to non-series (index 0 = oldest).
3. **`prev_calculated` resets to 0** on history changes and on every new bar once the chart hits
   *Max bars in chart*. Never gate alerts on `prev_calculated > 0`; the code uses `g_lastBarTime`.
4. **Don't put user text in resource names.** `ResourceCreate` documents no character rules; the combo
   text ("P/EB") is hashed instead. Failures are printed to the Experts log.
5. **OBJ_BITMAP size**: `OBJPROP_XSIZE/YSIZE` must not exceed the image or nothing is drawn.
   `OBJPROP_ANCHOR` (ANCHOR_UPPER / ANCHOR_LOWER) pins the image edge exactly to the price.
6. **Why not `DRAW_ARROW` buffers** (version 2): Wingdings glyph size per width is unknown, so the
   `PLOT_ARROW_SHIFT` pixel offset could only be guessed -> spacing looked wrong at some sizes.
   Self-drawn bitmaps give exact pixels. DPI: pixel inputs are multiplied by `TERMINAL_SCREEN_DPI/96`.
7. **Pips on indices**: pip = point on 2-digit symbols (0.01 on US2000/JPN225). Pip-based inputs are
   tiny there (2 pips = 0.02) and huge limits like 100000 pips are only ~1000 points.
8. **Template leftovers**: everything we create starts with `CSP_` and is deleted in OnInit/OnDeinit.

## How the original was reverse-engineered

Only the original's input list and screenshots were available (no source). Method: put both indicators
on the same chart (US2000 M12, JPN225 H12, EURAUD H6), extract every candle (OHLC in pixels) and every
arrow (colour, direction, size) from the screenshots with a small Python/Pillow script, and test candidate
rules bar by bar.

Findings (2026-10-11, US2000 M12 side-by-side):

| Question | Evidence | Conclusion |
|---|---|---|
| Engulf tolerance unit | All 12 bars the original marks have **zero** body shortfall; all 11 extras mine marked with a 10 %-of-range tolerance had 2–7 px shortfall. | `EB_Tolerance 2.0` is in **pips** (≈ no gap). Same unit assumed for HM/RT/DT. |
| Engulf rule | Original skipped bars whose body covers the previous body but close isn't near the end. | Original = body cover + close within 40 % + size ratio (`EngulfRule=Original`). |
| EB on outside bars | 4 of 4 outside bars showed only the white arrow, never white + yellow. | `EB_SkipIfOutside=true`. |
| Equal highs/lows | Original drew a white arrow on a bar with an equal low and higher high. | Outside bar uses `>=` / `<=`. |
| Outside bar close | Original's outside bars all close in the outer 40 %. | `OutsideRule=Original`. |
| `P/EB` meaning | In 3 different screenshots the label sits where a pin bar is followed by an engulf on the **next** bar. | Combos are bar sequences; `/` = next bar, `+` = same bar. Label right of the EB arrow, Arial Black 10, white. |
| Few signals on JPN225 | Original showed almost nothing on large H12 candles. | Caused by its `MaxBarHeight=100000` pips (≈1000 index points). Kept **off** here on purpose. |
| Pins / hanging men / rail tracks | Positions matched the original closely. | Rules kept. |

Still unknown / approximated: the original's level (arrow size) algorithm; its pip definition on indices;
whether it evaluates the forming bar (it appears to; CandleSetups does not, to avoid repainting).

## Ideas for later

* Ctrl+click a candle to print why it did/didn't signal (rule-by-rule) – useful for "why wasn't this marked?".
* Infer the original's level algorithm from more side-by-side screenshots.
* Optional "match original exactly" preset (incl. `MaxBarHeightPips=100000`, evaluate forming bar).
* Multi-symbol/timeframe scanner panel using the same `Detect()` rules.
