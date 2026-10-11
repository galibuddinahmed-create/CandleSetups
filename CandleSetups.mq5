//+------------------------------------------------------------------+
//|                                                CandleSetups.mq5  |
//|  Price-action setup arrows, rebuilt:                              |
//|   - each signal is ONE small self-drawn bitmap pinned to the wick |
//|     tip. The gap is baked into the image in exact pixels, so the  |
//|     distance to the candle is identical on every timeframe, symbol|
//|     and zoom level (no font-glyph size guessing).                 |
//|   - objects are created once per signal and never rebuilt -> no   |
//|     lag; all carry one prefix and are purged on load/unload, so   |
//|     templates can't leave stale arrows behind                     |
//|   - incremental calculation, closed bars only -> no repainting    |
//+------------------------------------------------------------------+
#property copyright   "Rebuilt 2026"
#property version     "3.10"
#property description "Outside / Engulfing / Pin / Hanging man / Rail tracks / Kong / Doji / Inside / Double top-bottom setups."
#property description "Arrows are pixel-exact bitmaps: same distance from the candle on every timeframe."
#property indicator_chart_window
#property indicator_buffers 0
#property indicator_plots   0

#define NPAT   9                    // number of patterns
#define NLEV   5                    // arrow size levels
#define NSLOT  4                    // max arrows stacked on one side of a bar
#define PFX    "CSP_"               // prefix of every object/resource we create

enum EPat { P_OB, P_EB, P_PB, P_HM, P_RT, P_KB, P_DS, P_IB, P_DT };
string PCODE[NPAT] = {"OB","EB","PB","HM","RT","KB","DS","IB","DT"};
string PNAME[NPAT] = {"Outside","Engulf","Pin","Hang man","Rail tr.","Kong","Doji","Inside","Dbl T/B"};

//--- General -------------------------------------------------------
input group "General"
input int    LookbackBars        = 500;      // Bars to scan (0 = all history)
input bool   ShowOnCurrentBar    = false;    // Evaluate the still-forming bar (repaints)
input bool   ShowBullishSetups   = true;
input bool   ShowBearishSetups   = true;
input bool   ShowFollowSameColor = true;     // Setup bar same color as previous bar
input bool   ShowFollowOppColor  = true;     // Setup bar opposite color to previous bar
input int    StartHour           = 0;        // Session start hour (bar open, server time)
input int    EndHour             = 23;       // Session end hour (wraps past midnight if < start)
input double MinBarHeightPips    = 0;        // Min bar range in pips (0 = off)
input double MaxBarHeightPips    = 0;        // Max bar range in pips (0 = off)

input group "Arrows & layout"
input int    ShowMinLevelArrows  = 1;        // Lowest level shown (1..5)
input int    ShowMaxLevelArrows  = 5;        // Highest level shown (1..5)
input string LevelThresholds     = "3,6,12,24"; // Swing bars needed for level 2,3,4,5
enum EArrowStyle { STYLE_FILLED = 0,  // Filled
                   STYLE_OUTLINE = 1  // Outline (hollow)
                 };
input EArrowStyle ArrowStyle     = STYLE_FILLED;
input bool   ArrowSizeByLevel    = true;     // false = every arrow the same size
input int    ArrowMinPx          = 11;       // Arrow height at level 1 (px)
input int    ArrowMaxPx          = 21;       // Arrow height at level 5 (px)
input int    ArrowGapPx          = 4;        // Gap between wick tip and nearest arrow (px)
input int    ArrowStackGapPx     = 2;        // Gap between stacked arrows (px)
input bool   ShowLegend          = true;
input bool   ShowCandleHeight    = false;    // Range (pips) label on signal bars

input group "Alerts"
input bool   ChartAlerts         = true;
input bool   PushAlerts          = false;
input bool   EmailAlerts         = false;
input string EmailSubject        = "MT5 chart setup:";
input string OutputFile          = "";       // CSV log in MQL5\Files (empty = off)

//--- Patterns ------------------------------------------------------
// All *_TolerancePips values are in pips, exactly like the original indicator.
enum EOutsideRule { OB_RULE_ANY     = 0,  // Either: scanner rule OR original rule (most signals)
                    OB_RULE_SCANNER = 1,  // Higher high + lower low, direction = candle colour (same as scanner)
                    OB_RULE_TUNED   = 2   // Original: close near the end, uses the OB_ settings below
                  };
input group "Outside bars"
input bool   OB_Show             = true;
input EOutsideRule OutsideRule   = OB_RULE_TUNED;
input color  OutsideBarColor     = clrWhite;
input double OB_CloseWithinXpct  = 40.0;
input double OB_MinBodyPct       = 0.0;
input double OB_MaxBodyPct       = 100.0;
input string BullOB_MustFollow   = "";
input string BearOB_MustFollow   = "";

enum EEngulfRule { EB_RULE_ANY   = 3,   // Either: scanner rule OR original rule (most signals)
                   EB_RULE_CLOSE = 0,   // Close beyond previous open (same as scanner)
                   EB_RULE_BODY  = 1,   // Strict: body engulfs previous body (scanner strict)
                   EB_RULE_TUNED = 2    // Original: full body cover, uses the EB_ settings below
                 };
input group "Engulfing bodies"
input bool   EB_Show             = true;
input bool   EB_SkipIfOutside    = true;     // No engulf arrow on a bar already marked as an outside bar
input EEngulfRule EngulfRule     = EB_RULE_TUNED;
input color  EngulfBodyColor     = clrYellow;
input double EB_CloseWithinXpct  = 40.0;
input double EB_MinBodyPct       = 0.0;
input double EB_MaxBodyPct       = 100.0;
input int    EB_SizeRatioPct     = 100;
input double EB_TolerancePips    = 2.0;
input bool   EB_MustBreak        = false;    // Close beyond previous bar's high/low
input bool   EB_PrevOppColor     = false;    // Previous bar must be opposite color
input string BullEB_MustFollow   = "";
input string BearEB_MustFollow   = "";

