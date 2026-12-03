//+------------------------------------------------------------------+
//|                                               LCT_Display.mqh    |
//|                                                       Lancelot   |
//|                                                                  |
//|  Affichage (specification 1.3, section 6). Lit la decision de     |
//|  LCT_Trade.mqh et le plan de LCT_Plan.mqh sans rien recalculer.   |
//|                                                                  |
//|   Graphique, vue PLAN : ligne de direction et ses contacts,      |
//|   zones D1 du plan, centre d'interet, zones H4, reperes opposes  |
//|   (jaune), imbalances visees, entonnoir (grande bougie), entree  |
//|   retenue, ordres et positions, dernier trade possible (journal, |
//|   dessine comme ses captures).                                   |
//|   Vue ANALYSE (bouton) : toutes les zones de toutes les unites.  |
//|   Panneaux : tableau, PLAN (boutons de direction), ZONES, TRACK  |
//|   RECORD, REGLAGES, MESURE, FONDAMENTAL ; simulateur a part.     |
//|                                                                  |
//|  Inclus par Lancelot.mq5 APRES ses inputs et ses globales.       |
//+------------------------------------------------------------------+
#ifndef LCT_DISPLAY_MQH
#define LCT_DISPLAY_MQH

#define MAX_DRAW 2500

//--- panneaux deplacables : etat global
#define LCT_PAN_N       8
#define LCT_PAN_TABLE   0
#define LCT_PAN_MEASURE 1
#define LCT_PAN_FUND    2
#define LCT_PAN_SIM     3
#define LCT_PAN_PLAN    4
#define LCT_PAN_TRACK   5
#define LCT_PAN_SET     6
#define LCT_PAN_ZONES   7
#define LCT_PAN_LAYOUT  3      // version de la disposition : change -> positions memorisees oubliees
#define LCT_GRIP        ":: "
#define LCT_PAN_W       800

// plan du symbole du graphique (g_ce >= 0 verifie avant usage)
#define PLN g_trader.m_pl.p[g_ce]

int  g_pan_x[LCT_PAN_N];
int  g_pan_y[LCT_PAN_N];
int  g_pan_px[LCT_PAN_N];
int  g_pan_py[LCT_PAN_N];
int  g_pan_w[LCT_PAN_N];
int  g_pan_h[LCT_PAN_N];
bool g_pan_fold[LCT_PAN_N];
int  g_drag      = -1;
int  g_drag_dx   = 0;
int  g_drag_dy   = 0;
bool g_mouse_down = false;
uint g_drag_tick = 0;
int  g_stack_y   = 0;
bool g_hide_all  = false;      // tous les panneaux masques (bouton "masquer")
bool g_analysis  = false;      // vue ANALYSE (N3) ; sinon vue PLAN

string HideKey() { return("LCT_HIDE_" + _Symbol + "_" + IntegerToString(ChartID() % 100000)); }
string ViewKey() { return("LCT_VIEW_" + _Symbol + "_" + IntegerToString(ChartID() % 100000)); }

bool PlanReady() { return(g_ce >= 0 && g_ce < ArraySize(g_trader.m_pl.p) && g_trader.m_pl.p[g_ce].made); }

int PanStackY(const int i, const int h)
  {
   if(g_pan_y[i] >= 0)
     {
      if(g_pan_x[i] < 0 || MathAbs(g_pan_x[i] - InpPanelX) < 60)
         g_stack_y = MathMax(g_stack_y, g_pan_y[i] + h + 6);
      return(g_pan_y[i]);
     }
   const int y = g_stack_y;
   g_stack_y += h + 6;
   return(y);
  }

// etiquettes de zone : meme bord et prix proches -> empilees vers le haut
datetime g_zl_t[];
double   g_zl_p[];
void ZlReset() { ArrayResize(g_zl_t, 0); ArrayResize(g_zl_p, 0); }
double ZlPlace(const datetime t, const double p)
  {
   const double ppp = (ChartGetDouble(0, CHART_PRICE_MAX) - ChartGetDouble(0, CHART_PRICE_MIN)) /
                      MathMax(1.0, (double)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS));
   const double step = 12.0 * ppp;
   double y = p;
   for(int guard = 0, moved = 1; moved > 0 && guard < 20; guard++)
     {
      moved = 0;
      for(int j = 0; j < ArraySize(g_zl_t); j++)
         if(MathAbs((double)(g_zl_t[j] - t)) <= 6.0 * PeriodSeconds(_Period) && MathAbs(g_zl_p[j] - y) < step)
           { y = g_zl_p[j] + step; moved = 1; }
     }
   const int n = ArraySize(g_zl_t);
   ArrayResize(g_zl_t, n + 1); ArrayResize(g_zl_p, n + 1);
   g_zl_t[n] = t; g_zl_p[n] = y;
   return(y);
  }

datetime RightEdge(const int bars) { return(TimeCurrent() + PeriodSeconds(_Period) * bars); }

//===================================================================//
//   OUTILS DE DESSIN                                                //
//===================================================================//
void ObjBox(const string id, const datetime t1, const double p1, const datetime t2, const double p2,
            const color clr, const bool fill, const int style, const string tip)
  {
   const string name = LCT_PREFIX + "PV_" + id;
   if(!ObjectCreate(0, name, OBJ_RECTANGLE, 0, t1, p1, t2, p2))
      return;
   ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);
   ObjectSetInteger(0, name, OBJPROP_FILL,       fill);
   ObjectSetInteger(0, name, OBJPROP_BACK,       true);
   ObjectSetInteger(0, name, OBJPROP_WIDTH,      1);
   ObjectSetInteger(0, name, OBJPROP_STYLE,      style);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
   ObjectSetString(0,  name, OBJPROP_TOOLTIP,    tip);
  }

void ObjSeg(const string id, const datetime t1, const datetime t2, const double p, const color clr,
            const int style, const int width, const string tip)
  {
   const string name = LCT_PREFIX + "PV_" + id;
   if(!ObjectCreate(0, name, OBJ_TREND, 0, t1, p, t2, p))
      return;
   ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);
   ObjectSetInteger(0, name, OBJPROP_STYLE,      style);
   ObjectSetInteger(0, name, OBJPROP_WIDTH,      width);
   ObjectSetInteger(0, name, OBJPROP_RAY_LEFT,   false);
   ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT,  false);
   ObjectSetInteger(0, name, OBJPROP_BACK,       false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
   ObjectSetString(0,  name, OBJPROP_TOOLTIP,    tip);
  }

void ObjText(const string id, const datetime t, const double p, const string text, const color clr,
             const int size, const ENUM_ANCHOR_POINT anchor, const string tip = "")
  {
   const string name = LCT_PREFIX + "PV_" + id;
   if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, p))
      return;
   ObjectSetString(0,  name, OBJPROP_TEXT,       text);
   ObjectSetString(0,  name, OBJPROP_FONT,       "Consolas");
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   size);
   ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR,     anchor);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
   if(tip != "")
      ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
  }

// couleurs des niveaux par figure (vue ANALYSE), celles de PatternScope v07
color LevelColor(const int type)
  {
   switch(type)
     {
      case FDS_HARAMI_BULL:  return(LCT_DARK ? clrDodgerBlue : clrRoyalBlue);
      case FDS_HARAMI_BEAR:  return(LCT_DARK ? clrOrange     : clrDarkOrange);
      case FDS_ENGULF_BULL:  return(LCT_DARK ? clrLimeGreen  : clrForestGreen);
      case FDS_ENGULF_BEAR:  return(LCT_DARK ? clrCrimson    : clrFireBrick);
      case FDS_DENGULF_BULL: return(LCT_DARK ? clrAqua       : clrDarkCyan);
      case FDS_DENGULF_BEAR: return(LCT_DARK ? clrMagenta    : clrDarkMagenta);
     }
   return(LCT_COL_STEEL);
  }

string ZoneName(const int slot, const int type)
  {
   return(g_eng[g_ce].SlotName(slot) + " " + FDS_PatternShort(type));
  }

//===================================================================//
//   VUE PLAN                                                        //
//===================================================================//
// la ligne qui porte la direction appliquee : celle qui tient la direction de Lancelot,
// sinon la plus longue si elle va dans le meme sens ; aucune si rien ne correspond
bool DirectionLine(LctLine &L)
  {
   if(!PlanReady())
      return(false);
   const int D = PLN.Dir();
   if(D == 0)
      return(false);
   if(D == PLN.algo && PLN.hold.ok && PLN.hold.n >= 2 && (PLN.hold.support ? 1 : -1) == D)
     {
      L = PLN.hold;
      return(true);
     }
   if(PLN.line.ok && PLN.line.n >= 2 && (PLN.line.support ? 1 : -1) == D)
     {
      L = PLN.line;
      return(true);
     }
   return(false);
  }

// valeur de la ligne a la derniere bougie close de son unite (prolongee depuis son calcul)
double LineAtLastClose(const string sym, const LctLine &L)
  {
   if(!L.ok || L.t_last <= 0)
      return(L.p_last);
   const int s = iBarShift(sym, L.tf, L.t_last, false);
   if(s < 1)
      return(L.p_last);
   return(L.p_last + L.slope * (s - 1));
  }

void DrawDirectionLine()
  {
   LctLine L;
   if(!DirectionLine(L))
      return;
   const int n = L.n;
   const string name = LCT_PREFIX + "PV_LINE";
   const string tip  = "Direction : " + g_trader.m_pl.LineText(L);
   if(ObjectCreate(0, name, OBJ_TREND, 0, L.t[0], L.p[0], L.t[n - 1], L.p[n - 1]))
     {
      ObjectSetInteger(0, name, OBJPROP_COLOR,      LCT_COL_TRENDLINE);
      ObjectSetInteger(0, name, OBJPROP_WIDTH,      2);
      ObjectSetInteger(0, name, OBJPROP_STYLE,      STYLE_SOLID);
      ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT,  true);
      ObjectSetInteger(0, name, OBJPROP_BACK,       false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetString(0,  name, OBJPROP_TOOLTIP,    tip);
     }
   for(int q = 0; q < n; q++)
     {
      const string dn = LCT_PREFIX + "PV_LC" + IntegerToString(q);
      if(!ObjectCreate(0, dn, OBJ_ARROW, 0, L.t[q], L.p[q]))
         continue;
      ObjectSetInteger(0, dn, OBJPROP_ARROWCODE,  159);
      ObjectSetInteger(0, dn, OBJPROP_COLOR,      LCT_COL_GOLD);
      ObjectSetInteger(0, dn, OBJPROP_WIDTH,      2);
      ObjectSetInteger(0, dn, OBJPROP_ANCHOR,     ANCHOR_CENTER);
      ObjectSetInteger(0, dn, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, dn, OBJPROP_HIDDEN,     true);
      ObjectSetString(0,  dn, OBJPROP_TOOLTIP,    "Contact " + IntegerToString(q + 1) + " : cloture " +
                      DoubleToString(L.p[q], _Digits) + " le " + TimeToString(L.t[q], TIME_DATE));
     }
   ObjText("LINEL", L.t[n - 1], L.p[n - 1],
           g_trader.m_pl.TfShort(L.tf) + (L.support ? " support " : " resistance ") + IntegerToString(n) + " contacts",
           LCT_COL_GOLD, 8, L.support ? ANCHOR_LEFT_UPPER : ANCHOR_LEFT_LOWER, tip);
  }

