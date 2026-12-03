//+------------------------------------------------------------------+
//|                                             LCT_Simulator.mqh    |
//|                                                       Lancelot   |
//|                                                                  |
//|  Simulateur de position (N4, R9) : trois lignes deplacables a la |
//|  souris (entree, stop, repere) et une fenetre qui montre les huit|
//|  controles de la decision de Lancelot, calcules par les memes    |
//|  fonctions (CLctTrader::Check).                                  |
//|                                                                  |
//|  Placement initial (bouton REGLES) :                             |
//|   1. l'entree retenue par Lancelot pour ce symbole ;             |
//|   2. sinon la zone d'entree M5 a H1 utilisable la plus proche,   |
//|      dans l'entonnoir d'abord (grande bougie H4/D1, 2.5) ;       |
//|   3. sinon une position libre autour du prix.                    |
//|                                                                  |
//|  POSER : ordre reel au numero magique de Lancelot, meme taille   |
//|  (1 % du capital initial), meme gestion. L'analyse (direction,   |
//|  entonnoir, ratio) reste la decision de Sola. Un garde-fou       |
//|  (horaires, limites, courtier) s'affiche sur le bouton ; un      |
//|  second clic dans les 10 s passe outre (1.2). Jamais leves :     |
//|  une zone une entree, une idee par symbole, la taille minimale.  |
//|  2e ENTREE : seconde entree a la main (S3).                      |
//|                                                                  |
//|  Prefixe LCTSIM_ : les objets survivent au redessin de l'EA.     |
//+------------------------------------------------------------------+
#ifndef LCT_SIMULATOR_MQH
#define LCT_SIMULATOR_MQH

#include <Lancelot\LCT_Trade.mqh>
#include <Lancelot\LCT_Theme.mqh>

#define SIM_PREFIX   "LCTSIM_"
#define SIM_L_ENTRY  "LCTSIM_ENTRY"
#define SIM_L_SL     "LCTSIM_SL"
#define SIM_L_TP     "LCTSIM_TP"
#define SIM_PANEL_W  372