input group "Pin bars"
input bool   PB_Show             = true;
input color  PinBarColor         = clrCornflowerBlue;
input double PB_CloseWithinXpct  = 50.0;
input double PB_MinOuterWickPct  = 50.0;
input int    PB_ClearBars        = 5;        // Nose must clear this many prior bars
input int    PB_ClearPips        = 10;       // ...by at least this many pips
input bool   PB_CheckColor       = false;    // Body color must match direction
input string BullPB_MustFollow   = "";
input string BearPB_MustFollow   = "";

input group "Hanging men"
input bool   HM_Show             = true;
input color  HangManColor        = clrOrangeRed;
input double HM_CloseWithinXpct  = 50.0;
input double HM_MinInnerWickPct  = 50.0;
input int    HM_MinTrendBars     = 5;
input double HM_TolerancePips    = 2.0;
input string BullHM_MustFollow   = "";
input string BearHM_MustFollow   = "";

input group "Rail tracks"
input bool   RT_Show             = true;
input color  RailTrackColor      = clrBlueViolet;
input double RT_MinBodyPct       = 60.0;
input double RT_MaxBodyDiffPct   = 20.0;
input double RT_TolerancePips    = 2.0;
input string BullRT_MustFollow   = "";
input string BearRT_MustFollow   = "";

input group "Kong bars"
input bool   KB_Show             = false;
input color  KongBarColor        = clrForestGreen;
input double KB_CloseWithinXpct  = 40.0;
input double KB_MinBodyPct       = 0.0;
input double KB_MaxBodyPct       = 100.0;
input int    KB_SizeRatioPct     = 125;
input int    KB_LookbackBars     = 25;
input bool   KB_UseAveHeights    = true;     // true = vs average, false = vs largest
input bool   KB_CompareBody      = true;     // true = bodies, false = full ranges
input string BullKB_MustFollow   = "";
input string BearKB_MustFollow   = "";

input group "Dojis"
input bool   DS_Show             = false;
input color  DojiColor           = clrDarkGoldenrod;
input double DojiMaxBodyPct      = 5.0;
input double DojiCentralPct      = 100.0;
input string BullDS_MustFollow   = "";
input string BearDS_MustFollow   = "";

input group "Inside bars"
input bool   IB_Show             = false;
input color  InsideBarColor      = clrHotPink;
input string BullIB_MustFollow   = "";
input string BearIB_MustFollow   = "";

input group "Double tops / bottoms"
input bool   DT_Show             = false;
input color  DoubleTBColor       = clrGray;
input double DoubleTB_TolerancePips = 2.0;
input int    DoubleTBLookback    = 5;
input int    DoubleTBBarsGap     = 0;
input bool   DoubleTBWiderClose  = false;

input group "Candle combos (P/EB = pin then engulf on next bar; PB+EB = same bar)"
input bool   ShowCombos          = true;
input bool   ComboAlertsOnly     = false;
input string ComboTextFont       = "Arial Black";
input int    ComboFontSize       = 10;       // Same as the original
input color  ComboTextColor      = clrWhite;
input string Combo1Text          = "P/EB";
input string Combo2Text          = "";
input string Combo3Text          = "";

//--- state ---------------------------------------------------------
bool   g_on[NPAT];
color  g_col[NPAT];
int    g_mfBull[NPAT], g_mfBear[NPAT];
#define MAXSTEP 4
int    g_comboStep[3][MAXSTEP];     // combo k = pattern masks on consecutive bars, oldest first
int    g_comboLen[3];
string g_comboText[3];
int    g_thr[];
double g_pip;
double g_dpi;
int    g_raw[][2];                  // raw pattern masks per bar [bull,bear] (for MustFollow)
int    g_fin[][2];                  // final displayed masks per bar
int    g_lev[][2];
datetime g_lastBarTime = 0;
string g_res[];                     // bitmap resources created so far (cache)

//+------------------------------------------------------------------+
//| Arrow geometry (physical pixels)                                  |
//+------------------------------------------------------------------+
int ArrowH(int lev)
{
   double px = ArrowSizeByLevel ? ArrowMinPx + (ArrowMaxPx-ArrowMinPx)*(lev-1)/(double)(NLEV-1)
                                : (ArrowMinPx+ArrowMaxPx)/2.0;
   return (int)MathMax(6, MathRound(px*g_dpi));
}

int ArrowW(int lev)
{
   int w = (int)MathRound(ArrowH(lev)*0.8);
   return w%2 == 0 ? w+1 : w;      // odd width -> sits exactly centred on the bar
}

//+------------------------------------------------------------------+
//| Tiny anti-aliased rasteriser for the arrow shape                  |
//+------------------------------------------------------------------+
bool InPoly(double x, double y, const double &vx[], const double &vy[], int n)
{
   bool in = false;
   for(int a=0, b=n-1; a<n; b=a++)
      if(((vy[a] > y) != (vy[b] > y)) && x < (vx[b]-vx[a])*(y-vy[a])/(vy[b]-vy[a]) + vx[a])
         in = !in;
   return in;
}

double SegDist(double px, double py, double ax, double ay, double bx, double by)
{
   double dx = bx-ax, dy = by-ay, len = dx*dx + dy*dy;
   double t  = len > 0 ? MathMax(0.0, MathMin(1.0, ((px-ax)*dx + (py-ay)*dy)/len)) : 0.0;
   double qx = ax + t*dx - px, qy = ay + t*dy - py;
   return MathSqrt(qx*qx + qy*qy);
}

color Shade(color c, double f)
{
   int r = (int)(( c        & 0xFF)*f), g = (int)(((c >> 8) & 0xFF)*f), b = (int)(((c >> 16) & 0xFF)*f);
   return (color)(r | (g << 8) | (b << 16));
}