void DrawPlanChart()
  {
   if(!PlanReady())
      return;
   ZlReset();
   const int D = PLN.Dir();
   const datetime t2 = RightEdge(20);
   for(int i = 0; i < ArraySize(PLN.z); i++)
     {
      if(PLN.z[i].broken)
         continue;                     // une zone cassee sort du plan (C5)
      const string id   = "Z" + IntegerToString(i);
      const string zn   = ZoneName(PLN.z[i].slot, PLN.z[i].type);
      const string rng  = DoubleToString(PLN.z[i].lo, _Digits) + " - " + DoubleToString(PLN.z[i].hi, _Digits);
      const bool   own  = (D != 0 && PLN.z[i].up == (D > 0));
      if(i == PLN.centre)
        {
         ObjBox(id, PLN.z[i].t_start, PLN.z[i].hi, t2, PLN.z[i].lo, LCT_COL_ZONE_FILL, true, STYLE_SOLID,
                "Centre d'interet " + zn + " | " + rng);
         ObjText(id + "L", t2, ZlPlace(t2, PLN.z[i].hi), "CENTRE " + zn, LCT_COL_GOLD, 8, ANCHOR_RIGHT_LOWER);
         continue;
        }
      if(PLN.z[i].role == PZ_H4)
        {
         ObjBox(id, PLN.z[i].t_start, PLN.z[i].hi, t2, PLN.z[i].lo, LCT_COL_ZONE_ENTRY, true, STYLE_SOLID,
                "Zone H4 du plan " + zn + " | " + rng);
         ObjText(id + "L", t2, ZlPlace(t2, PLN.z[i].hi), zn, LCT_COL_ARMOR, 7, ANCHOR_RIGHT_LOWER);
         continue;
        }
      if(PLN.z[i].role == PZ_OPP && (D == 0 || own))
         continue;                     // zones H4 de l'autre cote : reperes d'une position contraire seulement
      if(D == 0 || own)
        {
         // zone D1 du plan dans le sens (ou sans direction) : contour
         ObjBox(id, PLN.z[i].t_start, PLN.z[i].hi, t2, PLN.z[i].lo, LCT_COL_STEEL, false, STYLE_DOT,
                "Zone D1 du plan " + zn + " | " + rng);
         ObjText(id + "L", t2, ZlPlace(t2, PLN.z[i].hi), zn, LCT_COL_STEEL, 7, ANCHOR_RIGHT_LOWER);
         continue;
        }
      // zone forte opposee (R10) : repere jaune au bord que le prix rencontre
      const double edge = (D > 0) ? PLN.z[i].lo : PLN.z[i].hi;
      ObjBox(id, PLN.z[i].t_start, PLN.z[i].hi, t2, PLN.z[i].lo, LCT_COL_SIM_TGT, false, STYLE_DOT,
             "Zone forte opposee " + zn + " | " + rng);
      ObjSeg(id + "E", PLN.z[i].t_start, t2, edge, LCT_COL_SIM_TGT, STYLE_SOLID, 1, "Repere oppose " + zn + " " + DoubleToString(edge, _Digits));
      ObjText(id + "L", t2, ZlPlace(t2, edge), zn + " opp.", LCT_COL_SIM_TGT, 7, ANCHOR_RIGHT_LOWER);
     }
   //--- entonnoir (2.5, 1.3) : la grande bougie H4/D1 qui contient l'entree retenue
   const int c = g_trader.CandOf(g_ce);
   if(c >= 0 && g_trader.Funnel() == LCT_FUNNEL_BIG && !g_trader.m_cand[c].add)
     {
      const int b = g_eng[g_ce].BigContaining(g_trader.m_cand[c].lo, g_trader.m_cand[c].hi, g_trader.m_cand[c].buy);
      if(b >= 0)
        {
         const string bn = g_eng[g_ce].SlotName(g_eng[g_ce].g_big[b].slot);
         ObjBox("FUN", g_eng[g_ce].g_big[b].t, g_eng[g_ce].g_big[b].hi, t2, g_eng[g_ce].g_big[b].lo, LCT_COL_GOLD, false, STYLE_DASH,
                "Entonnoir : corps de la grande bougie " + bn + " (x" + DoubleToString(g_eng[g_ce].g_big[b].ratio, 1) +
                " la moyenne), jamais cassee | " + DoubleToString(g_eng[g_ce].g_big[b].lo, _Digits) + " - " +
                DoubleToString(g_eng[g_ce].g_big[b].hi, _Digits));
         ObjText("FUNL", t2, ZlPlace(t2, g_eng[g_ce].g_big[b].hi), "entonnoir " + bn, LCT_COL_GOLD, 7, ANCHOR_RIGHT_LOWER);
        }
     }
   if(InpShowImbalances)
      for(int i = 0; i < ArraySize(PLN.f); i++)
        {
         const string id = "F" + IntegerToString(i);
         ObjBox(id, PLN.f[i].t_start, PLN.f[i].top, t2, PLN.f[i].bot, PLN.f[i].bull ? LCT_COL_FVG_UP : LCT_COL_FVG_DN, true, STYLE_SOLID,
                "Imbalance visee (repere, ne barre pas la route) " + g_eng[g_ce].SlotName(PLN.f[i].slot));
         ObjText(id + "L", t2, ZlPlace(t2, PLN.f[i].top), "Imb " + g_eng[g_ce].SlotName(PLN.f[i].slot), LCT_COL_STEEL, 7, ANCHOR_RIGHT_LOWER);
        }
  }

// entree retenue (candidat), ordres et positions du symbole du graphique
void DrawTrades()
  {
   if(g_ce < 0)
      return;
   const datetime t2 = RightEdge(20);
   const int c = g_trader.CandOf(g_ce);
   if(c >= 0)
     {
      const bool ok = (g_trader.m_cand[c].block == "");
      const string st = !ok ? "bloque : " + g_trader.m_cand[c].block :
                        (g_trader.m_cand[c].warn != "" ? g_trader.m_cand[c].warn : (g_trader.ModeName() == "AUTO" ? "ordre" : "signal"));
      const string zn = ZoneName(g_trader.m_cand[c].slot, g_trader.m_cand[c].type);
      ObjBox("CZ", g_trader.m_cand[c].t_start, g_trader.m_cand[c].hi, t2, g_trader.m_cand[c].lo, LCT_COL_GOLD, true, STYLE_SOLID,
             "Zone d'entree " + zn + " | " + st);
      const datetime ta = TimeCurrent();
      const datetime tb = RightEdge(30);
      const string side = g_trader.m_cand[c].buy ? "ACHAT " : "VENTE ";
      ObjSeg("CE", ta, tb, g_trader.m_cand[c].entry, ok ? (g_trader.m_cand[c].buy ? LCT_COL_SIM_BUY : LCT_COL_SIM_SELL) : LCT_COL_STEEL,
             STYLE_DASH, ok ? 2 : 1, "Entree " + side + DoubleToString(g_trader.m_cand[c].entry, _Digits));
      ObjSeg("CS", ta, tb, g_trader.m_cand[c].sl, LCT_COL_SIM_SL, STYLE_DASH, 1, "Stop " + DoubleToString(g_trader.m_cand[c].sl, _Digits));
      ObjSeg("CT", ta, tb, g_trader.m_cand[c].tp, LCT_COL_SIM_TGT, STYLE_DOT, 1,
             "Repere " + DoubleToString(g_trader.TargetR(), 0) + " R (aucun objectif pose) " + DoubleToString(g_trader.m_cand[c].tp, _Digits));
      ObjText("CL", tb, g_trader.m_cand[c].entry, side + (g_trader.m_cand[c].market ? "marche " : "limite ") +
              DoubleToString(g_trader.m_cand[c].lots, 2) + " lot | " + st, ok ? LCT_COL_GOLD : LCT_COL_STEEL, 8, ANCHOR_LEFT);
     }
   // zones des ordres et positions de Lancelot (cle dans le commentaire)
   int n = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      const ulong t = OrderGetTicket(i);
      if(t == 0 || OrderGetInteger(ORDER_MAGIC) != InpMagic || OrderGetString(ORDER_SYMBOL) != _Symbol)
         continue;
      const double op = OrderGetDouble(ORDER_PRICE_OPEN);
      const double osl = OrderGetDouble(ORDER_SL);
      const long   ot = OrderGetInteger(ORDER_TYPE);
      const bool   obuy = (ot == ORDER_TYPE_BUY_LIMIT || ot == ORDER_TYPE_BUY_STOP);
      if(osl > 0.0)
        {
         const double p3 = obuy ? op + g_trader.TargetR() * MathAbs(op - osl) : op - g_trader.TargetR() * MathAbs(op - osl);
         ObjSeg("OT" + IntegerToString(n), TimeCurrent(), RightEdge(30), p3, LCT_COL_SIM_TGT, STYLE_DOT, 1,
                "Repere " + DoubleToString(g_trader.TargetR(), 0) + " R de l'ordre (aucun objectif pose)");
        }
      const int k = g_eng[g_ce].FindKey(g_trader.KeyFromComment(OrderGetString(ORDER_COMMENT)));
      if(k >= 0)
         ObjBox("OZ" + IntegerToString(n), g_eng[g_ce].g_zones[k].t_start, g_eng[g_ce].g_zones[k].hi, t2, g_eng[g_ce].g_zones[k].lo,
                LCT_COL_SIM_ZONE, true, STYLE_SOLID, "Ordre en attente sur " + g_eng[g_ce].ZoneKey(k));
      n++;
     }
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      const ulong t = PositionGetTicket(i);
      if(t == 0 || PositionGetInteger(POSITION_MAGIC) != InpMagic || PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;
      const double open = PositionGetDouble(POSITION_PRICE_OPEN);
      const bool   buy  = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
      const long   pid  = PositionGetInteger(POSITION_IDENTIFIER);
      const string gv   = "LCT_R_" + IntegerToString(pid);
      if(GlobalVariableCheck(gv))
        {
         const double r = GlobalVariableGet(gv);
         const double p3 = buy ? open + g_trader.TargetR() * r : open - g_trader.TargetR() * r;
         ObjSeg("PT" + IntegerToString(n), (datetime)PositionGetInteger(POSITION_TIME), t2, p3, LCT_COL_SIM_TGT, STYLE_DOT, 1,
                "Repere " + DoubleToString(g_trader.TargetR(), 0) + " R de la position (moitie fermee a ce niveau)");
        }
      const int k = g_eng[g_ce].FindKey(g_trader.KeyFromComment(g_trader.PosComment()));   // 27c : cle lue sur l'ouverture
      if(k >= 0)
         ObjBox("PZ" + IntegerToString(n), g_eng[g_ce].g_zones[k].t_start, g_eng[g_ce].g_zones[k].hi, t2, g_eng[g_ce].g_zones[k].lo,
                LCT_COL_SIM_ZONE, true, STYLE_SOLID, "Position sur " + g_eng[g_ce].ZoneKey(k));
      n++;
     }
  }

// "gain 2.80 R" -> "+2.8 R" ; "BE 0.00 R" -> "BE" ; sans R, le texte tel quel
string RText(const string res)
  {
   string w[];
   const int n = StringSplit(res, ' ', w);
   for(int i = n - 1; i >= 1; i--)
      if(w[i] == "R")
        {
         const double r = StringToDouble(w[i - 1]);
         if(MathAbs(r) < 0.05)
            return("BE");
         return((r > 0.0 ? "+" : "") + DoubleToString(r, 1) + " R");
        }
   return(res);
  }

// ordre en attente (1) ou position ouverte (2) de Lancelot sur cette zone ; 0 : aucun
int LiveState(const string key)
  {
   if(key == "")
      return(0);
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      const ulong t = PositionGetTicket(i);
      if(t != 0 && PositionGetInteger(POSITION_MAGIC) == InpMagic && PositionGetString(POSITION_SYMBOL) == _Symbol &&
         g_trader.KeyFromComment(g_trader.PosComment()) == key)
         return(2);
     }
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      const ulong t = OrderGetTicket(i);
      if(t != 0 && OrderGetInteger(ORDER_MAGIC) == InpMagic && OrderGetString(ORDER_SYMBOL) == _Symbol &&
         g_trader.KeyFromComment(OrderGetString(ORDER_COMMENT)) == key)
         return(1);
     }
   return(0);
  }

// fleche du dernier trade : vers le haut sous le prix, vers le bas au-dessus
void LastArrow(const string id, const datetime t, const double p, const bool up, const color clr, const string tip)
  {
   const string name = LCT_PREFIX + "PV_" + id;
   if(!ObjectCreate(0, name, OBJ_ARROW, 0, t, p))
      return;
   ObjectSetInteger(0, name, OBJPROP_ARROWCODE,  up ? 233 : 234);
   ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);
   ObjectSetInteger(0, name, OBJPROP_WIDTH,      3);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR,     up ? ANCHOR_TOP : ANCHOR_BOTTOM);
   ObjectSetInteger(0, name, OBJPROP_BACK,       false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
   ObjectSetString(0,  name, OBJPROP_TOOLTIP,    tip);
  }

