# Changelog

## 3.10 – 2026-10-11
* `P/EB` label styled and placed like the original: Arial Black 10, white, right of the engulf arrow,
  vertically centred on it. New input `ComboFontSize` (replaces `ComboTextSize`).
* Defaults now follow the original indicator (side-by-side analysis on US2000 M12):
  `EngulfRule = Original`, `OutsideRule = Original`; tolerances back in **pips** at 2.0
  (`EB_/HM_/RT_/DoubleTB_TolerancePips`). Removes roughly half of the engulf/outside arrows that the
  original never showed.
* Combos are now **sequences over consecutive bars** (`P/EB` = pin, then engulf on the next bar;
  `PB+EB` = same bar). Previously both had to be on the same bar, so `P/EB` almost never appeared.
* `EB_SkipIfOutside` (default on): no engulf arrow on a bar already marked as an outside bar.
* Outside bars accept equal highs/lows (`>=`, `<=`), as the original does.
* Robustness: price arrays explicitly non-series; alerts no longer lost when the chart reaches
  "Max bars in chart"; combo text no longer used in resource names; image creation failures logged.
* Bar-size filters renamed `MinBarHeightPips` / `MaxBarHeightPips`, **off by default** – the original's
  100000-pip maximum hid every large candle on indices.
* `EngulfRule` / `OutsideRule` also offer the EngulfingOutsideScanner rules and an "Either" mode.

## 3.00 – 2026-10-10
* Arrows redrawn as self-made anti-aliased bitmaps (`OBJ_BITMAP`) pinned to the wick tip. The gap is
  baked into the image in pixels, so the distance to the candle is identical on every timeframe and zoom.
  Replaces the `DRAW_ARROW` buffers of v2, whose Wingdings glyph size could only be guessed.
* New inputs `ArrowStyle` (filled/outline), `ArrowSizeByLevel`, `ArrowMinPx`, `ArrowMaxPx`,
  `ArrowGapPx`, `ArrowStackGapPx`; hover tooltips; combo text baked into the image.
* (Tried and reverted the same day: anchoring arrows outside Bollinger Bands.)

## 2.00 – 2026-10-10
* First rebuild from the original's inputs and screenshots: indicator buffers with pixel
  `PLOT_ARROW_SHIFT`, incremental calculation, closed-bar signals, prefix-based object cleanup,
  legend, alerts (popup/push/e-mail/CSV).
* Known issues fixed later: guessed glyph sizes (v3), engulf tolerance as % of range too strict at 2 and
  too loose at 10 (3.10 → pips), inherited `MaxBarHeight` hiding big index candles (3.10).

## Original (third-party, not included)
Object-based arrows refreshed every minute, price-based vertical spacing, hollow Wingdings arrows.
Inputs used as the specification: see README "Inputs reference" and the dropped-inputs note.