// draws one arrow into img (width W) inside the box [x0, x0+aw) x [y0, y0+ah)
void RenderArrow(uint &img[], int W, int x0, int y0, int aw, int ah, bool up, color clr)
{
   double cx = aw/2.0, hw = aw/2.0, hh = ah*0.56, sw = aw*0.19;
   double vx[7] = {cx, cx+hw, cx+sw, cx+sw, cx-sw, cx-sw, cx-hw};
   double vy[7] = {0,  hh,    hh,    ah,    ah,    hh,    hh   };
   if(!up) for(int k=0; k<7; k++) vy[k] = ah - vy[k];

   bool   outline = ArrowStyle == STYLE_OUTLINE;
   uint   fill    = ColorToARGB(clr, 255);
   uint   edge    = outline ? fill : ColorToARGB(Shade(clr, 0.40), 255);
   double stroke  = (outline ? 1.5 : 0.9)*g_dpi;
   const int SS = 4;                                // 4x4 supersampling

   for(int y=0; y<ah; y++)
      for(int x=0; x<aw; x++)
        {
         double sa = 0, sr = 0, sg = 0, sb = 0;
         for(int j=0; j<SS; j++)
            for(int i=0; i<SS; i++)
              {
               double px = x + (i+0.5)/SS, py = y + (j+0.5)/SS;
               if(!InPoly(px, py, vx, vy, 7)) continue;
               double d = DBL_MAX;
               for(int a=0, b=6; a<7; b=a++) d = MathMin(d, SegDist(px, py, vx[b], vy[b], vx[a], vy[a]));
               uint c;
               if(d <= stroke)  c = edge;
               else if(outline) continue;
               else             c = fill;
               double al = (c >> 24) & 0xFF;
               sa += al;
               sr += al*((c >> 16) & 0xFF); sg += al*((c >> 8) & 0xFF); sb += al*(c & 0xFF);
              }
         if(sa <= 0) continue;
         uint A = (uint)MathRound(sa/(SS*SS));
         uint R = (uint)MathRound(sr/sa), G = (uint)MathRound(sg/sa), B = (uint)MathRound(sb/sa);
         img[(y0+y)*W + x0+x] = (A << 24) | (R << 16) | (G << 8) | B;
        }
}

//+------------------------------------------------------------------+
//| One bitmap per (direction, level, patterns, combo text).          |
//| The image starts exactly at the wick tip; the gap is transparent. |
//+------------------------------------------------------------------+
string StackResource(int dir, int lev, int mask, string combo, int &W, int &H)
{
   int ah  = ArrowH(lev), aw = ArrowW(lev);
   int gap = (int)MathRound(ArrowGapPx*g_dpi), sg = (int)MathRound(ArrowStackGapPx*g_dpi);
   int n = 0;
   for(int p=0; p<NPAT; p++) if(((mask>>p)&1) != 0) n++;
   n = MathMin(n, NSLOT);

   // like the original, the combo label sits just right of the arrow of the pattern that
   // completed the combo (the EB in "P/EB"), vertically centred on that arrow
   uint tw = 0, th = 0;
   int  textGap = (int)MathRound(2*g_dpi);
   if(combo != "")
     {
      TextSetFont(ComboTextFont, -ComboFontSize*10);
      TextGetSize(combo, tw, th);
     }
   // the image is centred on the bar, so keep it symmetric: the label goes in the right half
   int half = combo != "" ? aw/2 + textGap + (int)tw : aw/2;
   W = 2*half + 1;
   int arrowsH = n*ah + (n-1)*sg;
   H = gap + arrowsH;
   if(combo != "") H = MathMax(H, gap + (int)th);

   int lastSteps = 0, textSlot = 0, s = 0;
   for(int k=0; k<3; k++) if(g_comboLen[k] > 0) lastSteps |= g_comboStep[k][g_comboLen[k]-1];
   for(int p=0; p<NPAT && s<n; p++)
      if(((mask>>p)&1) != 0)
        {
         if(((lastSteps>>p)&1) != 0) { textSlot = s; break; }
         s++;
        }

   // combo text can contain "/" etc., so only a hash of it goes into the resource name
   uint hash = 2166136261;
   for(int k=0; k<StringLen(combo); k++) { hash ^= (uint)StringGetCharacter(combo, k); hash *= 16777619; }
   string name = "::" + PFX + "R" + IntegerToString(dir) + "_" + IntegerToString(lev) + "_" +
                 IntegerToString(mask) + "_" + (combo == "" ? "0" : IntegerToString(hash));
   for(int k=0; k<ArraySize(g_res); k++) if(g_res[k] == name) return name;

   uint img[];
   ArrayResize(img, W*H);
   ArrayInitialize(img, 0);
   int x0 = (W-aw)/2, slot = 0;
   for(int p=0; p<NPAT && slot<n; p++)
      if(((mask>>p)&1) != 0)
        {
         // slot 0 is nearest the candle: top of the image for bull, bottom for bear
         int y0 = dir==0 ? gap + slot*(ah+sg) : H - gap - ah - slot*(ah+sg);
         RenderArrow(img, W, x0, y0, aw, ah, dir==0, g_col[p]);
         slot++;
        }
   if(combo != "")
     {
      int cy = dir==0 ? gap + textSlot*(ah+sg) + ah/2 : H - gap - textSlot*(ah+sg) - ah/2;
      int ty = (int)MathMax(0, MathMin(H - (int)th, cy - (int)th/2));
      TextSetFont(ComboTextFont, -ComboFontSize*10);
      TextOut(combo, W/2 + aw/2 + textGap, ty, TA_LEFT|TA_TOP, img, W, H,
              ColorToARGB(ComboTextColor, 255), COLOR_FORMAT_ARGB_NORMALIZE);
     }
   if(!ResourceCreate(name, img, W, H, 0, 0, W, COLOR_FORMAT_ARGB_NORMALIZE))
     {
      PrintFormat("CandleSetups: could not create arrow image %s (error %d)", name, GetLastError());
      return "";
     }
   int sz = ArraySize(g_res);
   ArrayResize(g_res, sz+1);
   g_res[sz] = name;
   return name;
}