// dernier trade possible (principe 4) : la derniere entree du journal du build en cours,
// dessinee comme ses captures (1.2) : boite grise de la zone, entree en tirets (bleue a
// l'achat, rouge a la vente), SL orange, repere 1:3 jaune, fleches d'entree et de sortie
// reliees en pointille. Sans cloture au journal : sortie estimee, marquee "estimation".
void DrawLastTrade()
  {
   LctLast L;
   if(g_ce < 0 || !g_trader.LastTrade(_Symbol, L) || L.entry <= 0.0 || L.sl <= 0.0)
      return;
   const int    dg   = _Digits;
   const int    bar  = PeriodSeconds(_Period);
   const double tr   = g_trader.TargetR();
   const double risk = MathAbs(L.entry - L.sl);
   const double tgt  = (L.tp > 0.0) ? L.tp : (L.buy ? L.entry + tr * risk : L.entry - tr * risk);
   const bool   sig  = (L.event == "SIGNAL");
   const bool   mkt  = (L.event == "ORDRE_MARCHE" || L.event == "MANUEL_MARCHE");
   const int    live = sig ? 0 : LiveState(L.key);

   //--- remplissage et sortie : le journal d'abord, sinon estimation sur les bougies M5
   //    (bougies au bid : un achat se remplit quand bid <= entree - spread)
   bool     fill = L.filled, out = L.closed, est_in = false, est_out = false;
   datetime tf = L.t_fill, tx = L.t_exit;
   double   pf = L.p_fill, px = L.p_exit;
   string   res = L.closed ? RText(L.result) : "";
   if(!fill && mkt && (live == 2 || out))
     {
      fill = true;                         // au marche : rempli a l'envoi
      tf   = L.time;
      pf   = L.entry;
     }
   if(!fill && (out || live == 2))
     {
      fill   = true;                       // clos ou ouvert sans ligne REMPLI (rempli quand aucun
      est_in = true;                       // graphique ne tradait ce marche) : entree estimee
      tf     = L.time;
      pf     = L.entry;
     }
   if(!out && live == 0 && (fill || sig))
     {
      MqlRates r[];
      const int    got = CopyRates(_Symbol, PERIOD_M5, fill ? tf : L.time, TimeCurrent(), r);
      const double spr = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
      for(int i = 0; i < got && !out; i++)
        {
         if(!fill)
           {
            if(!(L.buy ? (r[i].low <= L.entry - spr) : (r[i].high >= L.entry)))
               continue;
            fill   = true;
            est_in = true;
            tf     = r[i].time;
            pf     = L.entry;
           }
         if(L.buy ? (r[i].low <= L.sl) : (r[i].high + spr >= L.sl))
           {
            out = true; est_out = true; tx = r[i].time; px = L.sl; res = "-1.0 R";
           }
         else
            if(L.buy ? (r[i].high >= tgt) : (r[i].low + spr <= tgt))
              {
               out = true; est_out = true; tx = r[i].time; px = tgt; res = "+" + DoubleToString(tr, 1) + " R";
              }
        }
     }

   //--- etendue : de la zone (ou de l'annonce) a la sortie, au moins 10 bougies
   datetime t0 = L.time;
   double   zlo = 0.0, zhi = 0.0;
   const int k = g_eng[g_ce].FindKey(L.key);
   if(k >= 0)
     {
      if(g_eng[g_ce].g_zones[k].t_start < t0)
         t0 = g_eng[g_ce].g_zones[k].t_start;
      zlo = g_eng[g_ce].g_zones[k].lo;
      zhi = g_eng[g_ce].g_zones[k].hi;
     }
   datetime t1 = out ? tx : TimeCurrent();
   if(t1 < L.time + 10 * bar)
      t1 = L.time + 10 * bar;

   const color  cin  = L.buy ? LCT_COL_SIM_BUY : LCT_COL_SIM_SELL;
   string kind = L.buy ? "BUY" : "SELL";
   if(sig)
      kind = "SIGNAL " + kind;
   else
      if(!mkt)
         kind += " LIMIT";
   string state = "";
   if(!fill)
      state = (live == 1) ? "en attente" : (sig ? "non rempli (estimation)" : "non rempli");
   else
      if(!out)
         state = (live == 2) ? "en cours" : "en cours (estimation)";
   MqlDateTime dt;
   TimeToStruct(L.time, dt);
   const string head = "Dernier trade : " + g_trader.KeyShort(L.key) + StringFormat(" %02d.%02d %02d:%02d", dt.day, dt.mon, dt.hour, dt.min);
   const string tip  = head + " | " + L.event + (L.part != "" ? " | moitie " + RText(L.part) : "");

   //--- boite grise de la zone, lignes entree / SL / repere, libelles a gauche ; 1.4 : un
   //    ordre, une position ou l'entree retenue occupe deja la zone (boite pleine) : contour
   //    seulement, car deux rectangles pleins superposes s'annulent dans MT5
   const int  cc     = g_trader.CandOf(g_ce);
   const bool shared = (live != 0) || (cc >= 0 && g_trader.m_cand[cc].key == L.key);
   if(k >= 0)
      ObjBox("LZ", t0, zhi, t1, zlo, LCT_COL_SIM_ZONE, !shared, shared ? STYLE_DOT : STYLE_SOLID, tip);
   ObjSeg("LE", L.time, t1, L.entry, cin,             STYLE_DASH, 1, tip + " | entree " + DoubleToString(L.entry, dg));
   ObjSeg("LS", L.time, t1, L.sl,    LCT_COL_SIM_SL,  STYLE_DASH, 1, tip + " | SL " + DoubleToString(L.sl, dg));
   ObjSeg("LT", L.time, t1, tgt,     LCT_COL_SIM_TGT, STYLE_DOT,  1, tip + " | repere 1:" + DoubleToString(tr, 0) + " (aucun objectif pose)");
   ObjText("LEL", L.time, L.entry, kind + " " + DoubleToString(L.entry, dg) + (state != "" ? " | " + state : "") + " ", cin, 9, ANCHOR_RIGHT, tip);
   ObjText("LSL", L.time, L.sl, "SL " + DoubleToString(L.sl, dg) + " ", LCT_COL_SIM_SL, 9, ANCHOR_RIGHT, tip);
   ObjText("LTL", L.time, tgt, "1:" + DoubleToString(tr, 0) + " " + DoubleToString(tgt, dg) + " ", LCT_COL_SIM_TGT, 9, ANCHOR_RIGHT, tip);
   ObjText("LX", L.time, L.sl, head, LCT_COL_STEEL, 8, L.buy ? ANCHOR_LEFT_UPPER : ANCHOR_LEFT_LOWER, tip);

   //--- fleches : entree (remplissage) et sortie (cloture), reliees en pointille
   if(fill)
     {
      LastArrow("LAI", tf, pf, L.buy, cin, tip + " | entree " + DoubleToString(pf, dg) + (est_in ? " (estimation)" : ""));
      ObjText("LAIT", tf + bar, pf, "ENTREE " + DoubleToString(pf, dg) + (est_in ? " (estimation)" : ""), cin, 10,
              L.buy ? ANCHOR_LEFT_UPPER : ANCHOR_LEFT_LOWER, tip);
     }
   if(out)
     {
      const bool  gain = (StringFind(res, "+") == 0);
      const bool  loss = (StringFind(res, "-") == 0);
      const color rc   = gain ? LCT_COL_ZONE_VALID : (loss ? LCT_COL_MVS : LCT_COL_GOLD);
      const string ot  = "SORTIE " + DoubleToString(px, dg) + " " + res + (L.part != "" && !est_out ? " | moitie " + RText(L.part) : "") +
                         (est_out ? " (estimation)" : "");
      LastArrow("LAO", tx, px, !L.buy, rc, tip + " | " + ot);
      ObjText("LAOT", tx + bar, px, ot, rc, 10, L.buy ? ANCHOR_LEFT_LOWER : ANCHOR_LEFT_UPPER, tip);
      if(fill)
        {
         const string name = LCT_PREFIX + "PV_LAC";
         if(ObjectCreate(0, name, OBJ_TREND, 0, tf, pf, tx, px))
           {
            ObjectSetInteger(0, name, OBJPROP_COLOR,      rc);
            ObjectSetInteger(0, name, OBJPROP_STYLE,      STYLE_DOT);
            ObjectSetInteger(0, name, OBJPROP_WIDTH,      1);
            ObjectSetInteger(0, name, OBJPROP_RAY_LEFT,   false);
            ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT,  false);
            ObjectSetInteger(0, name, OBJPROP_BACK,       false);
            ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
            ObjectSetString(0,  name, OBJPROP_TOOLTIP,    tip);
           }
        }
     }
  }

//===================================================================//
//   VUE ANALYSE (N3) : toutes les zones, toutes les unites          //
//===================================================================//
void DrawLevelV07(const int k)
  {
   CLctZoneEngine *eng = GetPointer(g_eng[g_ce]);
   const int    st    = eng.g_zones[k].state;
   const bool   spent = (st != FDS_Z_VIERGE);
   const color  clr   = LevelColor(eng.g_zones[k].type);
   const string name  = LCT_PREFIX + "LVL_" + IntegerToString(k);
   const int    sec   = PeriodSeconds(eng.g_tf[eng.g_zones[k].slot]);
   const int    rank  = (sec >= PeriodSeconds(PERIOD_H4)) ? 2 : 1;
   const datetime t2  = (st == FDS_Z_CASSEE && eng.g_zones[k].t_end > 0) ? eng.g_zones[k].t_end : RightEdge(8);
   if(ObjectCreate(0, name, OBJ_TREND, 0, eng.g_zones[k].t_start, eng.g_zones[k].level, t2, eng.g_zones[k].level))
     {
      ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);
      ObjectSetInteger(0, name, OBJPROP_STYLE,      spent ? STYLE_DOT : STYLE_SOLID);
      ObjectSetInteger(0, name, OBJPROP_WIDTH,      rank);
      ObjectSetInteger(0, name, OBJPROP_RAY_LEFT,   false);
      ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT,  false);
      ObjectSetInteger(0, name, OBJPROP_BACK,       false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetString(0,  name, OBJPROP_TOOLTIP, eng.SlotName(eng.g_zones[k].slot) + " " +
                      FDS_PatternShort(eng.g_zones[k].type) + " | niveau " + DoubleToString(eng.g_zones[k].level, _Digits) +
                      (spent ? " | touchee" : " | vierge") + (eng.g_zones[k].sig ? " | significative" : "") +
                      (eng.g_zones[k].imp ? " | impulsion" : ""));
      const string ln = LCT_PREFIX + "LL_" + IntegerToString(k);
      if(sec >= PeriodSeconds(PERIOD_H4) && !spent &&
         ObjectCreate(0, ln, OBJ_TEXT, 0, eng.g_zones[k].t_start, ZlPlace(eng.g_zones[k].t_start, eng.g_zones[k].level)))
        {
         ObjectSetString(0,  ln, OBJPROP_TEXT, eng.SlotName(eng.g_zones[k].slot) + " " + FDS_PatternShort(eng.g_zones[k].type));
         ObjectSetString(0,  ln, OBJPROP_FONT, "Consolas");
         ObjectSetInteger(0, ln, OBJPROP_FONTSIZE, 7);
         ObjectSetInteger(0, ln, OBJPROP_COLOR, clr);
         ObjectSetInteger(0, ln, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
         ObjectSetInteger(0, ln, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, ln, OBJPROP_HIDDEN, true);
        }
     }
  }

void DrawAnalysis()
  {
   CLctZoneEngine *eng = GetPointer(g_eng[g_ce]);
   ZlReset();
   int drawn = 0;
   for(int k = 0; k < ArraySize(eng.g_zones) && drawn < MAX_DRAW; k++)
     {
      const int st = eng.g_zones[k].state;
      if(st == FDS_Z_CASSEE)
         continue;
      if(st != FDS_Z_VIERGE && !InpShowBroken)
         continue;
      DrawLevelV07(k);
      drawn++;
     }
   for(int k = 0; k < ArraySize(eng.g_fvg) && InpShowImbalances && drawn < MAX_DRAW; k++)
     {
      if(eng.g_fvg[k].spent && !InpShowBroken)
         continue;
      if(PeriodSeconds(eng.g_tf[eng.g_fvg[k].slot]) < PeriodSeconds(_Period))
         continue;
      const string name = LCT_PREFIX + "FVG_" + IntegerToString(k);
      const datetime t2 = eng.g_fvg[k].spent ? eng.g_fvg[k].t_end : RightEdge(8);
      if(!ObjectCreate(0, name, OBJ_RECTANGLE, 0, eng.g_fvg[k].t_start, eng.g_fvg[k].top, t2, eng.g_fvg[k].bot))
         continue;
      ObjectSetInteger(0, name, OBJPROP_COLOR, eng.g_fvg[k].spent ? LCT_COL_IMBALANCE : (eng.g_fvg[k].bull ? LCT_COL_FVG_UP : LCT_COL_FVG_DN));
      ObjectSetInteger(0, name, OBJPROP_FILL,  !eng.g_fvg[k].spent);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, name, OBJPROP_BACK,       true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetString(0, name, OBJPROP_TOOLTIP, eng.SlotName(eng.g_fvg[k].slot) + " " +
                      FDS_PatternShort(eng.g_fvg[k].bull ? FDS_FVG_BULL : FDS_FVG_BEAR) + (eng.g_fvg[k].spent ? " | mitigee" : " | fraiche"));
      drawn++;
     }
   for(int k = 0; k < ArraySize(eng.g_ind) && InpShowInd && drawn < MAX_DRAW; k++)
     {
      if(InpIndPairedOnly && !eng.g_ind[k].paired)
         continue;
      const string name = LCT_PREFIX + "IND_" + IntegerToString(k);
      const datetime t2 = (eng.g_ind[k].t_end > 0) ? eng.g_ind[k].t_end : RightEdge(8);
      if(!ObjectCreate(0, name, OBJ_TREND, 0, eng.g_ind[k].t_start, eng.g_ind[k].price, t2, eng.g_ind[k].price))
         continue;
      ObjectSetInteger(0, name, OBJPROP_COLOR, LCT_COL_INDUCEMENT);
      ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, eng.g_ind[k].paired ? 2 : 1);
      ObjectSetInteger(0, name, OBJPROP_STYLE, eng.g_ind[k].state == FDS_IND_VIERGE ? STYLE_SOLID : STYLE_DASH);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetString(0, name, OBJPROP_TOOLTIP, eng.SlotName(eng.g_ind[k].slot) + " " +
                      FDS_PatternShort(eng.g_ind[k].is_high ? FDS_IND_HIGH : FDS_IND_LOW) +
                      " x" + IntegerToString(eng.g_ind[k].touches));
      drawn++;
     }
   if(InpShowMarks)
      DrawMarks();
  }

void DrawMarks()
  {
   const int n = ArraySize(g_eng[g_ce].g_marks);
   for(int k = 0; k < n; k++)
     {
      const bool d1 = (g_eng[g_ce].g_marks[k].slot == SLOT_D1);
      if(!d1 && PeriodSeconds(_Period) >= PeriodSeconds(PERIOD_D1))
         continue;
      const string name = LCT_PREFIX + "MK_" + IntegerToString(k);
      if(!ObjectCreate(0, name, OBJ_TEXT, 0, g_eng[g_ce].g_marks[k].time, g_eng[g_ce].g_marks[k].price))
         continue;
      const string tfn = g_eng[g_ce].SlotName(g_eng[g_ce].g_marks[k].slot);
      ObjectSetString(0,  name, OBJPROP_TEXT,       g_eng[g_ce].g_marks[k].label + " " + tfn);
      ObjectSetString(0,  name, OBJPROP_FONT,       "Consolas");
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   d1 ? 8 : 7);
      ObjectSetInteger(0, name, OBJPROP_COLOR,      d1 ? LCT_COL_GOLD : LCT_COL_STEEL);
      ObjectSetInteger(0, name, OBJPROP_ANCHOR,     g_eng[g_ce].g_marks[k].is_high ? ANCHOR_LOWER : ANCHOR_UPPER);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
     }
  }