class CLctSimulator
  {
private:
   bool     m_on;
   string   m_sym;
   LctCand  m_c;           // trade du simulateur (zone, entree, stop, taille)
   double   m_tp;          // repere (aucun objectif pose)
   string   m_source;      // d'ou vient le placement
   string   m_note;
   string   m_trade_msg;   // resultat du dernier clic
   bool     m_hidden;
   int      m_nopp;
   double   m_opp_p[2];
   double   m_opp_r[2];
   string   m_opp_tf[2];
   double   m_rr;
   double   m_loss;
   double   m_gain;
   bool     m_valid;
   int      m_top;
   int      m_px, m_py;
   int      m_lx, m_ly;
   int      m_lw, m_lh;
   string   m_font;
   string   m_font_b;
   datetime m_confirm_until;   // POSER malgre un garde-fou : second clic avant cette heure (1.2)

public:
            CLctSimulator() : m_on(true), m_sym(""), m_tp(0.0), m_source(""), m_note(""), m_trade_msg(""), m_hidden(false),
                              m_nopp(0), m_rr(0.0), m_loss(0.0), m_gain(0.0), m_valid(false), m_top(22), m_px(-1), m_py(-1),
                              m_lx(0), m_ly(0), m_lw(0), m_lh(0), m_font("Bahnschrift"), m_font_b("Bahnschrift SemiBold"),
                              m_confirm_until(0)
     {
      Free();
     }

   bool     IsOn() const { return(m_on); }
   void     Place(const int x, const int y) { m_px = x; m_py = y; }
   int      PanelX() const { return(m_lx); }
   int      PanelY() const { return(m_ly); }
   int      PanelW() const { return(m_lw); }
   int      PanelH() const { return(m_lh); }
   void     SetFonts(const string regular, const string bold) { m_font = regular; m_font_b = bold; }
   void     SetHidden(const bool h) { m_hidden = h; if(h) ClearPanel(); }

   // aucune zone : position libre
   void Free()
     {
      m_c.e = -1; m_c.sym = m_sym; m_c.buy = true; m_c.add = false; m_c.slot = -1; m_c.type = 0;
      m_c.lo = 0.0; m_c.hi = 0.0; m_c.level = 0.0; m_c.t_start = 0; m_c.t_form = 0; m_c.key = "";
      m_c.market = false; m_c.entry = 0.0; m_c.sl = 0.0; m_c.tp = 0.0; m_c.rr = 0.0; m_c.wall = 0.0;
      m_c.lots = 0.0; m_c.block = ""; m_c.warn = ""; m_c.fun = "";
     }

   //================================================================//
   //   PLACEMENT SELON LA DECISION DE LANCELOT                      //
   //================================================================//
   void Reset(CLctZoneEngine &eng, CLctTrader &tr, const int e)
     {
      m_sym = eng.Symbol();
      m_note = "";
      m_confirm_until = 0;
      //--- 1. l'entree retenue par Lancelot
      const int ci = tr.CandOf(e);
      if(ci >= 0)
        {
         m_c = tr.m_cand[ci];
         m_tp = m_c.tp;
         m_source = "entree retenue par Lancelot (" + tr.KeyShort(m_c.key) + ")";
         m_note = m_c.block;
         Refresh(eng, tr, e, true, -1);
         return;
        }
      //--- 2. la zone d'entree utilisable la plus proche (dans l'entonnoir d'abord)
      const int D = (e >= 0 && e < ArraySize(tr.m_pl.p) && tr.m_pl.p[e].made) ? tr.m_pl.p[e].Dir() : 0;
      int    best = -1;
      bool   best_in = false;
      double best_d = DBL_MAX;
      for(int k = 0; k < ArraySize(eng.g_zones); k++)
        {
         const bool buy = eng.g_zones[k].up;
         if(D != 0 && (D > 0) != buy)
            continue;
         string why;
         if(!tr.EntryUsable(eng, e, k, buy, why))
            continue;
         const string key = eng.ZoneKey(k);
         if(tr.KeyUsed(m_sym, key) || tr.IsRefused(m_sym + "|" + key))
            continue;                  // zone deja jouee ou refusee : pas de second ordre dessus
         const bool   in_plan = tr.FunnelOk(eng, eng.g_zones[k].lo, eng.g_zones[k].hi, buy);
         const double d = tr.ZoneDistance(m_sym, eng.g_zones[k].lo, eng.g_zones[k].hi, buy);
         if((in_plan && !best_in) || (in_plan == best_in && d < best_d))
           {
            best = k;
            best_in = in_plan;
            best_d = d;
           }
        }
      if(best >= 0)
        {
         LctCand c;
         if(tr.BuildFromZone(eng, e, best, false, c))
           {
            m_c = c;
            m_tp = c.tp;
            m_source = "zone " + tr.KeyShort(c.key) + (best_in ? (tr.Funnel() == LCT_FUNNEL_NONE ? "" : " dans l'entonnoir") : " hors de l'entonnoir") +
                       (D == 0 ? ", sans direction" : "");
            Refresh(eng, tr, e, true, -1);
            return;
           }
        }
      //--- 3. position libre autour du prix (stop a 10 pips, a deplacer)
      Free();
      m_c.e = e;
      m_c.sym = m_sym;
      const double bid  = SymbolInfoDouble(m_sym, SYMBOL_BID);
      const double pt   = SymbolInfoDouble(m_sym, SYMBOL_POINT);
      const int    dg   = (int)SymbolInfoInteger(m_sym, SYMBOL_DIGITS);
      const double dist = 10.0 * pt * ((dg == 3 || dg == 5) ? 10 : 1);
      m_c.entry = NormalizeDouble(bid, dg);
      m_c.sl    = NormalizeDouble(bid - dist, dg);
      m_tp      = NormalizeDouble(bid + dist * tr.TargetR(), dg);
      m_source  = "position libre : aucune zone d'entree utilisable";
      Refresh(eng, tr, e, true, -1);
     }

   //================================================================//
   //   LIGNES                                                       //
   //================================================================//
   void Line(const string name, const double price, const color clr, const int width, const string tip,
             const ENUM_LINE_STYLE style = STYLE_SOLID, const string label = "")
     {
      const bool fresh = (ObjectFind(0, name) < 0);
      if(fresh)
         ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
      else
         ObjectSetDouble(0, name, OBJPROP_PRICE, price);
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
      ObjectSetInteger(0, name, OBJPROP_STYLE, style);
      if(label != "")
        {
         const string ln = SIM_PREFIX + "LB_" + StringSubstr(name, StringLen(SIM_PREFIX));
         const datetime tl = TimeCurrent() - PeriodSeconds(_Period) * 25;
         if(ObjectFind(0, ln) < 0)
            ObjectCreate(0, ln, OBJ_TEXT, 0, tl, price);
         ObjectSetInteger(0, ln, OBJPROP_TIME, 0, tl);
         ObjectSetDouble(0,  ln, OBJPROP_PRICE, 0, price);
         ObjectSetString(0,  ln, OBJPROP_TEXT, label);
         ObjectSetString(0,  ln, OBJPROP_FONT, "Consolas");
         ObjectSetInteger(0, ln, OBJPROP_FONTSIZE, 8);
         ObjectSetInteger(0, ln, OBJPROP_COLOR, clr);
         ObjectSetInteger(0, ln, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
         ObjectSetInteger(0, ln, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, ln, OBJPROP_HIDDEN, true);
        }
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, true);
      if(fresh)
         ObjectSetInteger(0, name, OBJPROP_SELECTED, true);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, false);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
      ObjectSetString(0,  name, OBJPROP_TEXT, tip);
      ObjectSetString(0,  name, OBJPROP_TOOLTIP, tip + " (glisser pour deplacer)");
     }

   void ZRect(const string id, const datetime t1, const double p1, const datetime t2, const double p2, const color clr, const string tip)
     {
      const string name = SIM_PREFIX + id;
      if(!ObjectCreate(0, name, OBJ_RECTANGLE, 0, t1, p1, t2, p2))
         return;
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
      ObjectSetInteger(0, name, OBJPROP_FILL, true);
      ObjectSetInteger(0, name, OBJPROP_BACK, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetString(0,  name, OBJPROP_TOOLTIP, tip);
     }

   // right (1.4) : libelle au bout droit du segment (zones de la route : ne recouvre plus
   // le libelle de l'ordre, a gauche)
   void ZSeg(const string id, const datetime t1, const datetime t2, const double p, const color clr,
             const ENUM_LINE_STYLE style, const string label, const bool right)
     {
      const string name = SIM_PREFIX + id;
      if(ObjectCreate(0, name, OBJ_TREND, 0, t1, p, t2, p))
        {
         ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
         ObjectSetInteger(0, name, OBJPROP_STYLE, style);
         ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
         ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
         ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
        }
      const string ln = name + "_l";
      if(ObjectCreate(0, ln, OBJ_TEXT, 0, right ? TimeCurrent() : t1, p))   // a droite : finit a la bougie en cours, toujours visible
        {
         ObjectSetString(0,  ln, OBJPROP_TEXT, label);
         ObjectSetString(0,  ln, OBJPROP_FONT, "Consolas");
         ObjectSetInteger(0, ln, OBJPROP_FONTSIZE, 8);
         ObjectSetInteger(0, ln, OBJPROP_COLOR, clr);
         ObjectSetInteger(0, ln, OBJPROP_ANCHOR, right ? ANCHOR_RIGHT_LOWER : ANCHOR_LEFT_LOWER);
         ObjectSetInteger(0, ln, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, ln, OBJPROP_HIDDEN, true);
        }
     }

   bool HasZone() const { return(m_c.key != "" && m_c.hi > m_c.lo); }

   double SecondPrice(CLctTrader &tr)
     {
      const int dg = (int)SymbolInfoInteger(m_sym, SYMBOL_DIGITS);
      const double h = m_c.hi - m_c.lo;
      return(NormalizeDouble(m_c.buy ? m_c.entry - tr.SecondFrac() * h : m_c.entry + tr.SecondFrac() * h, dg));
     }

   // le trade dessine comme ceux de reference : boite grise, ordre en tirets bleus (achat)
   // ou rouges (vente), SL orange, zones opposees jaunes, repere jaune fin
   void Draw(CLctTrader &tr)
     {
      if(!m_on || m_sym == "")
         return;
      const int dg = (int)SymbolInfoInteger(m_sym, SYMBOL_DIGITS);
      ObjectsDeleteAll(0, SIM_PREFIX + "Z_");
      const color ec = m_c.buy ? LCT_COL_SIM_BUY : LCT_COL_SIM_SELL;
      const string side = m_c.buy ? "BUY LIMIT " : "SELL LIMIT ";
      Line(SIM_L_ENTRY, m_c.entry, ec, 1, "Entree " + DoubleToString(m_c.entry, dg), STYLE_DASH, side + DoubleToString(m_c.lots, 2));
      Line(SIM_L_SL,    m_c.sl,    LCT_COL_SIM_SL, 1, "Stop " + DoubleToString(m_c.sl, dg), STYLE_DASH, "SL");
      Line(SIM_L_TP,    m_tp,      LCT_COL_SIM_TGT, 1, "Repere " + DoubleToString(m_tp, dg), STYLE_DOT, "1:" + DoubleToString(m_rr, 1));
      const datetime t1 = TimeCurrent() - PeriodSeconds(_Period) * 25;
      const datetime t2 = TimeCurrent() + PeriodSeconds(_Period) * 25;
      if(HasZone())
        {
         ZRect("Z_BOX", t1, m_c.hi, t2, m_c.lo, LCT_COL_SIM_ZONE, tr.KeyShort(m_c.key));
         ZSeg("Z_E2", t1, t2, SecondPrice(tr), ec, STYLE_DOT, "2e entree (a la main)", false);
        }
      for(int i = 0; i < m_nopp; i++)
         ZSeg("Z_OP" + IntegerToString(i), t1, t2, m_opp_p[i], LCT_COL_SIM_TGT, STYLE_SOLID,
              m_opp_tf[i] + "  " + DoubleToString(m_opp_r[i], 1) + " R", true);
     }

   //================================================================//
   //   CALCUL                                                       //
   //================================================================//
   void Recalc(CLctTrader &tr, const int e)
     {
      m_c.e   = e;
      m_c.sym = m_sym;
      m_c.buy = (m_tp > m_c.entry);
      m_valid = m_c.buy ? (m_c.sl < m_c.entry && m_tp > m_c.entry) : (m_c.sl > m_c.entry && m_tp < m_c.entry);
      const double risk = MathAbs(m_c.entry - m_c.sl);
      m_rr = (risk > 0.0) ? MathAbs(m_tp - m_c.entry) / risk : 0.0;
      m_c.lots = tr.LotsFor(m_sym, m_c.buy, m_c.entry, m_c.sl);   // R1 : la taille suit la regle (1.4 : profit reel)
      double p = 0.0;
      m_loss = 0.0;
      m_gain = 0.0;
      const ENUM_ORDER_TYPE ot = m_c.buy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
      if(m_c.lots > 0.0)
        {
         if(OrderCalcProfit(ot, m_sym, m_c.lots, m_c.entry, m_c.sl, p))
            m_loss = p;
         if(OrderCalcProfit(ot, m_sym, m_c.lots, m_c.entry, m_tp, p))
            m_gain = p;
        }
      //--- zones qui barrent la route a l'entree (1.4 : selon le reglage de route, 3.7 ; une
      //    zone qui contient l'entree ne barre pas), les deux plus proches, en R
      m_nopp = 0;
      if(risk <= 0.0 || e < 0 || e >= ArraySize(tr.m_pl.p) || !tr.m_pl.p[e].made)
         return;
      double bd[2];
      bd[0] = DBL_MAX;
      bd[1] = DBL_MAX;
      for(int i = 0; i < ArraySize(tr.m_pl.p[e].z); i++)
        {
         if(!tr.m_pl.EntryBlocks(e, i, m_c.buy, m_c.entry, tr.Route()))
            continue;
         const double lo = tr.m_pl.p[e].z[i].lo, hi = tr.m_pl.p[e].z[i].hi;
         const double edge = m_c.buy ? lo : hi;
         const double d = MathAbs(edge - m_c.entry);
         int pos = -1;
         if(d < bd[0])
            pos = 0;
         else
            if(d < bd[1])
               pos = 1;
         if(pos < 0)
            continue;
         if(pos == 0)
           {
            bd[1] = bd[0];
            m_opp_p[1] = m_opp_p[0];
            m_opp_r[1] = m_opp_r[0];
            m_opp_tf[1] = m_opp_tf[0];
           }
         bd[pos] = d;
         m_opp_p[pos] = edge;
         m_opp_r[pos] = d / risk;
         m_opp_tf[pos] = tr.m_pl.TfShort(tr.m_pl.SlotTf(tr.m_pl.p[e].z[i].slot));
        }
      m_nopp = (bd[1] < DBL_MAX) ? 2 : (bd[0] < DBL_MAX ? 1 : 0);
     }

   //================================================================//
   //   FENETRE                                                      //
   //================================================================//
   void Rect(const string id, const int x, const int y, const int w, const int h, const color bg, const color border)
     {
      const string name = SIM_PREFIX + "R_" + id;
      if(ObjectFind(0, name) < 0)
         ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER,      CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE,   x);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE,   y);
      ObjectSetInteger(0, name, OBJPROP_XSIZE,       MathMax(w, 1));
      ObjectSetInteger(0, name, OBJPROP_YSIZE,       MathMax(h, 1));
      ObjectSetInteger(0, name, OBJPROP_BGCOLOR,     bg);
      ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, name, OBJPROP_COLOR,       border);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE,  false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,      true);
      ObjectSetInteger(0, name, OBJPROP_BACK,        false);
     }

   void Text(const string id, const int x, const int y, const string text, const color clr,
             const int size, const bool bold, const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER, const string tip = "")
     {
      const string name = SIM_PREFIX + "T_" + id;
      if(ObjectFind(0, name) < 0)
         ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_ANCHOR,     anchor);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE,  x);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE,  y);
      ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   size);
      ObjectSetString(0,  name, OBJPROP_FONT,       bold ? m_font_b : m_font);
      ObjectSetString(0,  name, OBJPROP_TEXT,       (text == "") ? " " : text);
      ObjectSetString(0,  name, OBJPROP_TOOLTIP,    (tip == "") ? "\n" : tip);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetInteger(0, name, OBJPROP_BACK,       false);
     }

   void Button(const string id, const int x, const int y, const int w, const string text,
               const color bg = clrNONE, const int h = 20, const int size = 8)
     {
      const string name = SIM_PREFIX + "B_" + id;
      if(ObjectFind(0, name) < 0)
         ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE,    x);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE,    y);
      ObjectSetInteger(0, name, OBJPROP_XSIZE,        w);
      ObjectSetInteger(0, name, OBJPROP_YSIZE,        h);
      ObjectSetInteger(0, name, OBJPROP_BGCOLOR,      bg == clrNONE ? LCT_COL_INDIGO : bg);
      ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, LCT_COL_GOLD);
      ObjectSetInteger(0, name, OBJPROP_COLOR,        LCT_COL_BTN_TEXT);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE,     size);
      ObjectSetString(0,  name, OBJPROP_FONT,         m_font_b);
      ObjectSetString(0,  name, OBJPROP_TEXT,         text);
      ObjectSetInteger(0, name, OBJPROP_STATE,        false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE,   false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,       true);
     }

   void Section(const string id, const int x, const int y, const int w, const string title)
     {
      Text("S_" + id, x, y, title, LCT_COL_GOLD, 7, true);
      Rect("S_" + id, x + 8 + StringLen(title) * 7, y + 6, w - 8 - StringLen(title) * 7, 1, LCT_COL_GOLD_DIM, LCT_COL_GOLD_DIM);
     }

   // pastille : le texte entier (1.2), sur deux lignes plus petites s'il est long
   void Chip(const string id, const int x, const int y, const int w, const bool ok, const string text, const string tip)
     {
      Rect("C_" + id, x, y, w, 22, ok ? LCT_COL_BLAZE_DIM : LCT_COL_MVS_DIM, ok ? LCT_COL_BLAZE : LCT_COL_MVS);
      const string full = (tip == "") ? text : text + "\n" + tip;
      const int n = StringLen(text);
      if(n <= 26)
        {
         ObjectDelete(0, SIM_PREFIX + "T_C_" + id + "b");
         Text("C_" + id, x + w / 2, y + 11, text, LCT_COL_ARMOR, 8, true, ANCHOR_CENTER, full);
         return;
        }
      // coupe a l'espace le plus proche du milieu
      const int mid = n / 2;
      int cut = -1;
      for(int d = 0; d < mid && cut < 0; d++)
        {
         if(StringGetCharacter(text, mid - d) == ' ')
            cut = mid - d;
         else
            if(mid + d < n && StringGetCharacter(text, mid + d) == ' ')
               cut = mid + d;
        }
      string a = (cut > 0) ? StringSubstr(text, 0, cut) : StringSubstr(text, 0, mid);
      string b = (cut > 0) ? StringSubstr(text, cut + 1) : StringSubstr(text, mid);
      if(StringLen(a) > 34)
         a = StringSubstr(a, 0, 33) + ".";
      if(StringLen(b) > 34)
         b = StringSubstr(b, 0, 33) + ".";
      Text("C_" + id,       x + w / 2, y + 6,  a, LCT_COL_ARMOR, 7, true, ANCHOR_CENTER, full);
      Text("C_" + id + "b", x + w / 2, y + 16, b, LCT_COL_ARMOR, 7, true, ANCHOR_CENTER, full);
     }

   // garde-fou qu'aucune confirmation ne leve : une zone une entree, une idee par
   // symbole (et les conditions d'un ajout, R12), la taille minimale, R2 (l'ordre serait
   // suspendu, la position fermee) et la fenetre du vendredi (la position serait fermee
   // aussitot) ; vide sinon
   string Locked(CLctTrader &tr, const LctCheck &k)
     {
      if(!k.risk_ok)
         return(k.risk_txt);
      const string dup = tr.DupGuard(m_c);
      if(dup != "")
         return(dup);
      if(!m_c.add && tr.PositionsOn(m_sym) == 0 && tr.OpenIdeas() >= tr.MaxIdeas())
         return(IntegerToString(tr.MaxIdeas()) + " idees ouvertes (R2)");
      if(tr.FridayDue(m_sym))
         return("fermeture du vendredi (R11)");
      return("");
     }

   // la fenetre de confirmation vient de se fermer : le bouton redevient GARDE-FOU
   bool ConfirmExpired()
     {
      if(m_confirm_until > 0 && TimeLocal() >= m_confirm_until)
        {
         m_confirm_until = 0;
         m_trade_msg = "";
         return(true);
        }
      return(false);
     }

   // le garde-fou qui bloque (horaires d'abord, puis taille, puis limites)
   string GuardText(const LctCheck &k)
     {
      return(!k.time_ok ? k.time_txt : (!k.risk_ok ? k.risk_txt : k.limit_txt));
     }

   bool Armed() const { return(m_confirm_until > 0 && TimeLocal() < m_confirm_until); }

   string Money(const double v, const bool sign)
     {
      const string s   = DoubleToString(MathAbs(v), 2);
      const int    dot = StringFind(s, ".");
      const string ip  = (dot >= 0) ? StringSubstr(s, 0, dot) : s;
      const string fp  = (dot >= 0) ? StringSubstr(s, dot) : "";
      string out = "";
      const int n = StringLen(ip);
      for(int i = 0; i < n; i++)
        {
         out += StringSubstr(ip, i, 1);
         const int rem = n - 1 - i;
         if(rem > 0 && rem % 3 == 0)
            out += " ";
        }
      return((v < 0 ? "-" : (sign ? "+" : "")) + out + fp);
     }

   void DrawPanel(CLctZoneEngine &eng, CLctTrader &tr, const int e)
     {
      if(m_hidden)
        {
         ClearPanel();
         m_lw = 0; m_lh = 0;
         return;
        }
      const int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
      const int W  = SIM_PANEL_W;
      const int y0 = (m_py >= 0) ? m_py : m_top;
      if(!m_on)
        {
         const int bx = (m_px >= 0) ? m_px : MathMax(10, cw - 180);
         Button("OPEN", bx, y0, 110, "SIMULATEUR");
         m_lx = bx; m_ly = y0; m_lw = 110; m_lh = 20;
         return;
        }
      const int x0 = (m_px >= 0) ? MathMax(0, MathMin(m_px, cw - W - 10)) : MathMax(10, cw - W - 70);
      m_lx = x0; m_ly = y0; m_lw = W; m_lh = 490;

      const int    dg   = (int)SymbolInfoInteger(m_sym, SYMBOL_DIGITS);
      const double pt   = SymbolInfoDouble(m_sym, SYMBOL_POINT);
      const double pip  = pt * ((dg == 3 || dg == 5) ? 10 : 1);
      const string cur  = AccountInfoString(ACCOUNT_CURRENCY);
      const double cap  = tr.Capital();
      const double rpct = (cap > 0.0) ? -m_loss / cap * 100.0 : 0.0;
      const double gpct = (cap > 0.0) ?  m_gain / cap * 100.0 : 0.0;

      //--- les huit controles, par la decision de Lancelot
      LctCheck k;
      tr.Check(eng, e, m_c, k);
      const bool all_ok = m_valid && (k.score == 8);

      double margin = 0.0;
      if(m_c.lots > 0.0)
         if(!OrderCalcMargin(m_c.buy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, m_sym, m_c.lots, m_c.entry, margin))
            margin = 0.0;
      const double free_m = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      const bool   mg_ok  = (margin <= free_m);

      const int x  = x0 + 12;
      const int iw = W - 24;
      int y = y0;
      const color side_c = m_c.buy ? LCT_COL_BLAZE : LCT_COL_MVS;

      Rect("BODY", x0, y0, W, 600, LCT_COL_NIGHT, LCT_COL_GOLD);
      Rect("HEAD", x0, y0, W, 32, LCT_COL_ARMOR, LCT_COL_GOLD);
      Rect("CORE", x0 + 12, y0 + 11, 10, 10, LCT_COL_MVS, LCT_COL_GOLD);
      Text("TITLE", x0 + 30, y0 + 16, "LANCELOT", LCT_COL_NIGHT, 11, true, ANCHOR_LEFT);
      Text("VER",   x0 + 112, y0 + 16, LCT_VERSION_NAME, LCT_COL_GOLD, 9, true, ANCHOR_LEFT);
      Text("SUB",   x0 + 146, y0 + 16, "SIMULATEUR  " + m_sym, LCT_DARK ? LCT_COL_INDIGO : LCT_COL_VARIS, 9, false, ANCHOR_LEFT);
      Rect("SIDE", x0 + W - 86, y0 + 6, 74, 20, !m_valid ? LCT_COL_STEEL : side_c, LCT_COL_GOLD);
      Text("SIDE", x0 + W - 49, y0 + 16, !m_valid ? "INVALIDE" : (m_c.buy ? "ACHAT" : "VENTE"), LCT_COL_BTN_TEXT, 9, true, ANCHOR_CENTER);
      Rect("TRIM", x0, y0 + 32, W, 3, LCT_COL_GOLD, LCT_COL_GOLD);
      y = y0 + 44;

      //=== 1. DECISION
      Section("A", x, y, iw, "DECISION");
      y += 16;
      Rect("ABOX", x, y, iw, 176, LCT_COL_INDIGO_DIM, LCT_COL_INDIGO);
      const string verdict = !m_valid ? "INVALIDE" : (all_ok ? "CONFORME" : (!k.hard_ok ? "REFUSE" : "A TOI DE DECIDER"));
      Text("VERD", x + 12, y + 8, verdict, all_ok ? LCT_COL_WINGS : LCT_COL_MVS, 13, true);
      Text("SCORE", x + iw - 12, y + 8, IntegerToString(k.score) + " / 8", LCT_COL_GOLD, 13, true, ANCHOR_RIGHT_UPPER);
      Text("WHY", x + 12, y + 30, all_ok ? "memes regles que Lancelot : tout est respecte" : "manque : " + k.first,
           all_ok ? LCT_COL_WINGS : LCT_COL_ARMOR, 8, false);
      string src = (m_note != "") ? m_source + "  |  " + m_note : m_source;
      if(StringLen(src) > 58)
         src = StringSubstr(src, 0, 57) + ".";
      Text("SRC", x + 12, y + 46, src, LCT_COL_VARIS, 7, false, ANCHOR_LEFT_UPPER, m_source + "\n" + m_note);
      const int cwid = (iw - 24 - 6) / 2;
      const int cx1 = x + 12, cx2 = cx1 + cwid + 6;
      const int cy1 = y + 64, cy2 = cy1 + 26, cy3 = cy2 + 26, cy4 = cy3 + 26;
      Chip("1", cx1, cy1, cwid, k.dir_ok,    "1 " + k.dir_txt,    "Direction du plan et fondamental (D7, R3, R5)");
      Chip("2", cx2, cy1, cwid, k.zone_ok,   "2 " + k.zone_txt,   "Zone d'entree : regle de la methode (2.6)");
      Chip("3", cx1, cy2, cwid, k.funnel_ok, "3 " + k.funnel_txt, "Entonnoir (2.5) : reglage");
      Chip("4", cx2, cy2, cwid, k.stop_ok,   "4 " + k.stop_txt,   "Stop de la regle (3.3)");
      Chip("5", cx1, cy3, cwid, k.rr_ok,     "5 " + k.rr_txt,     "Ratio : " + DoubleToString(tr.TargetR(), 0) + " R sans zone forte D1/H4 opposee (J1, R10) ; dessous : decision de Sola (J2)");
      Chip("6", cx2, cy3, cwid, k.risk_ok,   "6 " + k.risk_txt,   "Taille : " + DoubleToString(tr.RiskPct(), 2) + " % du capital initial par entree (R1)");
      Chip("7", cx1, cy4, cwid, k.time_ok,   "7 " + k.time_txt,   "Annonce (S6), pause de minuit (S8), spread (S5), marche ouvert : garde-fou");
      Chip("8", cx2, cy4, cwid, k.limit_ok,  "8 " + k.limit_txt,  "Arret du jour, idees, ordres en attente, risque de l'idee, correlation : garde-fou");
      y += 188;

      //=== 2. LE TRADE
      Section("B", x, y, iw, "LE TRADE");
      y += 18;
      const int vx = x + 86;
      const double risk_p = MathAbs(m_c.entry - m_c.sl);
      const bool mkt = m_c.buy ? (SymbolInfoDouble(m_sym, SYMBOL_ASK) <= m_c.entry) : (SymbolInfoDouble(m_sym, SYMBOL_BID) >= m_c.entry);
      Text("P_O0", x,  y, "Ordre", LCT_COL_STEEL, 8, false);
      Text("P_O1", vx, y, (m_c.buy ? "BUY " : "SELL ") + (mkt ? string("MARCHE  ") : string("LIMIT  ")) + DoubleToString(m_c.entry, dg), side_c, 9, true);
      y += 17;
      Text("P_Z0", x,  y, "Zone", LCT_COL_STEEL, 8, false);
      Text("P_Z1", vx, y, HasZone() ? tr.KeyShort(m_c.key) + "  " + DoubleToString(m_c.lo, dg) + " - " + DoubleToString(m_c.hi, dg)
                                     : "aucune (position libre)", LCT_COL_ARMOR, 8, false);
      y += 16;
      Text("P_S0", x,  y, "Stop", LCT_COL_STEEL, 8, false);
      Text("P_S1", vx, y, DoubleToString(m_c.sl, dg) + "   " + DoubleToString(risk_p / pip, 1) + " pips", LCT_COL_SIM_SL, 8, false);
      y += 16;
      Text("P_2E0", x,  y, "2e entree", LCT_COL_STEEL, 8, false);
      Text("P_2E1", vx, y, HasZone() ? DoubleToString(SecondPrice(tr), dg) + "   a la main, meme stop (S3)" : "sans zone : non",
           LCT_COL_ARMOR, 8, false);
      y += 16;
      Text("P_T0", x,  y, "Repere", LCT_COL_STEEL, 8, false);
      Text("P_T1", vx, y, DoubleToString(m_tp, dg) + "   1:" + DoubleToString(m_rr, 1) + "   (aucun objectif pose)", LCT_COL_SIM_TGT, 8, false);
      y += 16;
      string opp = "aucune zone forte";
      if(m_nopp > 0)
        {
         opp = m_opp_tf[0] + " " + DoubleToString(m_opp_p[0], dg) + "  " + DoubleToString(m_opp_r[0], 1) + " R";
         if(m_nopp > 1)
            opp += "   |   " + m_opp_tf[1] + " " + DoubleToString(m_opp_r[1], 1) + " R";
        }
      Text("P_OP0", x,  y, "Opposees", LCT_COL_STEEL, 8, false);
      Text("P_OP1", vx, y, opp, LCT_COL_SIM_TGT, 8, false);
      y += 16;
      Text("P_L0", x,  y, "Lots", LCT_COL_STEEL, 8, false);
      Text("P_L1", vx, y, DoubleToString(m_c.lots, 2) + "   " + DoubleToString(tr.RiskPct(), 2) + " % du capital initial", LCT_COL_ARMOR, 8, false);
      y += 22;

      //=== 3. RISQUE
      Section("C", x, y, iw, "RISQUE");
      y += 16;
      const int tw = (iw - 8) / 2;
      Rect("LOSS", x, y, tw, 40, LCT_COL_PANEL, LCT_COL_MVS_DIM);
      Text("LOSS0", x + 10, y + 5, "AU STOP", LCT_COL_STEEL, 7, false);
      Text("LOSS1", x + 10, y + 18, Money(m_loss, false) + " " + cur, LCT_COL_MVS, 10, true);
      Text("LOSS2", x + tw - 10, y + 5, DoubleToString(-rpct, 2) + " %", LCT_COL_MVS, 7, false, ANCHOR_RIGHT_UPPER);
      Rect("GAIN", x + tw + 8, y, tw, 40, LCT_COL_PANEL, LCT_COL_BLAZE_DIM);
      Text("GAIN0", x + tw + 18, y + 5, "AU REPERE", LCT_COL_STEEL, 7, false);
      Text("GAIN1", x + tw + 18, y + 18, Money(m_gain, true) + " " + cur, LCT_COL_BLAZE, 10, true);
      Text("GAIN2", x + 2 * tw - 2, y + 5, "+" + DoubleToString(gpct, 2) + " %", LCT_COL_BLAZE, 7, false, ANCHOR_RIGHT_UPPER);
      y += 48;
      const int red_w = (m_rr > 0.0) ? (int)MathRound(iw / (1.0 + m_rr)) : iw;
      Rect("BAR_R", x, y, MathMax(red_w, 2), 6, LCT_COL_MVS, LCT_COL_MVS);
      Rect("BAR_G", x + red_w, y, MathMax(iw - red_w, 1), 6, LCT_COL_BLAZE, LCT_COL_BLAZE);
      y += 12;
      Text("MG0", x, y, "MARGE", LCT_COL_STEEL, 7, false);
      Text("MG1", x + iw, y - 1, Money(margin, false) + " " + cur + "  /  libre " + Money(free_m, false),
           mg_ok ? LCT_COL_ARMOR : LCT_COL_MVS, 8, !mg_ok, ANCHOR_RIGHT_UPPER);
      y += 20;

      //=== 4. ACTIONS : POSER toujours visible (1.2) ; un garde-fou demande un second clic
      const bool   mine  = tr.Own(e);          // 1.2 : seul le graphique qui trade ce marche pose
      const string lk    = (m_valid && !k.hard_ok) ? Locked(tr, k) : "";
      const bool   armed = Armed() && mine && m_valid && !k.hard_ok && lk == "";
      color pbg = !m_valid ? LCT_COL_STEEL : (!k.hard_ok ? LCT_COL_STEEL : (all_ok ? side_c : (m_c.buy ? LCT_COL_BLAZE_DIM : LCT_COL_MVS_DIM)));
      if(armed)
         pbg = LCT_COL_MVS;
      if(!mine)
         pbg = LCT_COL_STEEL;
      string ptxt;
      if(!mine)
         ptxt = "POSER : SUR LE GRAPHIQUE QUI TRADE " + m_sym;
      else
         if(!m_valid)
            ptxt = "LIGNES INCOHERENTES";
         else
            if(!k.hard_ok)
               ptxt = (lk != "") ? "IMPOSSIBLE : " + lk : (armed ? "CONFIRMER ? " : "GARDE-FOU : ") + GuardText(k);
            else
               ptxt = (all_ok ? "POSER " : "POSER QUAND MEME (" + IntegerToString(k.score) + "/8) ") + (m_c.buy ? "BUY " : "SELL ") +
                      (mkt ? "MARCHE" : "LIMIT " + DoubleToString(m_c.entry, dg));
      int psize = 8;                            // texte long : plus petit plutot que coupe
      if(StringLen(ptxt) > 52)
        {
         psize = 7;
         if(StringLen(ptxt) > 64)
            ptxt = StringSubstr(ptxt, 0, 63) + ".";
        }
      Button("POSE", x, y, iw, ptxt, pbg, 26, psize);
      y += 32;
      const int bw2 = (iw - 6) / 2;
      Button("SECOND", x,           y, bw2, "2e ENTREE (S3)");
      Button("FLIP",   x + bw2 + 6, y, bw2, "INVERSER");
      y += 26;
      Button("RULES", x,           y, bw2, "REGLES");
      Button("HIDE",  x + bw2 + 6, y, bw2, "MASQUER");
      y += 26;
      if(m_trade_msg != "")
        {
         string tm = m_trade_msg;
         if(StringLen(tm) > 60)
            tm = StringSubstr(tm, 0, 59) + ".";
         Text("P_TM", x, y, tm, StringFind(m_trade_msg, "envoye") >= 0 ? LCT_COL_ZONE_VALID : LCT_COL_MVS, 8, false, ANCHOR_LEFT_UPPER, m_trade_msg);
         y += 18;
        }
      ObjectSetInteger(0, SIM_PREFIX + "R_BODY", OBJPROP_YSIZE, y - y0);
      m_lh = y - y0;
     }

   // lines = false : redessin periodique de l'EA, les lignes ne bougent pas
   void Refresh(CLctZoneEngine &eng, CLctTrader &tr, const int e, const bool lines = true, const int top = -1)
     {
      if(m_sym == "")
         return;
      if(top >= 0)
         m_top = top;
      Recalc(tr, e);
      if(lines)
         Draw(tr);
      DrawPanel(eng, tr, e);
      ChartRedraw();
     }

   void Clear()
     {
      ObjectsDeleteAll(0, SIM_PREFIX);
     }

   void ClearPanel()
     {
      ObjectsDeleteAll(0, SIM_PREFIX + "R_");
      ObjectsDeleteAll(0, SIM_PREFIX + "T_");
      ObjectsDeleteAll(0, SIM_PREFIX + "B_");
     }

   //================================================================//
   //   SOURIS ET BOUTONS                                            //
   //================================================================//
   bool OnEvent(const int id, const string sparam, CLctZoneEngine &eng, CLctTrader &tr, const int e)
     {
      if(id == CHARTEVENT_OBJECT_DRAG || id == CHARTEVENT_OBJECT_CHANGE)
        {
         if(sparam != SIM_L_ENTRY && sparam != SIM_L_SL && sparam != SIM_L_TP)
            return(false);
         const int    dg = (int)SymbolInfoInteger(m_sym, SYMBOL_DIGITS);
         const double p  = NormalizeDouble(ObjectGetDouble(0, sparam, OBJPROP_PRICE), dg);
         if(sparam == SIM_L_ENTRY)
           {
            const double d = p - m_c.entry;     // l'entree emmene stop et repere
            m_c.entry = p;
            m_c.sl    = NormalizeDouble(m_c.sl + d, dg);
            m_tp      = NormalizeDouble(m_tp + d, dg);
           }
         if(sparam == SIM_L_SL)
            m_c.sl = p;
         if(sparam == SIM_L_TP)
            m_tp = p;
         m_source = "reglage a la souris";
         m_note   = "";
         m_confirm_until = 0;                  // le trade a change : nouvelle confirmation
         Refresh(eng, tr, e, true, -1);
         return(true);
        }
      if(id == CHARTEVENT_CHART_CHANGE)
        {
         Refresh(eng, tr, e, true, -1);
         return(false);
        }
      if(id != CHARTEVENT_OBJECT_CLICK || StringFind(sparam, SIM_PREFIX + "B_") != 0)
         return(false);
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      const string b = StringSubstr(sparam, StringLen(SIM_PREFIX) + 2);
      if(b == "OPEN")
        {
         m_on = true;
         Clear();
         Reset(eng, tr, e);
         return(true);
        }
      if(b == "HIDE")
        {
         m_on = false;
         Clear();
        }
      else
         if(b == "RULES")
           {
            m_trade_msg = "";
            Reset(eng, tr, e);
            return(true);
           }
         else
            if(b == "POSE")
              {
               if(!tr.Own(e))
                  m_trade_msg = "un autre graphique trade " + m_sym + " : poser depuis celui-ci";
               else
                  if(!m_valid)
                     m_trade_msg = "lignes incoherentes";
                  else
                    {
                     LctCheck k;
                     tr.Check(eng, e, m_c, k);
                     const string lk = k.hard_ok ? "" : Locked(tr, k);
                     if(lk != "")
                       {
                        m_confirm_until = 0;
                        m_trade_msg = lk;                     // jamais leve
                       }
                     else
                        if(!k.hard_ok && !Armed())
                          {
                           m_confirm_until = TimeLocal() + 10;  // premier clic : confirmation demandee
                           m_trade_msg = "garde-fou : clique encore sous 10 s pour confirmer";
                          }
                        else
                          {
                           const bool force = !k.hard_ok;
                           LctCand c = m_c;
                           c.e   = e;
                           c.sym = m_sym;
                           const string err = tr.ManualOrder(eng, e, c, force);
                           m_confirm_until = 0;
                           m_trade_msg = (err == "") ? (force ? "ordre envoye malgre le garde-fou" : "ordre envoye") : err;
                          }
                    }
              }
            else
               if(b == "SECOND")
                 {
                  if(!tr.Own(e))
                     m_trade_msg = "un autre graphique trade " + m_sym + " : poser depuis celui-ci";
                  else
                    {
                     const string err = tr.SecondEntry(eng, e, m_c.key, m_c.hi - m_c.lo);
                     m_trade_msg = (err == "") ? "seconde entree envoyee" : err;
                    }
                 }
               else
                  if(b == "FLIP")
                    {
                     const int dg = (int)SymbolInfoInteger(m_sym, SYMBOL_DIGITS);
                     m_c.sl = NormalizeDouble(2.0 * m_c.entry - m_c.sl, dg);
                     m_tp   = NormalizeDouble(2.0 * m_c.entry - m_tp, dg);
                     m_source = "inverse a la main";
                     m_note   = "";
                     m_confirm_until = 0;
                    }
      Refresh(eng, tr, e, true, -1);
      return(true);
     }
  };

#endif // LCT_SIMULATOR_MQH
//+------------------------------------------------------------------+