string MaskToNames(int mask)
{
   string s = "";
   for(int p=0; p<NPAT; p++)
      if(((mask>>p)&1) != 0) s += (s=="" ? "" : " + ") + PNAME[p];
   return s;
}

void PutStack(int dir, datetime t, double price, int mask, int lev, string combo)
{
   int W = 0, H = 0;
   string res = StackResource(dir, lev, mask, combo, W, H);
   if(res == "") return;
   string nm = PFX + "A" + IntegerToString(dir) + "_" + IntegerToString((long)t);
   if(ObjectFind(0, nm) < 0) ObjectCreate(0, nm, OBJ_BITMAP, 0, t, price);
   else ObjectMove(0, nm, 0, t, price);
   ObjectSetString(0, nm, OBJPROP_BMPFILE, res);
   ObjectSetInteger(0, nm, OBJPROP_XSIZE, W);
   ObjectSetInteger(0, nm, OBJPROP_YSIZE, H);
   ObjectSetInteger(0, nm, OBJPROP_ANCHOR, dir==0 ? ANCHOR_UPPER : ANCHOR_LOWER);  // pinned to the wick tip
   ObjectSetInteger(0, nm, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, nm, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, nm, OBJPROP_BACK, false);
   ObjectSetString(0, nm, OBJPROP_TOOLTIP, StringFormat("%s: %s  (level %d)%s", dir==0 ? "Bullish" : "Bearish",
                   MaskToNames(mask), lev, combo=="" ? "" : "  [" + combo + "]"));
}

void DeleteBarObjects(datetime t)
{
   string ts = IntegerToString((long)t);
   ObjectDelete(0, PFX + "A0_" + ts);
   ObjectDelete(0, PFX + "A1_" + ts);
   ObjectDelete(0, PFX + "H_" + ts);
}

int CodeToPat(string c)
{
   if(c=="OB" || c=="O")                          return P_OB;
   if(c=="EB" || c=="E")                          return P_EB;
   if(c=="PB" || c=="P")                          return P_PB;
   if(c=="HM" || c=="H")                          return P_HM;
   if(c=="RT" || c=="R")                          return P_RT;
   if(c=="KB" || c=="K")                          return P_KB;
   if(c=="DS" || c=="D" || c=="DJ")               return P_DS;
   if(c=="IB" || c=="I")                          return P_IB;
   if(c=="DT" || c=="DB" || c=="DTB")             return P_DT;
   return -1;
}

int ParseCodes(string s)
{
   StringToUpper(s);
   StringReplace(s, "/", ","); StringReplace(s, "+", ",");
   StringReplace(s, ";", ","); StringReplace(s, " ", ",");
   string parts[];
   int n = StringSplit(s, ',', parts), mask = 0;
   for(int k=0; k<n; k++)
     {
      int p = CodeToPat(parts[k]);
      if(p >= 0) mask |= (1<<p);
     }
   return mask;
}

string MaskToCodes(int mask)
{
   string s = "";
   for(int p=0; p<NPAT; p++)
      if(((mask>>p)&1) != 0) s += (s=="" ? "" : "+") + PCODE[p];
   return s;
}

//+------------------------------------------------------------------+
int OnInit()
{
   ObjectsDeleteAll(0, PFX);        // purge anything a saved template brought along

   g_pip = (_Digits==3 || _Digits==5) ? _Point*10.0 : _Point;
   g_dpi = MathMax(1.0, TerminalInfoInteger(TERMINAL_SCREEN_DPI)/96.0);

   bool   on[NPAT]  = {OB_Show, EB_Show, PB_Show, HM_Show, RT_Show, KB_Show, DS_Show, IB_Show, DT_Show};
   color  col[NPAT] = {OutsideBarColor, EngulfBodyColor, PinBarColor, HangManColor, RailTrackColor,
                       KongBarColor, DojiColor, InsideBarColor, DoubleTBColor};
   string mfb[NPAT] = {BullOB_MustFollow, BullEB_MustFollow, BullPB_MustFollow, BullHM_MustFollow,
                       BullRT_MustFollow, BullKB_MustFollow, BullDS_MustFollow, BullIB_MustFollow, ""};
   string mfs[NPAT] = {BearOB_MustFollow, BearEB_MustFollow, BearPB_MustFollow, BearHM_MustFollow,
                       BearRT_MustFollow, BearKB_MustFollow, BearDS_MustFollow, BearIB_MustFollow, ""};
   for(int p=0; p<NPAT; p++)
     {
      g_on[p]     = on[p];
      g_col[p]    = col[p];
      g_mfBull[p] = ParseCodes(mfb[p]);
      g_mfBear[p] = ParseCodes(mfs[p]);
     }

   string ct[3] = {Combo1Text, Combo2Text, Combo3Text};
   // "P/EB" = pin bar, then an engulfing bar on the next candle; "PB+EB" = both on one candle
   for(int k=0; k<3; k++)
     {
      g_comboText[k] = ct[k];
      g_comboLen[k]  = 0;
      if(!ShowCombos) continue;
      string steps[];
      int ns = StringSplit(ct[k], '/', steps);
      for(int j=0; j<ns && g_comboLen[k]<MAXSTEP; j++)
        {
         int m = ParseCodes(steps[j]);
         if(m != 0) g_comboStep[k][g_comboLen[k]++] = m;
        }
     }

   //--- level thresholds
   string parts[];
   int n = StringSplit(LevelThresholds, ',', parts);
   ArrayResize(g_thr, 0);
   for(int k=0; k<n && k<NLEV-1; k++)
     {
      int v = (int)StringToInteger(parts[k]);
      if(v > 0) { int sz = ArraySize(g_thr); ArrayResize(g_thr, sz+1); g_thr[sz] = v; }
     }
   if(ArraySize(g_thr) == 0) { ArrayResize(g_thr, 4); g_thr[0]=3; g_thr[1]=6; g_thr[2]=12; g_thr[3]=24; }

   IndicatorSetString(INDICATOR_SHORTNAME, "CandleSetups");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   if(ShowLegend) DrawLegend();
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   ObjectsDeleteAll(0, PFX);
   for(int k=0; k<ArraySize(g_res); k++) ResourceFree(g_res[k]);
   ArrayResize(g_res, 0);
   ChartRedraw();
}