//===================================================================//
//   PANNEAUX                                                        //
//===================================================================//
string PanKey(const int i, const string a)
  {
   return("LCT_PAN_" + _Symbol + "_" + IntegerToString(i) + "_" + a);
  }

bool FoldDefault(const int i)
  {
   return(i == LCT_PAN_MEASURE || i == LCT_PAN_FUND || i == LCT_PAN_SET || i == LCT_PAN_TRACK || i == LCT_PAN_ZONES);
  }

void PanLoad()
  {
   const string vk = "LCT_PAN_LAYOUT_" + _Symbol;
   if(!GlobalVariableCheck(vk) || (int)GlobalVariableGet(vk) != LCT_PAN_LAYOUT)
     {
      for(int i = 0; i < LCT_PAN_N; i++)
        {
         GlobalVariableDel(PanKey(i, "x"));
         GlobalVariableDel(PanKey(i, "y"));
         GlobalVariableDel(PanKey(i, "f"));
        }
      GlobalVariableSet(vk, LCT_PAN_LAYOUT);
     }
   for(int i = 0; i < LCT_PAN_N; i++)
     {
      g_pan_x[i] = GlobalVariableCheck(PanKey(i, "x")) ? (int)GlobalVariableGet(PanKey(i, "x")) : -1;
      g_pan_y[i] = GlobalVariableCheck(PanKey(i, "y")) ? (int)GlobalVariableGet(PanKey(i, "y")) : -1;
      g_pan_fold[i] = GlobalVariableCheck(PanKey(i, "f")) ? (GlobalVariableGet(PanKey(i, "f")) > 0.5) : FoldDefault(i);
      g_pan_px[i] = 0; g_pan_py[i] = 0; g_pan_w[i] = 0; g_pan_h[i] = 0;
     }
   if(GlobalVariableCheck(ViewKey()))
      g_analysis = (GlobalVariableGet(ViewKey()) > 0.5);
  }

void PanForget()
  {
   for(int i = 0; i < LCT_PAN_N; i++)
     {
      GlobalVariableDel(PanKey(i, "x"));
      GlobalVariableDel(PanKey(i, "y"));
      GlobalVariableDel(PanKey(i, "f"));
      g_pan_x[i] = -1;
      g_pan_y[i] = -1;
      g_pan_fold[i] = FoldDefault(i);
     }
   SetForget();
  }

void PanSave(const int i)
  {
   if(i < 0 || i >= LCT_PAN_N)
      return;
   GlobalVariableSet(PanKey(i, "x"), g_pan_x[i]);
   GlobalVariableSet(PanKey(i, "y"), g_pan_y[i]);
   GlobalVariableSet(PanKey(i, "f"), g_pan_fold[i] ? 1.0 : 0.0);
  }

int PanX(const int i, const int def) { return(g_pan_x[i] >= 0 ? g_pan_x[i] : def); }
int PanY(const int i, const int def) { return(g_pan_y[i] >= 0 ? g_pan_y[i] : def); }

void PanGeom(const int i, const int x, const int y, const int w, const int h)
  {
   g_pan_px[i] = x; g_pan_py[i] = y; g_pan_w[i] = w; g_pan_h[i] = h;
  }

int PanGrip(const int i) { return(i == LCT_PAN_SIM ? 32 : 20); }

void PanBack(const string id, const int x, const int y, const int w, const int h)
  {
   const string bg = LCT_PREFIX + "UI_" + id;
   if(!ObjectCreate(0, bg, OBJ_RECTANGLE_LABEL, 0, 0, 0))
      return;
   ObjectSetInteger(0, bg, OBJPROP_CORNER,      CORNER_LEFT_UPPER);
   ObjectSetInteger(0, bg, OBJPROP_XDISTANCE,   x);
   ObjectSetInteger(0, bg, OBJPROP_YDISTANCE,   y);
   ObjectSetInteger(0, bg, OBJPROP_XSIZE,       w);
   ObjectSetInteger(0, bg, OBJPROP_YSIZE,       h);
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR,     LCT_COL_NIGHT);
   ObjectSetInteger(0, bg, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, bg, OBJPROP_COLOR,       LCT_COL_GOLD);
   ObjectSetInteger(0, bg, OBJPROP_SELECTABLE,  false);
   ObjectSetInteger(0, bg, OBJPROP_HIDDEN,      true);
   ObjectSetInteger(0, bg, OBJPROP_BACK,        false);
  }

// 1.4 : largeur affichee d'un texte de cellule (Consolas 8 points, mise a l'echelle de
// Windows comme les libelles) ; a defaut, 6 pixels par caractere
int UiTextWidth(const string text)
  {
   uint w = 0, h = 0;
   if(TextSetFont("Consolas", -80, 0) && TextGetSize(text, w, h) && w > 0)
      return((int)w);
   return(6 * StringLen(text));
  }

void UiCell(const string id, const int x, const int y, const string text, const color clr)
  {
   // un OBJ_LABEL affiche 63 caracteres au plus : au-dela, suite sur un second label,
   // place a la largeur mesuree du premier (1.4 : plus de trou dans l'en-tete)
   if(StringLen(text) > 63)
     {
      const string head = StringSubstr(text, 0, 63);
      UiCell(id, x, y, head, clr);
      UiCell(id + "~", x + UiTextWidth(head), y, StringSubstr(text, 63), clr);
      return;
     }
   const string name = LCT_PREFIX + "UI_" + id;
   if(!ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0))
      return;
   ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR,     ANCHOR_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,  x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,  y);
   ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   8);
   ObjectSetString(0,  name, OBJPROP_FONT,       "Consolas");
   ObjectSetString(0,  name, OBJPROP_TEXT,       (text == "") ? " " : text);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
   ObjectSetInteger(0, name, OBJPROP_BACK,       false);
  }

// bouton : nom LCT_UI_B_<id>
void UiButton(const string id, const int x, const int y, const int w, const string text, const color bg, const string tip = "")
  {
   const string name = LCT_PREFIX + "UI_B_" + id;
   if(!ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0))
      return;
   ObjectSetInteger(0, name, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,    x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,    y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE,        w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE,        16);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR,      bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, LCT_COL_GOLD);
   ObjectSetInteger(0, name, OBJPROP_COLOR,        LCT_COL_BTN_TEXT);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,     8);
   ObjectSetString(0,  name, OBJPROP_FONT,         "Consolas");
   ObjectSetString(0,  name, OBJPROP_TEXT,         text);
   if(tip != "")
      ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
   ObjectSetInteger(0, name, OBJPROP_STATE,        false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE,   false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,       true);
  }

// reglages : LCT_UI_B_SET_<cle>_<m|p>
void SetButton(const string id, const int x, const int y, const string text, const color bg)
  {
   UiButton("SET_" + id, x, y, StringLen(text) > 1 ? 64 : 18, text, bg);
  }

void PanFoldButton(const int i, const int x, const int y, const int w)
  {
   const string name = LCT_PREFIX + "UI_B_FOLD" + IntegerToString(i);
   if(!ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0))
      return;
   ObjectSetInteger(0, name, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,    x + w - 22);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,    y + 2);
   ObjectSetInteger(0, name, OBJPROP_XSIZE,        18);
   ObjectSetInteger(0, name, OBJPROP_YSIZE,        16);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR,      LCT_COL_NIGHT);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, LCT_COL_GOLD);
   ObjectSetInteger(0, name, OBJPROP_COLOR,        LCT_COL_GOLD);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,     8);
   ObjectSetString(0,  name, OBJPROP_FONT,         "Consolas");
   ObjectSetString(0,  name, OBJPROP_TEXT,         g_pan_fold[i] ? "+" : "-");
   ObjectSetString(0,  name, OBJPROP_TOOLTIP,      g_pan_fold[i] ? "Deplier" : "Replier");
   ObjectSetInteger(0, name, OBJPROP_STATE,        false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE,   false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,       true);
  }

//+------------------------------------------------------------------+
//| TABLEAU DES SYMBOLES                                             |
//+------------------------------------------------------------------+
string FundShort(const int e)
  {
   if(e < 0 || e >= ArraySize(g_trader.m_pl.p) || !g_trader.m_pl.p[e].made)
      return("-");
   const int mode = g_trader.m_pl.p[e].fund_mode;
   if(mode == LCT_FUND_TECH)
      return("technique seul");
   if(!g_trader.m_pl.p[e].fund_ok)
      return("indisponible");
   const int D = g_trader.m_pl.p[e].Dir();
   if(D == 0)
      return(g_trader.m_pl.DirName(g_trader.m_pl.p[e].fund));
   string w = "";
   if(g_trader.m_pl.FundAllows(e, D, w))
      return(mode == LCT_FUND_PAIR ? "confirme" : "dollar ok");
   return(mode == LCT_FUND_PAIR ? "ne confirme pas" : "dollar contraire");
  }

void DrawTable()
  {
   const int px = PanX(LCT_PAN_TABLE, InpPanelX);
   const int py = PanY(LCT_PAN_TABLE, InpPanelY);
   const int cx[8] = {8, 132, 222, 342, 472, 712, 822, 1142};
   const string head[8] = {"Symbole", "Plan", "Direction", "Fondamental", "Centre d'interet D1", "Graphique", "Lancelot", "Prochaine annonce"};
   const int row_h  = 16;
   const int width  = 1380;
   const int rows   = ArraySize(g_eng);
   const bool fold  = g_pan_fold[LCT_PAN_TABLE];
   const int height = fold ? 20 : 8 + row_h * (rows + 2) + (g_ce < 0 ? row_h : 0);
   PanBack("BG", px, py, width, height);

   int y = py + 4;
   const string ds = g_trader.DayStop();
   const double cap = g_trader.Capital();
   const string day = (cap > 0.0 ? DoubleToString(100.0 * g_trader.PlToday() / cap, 2) : "0.00") + " %, " +
                      IntegerToString(g_trader.LossesToday()) + "/" + IntegerToString(g_trader.MaxLossesDay()) + " pertes";
   UiCell("TITLE", px + 8, y, LCT_GRIP + "LANCELOT " + LCT_VERSION_NAME + " | " + g_trader.ModeName() + " | " + LCT_BUILD + " " + LCT_BUILD_TITLE +
          " | jour " + day + (ds != "" ? " | ARRET" : "") + " | idees " + IntegerToString(g_trader.OpenIdeas()) + "/" +
          IntegerToString(g_trader.MaxIdeas()) + " | ordres " + IntegerToString(g_trader.PendingCount()) + "/" + IntegerToString(g_trader.MaxPending()),
          ds != "" ? LCT_COL_MVS : LCT_COL_GOLD);
   UiButton("VIEW",    px + width - 286, py + 2, 82, g_analysis ? "vue PLAN" : "vue ANALYSE", LCT_COL_INDIGO,
            g_analysis ? "Revenir au plan du jour" : "Toutes les zones de toutes les unites");
   UiButton("SET_HIDEALL", px + width - 198, py + 2, 64, "masquer", LCT_COL_INDIGO);
   UiButton("SET_THEME",   px + width - 128, py + 2, 64, LCT_DARK ? "clair" : "sombre", LCT_COL_INDIGO);
   const string drift = SetDrift();
   PanFoldButton(LCT_PAN_TABLE, px, py, width);
   if(fold)
     {
      g_table_bottom = py + height;
      PanGeom(LCT_PAN_TABLE, px, py, width, height);
      return;
     }
   y += row_h;
   for(int c = 0; c < 8; c++)
      UiCell("H" + IntegerToString(c), px + cx[c], y, head[c], LCT_COL_GOLD);
   y += row_h;

   for(int e = 0; e < rows; e++)
     {
      const string r = "R" + IntegerToString(e) + "_";
      const bool   made = (e < ArraySize(g_trader.m_pl.p) && g_trader.m_pl.p[e].made);
      const int    D = made ? g_trader.m_pl.p[e].Dir() : 0;
      string tfs = "";
      for(int s = 0; s < TF_SLOTS; s++)
         if(g_eng[e].TfNa(s) || !g_eng[e].TfReady(s))
            tfs += (tfs == "" ? " (" : " ") + g_eng[e].SlotName(s) + (g_eng[e].TfNa(s) ? " n/a" : "..");
      if(tfs != "")
         tfs += ")";
      UiCell(r + "0", px + cx[0], y, g_eng[e].Symbol() + tfs, e == g_ce ? LCT_COL_GOLD : LCT_COL_ARMOR);
      UiCell(r + "1", px + cx[1], y, made ? TimeToString(g_trader.m_pl.p[e].t_plan, TIME_DATE | TIME_MINUTES) : "en attente", LCT_COL_ARMOR);
      UiCell(r + "2", px + cx[2], y, (made ? g_trader.m_pl.DirName(D) : "-") + ((made && g_trader.m_pl.p[e].man_set) ? " (Sola)" : ""),
             D > 0 ? LCT_COL_ZONE_VALID : (D < 0 ? LCT_COL_MVS : LCT_COL_ARMOR));
      UiCell(r + "3", px + cx[3], y, FundShort(e), LCT_COL_ARMOR);
      string centre = "-";
      if(made && g_trader.m_pl.p[e].centre >= 0)
        {
         const int dg = (int)SymbolInfoInteger(g_eng[e].Symbol(), SYMBOL_DIGITS);
         centre = g_trader.m_pl.ZoneText(g_trader.m_pl.p[e].z[g_trader.m_pl.p[e].centre], dg) +
                  (g_trader.m_pl.p[e].z[g_trader.m_pl.p[e].centre].broken ? " (cassee)" : "");
        }
      UiCell(r + "4", px + cx[4], y, centre, LCT_COL_ARMOR);
      // 1.2 : qui trade ce marche (ce graphique, un autre, aucun)
      const string ow = OwnText(e);
      UiCell(r + "5", px + cx[5], y, ow, ow == "trade ici" ? LCT_COL_ZONE_VALID : (ow == "trade ailleurs" ? LCT_COL_ARMOR : LCT_COL_STEEL));
      string st = (e < LCT_MAX_SYMBOLS) ? g_trader.m_status[e] : "";
      if(StringLen(st) > 50)
         st = StringSubstr(st, 0, 49) + ".";       // la suite est dans le panneau PLAN
      UiCell(r + "6", px + cx[6], y, st, LCT_COL_GOLD);
      UiCell(r + "7", px + cx[7], y, g_eng[e].NextNewsText(), LCT_COL_ARMOR);
      y += row_h;
     }
   if(g_ce < 0)
      UiCell("NOTE", px + 8, y, "Le symbole de ce graphique n'est pas dans les marches suivis : aucun trace ni ordre ici.", LCT_COL_MVS);
   g_table_bottom = py + height;
   if(drift != "")
     {
      // rappel (N6) : reglages de l'ecran differents des inputs
      PanBack("DRB", px, g_table_bottom + 2, width, 20);
      UiCell("DRIFT", px + 8, g_table_bottom + 5, "! reglages de l'ecran differents des inputs : " + drift, LCT_COL_MVS);
      g_table_bottom += 22;
     }
   PanGeom(LCT_PAN_TABLE, px, py, width, height);
  }