//+------------------------------------------------------------------+
//| Bar helpers                                                       |
//+------------------------------------------------------------------+
double Rng(int i, const double &h[], const double &l[]) { return h[i]-l[i]; }

double BodyPct(int i, const double &o[], const double &h[], const double &l[], const double &c[])
{
   double r = h[i]-l[i];
   return r > 0 ? MathAbs(c[i]-o[i])/r*100.0 : 0.0;
}

bool InBody(double bp, double mn, double mx) { return bp >= mn && bp <= mx; }

bool CloseTop(int i, double pct, const double &h[], const double &l[], const double &c[])
{ double r = h[i]-l[i]; return r > 0 && (h[i]-c[i]) <= pct/100.0*r; }

bool CloseBot(int i, double pct, const double &h[], const double &l[], const double &c[])
{ double r = h[i]-l[i]; return r > 0 && (c[i]-l[i]) <= pct/100.0*r; }

double AvgRange(int i, const double &h[], const double &l[])
{
   int n = 0; double s = 0;
   for(int k=1; k<=14 && i-k>=0; k++) { s += h[i-k]-l[i-k]; n++; }
   return n > 0 ? s/n : h[i]-l[i];
}

//+------------------------------------------------------------------+
//| Raw pattern detection on bar i -> bit masks                       |
//+------------------------------------------------------------------+
void Detect(int i, const double &o[], const double &h[], const double &l[], const double &c[],
            int &bull, int &bear)
{
   bull = 0; bear = 0;
   if(i < 1) return;
   double r   = h[i]-l[i];
   if(r <= 0) return;
   double bp  = BodyPct(i, o, h, l, c);
   double avr = AvgRange(i, h, l);
   double bTop  = MathMax(o[i], c[i]),     bBot  = MathMin(o[i], c[i]);
   double pTop  = MathMax(o[i-1], c[i-1]), pBot  = MathMin(o[i-1], c[i-1]);
   bool   up    = c[i] > o[i],             dn    = c[i] < o[i];
   bool   pUp   = c[i-1] > o[i-1],         pDn   = c[i-1] < o[i-1];

   //--- Outside bar
   // equal highs/lows count (the original marks these), but not an identical range
   if(g_on[P_OB] && h[i] >= h[i-1] && l[i] <= l[i-1] && (h[i] > h[i-1] || l[i] < l[i-1]))
     {
      bool tuned  = InBody(bp, OB_MinBodyPct, OB_MaxBodyPct);
      bool tBull  = tuned && CloseTop(i, OB_CloseWithinXpct, h, l, c);
      bool tBear  = tuned && CloseBot(i, OB_CloseWithinXpct, h, l, c);
      bool oBull  = OutsideRule == OB_RULE_SCANNER ? up : OutsideRule == OB_RULE_TUNED ? tBull : (up || tBull);
      bool oBear  = OutsideRule == OB_RULE_SCANNER ? dn : OutsideRule == OB_RULE_TUNED ? tBear : (dn || tBear);
      if(oBull) bull |= 1<<P_OB;
      if(oBear) bear |= 1<<P_OB;
     }

   //--- Engulfing bodies
   if(g_on[P_EB])
     {
      // scanner "Close" rule: opposite-colour previous candle, close beyond its open
      // (the open may gap inside its body)
      bool closeBull = up && pDn && c[i] > o[i-1];
      bool closeBear = dn && pUp && c[i] < o[i-1];

      // scanner "Strict" rule: body engulfs previous body
      bool bodyBull = up && pDn && o[i] <= c[i-1] && c[i] >= o[i-1] && (o[i] < c[i-1] || c[i] > o[i-1]);
      bool bodyBear = dn && pUp && o[i] >= c[i-1] && c[i] <= o[i-1] && (o[i] > c[i-1] || c[i] < o[i-1]);

      // tuned rule: driven by the EB_ settings
      bool tunedBull = false, tunedBear = false;
      double tol = EB_TolerancePips*g_pip;
      double bs = bTop-bBot, ps = pTop-pBot;
      if(InBody(bp, EB_MinBodyPct, EB_MaxBodyPct) && bs > 0 && bTop >= pTop-tol && bBot <= pBot+tol
         && bs >= ps*EB_SizeRatioPct/100.0)
        {
         tunedBull = up && CloseTop(i, EB_CloseWithinXpct, h, l, c) && (!EB_MustBreak || c[i] > h[i-1]) && (!EB_PrevOppColor || pDn);
         tunedBear = dn && CloseBot(i, EB_CloseWithinXpct, h, l, c) && (!EB_MustBreak || c[i] < l[i-1]) && (!EB_PrevOppColor || pUp);
        }

      bool eBull = false, eBear = false;
      switch(EngulfRule)
        {
         case EB_RULE_CLOSE: eBull = closeBull; eBear = closeBear; break;
         case EB_RULE_BODY:  eBull = bodyBull;  eBear = bodyBear;  break;
         case EB_RULE_TUNED: eBull = tunedBull; eBear = tunedBear; break;
         default:            eBull = closeBull || tunedBull; eBear = closeBear || tunedBear; break;
        }
      // the original never doubles an outside bar up with an engulf arrow
      if(EB_SkipIfOutside) { eBull = eBull && (bull & (1<<P_OB)) == 0; eBear = eBear && (bear & (1<<P_OB)) == 0; }
      if(eBull) bull |= 1<<P_EB;
      if(eBear) bear |= 1<<P_EB;
     }

   //--- Pin bars (long OUTER wick that clears recent bars)
   if(g_on[P_PB] && i >= PB_ClearBars)
     {
      double lo = DBL_MAX, hi = -DBL_MAX;
      for(int k=1; k<=PB_ClearBars; k++) { lo = MathMin(lo, l[i-k]); hi = MathMax(hi, h[i-k]); }
      double clear = PB_ClearPips*g_pip;
      if((bBot-l[i]) >= PB_MinOuterWickPct/100.0*r && CloseTop(i, PB_CloseWithinXpct, h, l, c)
         && l[i] <= lo-clear && (!PB_CheckColor || !dn))
         bull |= 1<<P_PB;
      if((h[i]-bTop) >= PB_MinOuterWickPct/100.0*r && CloseBot(i, PB_CloseWithinXpct, h, l, c)
         && h[i] >= hi+clear && (!PB_CheckColor || !up))
         bear |= 1<<P_PB;
     }

   //--- Hanging men (long INNER wick at the end of a trend)
   if(g_on[P_HM] && i > HM_MinTrendBars)
     {
      int n = HM_MinTrendBars;
      double tol = HM_TolerancePips*g_pip, lo = DBL_MAX, hi = -DBL_MAX;
      for(int k=1; k<=n; k++) { lo = MathMin(lo, l[i-k]); hi = MathMax(hi, h[i-k]); }
      // bottom of a down-trend, long upper wick, close near the low
      if((h[i]-bTop) >= HM_MinInnerWickPct/100.0*r && CloseBot(i, HM_CloseWithinXpct, h, l, c)
         && l[i] <= lo+tol && c[i-1] < c[i-n])
         bull |= 1<<P_HM;
      // top of an up-trend, long lower wick, close near the high
      if((bBot-l[i]) >= HM_MinInnerWickPct/100.0*r && CloseTop(i, HM_CloseWithinXpct, h, l, c)
         && h[i] >= hi-tol && c[i-1] > c[i-n])
         bear |= 1<<P_HM;
     }

   //--- Rail tracks
   if(g_on[P_RT])
     {
      double b1 = pTop-pBot, b2 = bTop-bBot, mx = MathMax(b1, b2);
      double tol = RT_TolerancePips*g_pip;
      if(mx > 0 && bp >= RT_MinBodyPct && BodyPct(i-1, o, h, l, c) >= RT_MinBodyPct
         && MathAbs(b1-b2)/mx*100.0 <= RT_MaxBodyDiffPct && MathAbs(o[i]-c[i-1]) <= tol)
        {
         if(pDn && up) bull |= 1<<P_RT;
         if(pUp && dn) bear |= 1<<P_RT;
        }
     }

   //--- Kong bars
   if(g_on[P_KB] && i >= KB_LookbackBars && KB_LookbackBars > 0 && InBody(bp, KB_MinBodyPct, KB_MaxBodyPct))
     {
      double ref = 0;
      for(int k=1; k<=KB_LookbackBars; k++)
        {
         double m = KB_CompareBody ? MathAbs(c[i-k]-o[i-k]) : h[i-k]-l[i-k];
         ref = KB_UseAveHeights ? ref+m : MathMax(ref, m);
        }
      if(KB_UseAveHeights) ref /= KB_LookbackBars;
      double cur = KB_CompareBody ? bTop-bBot : r;
      if(ref > 0 && cur >= ref*KB_SizeRatioPct/100.0)
        {
         if(up && CloseTop(i, KB_CloseWithinXpct, h, l, c)) bull |= 1<<P_KB;
         if(dn && CloseBot(i, KB_CloseWithinXpct, h, l, c)) bear |= 1<<P_KB;
        }
     }

   //--- Dojis (direction from the bar they follow)
   if(g_on[P_DS] && bp <= DojiMaxBodyPct
      && MathAbs((o[i]+c[i])/2.0 - (h[i]+l[i])/2.0) <= DojiCentralPct/100.0*r/2.0)
     {
      if(pDn) bull |= 1<<P_DS;
      if(pUp) bear |= 1<<P_DS;
     }

   //--- Inside bars
   if(g_on[P_IB] && h[i] <= h[i-1] && l[i] >= l[i-1])
     {
      if(up) bull |= 1<<P_IB;
      if(dn) bear |= 1<<P_IB;
     }

   //--- Double tops / bottoms
   if(g_on[P_DT] && DoubleTBLookback > 0)
     {
      double tol = DoubleTB_TolerancePips*g_pip;
      double minMid = DBL_MAX, maxMid = -DBL_MAX;
      int jStart = i-1-MathMax(0, DoubleTBBarsGap), jEnd = MathMax(0, i-DoubleTBLookback);
      for(int k=jStart+1; k<i; k++) { minMid = MathMin(minMid, l[k]); maxMid = MathMax(maxMid, h[k]); }
      bool gotB = false, gotT = false;
      for(int j=jStart; j>=jEnd && !(gotB && gotT); j--)
        {
         if(!gotB && MathAbs(l[i]-l[j]) <= tol && minMid >= MathMin(l[i], l[j]) && (!DoubleTBWiderClose || c[i] > c[j]))
           { bull |= 1<<P_DT; gotB = true; }
         if(!gotT && MathAbs(h[i]-h[j]) <= tol && maxMid <= MathMax(h[i], h[j]) && (!DoubleTBWiderClose || c[i] < c[j]))
           { bear |= 1<<P_DT; gotT = true; }
         minMid = MathMin(minMid, l[j]);
         maxMid = MathMax(maxMid, h[j]);
        }
     }
}