// entonnoir (2.5, 1.3) : le reglage, et les grandes bougies H4/D1 du sens encore intactes
string FunnelText(const int D, const int dg)
  {
   if(g_trader.Funnel() == LCT_FUNNEL_NONE)
      return("aucun (reglage) : toute zone d'entree du sens convient");
   if(D == 0)
      return("grandes bougies H4/D1 du sens : sans direction");
   const bool up = (D > 0);
   int idx[];
   for(int k = 0; k < ArraySize(g_eng[g_ce].g_big); k++)
      if(g_eng[g_ce].g_big[k].up == up &&
         !g_eng[g_ce].BrokenPrice(g_eng[g_ce].g_big[k].slot, up, g_eng[g_ce].g_big[k].lo, g_eng[g_ce].g_big[k].hi))
        {
         const int m = ArraySize(idx);
         ArrayResize(idx, m + 1);
         idx[m] = k;
        }
   const int n = ArraySize(idx);
   for(int a = 0; a < n; a++)                       // les plus recentes d'abord
      for(int b = a + 1; b < n; b++)
         if(g_eng[g_ce].g_big[idx[b]].t > g_eng[g_ce].g_big[idx[a]].t)
           {
            const int tmp = idx[a];
            idx[a] = idx[b];
            idx[b] = tmp;
           }
   string s = "grandes bougies " + (up ? "haussieres" : "baissieres") + " intactes : " + IntegerToString(n);
   for(int a = 0; a < n && a < 2; a++)
      s += (a == 0 ? " | " : " ; ") + g_eng[g_ce].SlotName(g_eng[g_ce].g_big[idx[a]].slot) + " " +
           DoubleToString(g_eng[g_ce].g_big[idx[a]].lo, dg) + "-" + DoubleToString(g_eng[g_ce].g_big[idx[a]].hi, dg);
   return(s);
  }

//+------------------------------------------------------------------+
//| PANNEAU PLAN : le plan du jour du symbole du graphique, et les    |
//| boutons de correction de la direction (R3, R4)                    |
//+------------------------------------------------------------------+
void DrawPlanPanel()
  {
   if(g_ce < 0)
      return;
   const int row_h = 16;
   const int W     = LCT_PAN_W;
   const int x     = PanX(LCT_PAN_PLAN, InpPanelX);
   const bool fold = g_pan_fold[LCT_PAN_PLAN];
   const int lines = fold ? 1 : 13;
   const int height = fold ? 20 : 8 + row_h * lines + 4;
   const int y0 = PanStackY(LCT_PAN_PLAN, height);
   PanBack("PBG", x, y0, W, height);

   const string sym = g_eng[g_ce].Symbol();
   const int    dg  = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   int y = y0 + 4;
   if(!PlanReady())
     {
      UiCell("P_T", x + 8, y, LCT_GRIP + "PLAN " + sym + " : en attente (historique en cours de chargement)", LCT_COL_GOLD);
      PanFoldButton(LCT_PAN_PLAN, x, y0, W);
      PanGeom(LCT_PAN_PLAN, x, y0, W, height);
      return;
     }
   const int D = PLN.Dir();
   UiCell("P_T", x + 8, y, LCT_GRIP + "PLAN " + sym + " du " + TimeToString(PLN.t_plan, TIME_DATE | TIME_MINUTES) + " : " +
          (D > 0 ? "HAUSSE" : (D < 0 ? "BAISSE" : "AUCUNE DIRECTION")) + (PLN.man_set ? " (Sola)" : " (Lancelot)"),
          D > 0 ? LCT_COL_ZONE_VALID : (D < 0 ? LCT_COL_MVS : LCT_COL_GOLD));
   PanFoldButton(LCT_PAN_PLAN, x, y0, W);
   if(fold)
     {
      PanGeom(LCT_PAN_PLAN, x, y0, W, height);
      return;
     }
   y += row_h;
   //--- correction de la direction (tient jusqu'au plan suivant)
   UiCell("P_B0", x + 8, y + 1, "Corriger :", LCT_COL_STEEL);
   UiButton("DIRUP",   x + 90,  y, 70, "HAUSSE",  (PLN.man_set && PLN.man > 0) ? LCT_COL_BLAZE_DIM : LCT_COL_INDIGO, "Direction hausse jusqu'au plan suivant");
   UiButton("DIRDN",   x + 166, y, 70, "BAISSE",  (PLN.man_set && PLN.man < 0) ? LCT_COL_MVS_DIM : LCT_COL_INDIGO, "Direction baisse jusqu'au plan suivant");
   UiButton("DIRNO",   x + 242, y, 70, "AUCUNE",  (PLN.man_set && PLN.man == 0) ? LCT_COL_STEEL : LCT_COL_INDIGO, "Aucune direction : aucun nouvel ordre");
   UiButton("DIRAUTO", x + 318, y, 100, "PROPOSITION", PLN.man_set ? LCT_COL_INDIGO : LCT_COL_STEEL, "Revenir a la proposition de Lancelot");
   // proposition = direction que Lancelot applique sans correction (direction tenue)
   UiCell("P_B1", x + 430, y + 1, "proposition " + g_trader.m_pl.DirName(PLN.algo) +
          (PLN.prop != PLN.algo ? " ; ligne la plus longue " + g_trader.m_pl.DirName(PLN.prop) : ""), LCT_COL_STEEL);
   y += row_h + 4;

   UiCell("P_1", x + 8, y, "1 Direction   " + PLN.why, LCT_COL_ARMOR);
   y += row_h;
   // la ligne tracee (celle qui porte la direction appliquee), sinon la plus longue
   LctLine shown;
   const bool drawn = DirectionLine(shown);
   if(!drawn)
      shown = PLN.line;
   string ltxt = g_trader.m_pl.LineText(shown);
   if(shown.ok)
      ltxt += " ; a " + DoubleToString(LineAtLastClose(sym, shown), dg) + " a la derniere cloture";
   UiCell("P_2", x + 8, y, (drawn ? "  Ligne       " : "  Ligne (non tracee) ") + ltxt + " ; structure " +
          g_trader.m_pl.DirName(PLN.structure), LCT_COL_ARMOR);
   y += row_h;
   string ft = g_trader.m_pl.FundText(g_ce);
   if(StringFind(ft, " ; ") == 0)
      ft = StringSubstr(ft, 3);
   UiCell("P_3", x + 8, y, "2 Fondamental " + g_trader.m_pl.FundModeName(PLN.fund_mode) + " : " + ft +
          (PLN.fund_mode != LCT_FUND_TECH && PLN.fund_ok ? " (lu " + DoubleToString(PLN.fund_val, 2) + ")" : ""), LCT_COL_ARMOR);
   y += row_h;
   UiCell("P_4", x + 8, y, "3 Centre      " + g_trader.m_pl.CentreText(g_ce), LCT_COL_ARMOR);
   y += row_h;
   UiCell("P_5", x + 8, y, "4 Entonnoir   " + FunnelText(D, dg), LCT_COL_ARMOR);
   y += row_h;
   const int c = g_trader.CandOf(g_ce);
   string et = g_trader.m_status[g_ce];
   color  ec = LCT_COL_ARMOR;
   if(c >= 0)
     {
      et = ZoneName(g_trader.m_cand[c].slot, g_trader.m_cand[c].type) + " " + DoubleToString(g_trader.m_cand[c].lo, dg) + "-" +
           DoubleToString(g_trader.m_cand[c].hi, dg) + " | " + (g_trader.m_cand[c].buy ? "ACHAT " : "VENTE ") +
           (g_trader.m_cand[c].market ? "marche " : "limite ") + DoubleToString(g_trader.m_cand[c].entry, dg) + " | stop " +
           DoubleToString(g_trader.m_cand[c].sl, dg) + " | " + DoubleToString(g_trader.m_cand[c].lots, 2) + " lot | " +
           (g_trader.m_cand[c].rr >= 99.0 ? "route libre" : DoubleToString(g_trader.m_cand[c].rr, 1) + " R") + " | " +
           (g_trader.m_cand[c].block != "" ? "bloque : " + g_trader.m_cand[c].block : (g_trader.m_cand[c].warn != "" ? g_trader.m_cand[c].warn : "pret"));
      ec = (g_trader.m_cand[c].block == "" && g_trader.m_cand[c].warn == "") ? LCT_COL_ZONE_VALID : LCT_COL_GOLD;
     }
   UiCell("P_6", x + 8, y, "5 Entree      " + et, ec);
   y += row_h;
   //--- zones d'entree surveillees dans l'entonnoir (2.2)
   string wt;
   if(g_trader.PositionsOn(sym) > 0)
      wt = "position en cours : pas de nouvelle idee, ajouts seulement (R12)";
   else
      if(g_trader.IdeaPending(sym))
         wt = "ordre d'entree en attente : pas d'autre entree sur " + sym;
      else
         if(g_trader.m_watch[g_ce] > 0)
            wt = IntegerToString(g_trader.m_watch[g_ce]) + " : " + g_trader.m_watch_txt[g_ce] + (g_trader.m_watch[g_ce] > 3 ? " ..." : "");
         else
            wt = "aucune";
   UiCell("P_6W", x + 8, y, "  Surveillees " + wt, LCT_COL_ARMOR);
   y += row_h;
   //--- reperes opposes : zones contre la direction, de la plus proche du prix a la plus loin
   const double bid = SymbolInfoDouble(sym, SYMBOL_BID);
   int    oi[];
   double od[];
   int    no = 0;
   for(int i = 0; i < ArraySize(PLN.z); i++)
     {
      if(PLN.z[i].broken || D == 0 || PLN.z[i].up == (D > 0))
         continue;
      const double edge = (D > 0) ? PLN.z[i].lo : PLN.z[i].hi;
      const double dist = MathAbs(edge - bid);
      ArrayResize(oi, no + 1);
      ArrayResize(od, no + 1);
      int q = no;
      while(q > 0 && od[q - 1] > dist)
        {
         oi[q] = oi[q - 1];
         od[q] = od[q - 1];
         q--;
        }
      oi[q] = i;
      od[q] = dist;
      no++;
     }
   string opp = "";
   for(int q = 0; q < no && q < 3; q++)
     {
      const int zi = oi[q];
      const double edge = (D > 0) ? PLN.z[zi].lo : PLN.z[zi].hi;
      opp += (opp == "" ? "" : " ; ") + g_trader.m_pl.TfShort(g_trader.m_pl.SlotTf(PLN.z[zi].slot)) + " " + DoubleToString(edge, dg);
     }
   if(no > 3)
      opp += " ; +" + IntegerToString(no - 3);
   string imb = "";
   for(int i = 0; i < ArraySize(PLN.f); i++)
      imb += (imb == "" ? "" : ", ") + DoubleToString(PLN.f[i].bot, dg) + "-" + DoubleToString(PLN.f[i].top, dg);
   UiCell("P_7", x + 8, y, "6 Reperes     opposes " + (opp == "" ? "aucun" : opp) + (imb != "" ? " | imbalances " + imb : ""), LCT_COL_SIM_TGT);
   y += row_h;
   string nw = "";
   for(int i = 0; i < ArraySize(PLN.news_t) && i < 4; i++)
      nw += (nw == "" ? "" : " ; ") + TimeToString(PLN.news_t[i], TIME_MINUTES) + " " + StringSubstr(PLN.news_txt[i], 0, 22);
   UiCell("P_8", x + 8, y, "7 Annonces    " + (nw == "" ? (PLN.fund_mode == LCT_FUND_TECH && !g_eng[g_ce].NewsOn() ? "sans objet" : "aucune") : nw), LCT_COL_ARMOR);
   y += row_h;
   const string ds = g_trader.DayStop();
   UiCell("P_9", x + 8, y, "8 Risque      " + DoubleToString(g_trader.RiskPct(), 2) + " % = " + DoubleToString(g_trader.RiskMoney(), 0) + " " +
          AccountInfoString(ACCOUNT_CURRENCY) + " par entree | idee " + DoubleToString(g_trader.IdeaMaxPct(), 1) + " % | " +
          (ds != "" ? ds : "arret a -" + DoubleToString(g_trader.DayStopPct(), 1) + " % ou " + IntegerToString(g_trader.MaxLossesDay()) + " pertes"),
          ds != "" ? LCT_COL_MVS : LCT_COL_ARMOR);
   y += row_h;
   UiCell("P_N", x + 8, y, (PLN.note != "" ? PLN.note + " | " : "") + "plan suivant " + TimeToString(g_trader.m_pl.NextBoundary(TimeCurrent()), TIME_DATE | TIME_MINUTES) +
          " | plan_du_jour.csv", LCT_COL_STEEL);
   PanGeom(LCT_PAN_PLAN, x, y0, W, height);
  }

//+------------------------------------------------------------------+
//| TRACK RECORD                                                      |
//+------------------------------------------------------------------+
void DrawTrackPanel()
  {
   g_trader.RefreshTrack();
   const int row_h = 16;
   const int W     = LCT_PAN_W;
   const int x = PanX(LCT_PAN_TRACK, InpPanelX);
   const int nsym = ArraySize(g_trader.m_tr_sym);
   const bool fold = g_pan_fold[LCT_PAN_TRACK];
   const int lines = fold ? 1 : 1 + 1 + 1 + nsym + 1;
   const int height = fold ? 20 : 8 + row_h * lines;
   const int y0 = PanStackY(LCT_PAN_TRACK, height);
   PanBack("TBG", x, y0, W, height);
   int y = y0 + 4;
   const string since = (g_trader.m_track.since > 0) ? " depuis le " + TimeToString(g_trader.m_track.since, TIME_DATE) : "";
   UiCell("T_T", x + 8, y, LCT_GRIP + "TRACK RECORD" + since + (MQLInfoInteger(MQL_TESTER) ? " (testeur)" : ""), LCT_COL_GOLD);
   PanFoldButton(LCT_PAN_TRACK, x, y0, W);
   if(fold)
     {
      PanGeom(LCT_PAN_TRACK, x, y0, W, height);
      return;
     }
   y += row_h;
   const color tc = (g_trader.m_track.profit > 0) ? LCT_COL_ZONE_VALID : (g_trader.m_track.profit < 0 ? LCT_COL_MVS : LCT_COL_ARMOR);
   UiCell("T_ALL", x + 8, y, "Tous : " + g_trader.TrackLine(g_trader.m_track), tc);
   y += row_h;
   UiCell("T_S", x + 8, y, "Serie : " +
          (g_trader.m_track.streak > 0 ? IntegerToString(g_trader.m_track.streak) + " gains" :
           (g_trader.m_track.streak < 0 ? IntegerToString(-g_trader.m_track.streak) + " pertes" : "-")) +
          " | meilleur " + DoubleToString(g_trader.m_track.r_best, 1) + " R, pire " + DoubleToString(g_trader.m_track.r_worst, 1) + " R" +
          " | signaux " + IntegerToString(g_trader.m_track.signals), LCT_COL_ARMOR);
   y += row_h;
   for(int i = 0; i < nsym; i++)
     {
      const color c = (g_trader.m_tr_by[i].profit > 0) ? LCT_COL_ZONE_VALID : (g_trader.m_tr_by[i].profit < 0 ? LCT_COL_MVS : LCT_COL_ARMOR);
      UiCell("T_R" + IntegerToString(i), x + 8, y, g_trader.m_tr_sym[i] + " : " + g_trader.TrackLine(g_trader.m_tr_by[i]), c);
      y += row_h;
     }
   UiCell("T_N", x + 8, y, "Sorties closes (moitie a 3 R comprise) ; R = multiple du risque initial.", LCT_COL_ARMOR);
   PanGeom(LCT_PAN_TRACK, x, y0, W, height);
  }

//+------------------------------------------------------------------+
//| ZONES : journal des zones recentes du symbole affiche            |
//+------------------------------------------------------------------+
string ZoneStateName(const int st)
  {
   return(st == FDS_Z_VIERGE ? "vierge" : (st == FDS_Z_TOUCHEE ? "touchee" : (st == FDS_Z_VALIDEE ? "a reagi" : "cassee")));
  }

datetime ZoneLast(const int k)
  {
   CLctZoneEngine *eng = GetPointer(g_eng[g_ce]);
   if(eng.g_zones[k].state == FDS_Z_CASSEE && eng.g_zones[k].t_end > 0)
      return(eng.g_zones[k].t_end);
   if(eng.g_zones[k].t_touch > 0)
      return(eng.g_zones[k].t_touch);
   return(eng.g_zones[k].t_form);
  }

string SigFlags(const int k)
  {
   CLctZoneEngine *eng = GetPointer(g_eng[g_ce]);
   string s = "";
   if(eng.g_zones[k].big) s += "G";
   if(eng.g_zones[k].rev) s += "R";
   if(eng.g_zones[k].imp) s += "I";
   return(s == "" ? "-" : s);
  }

void DrawZonesPanel()
  {
   if(g_ce < 0)
      return;
   CLctZoneEngine *eng = GetPointer(g_eng[g_ce]);
   const int row_h = 16;
   const int W     = LCT_PAN_W;
   const int x = PanX(LCT_PAN_ZONES, InpPanelX);
   const bool fold = g_pan_fold[LCT_PAN_ZONES];
   const datetime since = TimeCurrent() - (datetime)InpZoneLogDays * 86400;
   int idx[];
   datetime when[];
   for(int k = 0; k < ArraySize(eng.g_zones); k++)
     {
      const datetime t = ZoneLast(k);
      if(t < since)
         continue;
      const int n = ArraySize(idx);
      ArrayResize(idx, n + 1); ArrayResize(when, n + 1);
      idx[n] = k; when[n] = t;
     }
   for(int a = 1; a < ArraySize(idx); a++)
     {
      const int ki = idx[a]; const datetime ti = when[a]; int b = a - 1;
      while(b >= 0 && when[b] < ti) { idx[b + 1] = idx[b]; when[b + 1] = when[b]; b--; }
      idx[b + 1] = ki; when[b + 1] = ti;
     }
   const int total = ArraySize(idx);
   const int shown = MathMin(total, InpZoneLogRows);
   const int height = fold ? 20 : 8 + row_h * (shown + 3);
   const int y0 = PanStackY(LCT_PAN_ZONES, height);
   PanBack("ZBG", x, y0, W, height);
   int y = y0 + 4;
   UiCell("Z_T", x + 8, y, LCT_GRIP + "ZONES " + _Symbol + " : " + IntegerToString(total) + " sur " +
          IntegerToString(InpZoneLogDays) + " jours (" + IntegerToString(shown) + " affichees)", LCT_COL_GOLD);
   PanFoldButton(LCT_PAN_ZONES, x, y0, W);
   if(fold)
     {
      PanGeom(LCT_PAN_ZONES, x, y0, W, height);
      return;
     }
   y += row_h;
   const int cx[8] = {8, 60, 120, 170, 330, 400, 520, 660};
   const string head[8] = {"Unite", "Figure", "Sens", "Boite", "Etat", "Formee", "Touchee / cassee", "Signif."};
   for(int c = 0; c < 8; c++)
      UiCell("Z_H" + IntegerToString(c), x + cx[c], y, head[c], LCT_COL_GOLD);
   y += row_h;
   for(int r = 0; r < shown; r++)
     {
      const int k = idx[r];
      const int st = eng.g_zones[k].state;
      const color col = (st == FDS_Z_VIERGE) ? LCT_COL_ARMOR : (st == FDS_Z_CASSEE ? LCT_COL_MVS_DIM : LCT_COL_ZONE_VALID);
      const string id = "Z_R" + IntegerToString(r) + "_";
      UiCell(id + "0", x + cx[0], y, eng.SlotName(eng.g_zones[k].slot), col);
      UiCell(id + "1", x + cx[1], y, FDS_PatternShort(eng.g_zones[k].type), col);
      UiCell(id + "2", x + cx[2], y, eng.g_zones[k].up ? "achat" : "vente", col);
      UiCell(id + "3", x + cx[3], y, DoubleToString(eng.g_zones[k].lo, _Digits) + "-" + DoubleToString(eng.g_zones[k].hi, _Digits), col);
      UiCell(id + "4", x + cx[4], y, ZoneStateName(st), col);
      UiCell(id + "5", x + cx[5], y, TimeToString(eng.g_zones[k].t_form, TIME_DATE | TIME_MINUTES), col);
      UiCell(id + "6", x + cx[6], y, (st == FDS_Z_CASSEE && eng.g_zones[k].t_end > 0) ? TimeToString(eng.g_zones[k].t_end, TIME_DATE | TIME_MINUTES)
                                     : (eng.g_zones[k].t_touch > 0 ? TimeToString(eng.g_zones[k].t_touch, TIME_DATE | TIME_MINUTES) : "-"), col);
      UiCell(id + "7", x + cx[7], y, SigFlags(k), col);
      y += row_h;
     }
   UiCell("Z_N", x + 8, y, "Signif. : G grande bougie, R retournement, I impulsion. Fichier zones_" + _Symbol + ".csv", LCT_COL_STEEL);
   PanGeom(LCT_PAN_ZONES, x, y0, W, height);
  }

void WriteZonesFile()
  {
   if(g_ce < 0 || !InpJournal || !g_trader.Own(g_ce))
      return;                       // 1.2 : le graphique qui trade ce marche ecrit ses fichiers
   CLctZoneEngine *eng = GetPointer(g_eng[g_ce]);
   const int h = FileOpen(g_trader.Prefix() + "zones_" + g_trader.m_pl.SafeName(_Symbol) + ".csv",
                          FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | g_trader.FileFlags());
   if(h == INVALID_HANDLE)
      return;
   FileWriteString(h, "unite;figure;sens;niveau;bas;haut;etat;formee;touchee;cassee;grande;retournement;impulsion;reactions\n");
   const datetime since = TimeCurrent() - (datetime)InpZoneLogDays * 86400;
   for(int k = 0; k < ArraySize(eng.g_zones); k++)
     {
      if(ZoneLast(k) < since)
         continue;
      const int st = eng.g_zones[k].state;
      FileWriteString(h, eng.SlotName(eng.g_zones[k].slot) + ";" + FDS_PatternShort(eng.g_zones[k].type) + ";" +
                      (eng.g_zones[k].up ? "achat" : "vente") + ";" + DoubleToString(eng.g_zones[k].level, _Digits) + ";" +
                      DoubleToString(eng.g_zones[k].lo, _Digits) + ";" + DoubleToString(eng.g_zones[k].hi, _Digits) + ";" +
                      ZoneStateName(st) + ";" + TimeToString(eng.g_zones[k].t_form, TIME_DATE | TIME_MINUTES) + ";" +
                      (eng.g_zones[k].t_touch > 0 ? TimeToString(eng.g_zones[k].t_touch, TIME_DATE | TIME_MINUTES) : "") + ";" +
                      ((st == FDS_Z_CASSEE && eng.g_zones[k].t_end > 0) ? TimeToString(eng.g_zones[k].t_end, TIME_DATE | TIME_MINUTES) : "") + ";" +
                      (eng.g_zones[k].big ? "1" : "0") + ";" + (eng.g_zones[k].rev ? "1" : "0") + ";" + (eng.g_zones[k].imp ? "1" : "0") + ";" +
                      IntegerToString(eng.g_zones[k].reactions) + "\n");
     }
   FileClose(h);
  }

//+------------------------------------------------------------------+
//| REGLAGES : choix cles modifiables a l'ecran, gardes par symbole   |
//| jusqu'a "oublier" ; rappel au demarrage (N6)                      |
//+------------------------------------------------------------------+
#define LCT_SET_N 9
string g_set_keys[LCT_SET_N] = {"mode", "risk", "ideas", "pending", "losses", "daystop", "target", "beatr", "market"};