//+------------------------------------------------------------------+
//| Level 1..5 = how many bars the setup's low/high is the extreme of |
//| (left side only, so it never repaints)                            |
//+------------------------------------------------------------------+
int BarLevel(int i, bool bull, const double &h[], const double &l[])
{
   double ref = bull ? MathMin(l[i], l[i-1]) : MathMax(h[i], h[i-1]);
   int cap = g_thr[ArraySize(g_thr)-1], n = 0;
   for(int k=2; k<=cap+1 && i-k>=0; k++)
     {
      if(bull ? l[i-k] > ref : h[i-k] < ref) n++;
      else break;
     }
   int lev = 1;
   for(int t=0; t<ArraySize(g_thr) && lev<NLEV; t++)
      if(n >= g_thr[t]) lev++;
   return lev;
}

bool PassGlobalFilters(int i, const datetime &t[], const double &o[], const double &h[],
                       const double &l[], const double &c[])
{
   MqlDateTime dt; TimeToStruct(t[i], dt);
   bool inSession = StartHour <= EndHour ? (dt.hour >= StartHour && dt.hour <= EndHour)
                                         : (dt.hour >= StartHour || dt.hour <= EndHour);
   if(!inSession) return false;

   double pips = (h[i]-l[i])/g_pip;
   if(MinBarHeightPips > 0 && pips < MinBarHeightPips) return false;
   if(MaxBarHeightPips > 0 && pips > MaxBarHeightPips) return false;

   int cur = c[i] > o[i] ? 1 : (c[i] < o[i] ? -1 : 0);
   int prv = c[i-1] > o[i-1] ? 1 : (c[i-1] < o[i-1] ? -1 : 0);
   if(cur != 0 && prv != 0)
     {
      if(cur == prv && !ShowFollowSameColor) return false;
      if(cur != prv && !ShowFollowOppColor)  return false;
     }
   return true;
}

//+------------------------------------------------------------------+
void ClearBar(int i)
{
   g_fin[i][0] = g_fin[i][1] = 0;
   g_lev[i][0] = g_lev[i][1] = 0;
}

void ProcessBar(int i, const datetime &t[], const double &o[], const double &h[],
                const double &l[], const double &c[])
{
   int raw[2];
   Detect(i, o, h, l, c, raw[0], raw[1]);
   g_raw[i][0] = raw[0];
   g_raw[i][1] = raw[1];
   if((raw[0] | raw[1]) == 0 || !PassGlobalFilters(i, t, o, h, l, c)) return;

   int prevAny = g_raw[i-1][0] | g_raw[i-1][1];
   bool showDir[2] = {ShowBullishSetups, ShowBearishSetups};

   for(int dir=0; dir<2; dir++)
     {
      if(!showDir[dir]) continue;
      int mask = raw[dir];
      for(int p=0; p<NPAT; p++)            // "must follow" = previous bar had one of the listed setups
        {
         int need = dir==0 ? g_mfBull[p] : g_mfBear[p];
         if((((mask>>p)&1) != 0) && need != 0 && (prevAny & need) == 0) mask &= ~(1<<p);
        }
      if(mask == 0) continue;

      int lev = BarLevel(i, dir==0, h, l);
      if(lev < ShowMinLevelArrows || lev > ShowMaxLevelArrows) continue;

      g_fin[i][dir] = mask;
      g_lev[i][dir] = lev;
      PutStack(dir, t[i], dir==0 ? l[i] : h[i], mask, lev, ComboString(i, dir));
     }
   DrawHeightLabel(i, t, h, l);
}

//+------------------------------------------------------------------+
//| Combo text / candle-height labels (only object usage)            |
//+------------------------------------------------------------------+
// combos that complete on bar i: the last step must be on bar i, earlier steps on the bars before it
string ComboString(int i, int dir)
{
   string s = "";
   for(int k=0; k<3; k++)
     {
      int n = g_comboLen[k];
      if(n == 0 || i-(n-1) < 0) continue;
      bool ok = true;
      for(int j=0; j<n && ok; j++)
        {
         int need = g_comboStep[k][j];
         ok = (g_fin[i-(n-1-j)][dir] & need) == need;
        }
      if(ok) s += (s=="" ? "" : " ") + g_comboText[k];
     }
   return s;
}

void PutText(string name, datetime t, double price, string txt, ENUM_ANCHOR_POINT anchor,
             string font, int size, color clr, string tip)
{
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_TEXT, 0, t, price);
   else ObjectMove(0, name, 0, t, price);
   ObjectSetString(0, name, OBJPROP_TEXT, txt);
   ObjectSetString(0, name, OBJPROP_FONT, font);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
}

// candle range label on the side opposite the arrows
void DrawHeightLabel(int i, const datetime &t[], const double &h[], const double &l[])
{
   if(!ShowCandleHeight || (g_fin[i][0] | g_fin[i][1]) == 0) return;
   string hn = PFX + "H_" + IntegerToString((long)t[i]);
   string txt = DoubleToString((h[i]-l[i])/g_pip, 1);
   bool bull = g_fin[i][0] != 0, bear = g_fin[i][1] != 0;
   if(bull && !bear)      PutText(hn, t[i], h[i], txt, ANCHOR_LOWER, "Segoe UI", 7, clrSilver, "Range (pips)");
   else if(bear && !bull) PutText(hn, t[i], l[i], txt, ANCHOR_UPPER, "Segoe UI", 7, clrSilver, "Range (pips)");
   else PutText(hn, t[i], (h[i]+l[i])/2.0, "   " + txt, ANCHOR_LEFT, "Segoe UI", 7, clrSilver, "Range (pips)");
}