// reglages de l'ecran : un jeu par compte et numero magique (ils valent pour les 5 marches)
string SetKey(const string key)
  {
   return("LCT_SET_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "_" + IntegerToString(InpMagic) + "_" + key);
  }

void SetApply(const string key, const double v)
  {
   const double kept = g_trader.Adjust(key, v);
   GlobalVariableSet(SetKey(key), kept);
  }

void SetLoad()
  {
   for(int i = 0; i < LCT_SET_N; i++)
      if(GlobalVariableCheck(SetKey(g_set_keys[i])))
         g_trader.Adjust(g_set_keys[i], GlobalVariableGet(SetKey(g_set_keys[i])));
  }

// 1.2 : un reglage change sur un graphique vaut pour tous, dans la seconde ; vrai si
// un reglage a change ici
bool SetSync()
  {
   if(MQLInfoInteger(MQL_TESTER))
      return(false);
   bool changed = false;
   for(int i = 0; i < LCT_SET_N; i++)
     {
      const string gk = SetKey(g_set_keys[i]);
      if(!GlobalVariableCheck(gk))
         continue;
      const double v = GlobalVariableGet(gk);
      if(MathAbs(v - g_trader.Get(g_set_keys[i])) > 1e-9)
        {
         const double kept = g_trader.Adjust(g_set_keys[i], v);
         if(MathAbs(kept - v) > 1e-9)
            GlobalVariableSet(gk, kept);         // valeur hors des bornes : la valeur gardee, une fois
         Print("Lancelot : reglage ", g_set_keys[i], " = ", SetText(g_set_keys[i], kept), " (change sur un autre graphique)");
         changed = true;
        }
     }
   return(changed);
  }

void SetForget()
  {
   for(int i = 0; i < LCT_SET_N; i++)
      GlobalVariableDel(SetKey(g_set_keys[i]));
  }

double SetInput(const string key)
  {
   if(key == "mode")    return(InpMode == LCT_MODE_AUTO ? 1.0 : 0.0);
   if(key == "risk")    return(InpRiskPct);
   if(key == "ideas")   return(InpMaxIdeas);
   if(key == "pending") return(InpMaxPending);
   if(key == "losses")  return(InpMaxLossesDay);
   if(key == "daystop") return(InpDayStopPct);
   if(key == "target")  return(InpTargetR);
   if(key == "beatr")   return(InpBeAtR);
   if(key == "market")  return(InpMarketInZone ? 1.0 : 0.0);
   return(0.0);
  }

string SetText(const string key, const double v)
  {
   if(key == "mode")    return(v > 0.5 ? "AUTO" : "SIGNAL");
   if(key == "market")  return(v > 0.5 ? "oui" : "non");
   if(key == "risk" || key == "daystop") return(DoubleToString(v, 2) + " %");
   if(key == "beatr" && v <= 0.0) return("aucun");                  // 1.4 : BE coupe
   if(key == "target" || key == "beatr") return(DoubleToString(v, 1) + " R");
   return(IntegerToString((int)MathRound(v)));
  }

// ce qui differe des inputs (mode compris) ; vide si rien
string SetDrift()
  {
   string d = "";
   for(int i = 0; i < LCT_SET_N; i++)
     {
      const string k = g_set_keys[i];
      if(k == "mode" && MQLInfoInteger(MQL_TESTER))
         continue;                         // le testeur force AUTO
      const double a = g_trader.Get(k);
      const double b = SetInput(k);
      if(MathAbs(a - b) > 1e-9)
         d += (d == "" ? "" : ", ") + k + " " + SetText(k, a) + " (input " + SetText(k, b) + ")";
     }
   return(d);
  }

void SetRow(const int x, const int y, const string key, const string label, const bool toggle)
  {
   const double v = g_trader.Get(key);
   UiCell("S_L" + key, x + 8,   y, label, LCT_COL_ARMOR);
   UiCell("S_V" + key, x + 300, y, SetText(key, v), LCT_COL_GOLD);
   if(toggle)
      SetButton(key + "_p", x + 420, y, "basculer", LCT_COL_INDIGO);
   else
     {
      SetButton(key + "_m", x + 420, y, "-", LCT_COL_INDIGO);
      SetButton(key + "_p", x + 442, y, "+", LCT_COL_INDIGO);
     }
   const double b = SetInput(key);
   UiCell("S_O" + key, x + 500, y, "input : " + SetText(key, b), MathAbs(v - b) > 1e-9 ? LCT_COL_MVS : LCT_COL_STEEL);
  }

void DrawSettingsPanel()
  {
   const int row_h = 16;
   const int W     = LCT_PAN_W;
   const int x = PanX(LCT_PAN_SET, InpPanelX);
   const bool fold = g_pan_fold[LCT_PAN_SET];
   const int height = fold ? 20 : 8 + row_h * (1 + LCT_SET_N + 1);
   const int y0 = PanStackY(LCT_PAN_SET, height);
   PanBack("SBG", x, y0, W, height);
   int y = y0 + 4;
   const bool is_auto = (g_trader.Get("mode") > 0.5);
   UiCell("S_T", x + 8, y, LCT_GRIP + "REGLAGES (tous les marches, " + (is_auto ? "AUTO" : "SIGNAL") + ")",
          is_auto ? LCT_COL_MVS : LCT_COL_GOLD);
   PanFoldButton(LCT_PAN_SET, x, y0, W);
   if(fold)
     {
      PanGeom(LCT_PAN_SET, x, y0, W, height);
      return;
     }
   y += row_h;
   SetRow(x, y, "mode",    "Mode (SIGNAL : alertes ; AUTO : ordres)", true);   y += row_h;
   SetRow(x, y, "risk",    "Risque par entree (R1)",                 false);  y += row_h;
   SetRow(x, y, "ideas",   "Idees ouvertes maximum (R2)",            false);  y += row_h;
   SetRow(x, y, "pending", "Ordres en attente maximum (R2)",         false);  y += row_h;
   SetRow(x, y, "losses",  "Pertes avant l'arret du jour (n. 16)",   false);  y += row_h;
   SetRow(x, y, "daystop", "Arret du jour, perte close (R1)",        false);  y += row_h;
   SetRow(x, y, "target",  "Ratio vise sans zone forte (J1)",        false);  y += row_h;
   SetRow(x, y, "beatr",   "BE a (n. 14)",                           false);  y += row_h;
   SetRow(x, y, "market",  "Prix dans la zone : au marche (I1)",     true);   y += row_h;
   UiCell("S_N", x + 8, y, "Garde pour ce compte jusqu'a 'oublier' ; rappel au demarrage.", LCT_COL_ARMOR);
   SetButton("RESET", x + W - 74, y, "oublier", LCT_COL_MVS);
   PanGeom(LCT_PAN_SET, x, y0, W, height);
  }

//+------------------------------------------------------------------+
//| MESURE : reaction des zones contre le hasard (symbole du graphique)
//+------------------------------------------------------------------+
string Pct(const int part, const int whole)
  {
   if(whole <= 0)
      return("-");
   return(IntegerToString((int)MathRound(100.0 * part / whole)) + "%");
  }

void MeasureRow(const string id, const int x, const int y, const string label,
                const int rs, const int rf, const int cs, const int cf)
  {
   const int  n    = rs + rf;
   const bool low  = (n < 30);
   string     diff = "-";
   color      dclr = LCT_COL_ARMOR;
   if(n > 0 && cs + cf > 0)
     {
      const int d = (int)MathRound(100.0 * rs / n) - (int)MathRound(100.0 * cs / (cs + cf));
      diff = (d > 0 ? "+" : "") + IntegerToString(d) + " pts";
      dclr = low ? LCT_COL_GOLD : (d > 0 ? LCT_COL_ZONE_VALID : LCT_COL_MVS);
     }
   UiCell(id + "a", x + 8,   y, label, LCT_COL_ARMOR);
   UiCell(id + "b", x + 130, y, IntegerToString(n) + (low ? " (peu)" : ""), low ? LCT_COL_GOLD : LCT_COL_ARMOR);
   UiCell(id + "c", x + 210, y, Pct(rs, n), LCT_COL_ZONE_VALID);
   UiCell(id + "d", x + 270, y, Pct(cs, cs + cf), LCT_COL_ARMOR);
   UiCell(id + "e", x + 330, y, diff, dclr);
  }

void DrawMeasure()
  {
   if(g_ce < 0 || !InpMeasure)
      return;
   const int row_h = 16;
   const int x     = PanX(LCT_PAN_MEASURE, InpPanelX);
   const int nrows = TF_SLOTS + FAM_N + 1;
   const int mh = g_pan_fold[LCT_PAN_MEASURE] ? 20 : 8 + row_h * (nrows + 3);
   const int y0 = PanStackY(LCT_PAN_MEASURE, mh);
   PanBack("MBG", x, y0, LCT_PAN_W, mh);
   int y = y0 + 4;
   UiCell("M_T", x + 8, y, LCT_GRIP + "MESURE " + _Symbol + " : reaction avant cassure, hors annonces", LCT_COL_GOLD);
   PanFoldButton(LCT_PAN_MEASURE, x, y0, LCT_PAN_W);
   if(g_pan_fold[LCT_PAN_MEASURE])
     {
      PanGeom(LCT_PAN_MEASURE, x, y0, LCT_PAN_W, 20);
      return;
     }
   y += row_h;
   UiCell("M_Ha", x + 8,   y, "",          LCT_COL_GOLD);
   UiCell("M_Hb", x + 130, y, "Resolues",  LCT_COL_GOLD);
   UiCell("M_Hc", x + 210, y, "Zones",     LCT_COL_GOLD);
   UiCell("M_Hd", x + 270, y, "Hasard",    LCT_COL_GOLD);
   UiCell("M_He", x + 330, y, "Ecart",     LCT_COL_GOLD);
   y += row_h;
   int rs, rf, cs, cf;
   for(int s = 0; s < TF_SLOTS; s++)
     {
      g_eng[g_ce].Stat(s, -1, rs, rf, cs, cf);
      MeasureRow("M_S" + IntegerToString(s), x, y, g_eng[g_ce].SlotName(s), rs, rf, cs, cf);
      y += row_h;
     }
   const string fam[FAM_N] = {"Harami", "Avalement", "Avalement double"};
   for(int f = 0; f < FAM_N; f++)
     {
      g_eng[g_ce].Stat(-1, f, rs, rf, cs, cf);
      MeasureRow("M_F" + IntegerToString(f), x, y, fam[f], rs, rf, cs, cf);
      y += row_h;
     }
   g_eng[g_ce].Stat(-1, -1, rs, rf, cs, cf);
   MeasureRow("M_TOT", x, y, "Total", rs, rf, cs, cf);
   y += row_h;
   UiCell("M_N", x + 8, y, "Temoin : meme geometrie, bougie au hasard. < 30 : peu fiable.", LCT_COL_ARMOR);
   PanGeom(LCT_PAN_MEASURE, x, y0, LCT_PAN_W, mh);
  }

//+------------------------------------------------------------------+
//| FONDAMENTAL : F1 calendrier, F2 scores, F3 taux, F4 correlations  |
//+------------------------------------------------------------------+
string FundSigned(const double v, const int d)
  {
   if(v == EMPTY_VALUE)
      return("-");
   return((v > 0 ? "+" : "") + DoubleToString(v, d));
  }

color FundColor(const double v)
  {
   if(v == EMPTY_VALUE || MathAbs(v) < 0.05)
      return(LCT_COL_ARMOR);
   return(v > 0 ? LCT_COL_ZONE_VALID : LCT_COL_MVS);
  }

void DrawFundamental()
  {
   const int row_h = 16;
   const int x     = PanX(LCT_PAN_FUND, InpPanelX);
   const int W     = LCT_PAN_W;
   const int ncur  = ArraySize(g_fund.m_cur);
   const int nsym  = g_fund.m_nsym;
   const int nweek = MathMin(5, ArraySize(g_fund.m_week));
   int ncorr = 0;
   for(int a = 0; a < nsym; a++)
      for(int b = a + 1; b < nsym; b++)
         if(MathAbs(g_fund.m_corr[a][b]) >= InpCorrStrong || g_fund.IsBreak(a, b))
            ncorr++;
   ncorr = MathMin(ncorr, 6);
   const int lines = 1 + (1 + 1 + ncur) + (1 + 1 + nsym) + (1 + MathMax(nweek, 1)) + (1 + MathMax(ncorr, 1)) + 1;
   const int fh = g_pan_fold[LCT_PAN_FUND] ? 20 : 8 + row_h * lines;
   const int y0 = PanStackY(LCT_PAN_FUND, fh);
   PanBack("FBG", x, y0, W, fh);
   int y = y0 + 4;
   const color clim = (g_fund.m_climate_n == 0) ? LCT_COL_ARMOR : FundColor(g_fund.m_climate);
   UiCell("F_T", x + 8, y, LCT_GRIP + "FONDAMENTAL", LCT_COL_GOLD);
   UiCell("F_C", x + 120, y, g_fund.ClimateText(), clim);
   PanFoldButton(LCT_PAN_FUND, x, y0, W);
   if(g_pan_fold[LCT_PAN_FUND])
     {
      PanGeom(LCT_PAN_FUND, x, y0, W, 20);
      return;
     }
   y += row_h;
   UiCell("F_DT", x + 8, y, "Devises : surprises des publications, taux directeur", LCT_COL_GOLD);
   y += row_h;
   UiCell("F_DHa", x + 8,   y, "Devise", LCT_COL_GOLD);
   UiCell("F_DHb", x + 70,  y, "Score",  LCT_COL_GOLD);
   UiCell("F_DHc", x + 130, y, "Publ.",  LCT_COL_GOLD);
   UiCell("F_DHd", x + 180, y, "Taux",   LCT_COL_GOLD);
   UiCell("F_DHe", x + 250, y, "Ton",    LCT_COL_GOLD);
   UiCell("F_DHf", x + 300, y, "Derniere publication forte (actuel, consensus, precedent)", LCT_COL_GOLD);
   y += row_h;
   for(int c = 0; c < ncur; c++)
     {
      const string id = "F_D" + IntegerToString(c);
      const double sc = g_fund.CurScore(g_fund.m_cur[c].code);
      string rt = "-";
      if(g_fund.m_cur[c].rate != EMPTY_VALUE)
        {
         rt = DoubleToString(g_fund.m_cur[c].rate, 2);
         if(g_fund.m_cur[c].rate_prev != EMPTY_VALUE && g_fund.m_cur[c].rate_prev != g_fund.m_cur[c].rate)
            rt += (g_fund.m_cur[c].rate > g_fund.m_cur[c].rate_prev) ? " ^" : " v";
        }
      const int tn = g_fund.m_cur[c].tone;
      UiCell(id + "a", x + 8,   y, g_fund.m_cur[c].code, LCT_COL_ARMOR);
      UiCell(id + "b", x + 70,  y, FundSigned(sc, 2), FundColor(sc));
      UiCell(id + "c", x + 130, y, IntegerToString(g_fund.m_cur[c].n_events), LCT_COL_ARMOR);
      UiCell(id + "d", x + 180, y, rt, LCT_COL_ARMOR);
      UiCell(id + "e", x + 250, y, tn > 0 ? "restr." : (tn < 0 ? "accom." : "-"), FundColor(tn));
      UiCell(id + "f", x + 300, y, g_fund.m_cur[c].last_txt == "" ? "-" : StringSubstr(g_fund.m_cur[c].last_txt, 0, 63), LCT_COL_ARMOR);
      y += row_h;
     }
   UiCell("F_ST", x + 8, y, "Symboles (D7, R5) : lecture maintenant, photo du plan, direction", LCT_COL_GOLD);
   y += row_h;
   UiCell("F_SHa", x + 8,   y, "Symbole",   LCT_COL_GOLD);
   UiCell("F_SHb", x + 120, y, "Regle",     LCT_COL_GOLD);
   UiCell("F_SHc", x + 240, y, "Maintenant", LCT_COL_GOLD);
   UiCell("F_SHd", x + 360, y, "Plan",      LCT_COL_GOLD);
   UiCell("F_SHe", x + 470, y, "Direction", LCT_COL_GOLD);
   y += row_h;
   for(int s = 0; s < nsym && s < ArraySize(g_eng); s++)
     {
      const string sym = g_fund.Sym(s);
      const string id  = "F_S" + IntegerToString(s);
      const int    lf  = g_trader.LiveFund(s);
      const bool   made = (s < ArraySize(g_trader.m_pl.p) && g_trader.m_pl.p[s].made);
      const int    D   = made ? g_trader.m_pl.p[s].Dir() : 0;
      UiCell(id + "a", x + 8,   y, sym, LCT_COL_ARMOR);
      UiCell(id + "b", x + 120, y, g_trader.m_pl.FundModeName(g_trader.FundMode(s)), LCT_COL_ARMOR);
      UiCell(id + "c", x + 240, y, g_trader.FundMode(s) == LCT_FUND_TECH ? "-" :
             (!g_trader.LiveFundOk(s) ? "indispo" : g_trader.m_pl.DirName(lf) + " (" + FundSigned(g_trader.LiveFundVal(s), 2) + ")"), FundColor(lf));
      UiCell(id + "d", x + 360, y, FundShort(s), LCT_COL_ARMOR);
      UiCell(id + "e", x + 470, y, made ? g_trader.m_pl.DirName(D) + (g_trader.m_pl.p[s].man_set ? " (Sola)" : "") : "-", FundColor(D));
      y += row_h;
     }
   UiCell("F_WT", x + 8, y, "Annonces a venir, fort impact", LCT_COL_GOLD);
   y += row_h;
   if(nweek == 0)
     {
      UiCell("F_W0", x + 8, y, "aucune annonce de ce niveau d'ici 7 jours", LCT_COL_ARMOR);
      y += row_h;
     }
   for(int w = 0; w < nweek; w++)
     {
      const string id = "F_W" + IntegerToString(w);
      UiCell(id + "a", x + 8,   y, TimeToString(g_fund.m_week[w].time, TIME_DATE | TIME_MINUTES), LCT_COL_ARMOR);
      UiCell(id + "b", x + 130, y, g_fund.m_week[w].cur, LCT_COL_GOLD);
      UiCell(id + "c", x + 170, y, StringSubstr(g_fund.m_week[w].name, 0, 40), LCT_COL_ARMOR);
      UiCell(id + "d", x + 460, y, "prev. " + g_fund.m_week[w].forecast + " / prec. " + g_fund.m_week[w].previous, LCT_COL_ARMOR);
      y += row_h;
     }
   UiCell("F_KT", x + 8, y, "Correlations fortes (longue / courte)", LCT_COL_GOLD);
   y += row_h;
   int k = 0;
   for(int a = 0; a < nsym && k < 6; a++)
      for(int b = a + 1; b < nsym && k < 6; b++)
        {
         const bool brk = g_fund.IsBreak(a, b);
         if(MathAbs(g_fund.m_corr[a][b]) < InpCorrStrong && !brk)
            continue;
         const string id = "F_K" + IntegerToString(k);
         UiCell(id + "a", x + 8,   y, g_fund.Sym(a) + " / " + g_fund.Sym(b), LCT_COL_ARMOR);
         UiCell(id + "b", x + 200, y, FundSigned(g_fund.m_corr[a][b], 2) + " / " + FundSigned(g_fund.m_corr_s[a][b], 2),
                FundColor(g_fund.m_corr[a][b]));
         UiCell(id + "c", x + 320, y, brk ? "RUPTURE" : (g_fund.m_corr[a][b] > 0 ? "meme sens" : "sens oppose"),
                brk ? LCT_COL_GOLD : LCT_COL_ARMOR);
         y += row_h;
         k++;
        }
   if(k == 0)
     {
      UiCell("F_K0", x + 8, y, "aucune paire au-dessus de " + DoubleToString(InpCorrStrong, 2), LCT_COL_ARMOR);
      y += row_h;
     }
   UiCell("F_N", x + 8, y, "EURUSD : doit confirmer. Or, petrole : le dollar ne doit pas contredire.", LCT_COL_ARMOR);
   PanGeom(LCT_PAN_FUND, x, y0, W, 8 + row_h * lines);
  }

//+------------------------------------------------------------------+
//| CLICS ET SOURIS                                                   |
//+------------------------------------------------------------------+
void DirectionClick(const int dir, const bool back)
  {
   if(!PlanReady())
      return;
   const string sym = g_eng[g_ce].Symbol();
   if(back)
      g_trader.m_pl.ClearManual(g_eng[g_ce], g_ce);
   else
      g_trader.m_pl.SetManual(g_eng[g_ce], g_ce, dir);
   g_trader.PublishDir(g_ce);              // 1.2 : la correction vaut pour les autres graphiques
   if(g_trader.Own(g_ce) || !OwnerAlive(sym))   // sinon le graphique qui trade ce marche l'annonce
      g_trader.Tell(sym + " : direction " + (back ? "revenue a la proposition de Lancelot (" + g_trader.m_pl.DirName(PLN.Dir()) + ")"
                                            : "corrigee par Sola : " + g_trader.m_pl.DirName(dir)) + ", jusqu'au plan suivant.");
   g_trader.Process(g_eng[g_ce], g_ce);
  }

bool PanClick(const string sparam)
  {
   const string bp = LCT_PREFIX + "UI_B_";
   if(StringFind(sparam, bp) != 0)
      return(false);
   ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
   const string b = StringSubstr(sparam, StringLen(bp));
   if(b == "SET_HIDEALL" || b == "SET_SHOWALL")
     {
      g_hide_all = (b == "SET_HIDEALL");
      GlobalVariableSet(HideKey(), g_hide_all ? 1.0 : 0.0);
      Render(false);
      return(true);
     }
   if(b == "SET_THEME")
     {
      LctThemeSet(!LCT_DARK);
      GlobalVariableSet("LCT_THEME_" + _Symbol + "_" + IntegerToString(ChartID() % 100000), LCT_DARK ? 1.0 : 0.0);
      if(InpApplyTheme)
         g_theme.Apply(ChartID());
      Render(true);
      return(true);
     }
   if(b == "VIEW")
     {
      g_analysis = !g_analysis;
      GlobalVariableSet(ViewKey(), g_analysis ? 1.0 : 0.0);
      Render(true);
      return(true);
     }
   if(b == "DIRUP" || b == "DIRDN" || b == "DIRNO" || b == "DIRAUTO")
     {
      DirectionClick(b == "DIRUP" ? 1 : (b == "DIRDN" ? -1 : 0), b == "DIRAUTO");
      Render(true);
      return(true);
     }
   if(b == "SET_RESET")
     {
      SetForget();
      Print("Lancelot : reglages de l'ecran oublies, relancer l'EA pour revenir aux inputs.");
      Render(false);
      return(true);
     }
   if(StringFind(b, "SET_") == 0)
     {
      // SET_<cle>_<m|p>
      const string rest = StringSubstr(b, 4);
      const int us = StringFind(rest, "_");
      if(us < 0)
         return(false);
      const string key  = StringSubstr(rest, 0, us);
      const bool   plus = (StringSubstr(rest, us + 1) == "p");
      double step = 1.0;
      if(key == "risk")    step = 0.25;
      if(key == "daystop") step = 0.5;
      if(key == "target")  step = 0.5;
      if(key == "beatr")   step = 0.5;
      if(key == "mode" || key == "market")
         SetApply(key, g_trader.Get(key) > 0.5 ? 0.0 : 1.0);
      else
         SetApply(key, g_trader.Get(key) + (plus ? step : -step));
      Render(false);
      return(true);
     }
   if(StringFind(b, "FOLD") == 0)
     {
      const int i = (int)StringToInteger(StringSubstr(b, 4));
      if(i < 0 || i >= LCT_PAN_N)
         return(false);
      g_pan_fold[i] = !g_pan_fold[i];
      PanSave(i);
      Render(false);
      return(true);
     }
   return(false);
  }

bool PanMouse(const int x, const int y, const int state)
  {
   const bool left = ((state & 1) != 0);
   if(g_drag < 0)
     {
      if(left && !g_mouse_down)
         for(int i = 0; i < LCT_PAN_N; i++)
           {
            if(g_pan_w[i] <= 0)
               continue;
            if(x < g_pan_px[i] || x >= g_pan_px[i] + g_pan_w[i] ||
               y < g_pan_py[i] || y >= g_pan_py[i] + PanGrip(i))
               continue;
            if(i == LCT_PAN_TABLE && x >= g_pan_px[i] + g_pan_w[i] - 300)
               continue;          // boutons du tableau
            if(i != LCT_PAN_SIM && x >= g_pan_px[i] + g_pan_w[i] - 24)
               continue;          // bouton replier
            g_drag    = i;
            g_drag_dx = x - g_pan_px[i];
            g_drag_dy = y - g_pan_py[i];
            g_drag_tick = GetTickCount();
            ChartSetInteger(0, CHART_MOUSE_SCROLL, false);
            break;
           }
      g_mouse_down = left;
      return(g_drag >= 0);
     }
   const int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   const int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS);
   const int nx = MathMax(0, MathMin(cw - 60, x - g_drag_dx));
   const int ny = MathMax(0, MathMin(ch - PanGrip(g_drag), y - g_drag_dy));
   if(left)
     {
      if(nx != g_pan_x[g_drag] || ny != g_pan_y[g_drag])
        {
         g_pan_x[g_drag] = nx;
         g_pan_y[g_drag] = ny;
         if(GetTickCount() - g_drag_tick >= 40)
           {
            g_drag_tick = GetTickCount();
            Render(false);
           }
        }
     }
   else
     {
      g_pan_x[g_drag] = nx;
      g_pan_y[g_drag] = ny;
      PanSave(g_drag);
      g_drag = -1;
      ChartSetInteger(0, CHART_MOUSE_SCROLL, true);
      Render(false);
     }
   g_mouse_down = left;
   return(true);
  }