void DrawLegend()
{
   int x = 10;
   TextSetFont("Segoe UI", -80);
   for(int p=0; p<NPAT; p++)
     {
      if(!g_on[p]) continue;
      string nm = PFX + "L" + IntegerToString(p), txt = ShortToString(0x25A0) + " " + PNAME[p];
      ObjectCreate(0, nm, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, nm, OBJPROP_CORNER, CORNER_LEFT_LOWER);
      ObjectSetInteger(0, nm, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, nm, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0, nm, OBJPROP_YDISTANCE, 8);
      ObjectSetString(0, nm, OBJPROP_TEXT, txt);
      ObjectSetString(0, nm, OBJPROP_FONT, "Segoe UI");
      ObjectSetInteger(0, nm, OBJPROP_FONTSIZE, 8);
      ObjectSetInteger(0, nm, OBJPROP_COLOR, g_col[p]);
      ObjectSetInteger(0, nm, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, nm, OBJPROP_HIDDEN, true);
      ObjectSetString(0, nm, OBJPROP_TOOLTIP, PCODE[p]);
      uint w = 0, hh = 0;
      TextGetSize(txt, w, hh);
      x += (int)w + 14;
     }
}

//+------------------------------------------------------------------+
//| Alerts for the bar that just closed                               |
//+------------------------------------------------------------------+
void FireAlerts(int i, const datetime &t[])
{
   string tf = StringSubstr(EnumToString((ENUM_TIMEFRAMES)_Period), 7);
   for(int dir=0; dir<2; dir++)
     {
      int mask = g_fin[i][dir];
      if(mask == 0) continue;
      string combo = ComboString(i, dir);
      if(ComboAlertsOnly && combo == "") continue;
      string msg = StringFormat("%s %s %s: %s (level %d)%s", _Symbol, tf, dir==0 ? "BULLISH" : "BEARISH",
                                MaskToCodes(mask), g_lev[i][dir], combo=="" ? "" : "  [" + combo + "]");
      if(ChartAlerts) Alert(msg);
      if(PushAlerts)  SendNotification(msg);
      if(EmailAlerts) SendMail(EmailSubject + " " + _Symbol + " " + tf, msg);
      if(OutputFile != "")
        {
         int fh = FileOpen(OutputFile, FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_SHARE_READ, ',');
         if(fh != INVALID_HANDLE)
           {
            FileSeek(fh, 0, SEEK_END);
            FileWrite(fh, TimeToString(t[i]), _Symbol, tf, dir==0 ? "BULL" : "BEAR",
                      MaskToCodes(mask), g_lev[i][dir], combo);
            FileClose(fh);
           }
        }
     }
}

//+------------------------------------------------------------------+
int OnCalculate(const int rates_total, const int prev_calculated,
                const datetime &time[], const double &open[], const double &high[],
                const double &low[], const double &close[], const long &tick_volume[],
                const long &volume[], const int &spread[])
{
   if(rates_total < 3) return 0;
   // MetaQuotes: don't rely on the default indexing of these arrays, set it explicitly.
   // Everything below uses index 0 = oldest bar, rates_total-1 = newest bar.
   ArraySetAsSeries(time, false);
   ArraySetAsSeries(open, false);
   ArraySetAsSeries(high, false);
   ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false);

   int from;
   if(prev_calculated <= 0 || prev_calculated > rates_total)
     {
      ArrayResize(g_raw, rates_total, 1000); ArrayInitialize(g_raw, 0);
      ArrayResize(g_fin, rates_total, 1000); ArrayInitialize(g_fin, 0);
      ArrayResize(g_lev, rates_total, 1000); ArrayInitialize(g_lev, 0);
      ObjectsDeleteAll(0, PFX + "A");
      ObjectsDeleteAll(0, PFX + "H");
      from = LookbackBars > 0 ? MathMax(1, rates_total - LookbackBars) : 1;
      // seed raw masks of the bar before the window so MustFollow works on the first bar
      if(from > 1) Detect(from-1, open, high, low, close, g_raw[from-1][0], g_raw[from-1][1]);
     }
   else
     {
      int old = ArrayRange(g_raw, 0);
      ArrayResize(g_raw, rates_total, 1000);
      ArrayResize(g_fin, rates_total, 1000);
      ArrayResize(g_lev, rates_total, 1000);
      for(int k=old; k<rates_total; k++) { g_raw[k][0]=g_raw[k][1]=0; g_fin[k][0]=g_fin[k][1]=0; g_lev[k][0]=g_lev[k][1]=0; }
      from = prev_calculated - 1;    // re-evaluate the bar that was forming, plus any new ones
      // keep the object count bounded: drop signals that slid out of the lookback window
      if(LookbackBars > 0)
         for(int k=prev_calculated-LookbackBars-1; k<rates_total-LookbackBars-1; k++)
            if(k >= 0) DeleteBarObjects(time[k]);
     }

   int last = rates_total - 1;
   for(int i=from; i<=last; i++)
     {
      if(prev_calculated > 0) DeleteBarObjects(time[i]);
      ClearBar(i);
      g_raw[i][0] = g_raw[i][1] = 0;
      if(i < last || ShowOnCurrentBar) ProcessBar(i, time, open, high, low, close);
     }

   //--- alert once per newly closed bar (never on the initial history load)
   if(time[last] != g_lastBarTime)
     {
      // g_lastBarTime is 0 only on the first call after loading. Don't gate on prev_calculated:
      // MT5 resets it to 0 on every new bar once the chart hits "Max bars in chart".
      if(g_lastBarTime != 0) FireAlerts(last-1, time);
      g_lastBarTime = time[last];
     }

   if(prev_calculated <= 0) ChartRedraw();
   return rates_total;
}
//+------------------------------------------------------------------+