//+------------------------------------------------------------------+
// chart = false : seuls les panneaux sont redessines ; chart = true :
// tout, objets du graphique compris (plan, zones, entree, dernier trade)
void Render(const bool chart = true)
  {
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE))
      return;
   if(chart)
      ObjectsDeleteAll(0, LCT_PREFIX);
   else
      ObjectsDeleteAll(0, LCT_PREFIX + "UI_");

   if(g_ce >= 0 && chart && InpDraw)
     {
      if(g_analysis)
         DrawAnalysis();
      else
         DrawPlanChart();
      DrawDirectionLine();
      DrawTrades();
      if(InpShowPastTrades > 0)
         DrawLastTrade();
     }

   Comment("");
   if(GlobalVariableCheck(HideKey()))
      g_hide_all = (GlobalVariableGet(HideKey()) > 0.5);
   if(g_hide_all)
     {
      UiButton("SET_SHOWALL", 10, InpPanelY, 64, "LANCELOT", LCT_COL_INDIGO);
      if(InpSimulator && g_ce >= 0)
        {
         g_sim.SetHidden(true);
         g_sim.Refresh(g_eng[g_ce], g_trader, g_ce, false, InpPanelY);
        }
      ChartRedraw();
      return;
     }
   if(InpSimulator)
      g_sim.SetHidden(false);
   if(InpShowTable)
      DrawTable();
   g_stack_y = (InpShowTable ? g_table_bottom : InpPanelY) + 6;
   if(InpShowPlan)
      DrawPlanPanel();
   if(InpShowZones)
     {
      DrawZonesPanel();
      if(chart)
         WriteZonesFile();
     }
   if(InpShowTrack)
      DrawTrackPanel();
   if(InpShowSettings)
      DrawSettingsPanel();
   if(InpShowMeasure)
      DrawMeasure();
   if(InpShowFund)
      DrawFundamental();
   if(InpSimulator && g_ce >= 0)
     {
      if(chart)
         g_sim.ClearPanel();        // recree apres les objets du graphique : reste au-dessus
      g_sim.Place(g_pan_x[LCT_PAN_SIM], g_pan_y[LCT_PAN_SIM]);
      g_sim.Refresh(g_eng[g_ce], g_trader, g_ce, false, InpShowTable ? g_table_bottom + 6 : InpPanelY);
      PanGeom(LCT_PAN_SIM, g_sim.PanelX(), g_sim.PanelY(), g_sim.PanelW(), g_sim.PanelH());
     }
   ChartRedraw();
  }

#endif // LCT_DISPLAY_MQH
//+------------------------------------------------------------------+
