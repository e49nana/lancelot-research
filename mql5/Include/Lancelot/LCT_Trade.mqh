//+------------------------------------------------------------------+
//|                                                 LCT_Trade.mqh    |
//|                                                       Lancelot   |
//|                                                                  |
//|  Decision, risque, ordres, gestion, journal (specification 1.3). |
//|                                                                  |
//|  Une seule decision (principe 4) : le plan du jour (LCT_Plan),   |
//|  la zone d'entree retenue, les garde-fous et l'ordre sont        |
//|  calcules ici ; le graphique, les panneaux et le simulateur      |
//|  lisent ce calcul sans le refaire.                               |
//|                                                                  |
//|   Entree    : zone d'entree du sens de la direction, dans        |
//|               l'entonnoir du reglage (regles retirees de la      |
//|               version publique)                                  |
//|   Ordre     : limite au bord de la zone, ou au marche ; stop de  |
//|               la regle (retiree) ; 1 % du capital initial par    |
//|               entree ; sous le ratio vise : signal seulement     |
//|   Graphiques: chacun ne trade que son marche (1.2)               |
//|   Gestion   : BE a 1 R (spread et commission compris), stop      |
//|               derriere les nouvelles zones, moitie a 3 R, sortie |
//|               a la zone opposee, fermeture du vendredi, ajouts   |
//|   Limites   : 2 % par idee, 2 idees, 5 ordres en attente, arret  |
//|               du jour, annonce, spread, 23:30-01:00              |
//+------------------------------------------------------------------+
#ifndef LCT_TRADE_MQH
#define LCT_TRADE_MQH

#include <Trade\Trade.mqh>
#include <Lancelot\LCT_ZoneEngine.mqh>
#include <Lancelot\LCT_Plan.mqh>
#include <Lancelot\LCT_Theme.mqh>

#define LCT_MAX_SYMBOLS 32

enum ENUM_LCT_MODE
  {
   LCT_MODE_SIGNAL = 0,   // signal : alerte et journal, aucun ordre de Lancelot
   LCT_MODE_AUTO   = 1    // auto : ordres et gestion
  };

// entonnoir (2.5, 1.3) : le rejeu compare les deux
enum ENUM_LCT_FUNNEL
  {
   LCT_FUNNEL_BIG  = 0,   // grande bougie H4/D1 du sens, jamais cassee
   LCT_FUNNEL_NONE = 1    // sans entonnoir
  };

// 1.4 (2.6) : unites d'entree, reglage optimisable
enum ENUM_LCT_UNITS
  {
   LCT_UNITS_M5_H1   = 0,   // M5, M15, M30 et H1 (2.6)
   LCT_UNITS_M15_H1  = 1,   // M15, M30 et H1
   LCT_UNITS_M15_M30 = 2    // M15 et M30
  };

// 1.4 (4) : stop suiveur, reglage optimisable
enum ENUM_LCT_TRAIL
  {
   LCT_TRAIL_ENTRY = 0,     // sur l'unite de la zone d'entree (K2)
   LCT_TRAIL_H1    = 1,     // sur H1
   LCT_TRAIL_NONE  = 2      // aucun stop suiveur
  };

//--- marches suivis (B1, R13)
#define LCT_MK_OTHER   -1
#define LCT_MK_EURUSD  0
#define LCT_MK_GOLD    1
#define LCT_MK_OIL     2
#define LCT_MK_BTC     3
#define LCT_MK_BOOM    4

//--- prefixes des commentaires d'ordre
#define LCT_TAG_MAIN   "LCT|"     // premiere entree (Lancelot ou simulateur)
#define LCT_TAG_SECOND "LCT2|"    // seconde entree, posee a la main (R9)
#define LCT_TAG_ADD    "LCT+|"    // ajout a BE (R12)
#define LCT_EDGE_CLOSE_MIN 15     // 27c (3.6, 5) : minutes avant une fin de seance (ordres retires, aucun nouveau)
#define LCT_EDGE_OPEN_MIN  5      // 27c (3.6, 5) : minutes apres une reprise de cotation (aucun nouvel ordre)
#define LCT_GAP_SEC    1800       // 27c : pause de cotation (plus de 30 minutes entre deux bougies M5)

struct LctTradeConfig
  {
   ENUM_LCT_MODE Mode;
   long          Magic;
   double        Capital;         // capital initial (3.4)
   double        RiskPct;         // R1 : par entree
   double        IdeaMaxPct;      // R1 : par idee
   int           MaxIdeas;        // R2
   int           MaxPending;      // R2
   double        DayStopPct;      // R1 : arret du jour, perte close du jour
   int           MaxLossesDay;    // n. 16
   double        TargetR;         // J1
   double        BeAtR;           // n. 14
   double        PartialAtR;      // S4
   double        SecondFrac;      // S3
   int           MaxAdds;         // R12
   bool          MarketInZone;    // I1
   double        SpreadMaxPct;    // S5
   int           QuietFrom;       // S8 : minutes depuis minuit, serveur (23:30 = 1410)
   int           QuietTo;         //      (01:00 = 60)
   bool          FridayClose;     // R11
   int           FridayMin;       // minutes avant la fermeture du vendredi
   bool          CorrGuard;       // L7
   double        CorrGuardLevel;
   int           PlanHour;        // C2
   int           Funnel;          // ENUM_LCT_FUNNEL (2.5)
   int           ZoneMaxAgeH;     // 1.4 (2.6) : age maximum d'une zone d'entree, heures de marche (0 = sans limite)
   int           Route;           // 1.4 (3.7) : ENUM_LCT_ROUTE
   int           EntryUnits;      // 1.4 (2.6) : ENUM_LCT_UNITS
   double        MarginMult;      // 1.4 : multiplicateur de la marge
   int           Trail;           // 1.4 (4) : ENUM_LCT_TRAIL
   bool          ExitOpposite;    // 1.4 (K5) : sortie complete a la zone opposee
   int           LinePivot;       // S10
   int           LineContacts;
   double        LineTol;
   bool          Alerts;
   bool          Push;
   bool          Journal;
   bool          FilesCommon;
   bool          TgOn;
   string        TgToken;
   string        TgChat;
  };

//--- une entree possible : zone d'entree, ordre, garde-fous (copie : aucun indice de zone)
struct LctCand
  {
   int      e;          // moteur (symbole)
   string   sym;
   bool     buy;
   bool     add;        // ajout sur une position a BE (R12)
   int      slot;       // unite de la zone d'entree (M5 a H1), -1 : position libre
   int      type;
   double   lo;
   double   hi;
   double   level;
   datetime t_start;
   datetime t_form;
   string   key;        // "M30|3|1729584000", "" : position libre
   bool     market;     // I1 : prix deja dans la zone
   double   entry;
   double   sl;
   double   tp;         // repere a TargetR (aucun objectif pose)
   double   rr;         // R disponibles avant la premiere zone forte (99 : route libre)
   double   wall;       // bord de la premiere zone forte (0 : aucune)
   double   lots;
   string   block;      // garde-fou qui empeche l'ordre ("" : rien)
   string   warn;       // sous le ratio vise : signal seulement
   string   fun;        // entonnoir retenu (journal, 2.5) : grande bougie, aucun, ajout
  };

//--- controle des regles pour le simulateur (memes fonctions que la decision)
struct LctCheck
  {
   bool     dir_ok;
   string   dir_txt;
   bool     zone_ok;
   string   zone_txt;
   bool     funnel_ok;
   string   funnel_txt;
   bool     stop_ok;
   string   stop_txt;
   bool     rr_ok;
   string   rr_txt;
   bool     risk_ok;
   string   risk_txt;
   bool     time_ok;
   string   time_txt;
   bool     limit_ok;
   string   limit_txt;
   int      score;
   string   first;      // premiere regle manquante
   bool     hard_ok;    // garde-fous (horaires et limites) : sinon l'ordre est refuse
  };

// dernier trade possible : derniere ligne ORDRE / SIGNAL / MANUEL du journal du build en cours
struct LctLast
  {
   bool     ok;
   datetime time;
   string   event;
   bool     buy;
   string   key;
   double   entry;
   double   sl;
   double   tp;
   bool     filled;     // ligne REMPLI lue
   datetime t_fill;
   double   p_fill;
   bool     closed;     // ligne CLOTURE lue
   string   result;
   datetime t_exit;
   double   p_exit;
   string   part;       // resultat de la moitie (CLOTURE_PARTIELLE), vide sinon
  };

// track record : bilan des trades clos au numero magique
struct LctTrack
  {
   int      trades, gains, pertes, be;
   double   profit, r_total, r_best, r_worst;
   int      streak;
   int      signals;
   datetime since;
  };

//+------------------------------------------------------------------+
class CLctTrader
  {
private:
   LctTradeConfig m_cfg;
   CTrade         m_trade;
   string         m_prefix;       // "Lancelot\\" ou "Lancelot\\rejeu_<symbole>_" (testeur)
   string         m_signaled[];   // annonces deja faites (anti-doublon)
   string         m_tick_warned[]; // 1.4 : symboles dont la valeur du tick s'ecarte du profit reel (signale une fois)
   string         m_manual_keys[]; // 1.4 : "symbole|zone" des ordres poses a la main (journal, tous builds)
   string         m_refused[];    // zones refusees par le courtier aujourd'hui
   string         m_tg_queue[];
   datetime       m_tr_time;
   int            m_losses_today;
   double         m_pl_today;
   datetime       m_day;
   datetime       m_day_calc;
   bool           m_tg_dead;
   string         m_corr_key[];
   double         m_corr_val[];
   int            m_nsym;
   string         m_msym[LCT_MAX_SYMBOLS];
   int            m_kind[LCT_MAX_SYMBOLS];
   int            m_fmode[LCT_MAX_SYMBOLS];
   double         m_maxz[LCT_MAX_SYMBOLS];      // bornes par marche (2.6, 3.3)
   double         m_minz[LCT_MAX_SYMBOLS];
   double         m_smin[LCT_MAX_SYMBOLS];
   double         m_smax[LCT_MAX_SYMBOLS];
   double         m_marg[LCT_MAX_SYMBOLS];
   bool           m_own[LCT_MAX_SYMBOLS];       // ce graphique trade ce marche (1.2)
   int            m_fund[LCT_MAX_SYMBOLS];
   double         m_fval[LCT_MAX_SYMBOLS];
   bool           m_fok[LCT_MAX_SYMBOLS];
   bool           m_netting;      // compte en netting : ajouts et seconde entree fusionneraient
   long           m_agefloor[LCT_MAX_SYMBOLS];  // 1.4 : ouverture de la plus ancienne bougie M5 dans l'age (0 : sans limite, -1 : inconnu)
   int            m_brk_day[LCT_MAX_SYMBOLS];   // 27c : jour du dernier releve des pauses de cotation (0 : a faire)
   int            m_brk_min[LCT_MAX_SYMBOLS][7]; // 27c : par jour de semaine, minute ou la cotation s'arrete (-1 : aucune)
   int            m_brk_wk[LCT_MAX_SYMBOLS];    // 27c : minute ou la cotation s'arrete le vendredi avant le week-end (-1 : aucune)
   long           m_pc_id[];      // 27c : positions dont le commentaire d'ouverture est connu
   string         m_pc_cm[];      // 27c : ce commentaire (nature de l'entree et zone)
   string         m_idea_sym[];   // R2 : symboles qui avaient une position au dernier controle
   bool           m_idea_init;    // R2 : premier controle fait (les idees deja la ne sont jamais fermees)

public:
   CLctPlanner    m_pl;
   int            m_watch[LCT_MAX_SYMBOLS];      // zones d'entree surveillees dans l'entonnoir (2.2)
   string         m_watch_txt[LCT_MAX_SYMBOLS];
   LctCand        m_cand[];       // une entree possible au plus par symbole (dernier passage)
   string         m_status[LCT_MAX_SYMBOLS];
   LctTrack       m_track;
   string         m_tr_sym[];
   LctTrack       m_tr_by[];

   //+---------------------------------------------------------------+
   void Init(const LctTradeConfig &cfg, const string prefix, const int nsym)
     {
      m_cfg    = cfg;
      m_prefix = prefix;
      m_nsym   = MathMin(nsym, LCT_MAX_SYMBOLS);
      m_trade.SetExpertMagicNumber((ulong)cfg.Magic);
      m_trade.SetDeviationInPoints(10);
      ArrayResize(m_signaled, 0);
      ArrayResize(m_refused, 0);
      ArrayResize(m_cand, 0);
      m_tr_time = 0;
      TrackReset(m_track);
      m_losses_today = 0;
      m_pl_today = 0.0;
      m_day = 0;
      m_day_calc = 0;
      m_tg_dead = false;
      ArrayResize(m_idea_sym, 0);
      m_idea_init = false;
      m_netting = (AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
      if(m_netting)
         Print("Lancelot : compte en netting, ajouts et seconde entree coupes (ils fusionneraient avec la position).");
      for(int i = 0; i < LCT_MAX_SYMBOLS; i++)
        {
         m_watch[i] = 0;
         m_watch_txt[i] = "";
         m_status[i] = "";
         m_msym[i] = "";
         m_kind[i] = LCT_MK_OTHER;
         m_fmode[i] = LCT_FUND_TECH;
         m_maxz[i] = 0.0;
         m_minz[i] = 0.0;
         m_smin[i] = 0.0;
         m_smax[i] = 0.0;
         m_marg[i] = 0.0;
         m_own[i]  = false;               // fixe par le graphique au demarrage (Ownership)
         m_fund[i] = 0;
         m_fval[i] = 0.0;
         m_fok[i] = false;
         m_agefloor[i] = -1;              // 1.4 : inconnu tant que le premier passage ne l'a pas lu
         m_brk_day[i] = 0;                // 27c : releve des pauses a faire
         m_brk_wk[i]  = -1;
         for(int k = 0; k < 7; k++)
            m_brk_min[i][k] = -1;
        }
      ArrayResize(m_pc_id, 0);
      ArrayResize(m_pc_cm, 0);
      m_pl.Init(cfg.PlanHour, cfg.LinePivot, cfg.LineContacts, cfg.LineTol,
                !MQLInfoInteger(MQL_TESTER), FileFlags(), prefix, cfg.Journal);
      m_pl.Resize(m_nsym);
      JournalHeader();
      RebuildSignaled();
      RebuildManual();
      DayStats(true);
     }

   // bornes : zone min, zone max, stop min, stop max, marge du stop (prix ; 0 : aucune)
   void SetMarket(const int e, const string sym, const int kind, const int fmode, const double zmin, const double zmax,
                  const double smin, const double smax, const double marg)
     {
      if(e < 0 || e >= m_nsym)
         return;
      m_msym[e]  = sym;
      m_kind[e]  = kind;
      m_fmode[e] = fmode;
      m_minz[e]  = zmin;
      m_maxz[e]  = zmax;
      m_smin[e]  = smin;
      m_smax[e]  = smax;
      m_marg[e]  = marg;
      m_pl.Load(e, sym);
     }

   //--- plusieurs graphiques (1.2) : chacun ne trade que son marche ; les autres
   //    marches sont calcules pour l'affichage, sans ordre, alerte ni fichier
   void SetOwn(const int e, const bool own)
     {
      if(e < 0 || e >= m_nsym)
         return;
      m_own[e] = own;
      if(e < ArraySize(m_pl.p))
         m_pl.p[e].writer = own;
     }

   bool Own(const int e) const { return(e >= 0 && e < m_nsym && m_own[e]); }

   bool Owns(const string sym)
     {
      for(int e = 0; e < m_nsym; e++)
         if(m_msym[e] == sym)
            return(m_own[e]);
      return(false);
     }

   string OwnedList()
     {
      string s = "";
      for(int e = 0; e < m_nsym; e++)
         if(m_own[e])
            s += (s == "" ? "" : ", ") + m_msym[e];
      return(s);
     }

   // fondamental lu maintenant (le plan en garde une photo a son etablissement)
   void SetFund(const int e, const int f, const double v, const bool ok)
     {
      if(e < 0 || e >= m_nsym)
         return;
      m_fund[e] = f;
      m_fval[e] = v;
      m_fok[e]  = ok;
     }

   int    Kind(const int e) const      { return((e >= 0 && e < m_nsym) ? m_kind[e] : LCT_MK_OTHER); }
   int    FundMode(const int e) const  { return((e >= 0 && e < m_nsym) ? m_fmode[e] : LCT_FUND_TECH); }
   double MaxZone(const int e) const   { return((e >= 0 && e < m_nsym) ? m_maxz[e] : 0.0); }
   double MinZone(const int e) const   { return((e >= 0 && e < m_nsym) ? m_minz[e] : 0.0); }
   int    Funnel() const               { return(m_cfg.Funnel); }
   int    ZoneMaxAgeH() const          { return(m_cfg.ZoneMaxAgeH); }
   int    Route() const                { return(m_cfg.Route); }
   int    LiveFund(const int e) const  { return((e >= 0 && e < m_nsym) ? m_fund[e] : 0); }
   double LiveFundVal(const int e) const { return((e >= 0 && e < m_nsym) ? m_fval[e] : 0.0); }
   bool   LiveFundOk(const int e) const  { return((e >= 0 && e < m_nsym) ? m_fok[e] : false); }

   string ModeName() const     { return(m_cfg.Mode == LCT_MODE_AUTO ? "AUTO" : "SIGNAL"); }
   double Capital() const      { return(m_cfg.Capital); }
   double RiskPct() const      { return(m_cfg.RiskPct); }
   double IdeaMaxPct() const   { return(m_cfg.IdeaMaxPct); }
   double TargetR() const      { return(m_cfg.TargetR); }
   double SecondFrac() const   { return(m_cfg.SecondFrac); }
   int    MaxIdeas() const     { return(m_cfg.MaxIdeas); }
   int    MaxPending() const   { return(m_cfg.MaxPending); }
   int    MaxLossesDay() const { return(m_cfg.MaxLossesDay); }
   double DayStopPct() const   { return(m_cfg.DayStopPct); }
   int    LossesToday() const  { return(m_losses_today); }
   double PlToday() const      { return(m_pl_today); }
   int    FileFlags() const    { return(m_cfg.FilesCommon ? FILE_COMMON : 0); }
   string FilesWhere() const   { return((m_cfg.FilesCommon ? "Terminal\\Common\\Files\\" : "MQL5\\Files\\") + m_prefix); }
   string Prefix() const       { return(m_prefix); }
   bool   Netting() const      { return(m_netting); }
   int    MaxAdds() const      { return(m_netting ? 0 : m_cfg.MaxAdds); }

   // un candidat vide (aucune zone)
   void CandReset(LctCand &c)
     {
      c.e = -1; c.sym = ""; c.buy = true; c.add = false; c.slot = -1; c.type = 0;
      c.lo = 0.0; c.hi = 0.0; c.level = 0.0; c.t_start = 0; c.t_form = 0; c.key = "";
      c.market = false; c.entry = 0.0; c.sl = 0.0; c.tp = 0.0; c.rr = 0.0; c.wall = 0.0;
      c.lots = 0.0; c.block = ""; c.warn = ""; c.fun = "";
     }

   // prix arrondi au pas de cotation du symbole (courtiers a pas de 0,5 ou 1)
   double NormPrice(const string sym, const double p)
     {
      const int    dg = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      const double ts = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
      if(ts <= 0.0)
         return(NormalizeDouble(p, dg));
      return(NormalizeDouble(MathRound(p / ts) * ts, dg));
     }

   // arrondi du cote qui protege : vers le haut pour le stop BE d'un achat, vers le bas d'une vente
   double NormPriceSafe(const string sym, const double p, const bool up)
     {
      const int    dg = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      const double ts = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
      if(ts <= 0.0)
         return(NormalizeDouble(p, dg));
      const double q = p / ts;
      return(NormalizeDouble((up ? MathCeil(q - 1e-9) : MathFloor(q + 1e-9)) * ts, dg));
     }
   double RiskMoney() const    { return(m_cfg.Capital * m_cfg.RiskPct / 100.0); }

   //================================================================//
   //   REGLAGES MODIFIABLES DEPUIS LE GRAPHIQUE (panneau REGLAGES)  //
   //================================================================//
   double Get(const string key)
     {
      if(key == "mode")    return(m_cfg.Mode == LCT_MODE_AUTO ? 1 : 0);
      if(key == "risk")    return(m_cfg.RiskPct);
      if(key == "ideas")   return(m_cfg.MaxIdeas);
      if(key == "pending") return(m_cfg.MaxPending);
      if(key == "losses")  return(m_cfg.MaxLossesDay);
      if(key == "daystop") return(m_cfg.DayStopPct);
      if(key == "target")  return(m_cfg.TargetR);
      if(key == "beatr")   return(m_cfg.BeAtR);
      if(key == "market")  return(m_cfg.MarketInZone ? 1 : 0);
      return(0);
     }

   double Adjust(const string key, const double v)
     {
      if(key == "mode")    { m_cfg.Mode = (v > 0.5) ? LCT_MODE_AUTO : LCT_MODE_SIGNAL; return(Get(key)); }
      if(key == "risk")    { m_cfg.RiskPct = MathMax(0.25, MathMin(2.0, v)); return(m_cfg.RiskPct); }
      if(key == "ideas")   { m_cfg.MaxIdeas = (int)MathMax(1, MathMin(5, v)); return(m_cfg.MaxIdeas); }
      if(key == "pending") { m_cfg.MaxPending = (int)MathMax(1, MathMin(10, v)); return(m_cfg.MaxPending); }
      if(key == "losses")  { m_cfg.MaxLossesDay = (int)MathMax(1, MathMin(10, v)); return(m_cfg.MaxLossesDay); }
      if(key == "daystop") { m_cfg.DayStopPct = MathMax(0.5, MathMin(5.0, v)); return(m_cfg.DayStopPct); }
      if(key == "target")  { m_cfg.TargetR = MathMax(1.0, MathMin(6.0, v)); return(m_cfg.TargetR); }
      if(key == "beatr")   { m_cfg.BeAtR = MathMax(0.0, MathMin(3.0, v)); return(m_cfg.BeAtR); }   // 1.4 : 0 = aucun BE
      if(key == "market")  { m_cfg.MarketInZone = (v > 0.5); return(Get(key)); }
      return(0);
     }

   //================================================================//
   //   TRACK RECORD                                                 //
   //================================================================//
   int TrackIndex(const string sym)
     {
      for(int i = 0; i < ArraySize(m_tr_sym); i++)
         if(m_tr_sym[i] == sym)
            return(i);
      const int n = ArraySize(m_tr_sym);
      ArrayResize(m_tr_sym, n + 1);
      ArrayResize(m_tr_by, n + 1);
      m_tr_sym[n] = sym;
      TrackReset(m_tr_by[n]);
      return(n);
     }

   void TrackReset(LctTrack &t)
     {
      t.trades = 0; t.gains = 0; t.pertes = 0; t.be = 0;
      t.profit = 0.0; t.r_total = 0.0; t.r_best = 0.0; t.r_worst = 0.0;
      t.streak = 0; t.signals = 0; t.since = 0;
     }

   void TrackAdd(LctTrack &t, const string cls, const double pr, const double r, const datetime when)
     {
      t.trades++;
      t.profit += pr;
      if(cls == "gain")
        { t.gains++; t.streak = (t.streak > 0) ? t.streak + 1 : 1; }
      else
         if(cls == "perte")
           { t.pertes++; t.streak = (t.streak < 0) ? t.streak - 1 : -1; }
         else
            t.be++;
      t.r_total += r;
      if(r > t.r_best)  t.r_best  = r;
      if(r < t.r_worst) t.r_worst = r;
      if(t.since == 0 || when < t.since)
         t.since = when;
     }

   void RefreshTrack(const bool force = false)
     {
      if(!force && TimeCurrent() - m_tr_time < 60)
         return;
      m_tr_time = TimeCurrent();
      TrackReset(m_track);
      ArrayResize(m_tr_sym, 0);
      ArrayResize(m_tr_by, 0);
      if(HistorySelect(0, TimeCurrent() + 86400))
        {
         ulong outs[];
         const int n = HistoryDealsTotal();
         for(int i = 0; i < n; i++)
           {
            const ulong d = HistoryDealGetTicket(i);
            if(d == 0 || HistoryDealGetInteger(d, DEAL_MAGIC) != m_cfg.Magic)
               continue;
            const long en = HistoryDealGetInteger(d, DEAL_ENTRY);
            if(en != DEAL_ENTRY_OUT && en != DEAL_ENTRY_INOUT)
               continue;
            const int k = ArraySize(outs);
            ArrayResize(outs, k + 1);
            outs[k] = d;
           }
         for(int i = 0; i < ArraySize(outs); i++)
           {
            double r;
            const string cls = Outcome(outs[i], r);
            if(cls == "")
               continue;
            HistoryDealSelect(outs[i]);
            const string sym  = HistoryDealGetString(outs[i], DEAL_SYMBOL);
            const double pr   = HistoryDealGetDouble(outs[i], DEAL_PROFIT) +
                                HistoryDealGetDouble(outs[i], DEAL_SWAP) +
                                HistoryDealGetDouble(outs[i], DEAL_COMMISSION);
            const datetime when = (datetime)HistoryDealGetInteger(outs[i], DEAL_TIME);
            TrackAdd(m_track, cls, pr, r, when);
            TrackAdd(m_tr_by[TrackIndex(sym)], cls, pr, r, when);
           }
        }
      if(m_cfg.Journal)
        {
         const int h = FileOpen(m_prefix + "journal.csv", FILE_READ | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE | FileFlags());
         if(h != INVALID_HANDLE)
           {
            while(!FileIsEnding(h))
              {
               string f[];
               if(StringSplit(FileReadString(h), ';', f) < 3 || f[2] != "SIGNAL")
                  continue;
               m_track.signals++;
               m_tr_by[TrackIndex(f[1])].signals++;
              }
            FileClose(h);
           }
        }
     }

   string TrackLine(const LctTrack &t)
     {
      if(t.trades == 0)
         return("aucun trade clos" + (t.signals > 0 ? ", " + IntegerToString(t.signals) + " signaux" : ""));
      const int decided = t.gains + t.pertes;
      const string wr = (decided > 0) ? IntegerToString((int)MathRound(100.0 * t.gains / decided)) + " %" : "-";
      return(IntegerToString(t.trades) + " sorties : " + IntegerToString(t.gains) + " gains / " +
             IntegerToString(t.pertes) + " pertes / " + IntegerToString(t.be) + " BE | reussite " + wr +
             " | " + (t.profit >= 0 ? "+" : "") + DoubleToString(t.profit, 0) + " " + AccountInfoString(ACCOUNT_CURRENCY) +
             " | R total " + (t.r_total >= 0 ? "+" : "") + DoubleToString(t.r_total, 1));
     }

   //================================================================//
   //   COMPTES : positions, ordres, idees, risque                   //
   //================================================================//
   string TagOf(const string comment)
     {
      if(StringFind(comment, LCT_TAG_SECOND) == 0) return(LCT_TAG_SECOND);
      if(StringFind(comment, LCT_TAG_ADD) == 0)    return(LCT_TAG_ADD);
      if(StringFind(comment, LCT_TAG_MAIN) == 0)   return(LCT_TAG_MAIN);
      return("");
     }

   string KeyFromComment(const string comment)
     {
      const string tag = TagOf(comment);
      if(tag == "")
         return("");
      return(StringSubstr(comment, StringLen(tag)));
     }

   // commentaire de la transaction qui a ouvert la position (vide si illisible)
   string OpenComment(const long pid)
     {
      if(!HistorySelectByPosition(pid))
         return("");
      for(int i = 0; i < HistoryDealsTotal(); i++)
        {
         const ulong t = HistoryDealGetTicket(i);
         if(t != 0 && HistoryDealGetInteger(t, DEAL_ENTRY) == DEAL_ENTRY_IN)
            return(HistoryDealGetString(t, DEAL_COMMENT));
        }
      return("");
     }

   //--- 27c (10.4) : commentaire d'ouverture de la position selectionnee (nature de l'entree
   //    et zone). Le testeur efface le commentaire d'une position apres une cloture partielle ;
   //    la transaction d'entree, elle, ne change pas. Lu une fois par position, puis garde.
   string PosComment()
     {
      const long pid = PositionGetInteger(POSITION_IDENTIFIER);
      for(int i = ArraySize(m_pc_id) - 1; i >= 0; i--)
         if(m_pc_id[i] == pid)
            return(m_pc_cm[i]);
      string cm = PositionGetString(POSITION_COMMENT);
      const string oc = OpenComment(pid);
      if(oc != "" && (TagOf(oc) != "" || TagOf(cm) == ""))
         cm = oc;                                 // l'ouverture fait foi, sauf si seul le commentaire actuel porte la marque
      if(TagOf(cm) == "")
         return(cm);                              // sans marque de Lancelot : rien a garder, relu au passage suivant
      int n = ArraySize(m_pc_id);
      if(n >= 500)                                // 500 positions gardees au plus : on repart de zero (relu sur l'historique)
        {
         ArrayResize(m_pc_id, 0);
         ArrayResize(m_pc_cm, 0);
         n = 0;
        }
      ArrayResize(m_pc_id, n + 1);
      ArrayResize(m_pc_cm, n + 1);
      m_pc_id[n] = pid;
      m_pc_cm[n] = cm;
      return(cm);
     }

   int PositionsOn(const string sym)
     {
      int n = 0;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         const ulong t = PositionGetTicket(i);
         if(t != 0 && PositionGetInteger(POSITION_MAGIC) == m_cfg.Magic && PositionGetString(POSITION_SYMBOL) == sym)
            n++;
        }
      return(n);
     }

   int OpenPositions()
     {
      int n = 0;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         const ulong t = PositionGetTicket(i);
         if(t != 0 && PositionGetInteger(POSITION_MAGIC) == m_cfg.Magic)
            n++;
        }
      return(n);
     }

   // R2 : une idee ouverte = un symbole avec au moins une position (ajouts compris)
   int OpenIdeas()
     {
      string seen[];
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         const ulong t = PositionGetTicket(i);
         if(t == 0 || PositionGetInteger(POSITION_MAGIC) != m_cfg.Magic)
            continue;
         const string s = PositionGetString(POSITION_SYMBOL);
         bool have = false;
         for(int k = 0; k < ArraySize(seen) && !have; k++)
            have = (seen[k] == s);
         if(!have)
           {
            const int n = ArraySize(seen);
            ArrayResize(seen, n + 1);
            seen[n] = s;
           }
        }
      return(ArraySize(seen));
     }

   int PendingCount()
     {
      int n = 0;
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         const ulong t = OrderGetTicket(i);
         if(t != 0 && OrderGetInteger(ORDER_MAGIC) == m_cfg.Magic)
            n++;
        }
      return(n);
     }

   // ordre de premiere ou seconde entree en attente sur le symbole (une idee a la fois)
   bool IdeaPending(const string sym)
     {
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         const ulong t = OrderGetTicket(i);
         if(t == 0 || OrderGetInteger(ORDER_MAGIC) != m_cfg.Magic || OrderGetString(ORDER_SYMBOL) != sym)
            continue;
         const string tag = TagOf(OrderGetString(ORDER_COMMENT));
         if(tag == LCT_TAG_MAIN || tag == LCT_TAG_SECOND || tag == "")
            return(true);
        }
      return(false);
     }

   // un ordre ou une position porte deja cette zone
   bool KeyUsed(const string sym, const string key)
     {
      if(key == "")
         return(false);
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         const ulong t = OrderGetTicket(i);
         if(t != 0 && OrderGetInteger(ORDER_MAGIC) == m_cfg.Magic && OrderGetString(ORDER_SYMBOL) == sym &&
            KeyFromComment(OrderGetString(ORDER_COMMENT)) == key)
            return(true);
        }
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         const ulong t = PositionGetTicket(i);
         if(t != 0 && PositionGetInteger(POSITION_MAGIC) == m_cfg.Magic && PositionGetString(POSITION_SYMBOL) == sym &&
            KeyFromComment(PosComment()) == key)
            return(true);
        }
      return(false);
     }

   // R12 : ajouts de l'idee ouverte depuis t_from : ordres en attente + ajouts remplis
   // (ouverts ou deja clos, lus dans l'historique)
   int AddsOn(const string sym, const datetime t_from)
     {
      int n = 0;
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         const ulong t = OrderGetTicket(i);
         if(t != 0 && OrderGetInteger(ORDER_MAGIC) == m_cfg.Magic && OrderGetString(ORDER_SYMBOL) == sym &&
            TagOf(OrderGetString(ORDER_COMMENT)) == LCT_TAG_ADD)
            n++;
        }
      if(t_from > 0 && HistorySelect(t_from, TimeCurrent() + 60))
        {
         const int nd = HistoryDealsTotal();
         for(int i = 0; i < nd; i++)
           {
            const ulong d = HistoryDealGetTicket(i);
            if(d == 0 || HistoryDealGetInteger(d, DEAL_MAGIC) != m_cfg.Magic || HistoryDealGetString(d, DEAL_SYMBOL) != sym)
               continue;
            if(HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN && TagOf(HistoryDealGetString(d, DEAL_COMMENT)) == LCT_TAG_ADD)
               n++;
           }
        }
      return(n);
     }

   // 1.4 (3.4) : argent d'une variation de prix pour 1 lot, en monnaie du compte, par le
   // profit reel du symbole (OrderCalcProfit, comme le testeur et le simulateur) ; 0 si illisible.
   // Au rejeu du 26.10, la valeur du tick donnait 10 fois moins que le profit reel de l'or.
   double MoneyPerLot(const string sym, const bool buy, const double from, const double to)
     {
      if(from <= 0.0 || to <= 0.0 || from == to)
         return(0.0);
      double p = 0.0;
      if(!OrderCalcProfit(buy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, sym, 1.0, from, to, p))
         return(0.0);
      return(MathAbs(p));
     }

   double MoneyAt(const string sym, const bool buy, const double from, const double to, const double lots)
     {
      return(MoneyPerLot(sym, buy, from, to) * lots);
     }

   // 1.4 : valeur du tick du symbole contre le profit reel ; un ecart de plus de 10 % est
   // ecrit une fois au journal et signale, sans bloquer (la taille suit le profit reel)
   void TickCheck(const string sym, const double dist, const double real)
     {
      const double tv = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE);
      const double ts = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
      if(tv <= 0.0 || ts <= 0.0 || real <= 0.0 || dist <= 0.0)
         return;
      const double via_tick = dist / ts * tv;
      if(MathAbs(via_tick - real) <= 0.10 * real)
         return;
      for(int i = 0; i < ArraySize(m_tick_warned); i++)
         if(m_tick_warned[i] == sym)
            return;
      const int n = ArraySize(m_tick_warned);
      ArrayResize(m_tick_warned, n + 1);
      m_tick_warned[n] = sym;
      const string msg = sym + " : la valeur du tick donne " + DoubleToString(via_tick / real, 2) +
                         " fois le profit reel ; taille calculee sur le profit reel (1.4)";
      if(!Owns(sym))
        {
         Print("Lancelot - ", msg);             // les autres graphiques : journal des experts seulement
         return;
        }
      JournalLine(sym, "TAILLE", "", "", 0, 0, 0, 0, 0, 0, msg);
      Say(msg);
     }

   // R1 : risque en jeu sur l'idee d'un symbole (positions dont le stop est encore
   // du cote perdant, ordres en attente), en monnaie du compte
   double IdeaRisk(const string sym)
     {
      double risk = 0.0;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         const ulong t = PositionGetTicket(i);
         if(t == 0 || PositionGetInteger(POSITION_MAGIC) != m_cfg.Magic || PositionGetString(POSITION_SYMBOL) != sym)
            continue;
         const bool   buy  = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
         const double open = PositionGetDouble(POSITION_PRICE_OPEN);
         const double sl   = PositionGetDouble(POSITION_SL);
         if(sl <= 0.0)
            continue;
         if(buy ? (sl < open) : (sl > open))
            risk += MoneyAt(sym, buy, open, sl, PositionGetDouble(POSITION_VOLUME));
        }
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         const ulong t = OrderGetTicket(i);
         if(t == 0 || OrderGetInteger(ORDER_MAGIC) != m_cfg.Magic || OrderGetString(ORDER_SYMBOL) != sym)
            continue;
         const double sl = OrderGetDouble(ORDER_SL);
         const long   ot = OrderGetInteger(ORDER_TYPE);
         const bool   ob = (ot == ORDER_TYPE_BUY_LIMIT || ot == ORDER_TYPE_BUY_STOP || ot == ORDER_TYPE_BUY_STOP_LIMIT);
         if(sl > 0.0)
            risk += MoneyAt(sym, ob, OrderGetDouble(ORDER_PRICE_OPEN), sl, OrderGetDouble(ORDER_VOLUME_CURRENT));
        }
      return(risk);
     }

   //--- L7 : positions seulement
   void SetCorr(const string a, const string b, const double v)
     {
      const string k = (a < b) ? a + "|" + b : b + "|" + a;
      for(int i = 0; i < ArraySize(m_corr_key); i++)
         if(m_corr_key[i] == k)
           { m_corr_val[i] = v; return; }
      const int n = ArraySize(m_corr_key);
      ArrayResize(m_corr_key, n + 1);
      ArrayResize(m_corr_val, n + 1);
      m_corr_key[n] = k;
      m_corr_val[n] = v;
     }

   double CorrOf(const string a, const string b)
     {
      const string k = (a < b) ? a + "|" + b : b + "|" + a;
      for(int i = 0; i < ArraySize(m_corr_key); i++)
         if(m_corr_key[i] == k)
            return(m_corr_val[i]);
      return(0.0);
     }

   string CorrConflict(const string sym, const bool buy)
     {
      if(!m_cfg.CorrGuard)
         return("");
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         const ulong t = PositionGetTicket(i);
         if(t == 0 || PositionGetInteger(POSITION_MAGIC) != m_cfg.Magic)
            continue;
         const string s2 = PositionGetString(POSITION_SYMBOL);
         if(s2 == sym)
            continue;
         const bool b2 = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
         if(CorrOf(sym, s2) * (buy ? 1.0 : -1.0) * (b2 ? 1.0 : -1.0) >= m_cfg.CorrGuardLevel)
            return("meme risque que " + s2);
        }
      return("");
     }

   //================================================================//
   //   JOURNEE : pertes closes et resultat du jour (R1, n. 16)      //
   //================================================================//
   void DayStats(const bool force = false)
     {
      const datetime now   = TimeCurrent();
      const datetime start = now - (now % 86400);
      bool redo = force;
      if(start != m_day)
        {
         ArrayResize(m_refused, 0);     // nouveau jour : nouvel essai
         m_day = start;
         redo = true;
        }
      if(!redo && now - m_day_calc < 60)
         return;
      m_day_calc = now;
      m_losses_today = 0;
      m_pl_today = 0.0;
      if(!HistorySelect(start, now + 60))
         return;
      ulong outs[];
      const int n = HistoryDealsTotal();
      for(int i = 0; i < n; i++)
        {
         const ulong d = HistoryDealGetTicket(i);
         if(d == 0 || HistoryDealGetInteger(d, DEAL_MAGIC) != m_cfg.Magic)
            continue;
         m_pl_today += HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_SWAP) +
                       HistoryDealGetDouble(d, DEAL_COMMISSION);
         const long en = HistoryDealGetInteger(d, DEAL_ENTRY);
         if(en != DEAL_ENTRY_OUT && en != DEAL_ENTRY_INOUT)
            continue;
         const int k = ArraySize(outs);
         ArrayResize(outs, k + 1);
         outs[k] = d;
        }
      for(int i = 0; i < ArraySize(outs); i++)
        {
         double r;
         if(Outcome(outs[i], r) == "perte")
            m_losses_today++;
        }
     }

   // arret du jour (R1, n. 16, L8) : jusqu'a minuit du serveur
   string DayStop()
     {
      if(m_cfg.MaxLossesDay > 0 && m_losses_today >= m_cfg.MaxLossesDay)
         return("arret du jour : " + IntegerToString(m_losses_today) + " pertes");
      if(m_cfg.Capital > 0.0 && m_pl_today <= -m_cfg.DayStopPct / 100.0 * m_cfg.Capital)
         return("arret du jour : " + DoubleToString(100.0 * m_pl_today / m_cfg.Capital, 2) + " %");
      return("");
     }

   // classe d'un deal de sortie : "gain", "perte" ou "BE" ; r en multiples du risque initial
   string Outcome(const ulong d, double &r)
     {
      r = 0.0;
      if(!HistoryDealSelect(d))
         return("");
      const string sym   = HistoryDealGetString(d, DEAL_SYMBOL);
      const double close = HistoryDealGetDouble(d, DEAL_PRICE);
      const double pr    = HistoryDealGetDouble(d, DEAL_PROFIT) +
                           HistoryDealGetDouble(d, DEAL_SWAP) +
                           HistoryDealGetDouble(d, DEAL_COMMISSION);
      const long   pid   = HistoryDealGetInteger(d, DEAL_POSITION_ID);
      const bool   sell  = (HistoryDealGetInteger(d, DEAL_TYPE) == DEAL_TYPE_SELL);
      double open = 0.0, sl = 0.0;
      if(HistorySelectByPosition(pid))
        {
         for(int i = 0; i < HistoryDealsTotal(); i++)
           {
            const ulong t = HistoryDealGetTicket(i);
            if(t != 0 && HistoryDealGetInteger(t, DEAL_ENTRY) == DEAL_ENTRY_IN)
              {
               open = HistoryDealGetDouble(t, DEAL_PRICE);
               const ulong o = (ulong)HistoryDealGetInteger(t, DEAL_ORDER);
               if(o != 0 && HistoryOrderSelect(o))
                  sl = HistoryOrderGetDouble(o, ORDER_SL);
               break;
              }
           }
        }
      // classe lue en R quand le risque initial est connu (le spread du moment ne sert plus)
      if(open > 0.0 && sl > 0.0 && MathAbs(open - sl) > 0.0)
        {
         r = (close - open) * (sell ? 1.0 : -1.0) / MathAbs(open - sl);
         if(MathAbs(r) < 0.05)
            return("BE");
         return(r < 0.0 ? "perte" : "gain");
        }
      const double point = SymbolInfoDouble(sym, SYMBOL_POINT);
      const double band  = 3.0 * SymbolInfoInteger(sym, SYMBOL_SPREAD) * point;
      if(open > 0.0 && MathAbs(close - open) <= band)
         return("BE");
      return(pr < 0.0 ? "perte" : (pr > 0.0 ? "gain" : "BE"));
     }

   //================================================================//
   //   LA DECISION (un passage par symbole)                         //
   //================================================================//
   void Forget(const int e)
     {
      int w = 0;
      for(int i = 0; i < ArraySize(m_cand); i++)
         if(m_cand[i].e != e)
           {
            if(w != i)
               m_cand[w] = m_cand[i];
            w++;
           }
      ArrayResize(m_cand, w);
     }

   int CandOf(const int e)
     {
      for(int i = 0; i < ArraySize(m_cand); i++)
         if(m_cand[i].e == e)
            return(i);
      return(-1);
     }

   // plan du jour : etabli a l'heure, puis les zones cassees en sortent
   bool Plans(CLctZoneEngine &eng, const int e)
     {
      if(e < 0 || e >= m_nsym)
         return(false);
      if(m_pl.Due(e))
        {
         if(!eng.DataReady() || !eng.TfReady(SLOT_D1) || !eng.TfReady(SLOT_H4))
            return(false);                       // jamais de plan sans les zones D1 et H4
         string msg;
         if(!m_pl.Build(eng, e, m_fmode[e], m_fund[e], m_fval[e], m_fok[e], msg))
            return(false);
         if(Own(e))
            Tell(msg);                           // une annonce par marche : le graphique qui le trade
         return(true);
        }
      return(m_pl.Update(eng, e));
     }

   // R4 : aucune direction, Lancelot demande a Sola (une fois par plan)
   void AskDirection(const int e)
     {
      if(e < 0 || e >= m_nsym || !m_pl.p[e].made || m_pl.p[e].asked || m_pl.p[e].Dir() != 0 || m_pl.p[e].man_set)
         return;                                   // AUCUNE choisi par Sola : rien a demander
      m_pl.p[e].asked = true;
      m_pl.Save(e);
      Say(m_pl.p[e].sym + " : aucune direction (" + m_pl.p[e].why + "). Choisis-la dans le panneau PLAN ; sans reponse, aucun nouvel ordre.");
     }

   void Process(CLctZoneEngine &eng, const int e)
     {
      if(e < 0 || e >= m_nsym)
         return;
      Forget(e);
      DayStats();
      Plans(eng, e);
      const string sym = eng.Symbol();
      if(!m_pl.p[e].made)
        {
         m_status[e] = "plan en attente (historique)";
         return;
        }
      m_pl.RefreshFund(e, m_fund[e], m_fval[e], m_fok[e]);
      m_agefloor[e] = AgeFloor(sym);    // 1.4 (2.6) : une lecture par passage
      const int  D   = m_pl.p[e].Dir();
      const bool own = Own(e);          // 1.2 : seul le graphique de ce marche le trade
      if(D == 0 && own)
         AskDirection(e);

      if(own)
         Hygiene(eng, e);

      LctCand c;
      CandReset(c);
      m_watch[e] = 0;
      m_watch_txt[e] = "";
      bool have = false;
      if(PositionsOn(sym) > 0)
         have = AddCandidate(eng, e, c);
      else
         if(!IdeaPending(sym))
            have = EntryCandidate(eng, e, D, c);

      if(have)
        {
         Guards(eng, e, c, false);
         if(own)
           {
            if(c.block == "" && c.warn == "" && m_cfg.Mode == LCT_MODE_AUTO)
              {
               if(!Place(eng, e, c))
                  if(c.block == "")
                     c.block = "ordre non pose";
              }
            else
               if(c.block == "")
                  Signal(eng, e, c);
           }
         const int n = ArraySize(m_cand);
         ArrayResize(m_cand, n + 1);
         m_cand[n] = c;
        }
      m_status[e] = StatusText(eng, e, have, c);
     }

   bool PriceInside(const string sym, const double lo, const double hi, const bool buy)
     {
      const double bid = SymbolInfoDouble(sym, SYMBOL_BID);
      return(buy ? (bid <= hi && bid > lo) : (bid >= lo && bid < hi));
     }

   //--- 1.4 (2.6) : age d'une zone d'entree, compte en bougies M5 cotees depuis la derniere
   //    bougie de sa figure (le week-end et les pauses ne comptent pas). Rend l'ouverture de
   //    la plus ancienne bougie M5 encore dans l'age ; 0 : sans limite ; -1 : historique M5
   //    manquant (pas de nouvel ordre, rien n'est retire)
   long AgeFloor(const string sym)
     {
      if(m_cfg.ZoneMaxAgeH <= 0)
         return(0);
      const datetime t = iTime(sym, PERIOD_M5, m_cfg.ZoneMaxAgeH * 12);
      if(t <= 0)
         return(-1);
      return((long)t);
     }

   // debut de la figure lu dans la cle "TF|type|debut" (0 : illisible)
   datetime KeyTime(const string key)
     {
      string f[];
      if(StringSplit(key, '|', f) != 3)
         return(0);
      return((datetime)StringToInteger(f[2]));
     }

   // 1.4 (3.6) : la zone de cet ordre a depasse l'age maximal ; zone absente du scan : son
   // age se lit dans la cle (debut de la figure)
   bool Expired(CLctZoneEngine &eng, const int e, const string key, const int k)
     {
      if(e < 0 || e >= m_nsym || m_agefloor[e] <= 0)
         return(false);
      const datetime t = (k >= 0) ? eng.g_zones[k].t_form : KeyTime(key);
      return(t > 0 && (long)t < m_agefloor[e]);
     }

   // 1.4 (3.6) : ordre pose a la main par le simulateur ; l'age ne le retire pas
   string ManualKey(const ulong ticket) const { return("LCT_MAN_" + IntegerToString((long)ticket)); }
   bool ManualTicket(const ulong ticket)
     {
      const string k = ManualKey(ticket);
      if(!GlobalVariableCheck(k))
         return(false);
      GlobalVariableSet(k, GlobalVariableGet(k));   // garde la variable vivante (4 semaines sans acces)
      return(true);
     }

   // 1.4 (2.6) : unites d'entree du reglage
   bool UnitAllowed(const int slot) const
     {
      if(!LCT_IsEntrySlot(slot))
         return(false);
      if(m_cfg.EntryUnits == LCT_UNITS_M15_H1)
         return(slot != SLOT_M5);
      if(m_cfg.EntryUnits == LCT_UNITS_M15_M30)
         return(slot == SLOT_M15 || slot == SLOT_M30);
      return(true);
     }

   string UnitsText() const
     {
      if(m_cfg.EntryUnits == LCT_UNITS_M15_H1)
         return("M15 a H1");
      if(m_cfg.EntryUnits == LCT_UNITS_M15_M30)
         return("M15 et M30");
      return("M5 a H1");
     }

   // Zone d'entree utilisable [corps retire de la version publique]
   bool EntryUsable(CLctZoneEngine &eng, const int e, const int k, const bool buy, string &why)
     {
      // [version publique] corps retire : regle de la methode.
      return(false);
     }

   double ZoneDistance(const string sym, const double lo, const double hi, const bool buy)
     {
      const double bid = SymbolInfoDouble(sym, SYMBOL_BID);
      return(buy ? MathMax(0.0, bid - hi) : MathMax(0.0, lo - bid));
     }

   // Controle de l'entonnoir [corps retire de la version publique]
   bool FunnelOk(CLctZoneEngine &eng, const double lo, const double hi, const bool buy)
     {
      // [version publique] corps retire : regle de la methode.
      return(false);
     }

   // Choix de la zone d'entree du plan [corps retire de la version publique]
   bool EntryCandidate(CLctZoneEngine &eng, const int e, const int D, LctCand &c)
     {
      // [version publique] corps retire : regle de la methode.
      return(false);
     }

   // position de l'idee : sens, ouverture la plus ancienne, toutes les entrees a BE ?
   bool IdeaState(const string sym, bool &buy, datetime &t_open, bool &at_be)
     {
      bool found = false;
      at_be = true;
      t_open = 0;
      buy = true;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         const ulong t = PositionGetTicket(i);
         if(t == 0 || PositionGetInteger(POSITION_MAGIC) != m_cfg.Magic || PositionGetString(POSITION_SYMBOL) != sym)
            continue;
         if(TagOf(PosComment()) == LCT_TAG_ADD)
            continue;
         const bool   b    = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
         const double open = PositionGetDouble(POSITION_PRICE_OPEN);
         const double sl   = PositionGetDouble(POSITION_SL);
         const datetime to = (datetime)PositionGetInteger(POSITION_TIME);
         if(!found || to < t_open)
           {
            t_open = to;
            buy = b;
           }
         found = true;
         if(sl <= 0.0 || (b ? (sl < open) : (sl > open)))
            at_be = false;
        }
      return(found);
     }

   // Choix de la zone d'un ajout [corps retire de la version publique]
   bool AddCandidate(CLctZoneEngine &eng, const int e, LctCand &c)
     {
      // [version publique] corps retire : regle de la methode.
      return(false);
     }

   // Candidat construit a partir d'une zone [corps retire de la version publique]
   bool BuildFromZone(CLctZoneEngine &eng, const int e, const int k, const bool add, LctCand &c)
     {
      // [version publique] corps retire : regle de la methode.
      return(false);
     }

   // entonnoir de la zone, pour le journal (le rejeu compare les deux reglages, 2.5)
   string FunnelNote(CLctZoneEngine &eng, const LctCand &c)
     {
      if(c.add)
         return("ajout (entonnoir non exige)");
      if(m_cfg.Funnel == LCT_FUNNEL_NONE)
         return("sans entonnoir");
      const int b = eng.BigContaining(c.lo, c.hi, c.buy);
      if(b < 0)
         return("hors des grandes bougies");
      const int dg = (int)SymbolInfoInteger(c.sym, SYMBOL_DIGITS);
      return("entonnoir " + eng.SlotName(eng.g_big[b].slot) + " " + DoubleToString(eng.g_big[b].lo, dg) + "-" +
             DoubleToString(eng.g_big[b].hi, dg));
     }

   double SpreadNow(const string sym)
     {
      const double s = SymbolInfoDouble(sym, SYMBOL_ASK) - SymbolInfoDouble(sym, SYMBOL_BID);
      if(s > 0.0)
         return(s);
      return(SymbolInfoInteger(sym, SYMBOL_SPREAD) * SymbolInfoDouble(sym, SYMBOL_POINT));
     }

   // Prix d'entree du candidat [corps retire de la version publique]
   bool Price(LctCand &c, const bool allow_market)
     {
      // [version publique] corps retire : regle de la methode.
      return(false);
     }

   // Marge du stop par marche [corps retire de la version publique]
   double Margin(const int e, const double h) const
     {
      // [version publique] corps retire : regle de la methode.
      return(0.0);
     }

   // Bord d'entree selon la figure [corps retire de la version publique]
   double EntryEdge(const LctCand &c) const
     {
      // [version publique] corps retire : regle de la methode.
      return(0.0);
     }

   // Stop de la regle [corps retire de la version publique]
   double RuleStop(const LctCand &c, const double entry, const double spread) const
     {
      // [version publique] corps retire : regle de la methode.
      return(0.0);
     }

   // repere a TargetR et premiere zone forte sur la route (J1, R10) ; taille (R1)
   void Targets(LctCand &c)
     {
      const double risk = MathAbs(c.entry - c.sl);
      c.block = "";
      c.warn  = "";
      c.tp    = NormPrice(c.sym, c.buy ? c.entry + m_cfg.TargetR * risk : c.entry - m_cfg.TargetR * risk);
      c.wall  = m_pl.EntryWall(c.e, c.buy, c.entry, m_cfg.Route);   // 1.4 (3.7)
      c.rr    = (c.wall > 0.0 && risk > 0.0) ? MathAbs(c.wall - c.entry) / risk : 99.0;
      if(c.rr < m_cfg.TargetR - 1e-9)
         c.warn = "zone forte a " + DoubleToString(c.rr, 1) + " R : signal seulement";
      c.lots = LotsFor(c.sym, c.buy, c.entry, c.sl);
     }

   // R1, 3.4 (1.4) : taille pour perdre RiskMoney au stop, par le profit reel du symbole.
   // 0 : profit reel illisible, taille sous le minimum, ou perte au stop au-dela du risque
   // vise de plus de 10 % (SizeWhy dit laquelle)
   double LotsFor(const string sym, const bool buy, const double entry, const double sl)
     {
      const double step = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
      const double vmin = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
      const double vmax = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
      const double dist = MathAbs(entry - sl);
      if(step <= 0.0 || dist <= 0.0 || m_cfg.Capital <= 0.0)
         return(0.0);
      const double per_lot = MoneyPerLot(sym, buy, entry, sl);      // perte au stop pour 1 lot
      if(per_lot <= 0.0)
         return(0.0);
      TickCheck(sym, dist, per_lot);
      const double money = RiskMoney();
      double lots = MathFloor(money / per_lot / step + 1e-9) * step;
      if(lots < vmin)
         return(0.0);
      if(lots > vmax)
         lots = vmax;
      int dec = 0;
      for(double s = step; s < 1.0 - 1e-12 && dec < 8; s *= 10.0)
         dec++;
      lots = NormalizeDouble(lots, dec);
      if(per_lot * lots > money * 1.10)
         return(0.0);                          // controle : jamais plus que le risque vise + 10 %
      return(lots);
     }

   // pourquoi LotsFor rend 0 (texte du garde-fou)
   string SizeWhy(const string sym, const bool buy, const double entry, const double sl)
     {
      if(m_cfg.Capital <= 0.0)
         return("capital initial inconnu");
      const double per_lot = MoneyPerLot(sym, buy, entry, sl);
      if(per_lot <= 0.0)
         return("taille incalculable (profit du symbole illisible)");
      const double step = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
      const double vmin = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
      if(step > 0.0 && MathFloor(RiskMoney() / per_lot / step + 1e-9) * step < vmin)
         return("taille sous le minimum");
      return("taille incalculable (volumes du symbole)");
     }

   bool InQuiet(const datetime t)
     {
      if(m_cfg.QuietFrom == m_cfg.QuietTo)
         return(false);
      MqlDateTime d;
      TimeToStruct(t, d);
      const int m = d.hour * 60 + d.min;
      if(m_cfg.QuietFrom < m_cfg.QuietTo)
         return(m >= m_cfg.QuietFrom && m < m_cfg.QuietTo);
      return(m >= m_cfg.QuietFrom || m < m_cfg.QuietTo);
     }

   string QuietText()
     {
      return(StringFormat("%02d:%02d-%02d:%02d", m_cfg.QuietFrom / 60, m_cfg.QuietFrom % 60, m_cfg.QuietTo / 60, m_cfg.QuietTo % 60));
     }

   //--- 27c (3.6, 5, 10.3) : fin et reprise de seance. Sur MetaQuotes-Demo, la premiere
   //    bougie M5 apres la pause de l'or est anormale 44 fois sur 104, et le testeur y
   //    remplissait les achats limites. Rend 1 a moins de LCT_EDGE_CLOSE_MIN minutes d'une fin
   //    de seance du symbole, 2 dans les LCT_EDGE_OPEN_MIN minutes apres une pause de cotation,
   //    0 sinon. 15 minutes avant la fin : dans le testeur sans minuterie, seul un tick declenche
   //    le retrait, et le dernier tick du jour peut venir avant la derniere bougie habituelle.
   int SessionEdge(const int e, const string sym)
     {
      const datetime now = TimeCurrent();
      const datetime b0 = iTime(sym, PERIOD_M5, 0);
      const datetime b1 = iTime(sym, PERIOD_M5, 1);
      if(b0 > 0 && b1 > 0 && b0 - b1 > LCT_GAP_SEC && now - b0 < LCT_EDGE_OPEN_MIN * 60)
         return(2);
      MqlDateTime d;
      TimeToStruct(now, d);
      const int m = d.hour * 60 + d.min;
      if(e >= 0 && e < m_nsym)
        {
         BreakScan(e, sym, d);
         const int b = m_brk_min[e][d.day_of_week];
         if(b > 0 && m >= b - LCT_EDGE_CLOSE_MIN && m < b)
            return(1);
        }
      if(SessionEndNear(sym, d.day_of_week, m))
         return(1);
      return(0);
     }

   // pauses de cotation des deux dernieres semaines, jour par jour : minute ou la cotation
   // s'arrete (fin de la derniere bougie M5 avant plus de 30 minutes sans cotation). Une
   // fois par jour et par marche ; la plus recente de chaque jour de semaine compte.
   void BreakScan(const int e, const string sym, const MqlDateTime &d)
     {
      const int day = d.year * 1000 + d.day_of_year;
      if(m_brk_day[e] == day)
         return;
      datetime tt[];
      const int n = CopyTime(sym, PERIOD_M5, 0, 4100, tt);
      if(n < 600)
         return;                                   // historique pas pret : nouvel essai au passage suivant
      for(int k = 0; k < 7; k++)
         m_brk_min[e][k] = -1;
      m_brk_wk[e] = -1;
      for(int i = 0; i + 1 < n; i++)
         if(tt[i + 1] - tt[i] > LCT_GAP_SEC)
           {
            MqlDateTime b;
            TimeToStruct(tt[i], b);
            m_brk_min[e][b.day_of_week] = b.hour * 60 + b.min + 5;
            if(b.day_of_week == FRIDAY && tt[i + 1] - tt[i] > 86400)
               m_brk_wk[e] = b.hour * 60 + b.min + 5;   // pause du week-end apres le vendredi
           }
      m_brk_day[e] = day;
     }

   // fin d'une seance du courtier dans les LCT_EDGE_CLOSE_MIN minutes, suivie d'une vraie pause
   bool SessionEndNear(const string sym, const int dow, const int m)
     {
      datetime f, t;
      for(int s = 0; s < 10; s++)
        {
         if(!SymbolInfoSessionTrade(sym, (ENUM_DAY_OF_WEEK)dow, s, f, t))
            break;
         const int end = (int)((long)t / 60);
         if(m < end - LCT_EDGE_CLOSE_MIN || m >= end)
            continue;
         if(SessionResumes(sym, dow, end))
            continue;                                // reprise en moins de 30 minutes : pas de pause
         return(true);
        }
      return(false);
     }

   // une seance du courtier reprend moins de 30 minutes apres la minute 'end' (le jour meme,
   // ou le lendemain pour une fin vers minuit) : comme pour les pauses de cotation (10.3)
   bool SessionResumes(const string sym, const int dow, const int end)
     {
      const int lim = end + LCT_GAP_SEC / 60;
      datetime f, t;
      for(int s = 0; s < 10; s++)
        {
         if(!SymbolInfoSessionTrade(sym, (ENUM_DAY_OF_WEEK)dow, s, f, t))
            break;
         const int bg = (int)((long)f / 60);
         if(bg >= end && bg < lim)
            return(true);
        }
      if(lim > 1440)
         for(int s = 0; s < 10; s++)
           {
            if(!SymbolInfoSessionTrade(sym, (ENUM_DAY_OF_WEEK)((dow + 1) % 7), s, f, t))
               break;
            if((int)((long)f / 60) < lim - 1440)
               return(true);
           }
      return(false);
     }

   // garde-fous d'horaire : annonce (S6), minuit (S8), spread (S5), marche ferme
   string TimeGuard(CLctZoneEngine &eng, const LctCand &c)
     {
      const datetime now = TimeCurrent();
      // n. 17 : sans calendrier on ne sait pas si une annonce tombe (le testeur n'en a pas)
      if(eng.NewsOn() && !eng.CalOk() && !MQLInfoInteger(MQL_TESTER))
         return("calendrier indisponible");
      if(eng.NewsOn() && eng.InNewsWindow(now))
         return("annonce en cours");
      if(FridayDue(c.sym))
         return("fermeture du vendredi");       // une position ouverte maintenant serait fermee aussitot (R11)
      if(InQuiet(now))
         return("pause " + QuietText());
      const int edge = SessionEdge(c.e, c.sym);   // 27c (5)
      if(edge == 1)
         return("fin de seance (3.6)");
      if(edge == 2)
         return("reouverture de seance (3.6)");
      const double risk = MathAbs(c.entry - c.sl);
      const double spread = SpreadNow(c.sym);
      if(risk > 0.0 && spread > m_cfg.SpreadMaxPct / 100.0 * risk)
         return("spread " + DoubleToString(100.0 * spread / risk, 0) + " % du risque");
      if(!MarketOpen(c.sym))
         return("marche ferme");
      return("");
     }

   // limites : arret du jour, idees, ordres en attente, risque de l'idee, correlation
   string LimitGuard(const LctCand &c)
     {
      const string ds = DayStop();
      if(ds != "")
         return(ds);
      if(!c.add && PositionsOn(c.sym) == 0 && OpenIdeas() >= m_cfg.MaxIdeas)
         return(IntegerToString(m_cfg.MaxIdeas) + " idees ouvertes");
      if(!c.market && PendingCount() >= m_cfg.MaxPending)
         return(IntegerToString(m_cfg.MaxPending) + " ordres en attente");
      if(c.lots <= 0.0)
         return(SizeWhy(c.sym, c.buy, c.entry, c.sl));
      const double add_risk = MoneyAt(c.sym, c.buy, c.entry, c.sl, c.lots);
      if(m_cfg.Capital > 0.0 && IdeaRisk(c.sym) + add_risk > m_cfg.IdeaMaxPct / 100.0 * m_cfg.Capital * 1.001)
         return("risque de l'idee au-dela de " + DoubleToString(m_cfg.IdeaMaxPct, 1) + " %");
      return(CorrConflict(c.sym, c.buy));
     }

   void Guards(CLctZoneEngine &eng, const int e, LctCand &c, const bool manual)
     {
      c.block = "";
      if(!manual && e >= 0 && e < m_nsym && m_kind[e] == LCT_MK_BOOM)
        {
         c.block = "Boom 1000 sans trade de reference";   // 2.6 : a decider par Sola ; ni ordre ni signal
         return;
        }
      if(!manual && !c.add)
        {
         const int D = m_pl.p[e].Dir();
         if(D == 0)
            c.block = "aucune direction";
         else
           {
            string why;
            if(!m_pl.FundAllows(e, D, why))
               c.block = why;
           }
        }
      if(c.block == "")
         c.block = LimitGuard(c);
      if(c.block == "")
         c.block = TimeGuard(eng, c);
      if(c.block == "")
         c.block = BrokerCheck(c);
     }

   string BrokerCheck(const LctCand &c)
     {
      const string sym = c.sym;
      const double point = SymbolInfoDouble(sym, SYMBOL_POINT);
      const double stops = SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL) * point;
      const double vmax  = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
      const long mode = SymbolInfoInteger(sym, SYMBOL_TRADE_MODE);
      if(mode == SYMBOL_TRADE_MODE_DISABLED || mode == SYMBOL_TRADE_MODE_CLOSEONLY)
         return("symbole non negociable");
      if(mode == SYMBOL_TRADE_MODE_LONGONLY && !c.buy)
         return("achat seulement chez le courtier");
      if(mode == SYMBOL_TRADE_MODE_SHORTONLY && c.buy)
         return("vente seulement chez le courtier");
      if(stops > 0.0 && MathAbs(c.entry - c.sl) < stops)
         return("stop sous la distance minimale du courtier");
      if(c.lots > 0.0 && vmax > 0.0 && c.lots >= vmax)
         return("volume au plafond du courtier");
      double margin = 0.0;
      if(c.lots > 0.0 && OrderCalcMargin(c.buy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, sym, c.lots, c.entry, margin) &&
         margin > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
         return("marge insuffisante");
      return("");
     }

   //================================================================//
   //   ORDRES EN ATTENTE : cassure, ajouts orphelins, R2            //
   //================================================================//
   void Hygiene(CLctZoneEngine &eng, const int e)
     {
      const string sym = eng.Symbol();
      if(!MarketOpen(sym))
         return;                                // 1.4 : marche ferme, rien ne peut etre supprime
      const bool has_pos = (PositionsOn(sym) > 0);
      const bool r2 = (!has_pos && OpenIdeas() >= m_cfg.MaxIdeas);
      const bool closing = (SessionEdge(e, sym) == 1);   // 27c (3.6) : fin de seance proche
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         const ulong t = OrderGetTicket(i);
         if(t == 0 || OrderGetInteger(ORDER_MAGIC) != m_cfg.Magic || OrderGetString(ORDER_SYMBOL) != sym)
            continue;
         const string cm  = OrderGetString(ORDER_COMMENT);
         const string tag = TagOf(cm);
         const string key = KeyFromComment(cm);
         const long   ot  = OrderGetInteger(ORDER_TYPE);
         const bool   obuy = (ot == ORDER_TYPE_BUY_LIMIT || ot == ORDER_TYPE_BUY_STOP);
         const double op  = OrderGetDouble(ORDER_PRICE_OPEN);
         string why = "";
         if(tag == LCT_TAG_ADD && !has_pos)
            why = "ajout sans position";
         else
           {
            const int k = eng.FindKey(key);
            if(k >= 0 && eng.BrokenNow(k))
               why = "zone cassee";             // I11
            else
               if(r2 && tag != LCT_TAG_ADD)
                  why = IntegerToString(m_cfg.MaxIdeas) + " idees ouvertes : ordre suspendu (R2)";
               else
                  if(tag != LCT_TAG_SECOND && !ManualTicket(t) && !ManualZone(sym, key))
                    {
                     if(Expired(eng, e, key, k))
                        why = "zone de plus de " + IntegerToString(m_cfg.ZoneMaxAgeH) + " h (3.6)";   // 1.4
                     else
                        if(closing)
                           why = "fin de seance : retire, repose apres la reouverture (3.6)";      // 27c
                    }
           }
         if(why == "")
            continue;
         if(m_trade.OrderDelete(t))
            JournalLine(sym, "ANNULE", obuy ? "achat" : "vente", key, op, 0, 0, 0, 0, 0, why);
        }
     }

   //================================================================//
   //   ENVOI                                                        //
   //================================================================//
   bool Place(CLctZoneEngine &eng, const int e, LctCand &c)
     {
      const string sym   = c.sym;
      const double point = SymbolInfoDouble(sym, SYMBOL_POINT);
      const double ask   = SymbolInfoDouble(sym, SYMBOL_ASK);
      const double bid   = SymbolInfoDouble(sym, SYMBOL_BID);
      const double stops = SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL) * point;
      if(!c.market && ((c.buy && c.entry >= ask - stops) || (!c.buy && c.entry <= bid + stops)))
        {
         c.block = "prix trop proche de l'entree";
         return(false);
        }
      m_trade.SetTypeFillingBySymbol(sym);
      const string comment = (c.add ? LCT_TAG_ADD : LCT_TAG_MAIN) + c.key;
      bool ok;
      if(c.market)
         ok = c.buy ? m_trade.Buy(c.lots, sym, 0.0, c.sl, 0.0, comment)
                    : m_trade.Sell(c.lots, sym, 0.0, c.sl, 0.0, comment);
      else
         ok = c.buy ? m_trade.BuyLimit(c.lots, c.entry, sym, c.sl, 0.0, ORDER_TIME_GTC, 0, comment)
                    : m_trade.SellLimit(c.lots, c.entry, sym, c.sl, 0.0, ORDER_TIME_GTC, 0, comment);
      if(ok)
        {
         Notify(e, c, c.add ? (c.market ? "AJOUT_MARCHE" : "AJOUT") : (c.market ? "ORDRE_MARCHE" : "ORDRE"));
         return(true);
        }
      const int rc = (int)m_trade.ResultRetcode();
      const bool definitive = (rc == TRADE_RETCODE_INVALID || rc == TRADE_RETCODE_INVALID_VOLUME ||
                               rc == TRADE_RETCODE_INVALID_PRICE || rc == TRADE_RETCODE_INVALID_STOPS ||
                               rc == TRADE_RETCODE_TRADE_DISABLED || rc == TRADE_RETCODE_NO_MONEY ||
                               rc == TRADE_RETCODE_LONG_ONLY || rc == TRADE_RETCODE_SHORT_ONLY ||
                               rc == TRADE_RETCODE_LIMIT_ORDERS || rc == TRADE_RETCODE_LIMIT_VOLUME ||
                               rc == TRADE_RETCODE_INVALID_FILL || rc == TRADE_RETCODE_INVALID_EXPIRATION);
      if(definitive)
        {
         const int n = ArraySize(m_refused);
         ArrayResize(m_refused, n + 1);
         m_refused[n] = sym + "|" + c.key;
         c.block = "refuse par le courtier aujourd'hui";
        }
      else
         c.block = "courtier indisponible (" + IntegerToString(rc) + ")";
      const string rid = sym + "|" + c.key + "|refus" + IntegerToString(rc) + "|" + TimeToString(TimeCurrent(), TIME_DATE);
      if(definitive || !WasSignaled(rid))
        {
         if(!definitive)
            MarkSignaled(rid);
         JournalLine(sym, "REFUS", c.buy ? "achat" : "vente", c.key, c.entry, c.sl, c.tp, c.rr, c.lots, 0,
                     "retcode " + IntegerToString(rc) + (definitive ? "" : " (passager)"));
        }
      return(false);
     }

   // SIGNAL (mode SIGNAL, ou sous le ratio vise en AUTO) : une fois par zone
   void Signal(CLctZoneEngine &eng, const int e, const LctCand &c)
     {
      const string id = c.sym + "|" + c.key;
      if(WasSignaled(id))
         return;
      MarkSignaled(id);
      Notify(e, c, "SIGNAL");
     }

   bool WasSignaled(const string id)
     {
      for(int i = 0; i < ArraySize(m_signaled); i++)
         if(m_signaled[i] == id)
            return(true);
      return(false);
     }

   void MarkSignaled(const string id)
     {
      const int n = ArraySize(m_signaled);
      ArrayResize(m_signaled, n + 1);
      m_signaled[n] = id;
     }

   bool IsRefused(const string id)
     {
      for(int i = 0; i < ArraySize(m_refused); i++)
         if(m_refused[i] == id)
            return(true);
      return(false);
     }

   // redemarrage : les signaux deja ecrits ne sont pas annonces une seconde fois
   void RebuildSignaled()
     {
      if(!m_cfg.Journal)
         return;
      const int h = FileOpen(m_prefix + "journal.csv", FILE_READ | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE | FileFlags());
      if(h == INVALID_HANDLE)
         return;
      while(!FileIsEnding(h))
        {
         string f[];
         if(StringSplit(FileReadString(h), ';', f) < 16 || f[2] != "SIGNAL" || f[15] != LCT_BUILD)
            continue;                         // 1.3 : un nouveau build peut signaler une zone une fois de plus
         const string id = f[1] + "|" + f[4];
         if(!WasSignaled(id))
            MarkSignaled(id);
        }
      FileClose(h);
     }

   // 1.4 (3.6) : ordres poses a la main avant ce build (journal, tous builds) : l'age ne les
   // retire pas non plus
   void RebuildManual()
     {
      ArrayResize(m_manual_keys, 0);
      if(!m_cfg.Journal)
         return;
      const int h = FileOpen(m_prefix + "journal.csv", FILE_READ | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE | FileFlags());
      if(h == INVALID_HANDLE)
         return;
      while(!FileIsEnding(h))
        {
         string f[];
         if(StringSplit(FileReadString(h), ';', f) < 5 || (f[2] != "MANUEL_LIMITE" && f[2] != "MANUEL_AJOUT") || f[4] == "")
            continue;
         const string id = f[1] + "|" + f[4];
         bool have = false;
         for(int i = 0; i < ArraySize(m_manual_keys) && !have; i++)
            have = (m_manual_keys[i] == id);
         if(!have)
           {
            const int n = ArraySize(m_manual_keys);
            ArrayResize(m_manual_keys, n + 1);
            m_manual_keys[n] = id;
           }
        }
      FileClose(h);
     }

   bool ManualZone(const string sym, const string key)
     {
      const string id = sym + "|" + key;
      for(int i = 0; i < ArraySize(m_manual_keys); i++)
         if(m_manual_keys[i] == id)
            return(true);
      return(false);
     }

   bool MarketOpen(const string sym)
     {
      MqlDateTime dt;
      TimeToStruct(TimeTradeServer(), dt);
      const int now = dt.hour * 3600 + dt.min * 60 + dt.sec;
      datetime from, to;
      for(int s = 0; s < 8; s++)
        {
         if(!SymbolInfoSessionTrade(sym, (ENUM_DAY_OF_WEEK)dt.day_of_week, s, from, to))
           {
            if(s > 0)
               return(false);
            datetime f2, t2;
            return(!SymbolInfoSessionTrade(sym, MONDAY, 0, f2, t2) &&
                   !SymbolInfoSessionTrade(sym, WEDNESDAY, 0, f2, t2));
           }
         if(now >= (int)from && now < (int)to)
            return(true);
        }
      return(false);
     }

   // AUTO : ordres en attente du marche de ce graphique supprimes quand l'EA en est retire
   void DeletePending()
     {
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         const ulong t = OrderGetTicket(i);
         if(t != 0 && OrderGetInteger(ORDER_MAGIC) == m_cfg.Magic && Owns(OrderGetString(ORDER_SYMBOL)))
            m_trade.OrderDelete(t);
        }
     }

   //--- correction de direction partagee entre graphiques (1.2) : une variable globale
   //    par marche, valable pour le plan en cours (2 : retour a la proposition)
   string DirKey(const string sym)
     {
      return("LCT_DIR_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "_" + IntegerToString(m_cfg.Magic) + "_" + sym);
     }

   string DirTKey(const string sym)
     {
      return("LCT_DIRT_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "_" + IntegerToString(m_cfg.Magic) + "_" + sym);
     }

   void PublishDir(const int e)
     {
      if(e < 0 || e >= m_nsym || !m_pl.p[e].made || MQLInfoInteger(MQL_TESTER))
         return;
      GlobalVariableSet(DirKey(m_msym[e]), m_pl.p[e].man_set ? (double)m_pl.p[e].man : 2.0);
      GlobalVariableSet(DirTKey(m_msym[e]), (double)(long)m_pl.p[e].t_plan);
     }

   // une correction faite sur un autre graphique s'applique ici ; vrai si le plan a change
   bool ApplySharedDir(CLctZoneEngine &eng, const int e)
     {
      if(e < 0 || e >= m_nsym || !m_pl.p[e].made || MQLInfoInteger(MQL_TESTER))
         return(false);
      const string k  = DirKey(m_msym[e]);
      const string kt = DirTKey(m_msym[e]);
      if(!GlobalVariableCheck(k) || !GlobalVariableCheck(kt))
         return(false);
      if((long)MathRound(GlobalVariableGet(kt)) != (long)m_pl.p[e].t_plan)
         return(false);                          // correction d'un plan precedent
      const int v = (int)MathRound(GlobalVariableGet(k));
      if(v == 2)
        {
         if(!m_pl.p[e].man_set)
            return(false);
         m_pl.ClearManual(eng, e);
         return(true);
        }
      if(v < -1 || v > 1 || (m_pl.p[e].man_set && m_pl.p[e].man == v))
         return(false);
      m_pl.SetManual(eng, e, v);
      return(true);
     }

   //================================================================//
   //   SIMULATEUR : memes regles, memes garde-fous (N4)             //
   //================================================================//
   // controle complet d'un trade du simulateur ; c.key = "" : position libre
   void Check(CLctZoneEngine &eng, const int e, LctCand &c, LctCheck &k)
     {
      const string sym = c.sym;
      const double pt  = SymbolInfoDouble(sym, SYMBOL_POINT);
      const double spread = SpreadNow(sym);
      const bool   zone = (c.key != "" && c.hi > c.lo);
      const double h = zone ? c.hi - c.lo : 0.0;
      const int    D = (e >= 0 && e < m_nsym && m_pl.p[e].made) ? m_pl.p[e].Dir() : 0;
      string w = "";

      // 1 direction et fondamental
      k.dir_ok = (D != 0 && (D > 0) == c.buy);
      if(k.dir_ok && !m_pl.FundAllows(e, D, w))
         k.dir_ok = false;
      k.dir_txt = (D == 0) ? "aucune direction" : (((D > 0) != c.buy) ? "contre la direction" : (w != "" ? w : "sens = direction"));

      // 2 zone d'entree : vierge, impulsion, taille, entree au bord
      k.zone_ok = false;
      k.zone_txt = "pas de zone d'entree";
      if(zone)
        {
         const int z = eng.FindKey(c.key);
         string why = "";
         if(z < 0)
            k.zone_txt = "zone absente du scan";
         else
            if(IsRefused(sym + "|" + c.key))
               k.zone_txt = "refusee par le courtier aujourd'hui";
         else
            if(c.add ? (eng.g_zones[z].up != c.buy) : !EntryUsable(eng, e, z, c.buy, why))
               k.zone_txt = (why != "") ? why : "zone de l'autre sens";
            else
              {
               const double want = c.buy ? EntryEdge(c) + spread : EntryEdge(c);
               const bool edge = MathAbs(c.entry - want) <= spread + 3 * pt || PriceInside(sym, c.lo, c.hi, c.buy);
               k.zone_ok  = edge;
               k.zone_txt = edge ? "zone vierge, au bord" : "entree hors du bord";
              }
        }

      // 3 entonnoir (2.5, 1.3) : grande bougie H4/D1 du sens, ou aucun (reglage)
      const bool no_funnel = (m_cfg.Funnel == LCT_FUNNEL_NONE);
      k.funnel_ok  = zone && FunnelOk(eng, c.lo, c.hi, c.buy);
      k.funnel_txt = !zone ? "hors entonnoir" : (no_funnel ? "sans entonnoir (reglage)" :
                     (k.funnel_ok ? "dans une grande bougie" : "hors des grandes bougies"));

      // 4 stop : comparaison au stop de la regle
      if(zone)
        {
         const double want = RuleStop(c, c.entry, spread);
         const double m    = Margin(e, h);
         k.stop_ok  = MathAbs(c.sl - want) <= 0.5 * m + spread;
         k.stop_txt = k.stop_ok ? "stop a la marge" : ((c.buy ? c.sl > want : c.sl < want) ? "stop trop pres" : "stop trop loin");
        }
      else
        {
         k.stop_ok  = false;
         k.stop_txt = "stop libre";
        }

      // 5 ratio : TargetR sans zone forte sur la route
      const double risk = MathAbs(c.entry - c.sl);
      const double wall = m_pl.EntryWall(e, c.buy, c.entry, m_cfg.Route);   // 1.4 (3.7)
      const double rr   = (wall > 0.0 && risk > 0.0) ? MathAbs(wall - c.entry) / risk : 99.0;
      k.rr_ok  = (rr >= m_cfg.TargetR - 1e-9);
      k.rr_txt = (wall > 0.0) ? "zone forte a " + DoubleToString(rr, 1) + " R" : DoubleToString(m_cfg.TargetR, 0) + " R libres";

      // 6 risque : 1 % du capital initial (taille calculee par la regle)
      const double money = MoneyAt(sym, c.buy, c.entry, c.sl, c.lots);
      k.risk_ok  = (c.lots > 0.0);
      k.risk_txt = (c.lots > 0.0) ? "risque " + DoubleToString(m_cfg.Capital > 0.0 ? 100.0 * money / m_cfg.Capital : 0.0, 2) + " %" :
                   SizeWhy(sym, c.buy, c.entry, c.sl);

      // 7 horaires : annonce, minuit, spread, marche
      const string tg = TimeGuard(eng, c);
      k.time_ok  = (tg == "");
      k.time_txt = (tg == "") ? "horaire et spread ok" : tg;

      // 8 limites : arret du jour, idees, ordres, risque de l'idee, correlation,
      //   ordre deja pose sur la zone, contraintes du courtier
      string lg = LimitGuard(c);
      if(lg == "")
         lg = DupGuard(c);
      if(lg == "")
         lg = BrokerCheck(c);
      k.limit_ok  = (lg == "");
      k.limit_txt = (lg == "") ? "limites ok" : lg;

      k.score = (k.dir_ok ? 1 : 0) + (k.zone_ok ? 1 : 0) + (k.funnel_ok ? 1 : 0) + (k.stop_ok ? 1 : 0) +
                (k.rr_ok ? 1 : 0) + (k.risk_ok ? 1 : 0) + (k.time_ok ? 1 : 0) + (k.limit_ok ? 1 : 0);
      k.hard_ok = k.time_ok && k.limit_ok && k.risk_ok;
      k.first = "";
      if(!k.dir_ok)         k.first = k.dir_txt;
      else if(!k.zone_ok)   k.first = k.zone_txt;
      else if(!k.funnel_ok) k.first = k.funnel_txt;
      else if(!k.stop_ok)   k.first = k.stop_txt;
      else if(!k.rr_ok)     k.first = k.rr_txt;
      else if(!k.risk_ok)   k.first = k.risk_txt;
      else if(!k.time_ok)   k.first = k.time_txt;
      else if(!k.limit_ok)  k.first = k.limit_txt;
     }

   // ordre du simulateur en double : une zone, une entree ; une idee par symbole ;
   // un ajout seulement sur une position a BE (R12)
   string DupGuard(const LctCand &c)
     {
      const string sym = c.sym;
      if(c.key != "" && KeyUsed(sym, c.key))
         return("ordre ou position deja sur cette zone (2e ENTREE)");
      if(c.add)
        {
         bool buy, at_be;
         datetime t_open;
         if(!IdeaState(sym, buy, t_open, at_be))
            return("ajout sans position ouverte");
         if(!at_be)
            return("ajout seulement a BE (R12)");
         if(buy != c.buy)
            return("ajout contre la position");
         if(AddsOn(sym, t_open) >= MaxAdds())
            return(m_netting ? "pas d'ajout en netting" : IntegerToString(m_cfg.MaxAdds) + " ajouts deja pris");
         return("");
        }
      if(PositionsOn(sym) > 0)
         return("position en cours sur ce symbole");
      if(IdeaPending(sym))
         return("ordre d'entree deja en attente sur ce symbole");
      return("");
     }

   // ordre du simulateur : garde-fous durs, taille par la regle ; l'analyse
   // (direction, entonnoir, ratio) reste la decision de Sola (J2, N5).
   // force (1.2) : Sola a confirme malgre un garde-fou (horaires, limites, courtier) ;
   // restent : une zone une entree, une idee par symbole, la taille minimale
   string ManualOrder(CLctZoneEngine &eng, const int e, LctCand &c, const bool force = false)
     {
      if(c.entry <= 0.0 || c.sl <= 0.0 || (c.buy ? c.sl >= c.entry : c.sl <= c.entry))
         return("stop du mauvais cote de l'entree");
      const string sym = c.sym;
      const string dup = DupGuard(c);
      if(dup != "")
         return(dup);
      const double ask = SymbolInfoDouble(sym, SYMBOL_ASK);
      const double bid = SymbolInfoDouble(sym, SYMBOL_BID);
      // prix deja au-dela de l'entree : au marche si permis (I1)
      c.market = c.buy ? (ask <= c.entry) : (bid >= c.entry);
      if(c.market && !m_cfg.MarketInZone)
         return("entree deja atteinte (ordre au marche coupe)");
      if(c.market)
         c.entry = c.buy ? ask : bid;
      c.lots = LotsFor(sym, c.buy, c.entry, c.sl);
      if(c.lots <= 0.0)
         return(SizeWhy(sym, c.buy, c.entry, c.sl));
      if(force)
        {
         // ni R2 (l'ordre serait suspendu, la position fermee) ni la fenetre du vendredi
         // (la position serait fermee aussitot) ne se levent
         if(!c.add && PositionsOn(sym) == 0 && OpenIdeas() >= m_cfg.MaxIdeas)
            return(IntegerToString(m_cfg.MaxIdeas) + " idees ouvertes (R2)");
         if(FridayDue(sym))
            return("fermeture du vendredi (R11)");
        }
      else
        {
         const string lg = LimitGuard(c);
         if(lg != "")
            return(lg);
         const string tg = TimeGuard(eng, c);
         if(tg != "")
            return(tg);
         const string bc = BrokerCheck(c);
         if(bc != "")
            return(bc);
        }
      m_trade.SetTypeFillingBySymbol(sym);
      c.entry = NormPrice(sym, c.entry);
      c.sl    = NormPrice(sym, c.sl);
      const string comment = (c.add ? LCT_TAG_ADD : LCT_TAG_MAIN) + (c.key == "" ? "MAN" : c.key);
      bool ok;
      if(c.market)
         ok = c.buy ? m_trade.Buy(c.lots, sym, 0.0, c.sl, 0.0, comment)
                    : m_trade.Sell(c.lots, sym, 0.0, c.sl, 0.0, comment);
      else
         ok = c.buy ? m_trade.BuyLimit(c.lots, c.entry, sym, c.sl, 0.0, ORDER_TIME_GTC, 0, comment)
                    : m_trade.SellLimit(c.lots, c.entry, sym, c.sl, 0.0, ORDER_TIME_GTC, 0, comment);
      if(!ok)
         return("refus du courtier : " + m_trade.ResultRetcodeDescription());
      if(!c.market && m_trade.ResultOrder() > 0)
        {
         GlobalVariableSet(ManualKey(m_trade.ResultOrder()), (double)TimeCurrent());   // 1.4 (3.6) : l'age ne le retire pas
         GlobalVariablesFlush();                // survit a un arret brutal du terminal
        }
      Notify(e, c, c.add ? "MANUEL_AJOUT" : (c.market ? "MANUEL_MARCHE" : "MANUEL_LIMITE"));
      // N5 : sans direction, le trade manuel la fixe (pour tous les graphiques)
      if(e >= 0 && e < m_nsym && m_pl.p[e].made && m_pl.p[e].Dir() == 0)
        {
         m_pl.SetManual(eng, e, c.buy ? 1 : -1);
         PublishDir(e);
        }
      return("");
     }

   // R9, S3 : seconde entree posee a la main, SecondFrac hauteur plus a l'interieur,
   // meme stop, risque d'une entree ; l'idee porte alors IdeaMaxPct au plus
   string SecondEntry(CLctZoneEngine &eng, const int e, const string key, const double h)
     {
      if(key == "")
         return("pas de zone : seconde entree impossible");
      if(m_netting)
         return("compte en netting : seconde entree impossible");
      const string sym = eng.Symbol();
      double p1 = 0.0, sl = 0.0;
      bool   buy = true, found = false;
      for(int i = OrdersTotal() - 1; i >= 0 && !found; i--)
        {
         const ulong t = OrderGetTicket(i);
         if(t == 0 || OrderGetInteger(ORDER_MAGIC) != m_cfg.Magic || OrderGetString(ORDER_SYMBOL) != sym)
            continue;
         const string cm = OrderGetString(ORDER_COMMENT);
         if(TagOf(cm) == LCT_TAG_SECOND && KeyFromComment(cm) == key)
            return("seconde entree deja posee");
         if(TagOf(cm) == LCT_TAG_MAIN && KeyFromComment(cm) == key)
           {
            const long ot = OrderGetInteger(ORDER_TYPE);
            buy = (ot == ORDER_TYPE_BUY_LIMIT || ot == ORDER_TYPE_BUY_STOP);
            p1 = OrderGetDouble(ORDER_PRICE_OPEN);
            sl = OrderGetDouble(ORDER_SL);
            found = true;
           }
        }
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         const ulong t = PositionGetTicket(i);
         if(t == 0 || PositionGetInteger(POSITION_MAGIC) != m_cfg.Magic || PositionGetString(POSITION_SYMBOL) != sym)
            continue;
         const string cm = PosComment();
         if(TagOf(cm) == LCT_TAG_SECOND && KeyFromComment(cm) == key)
            return("seconde entree deja prise");
         if(!found && TagOf(cm) == LCT_TAG_MAIN && KeyFromComment(cm) == key)
           {
            buy = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
            p1 = PositionGetDouble(POSITION_PRICE_OPEN);
            sl = PositionGetDouble(POSITION_SL);
            found = true;
           }
        }
      if(!found)
         return("pas de premiere entree sur cette zone");
      if(sl <= 0.0 || h <= 0.0)
         return("stop ou hauteur de zone inconnus");
      LctCand c;
      c.e = e; c.sym = sym; c.buy = buy; c.add = false; c.key = key; c.slot = -1; c.type = 0;
      c.lo = 0; c.hi = 0; c.level = 0; c.t_start = 0; c.t_form = 0; c.tp = 0; c.rr = 0; c.wall = 0;
      c.block = ""; c.warn = ""; c.fun = "seconde entree (S3)";
      c.entry = NormPrice(sym, buy ? p1 - m_cfg.SecondFrac * h : p1 + m_cfg.SecondFrac * h);
      c.sl = sl;
      if(buy ? (c.sl >= c.entry) : (c.sl <= c.entry))
         return("seconde entree au-dela du stop");
      const double ask = SymbolInfoDouble(sym, SYMBOL_ASK);
      const double bid = SymbolInfoDouble(sym, SYMBOL_BID);
      c.market = buy ? (ask <= c.entry) : (bid >= c.entry);
      if(c.market && !m_cfg.MarketInZone)
         return("niveau deja atteint (ordre au marche coupe)");
      if(c.market)
         c.entry = buy ? ask : bid;
      c.lots = LotsFor(sym, buy, c.entry, c.sl);
      const string lg = LimitGuard(c);
      if(lg != "")
         return(lg);
      const string tg = TimeGuard(eng, c);
      if(tg != "")
         return(tg);
      const string bc = BrokerCheck(c);
      if(bc != "")
         return(bc);
      m_trade.SetTypeFillingBySymbol(sym);
      const string comment = LCT_TAG_SECOND + key;
      bool ok;
      if(c.market)
         ok = buy ? m_trade.Buy(c.lots, sym, 0.0, c.sl, 0.0, comment) : m_trade.Sell(c.lots, sym, 0.0, c.sl, 0.0, comment);
      else
         ok = buy ? m_trade.BuyLimit(c.lots, c.entry, sym, c.sl, 0.0, ORDER_TIME_GTC, 0, comment)
                  : m_trade.SellLimit(c.lots, c.entry, sym, c.sl, 0.0, ORDER_TIME_GTC, 0, comment);
      if(!ok)
         return("refus du courtier : " + m_trade.ResultRetcodeDescription());
      c.tp = NormPrice(sym, buy ? c.entry + m_cfg.TargetR * MathAbs(c.entry - c.sl) : c.entry - m_cfg.TargetR * MathAbs(c.entry - c.sl));
      Notify(e, c, "SECONDE_ENTREE");
      return("");
     }

   //================================================================//
   //   GESTION (section 4), en SIGNAL comme en AUTO (N4)            //
   //================================================================//
   // risque initial d'une position, garde en variable globale (survit au BE et au redemarrage)
   double InitialRisk(const long pid, const double open, const double sl_now, const bool buy)
     {
      const string gv = "LCT_R_" + IntegerToString(pid);
      if(GlobalVariableCheck(gv))
         return(GlobalVariableGet(gv));
      double sl = 0.0;
      if(HistorySelectByPosition(pid))
         for(int i = 0; i < HistoryDealsTotal(); i++)
           {
            const ulong t = HistoryDealGetTicket(i);
            if(t != 0 && HistoryDealGetInteger(t, DEAL_ENTRY) == DEAL_ENTRY_IN)
              {
               const ulong o = (ulong)HistoryDealGetInteger(t, DEAL_ORDER);
               if(o != 0 && HistoryOrderSelect(o))
                  sl = HistoryOrderGetDouble(o, ORDER_SL);
               break;
              }
           }
      if(sl <= 0.0 && sl_now > 0.0 && (buy ? sl_now < open : sl_now > open))
         sl = sl_now;
      if(sl <= 0.0)
         return(0.0);
      const double r = MathAbs(open - sl);
      GlobalVariableSet(gv, r);
      return(r);
     }

   // commission d'un aller-retour, en distance de prix (K1)
   double CommissionDist(const long pid, const string sym, const double vol)
     {
      const string gv = "LCT_C_" + IntegerToString(pid);
      if(GlobalVariableCheck(gv))
         return(GlobalVariableGet(gv));
      double comm = 0.0, lots = 0.0;
      if(HistorySelectByPosition(pid))
         for(int i = 0; i < HistoryDealsTotal(); i++)
           {
            const ulong t = HistoryDealGetTicket(i);
            if(t != 0 && HistoryDealGetInteger(t, DEAL_ENTRY) == DEAL_ENTRY_IN)
              {
               comm = MathAbs(HistoryDealGetDouble(t, DEAL_COMMISSION));
               lots = HistoryDealGetDouble(t, DEAL_VOLUME);
               break;
              }
           }
      // 1.4 : argent par unite de prix et par lot, par le profit reel du symbole
      const double p0   = SymbolInfoDouble(sym, SYMBOL_BID);
      const double pt   = SymbolInfoDouble(sym, SYMBOL_POINT);
      const double span = 1000.0 * pt;
      const double v    = (span > 0.0) ? MoneyPerLot(sym, true, p0, p0 + span) / span : 0.0;
      double d = 0.0;
      if(comm > 0.0 && lots > 0.0 && v > 0.0)
         d = 2.0 * comm / (lots * v);
      if(comm <= 0.0 || d > 0.0)
         GlobalVariableSet(gv, d);           // illisible : nouvel essai au passage suivant
      return(d);
     }

   // R11 : derniere heure avant la fermeture du vendredi (marches fermes le week-end)
   bool FridayDue(const string sym)
     {
      if(!m_cfg.FridayClose)
         return(false);
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      if(dt.day_of_week != FRIDAY)
         return(false);
      datetime f, t;
      int end = -1;
      if(!SymbolInfoSessionTrade(sym, SATURDAY, 0, f, t))   // le courtier ne le cote pas le samedi
        {
         for(int s = 0; s < 10; s++)
           {
            if(!SymbolInfoSessionTrade(sym, FRIDAY, s, f, t))
               break;
            end = MathMax(end, (int)t);
           }
        }
      //--- 27c (10.4) : fin de cotation observee le vendredi avant le week-end, si plus tot.
      //    Sur MetaQuotes-Demo, l'or garde une position du 14 au 17.08 : la seance declaree ne
      //    collait pas a la derniere cotation (23:00) [a confirmer]
      for(int e = 0; e < m_nsym; e++)
         if(m_msym[e] == sym)
           {
            BreakScan(e, sym, dt);
            const int ob = m_brk_wk[e] * 60;
            if(ob > 0 && (end <= 0 || ob < end))
               end = ob;
            break;
           }
      if(end <= 0)
         return(false);                       // cote le samedi : reste ouvert
      const int now = dt.hour * 3600 + dt.min * 60 + dt.sec;
      return(now >= end - m_cfg.FridayMin * 60 && now < end);
     }

   int SlotFromKey(const string key)
     {
      if(StringFind(key, "M30|") == 0)
         return(SLOT_M30);
      if(StringFind(key, "M15|") == 0)
         return(SLOT_M15);
      if(StringFind(key, "M5|") == 0)
         return(SLOT_M5);
      if(StringFind(key, "H1|") == 0)
         return(SLOT_H1);
      return(SLOT_H1);                        // position libre : suivi en H1
     }

   void Manage(CLctZoneEngine &eng, const int e)
     {
      const string sym = eng.Symbol();
      const double point = SymbolInfoDouble(sym, SYMBOL_POINT);
      const double stops = SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL) * point;
      if(point <= 0.0)
         return;
      if(PositionsOn(sym) == 0 || !MarketOpen(sym))
         return;                                 // marche ferme : rien ne peut etre modifie
      const double bid = SymbolInfoDouble(sym, SYMBOL_BID);
      const double ask = SymbolInfoDouble(sym, SYMBOL_ASK);
      const bool   friday = FridayDue(sym);

      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         const ulong t = PositionGetTicket(i);
         if(t == 0 || PositionGetInteger(POSITION_MAGIC) != m_cfg.Magic || PositionGetString(POSITION_SYMBOL) != sym)
            continue;
         const long   pid  = PositionGetInteger(POSITION_IDENTIFIER);
         const bool   buy  = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
         const double open = PositionGetDouble(POSITION_PRICE_OPEN);
         const double sl   = PositionGetDouble(POSITION_SL);
         const double vol  = PositionGetDouble(POSITION_VOLUME);
         const datetime topen = (datetime)PositionGetInteger(POSITION_TIME);
         const string key  = KeyFromComment(PosComment());     // 27c : cle lue sur l'ouverture
         const double R    = InitialRisk(pid, open, sl, buy);
         const double gain = buy ? (bid - open) : (open - ask);

         //--- K5 : le prix atteint la zone opposee (D1/H4 du plan, non cassee),
         //    une zone entierement au-dela du prix d'ouverture
         const double wall = m_cfg.ExitOpposite ? m_pl.FirstWall(e, buy, open, true) : 0.0;   // 1.4 : reglage
         if(wall > 0.0 && (buy ? (bid >= wall) : (ask <= wall)))
           {
            if(m_trade.PositionClose(t))
               JournalLine(sym, "SORTIE_ZONE", buy ? "achat" : "vente", key, open, sl, wall, 0, vol, 0, "zone opposee atteinte (K5)");
            continue;
           }
         //--- R11 : fermeture du vendredi
         if(friday)
           {
            if(m_trade.PositionClose(t))
               JournalLine(sym, "VENDREDI", buy ? "achat" : "vente", key, open, sl, 0, 0, vol, 0, "fermeture avant le week-end (R11)");
            continue;
           }
         //--- S4 : moitie de la position a PartialAtR
         const string gvp = "LCT_P_" + IntegerToString(pid);
         if(R > 0.0 && m_cfg.PartialAtR > 0.0 && gain >= m_cfg.PartialAtR * R && !GlobalVariableCheck(gvp))
           {
            const double step = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
            const double vmin = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
            double half = (step > 0.0) ? MathFloor(vol / 2.0 / step + 1e-9) * step : 0.0;
            if(half >= vmin && half < vol)
              {
               int dec = 0;
               for(double s = step; s < 1.0 - 1e-12 && dec < 8; s *= 10.0)
                  dec++;
               half = NormalizeDouble(half, dec);
               if(m_trade.PositionClosePartial(t, half))
                 {
                  GlobalVariableSet(gvp, 1.0);     // une seule fois, et seulement si elle a ete prise
                  JournalLine(sym, "MOITIE", buy ? "achat" : "vente", key, open, sl, 0, m_cfg.PartialAtR, half, 0,
                              "moitie a " + DoubleToString(m_cfg.PartialAtR, 1) + " R (S4)");
                 }
              }
            else
               GlobalVariableSet(gvp, 1.0);        // volume minimum : pas de moitie possible
           }
         //--- n. 14, K1 : BE a BeAtR, au prix qui annule la commission (le spread
         //    est deja paye : un achat s'ouvre a l'ask et se ferme au bid)
         const bool at_be = (sl > 0.0) && (buy ? (sl >= open) : (sl <= open));
         if(!at_be && m_cfg.BeAtR > 0.0)                // 1.4 : BeAtR = 0, aucun BE
           {
            if(R > 0.0 && gain >= m_cfg.BeAtR * R)
              {
               const double cd  = CommissionDist(pid, sym, vol);
               const double nsl = NormPriceSafe(sym, buy ? open + cd : open - cd, buy);
               const bool valid = buy ? (nsl < bid - stops) : (nsl > ask + stops);
               if(valid && m_trade.PositionModify(t, nsl, 0.0))
                  JournalLine(sym, "BREAK_EVEN", buy ? "achat" : "vente", key, open, nsl, 0, m_cfg.BeAtR, vol, 0, "BE a " + DoubleToString(m_cfg.BeAtR, 1) + " R");
              }
            continue;
           }
         //--- K2, K3, S7 : stop suiveur sur l'unite de la zone d'entree : derriere
         //    la derniere zone du sens du trade formee depuis l'ouverture
         //    (formee = bougie d'impulsion close, I10). 1.4 : reglage (unite d'entree, H1,
         //    aucun) ; sans BE, il part des la premiere zone, s'il ameliore le stop
         if(m_cfg.Trail == LCT_TRAIL_NONE)
            continue;
         const int slot = (m_cfg.Trail == LCT_TRAIL_H1) ? SLOT_H1 : SlotFromKey(key);
         const int psec = PeriodSeconds(eng.g_tf[slot]);
         int best = -1;
         for(int k = 0; k < ArraySize(eng.g_zones); k++)
           {
            if(eng.g_zones[k].slot != slot || eng.g_zones[k].up != buy || !eng.g_zones[k].imp)
               continue;
            if(eng.g_zones[k].t_imp + psec <= topen || eng.BrokenNow(k))
               continue;
            if(best < 0 || eng.g_zones[k].t_imp > eng.g_zones[best].t_imp)
               best = k;
           }
         if(best < 0)
            continue;
         const double h   = eng.g_zones[best].hi - eng.g_zones[best].lo;
         const double mg  = Margin(e, h);                 // K3 : comme le stop initial (marge 1.3)
         const double nsl = NormPrice(sym, buy ? eng.g_zones[best].lo - mg : eng.g_zones[best].hi + mg + SpreadNow(sym));
         const bool better = buy ? (nsl > sl + point * 0.5) : (nsl < sl - point * 0.5);
         const bool valid  = buy ? (nsl < bid - stops) : (nsl > ask + stops);
         if(better && valid && m_trade.PositionModify(t, nsl, 0.0))
            JournalLine(sym, "STOP_SUIVEUR", buy ? "achat" : "vente", key, open, nsl, 0, 0, vol, 0,
                        "derriere " + eng.ZoneKey(best));
        }
     }

   // R2 : une idee nouvelle (premier remplissage sur un symbole, vu pendant que Lancelot
   // tourne) au-dela de la limite est fermee aussitot. Une idee deja ouverte au controle
   // precedent n'est jamais fermee : baisser la limite ou redemarrer ne ferme rien.
   void IdeaCap()
     {
      string sy[];                    // symboles avec une position maintenant
      long   tm[];                    // premiere ouverture sur chacun (ms)
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         const ulong t = PositionGetTicket(i);
         if(t == 0 || PositionGetInteger(POSITION_MAGIC) != m_cfg.Magic)
            continue;
         const string s  = PositionGetString(POSITION_SYMBOL);
         const long   ms = PositionGetInteger(POSITION_TIME_MSC);
         int k = -1;
         for(int j = 0; j < ArraySize(sy) && k < 0; j++)
            if(sy[j] == s)
               k = j;
         if(k < 0)
           {
            k = ArraySize(sy);
            ArrayResize(sy, k + 1);
            ArrayResize(tm, k + 1);
            sy[k] = s;
            tm[k] = ms;
           }
         else
            if(ms < tm[k])
               tm[k] = ms;
        }
      const int n = ArraySize(sy);
      if(m_idea_init && n > m_cfg.MaxIdeas)
        {
         bool fresh[];
         ArrayResize(fresh, n);
         int kept = 0;                        // idees deja la au controle precedent
         for(int j = 0; j < n; j++)
           {
            fresh[j] = !SymSeen(sy[j]);
            if(!fresh[j])
               kept++;
           }
         // idees nouvelles, de la plus ancienne a la plus recente : les places libres d'abord
         while(true)
           {
            int b = -1;
            for(int j = 0; j < n; j++)
               if(fresh[j] && (b < 0 || tm[j] < tm[b]))
                  b = j;
            if(b < 0)
               break;
            fresh[b] = false;
            if(kept < m_cfg.MaxIdeas)
               kept++;
            else
               if(Owns(sy[b]))
                  CloseIdea(sy[b]);             // le graphique de ce marche s'en charge
           }
        }
      // une fermeture refusee laisse l'idee ouverte : elle compte desormais comme deja la
      // (une seule alerte, pas de nouvel essai a chaque seconde)
      ArrayResize(m_idea_sym, n);
      for(int j = 0; j < n; j++)
         m_idea_sym[j] = sy[j];
      m_idea_init = true;
     }

   bool SymSeen(const string sym)
     {
      for(int i = 0; i < ArraySize(m_idea_sym); i++)
         if(m_idea_sym[i] == sym)
            return(true);
      return(false);
     }

   // ferme toutes les positions d'une idee de trop (R2) ; alerte selon le resultat
   void CloseIdea(const string sym)
     {
      int    ok = 0, ko = 0;
      string why = "";
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         const ulong t = PositionGetTicket(i);
         if(t == 0 || PositionGetInteger(POSITION_MAGIC) != m_cfg.Magic || PositionGetString(POSITION_SYMBOL) != sym)
            continue;
         const bool   buy = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
         const string key = KeyFromComment(PosComment());
         if(m_trade.PositionClose(t))
           {
            ok++;
            JournalLine(sym, "FERMEE_R2", buy ? "achat" : "vente", key, 0, 0, 0, 0, 0, 0,
                        IntegerToString(m_cfg.MaxIdeas) + " idees deja ouvertes (R2)");
           }
         else
           {
            ko++;
            why = m_trade.ResultRetcodeDescription();
           }
        }
      if(ko > 0)
         Say(sym + " : idee de trop (R2), fermeture refusee par le courtier (" + why + ") : a fermer a la main.");
      else
         if(ok > 0)
            Say(sym + " : idee fermee aussitot, " + IntegerToString(m_cfg.MaxIdeas) + " idees etaient deja ouvertes (R2).");
     }

   //================================================================//
   //   EVENEMENTS DE COMPTE (remplissage, cloture)                  //
   //================================================================//
   string KeyOfPosition(const long pid)
     {
      return(KeyFromComment(OpenComment(pid)));
     }

   void OnDeal(const ulong deal)
     {
      if(deal == 0 || !HistoryDealSelect(deal))
         return;
      if(HistoryDealGetInteger(deal, DEAL_MAGIC) != m_cfg.Magic)
         return;
      const string sym   = HistoryDealGetString(deal, DEAL_SYMBOL);
      const long   entry = HistoryDealGetInteger(deal, DEAL_ENTRY);
      const double price = HistoryDealGetDouble(deal, DEAL_PRICE);
      const double vol   = HistoryDealGetDouble(deal, DEAL_VOLUME);
      const bool   buy   = (HistoryDealGetInteger(deal, DEAL_TYPE) == DEAL_TYPE_BUY);
      const long   pid   = HistoryDealGetInteger(deal, DEAL_POSITION_ID);
      const string dcm   = HistoryDealGetString(deal, DEAL_COMMENT);
      const int    dg    = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);

      const bool own = Owns(sym);        // 1.2 : le graphique de ce marche journalise et alerte
      if(entry == DEAL_ENTRY_IN)
        {
         const string key = KeyFromComment(dcm);
         if(own)
           {
            JournalLine(sym, "REMPLI", buy ? "achat" : "vente", key, price, 0, 0, 0, vol, 0, TagOf(dcm));
            Say(sym + " : ordre rempli " + (buy ? "achat " : "vente ") + DoubleToString(price, dg));
           }
         IdeaCap();
         return;
        }
      if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_INOUT)
         return;
      const double pr = HistoryDealGetDouble(deal, DEAL_PROFIT) +
                        HistoryDealGetDouble(deal, DEAL_SWAP) +
                        HistoryDealGetDouble(deal, DEAL_COMMISSION);
      const string key = KeyOfPosition(pid);
      double r;
      const string cls = Outcome(deal, r);
      const bool partial = PositionSelectByTicket((ulong)pid);
      if(own)
         JournalLine(sym, partial ? "CLOTURE_PARTIELLE" : "CLOTURE", buy ? "vente" : "achat", key, price, 0, 0, 0, vol, pr,
                     cls + (r != 0.0 ? " " + DoubleToString(r, 2) + " R" : ""));
      if(!partial)
        {
         if(own)
            WriteReview(sym, key, cls, pr, r);
         GlobalVariableDel("LCT_R_" + IntegerToString(pid));
         GlobalVariableDel("LCT_C_" + IntegerToString(pid));
         GlobalVariableDel("LCT_P_" + IntegerToString(pid));
        }
      DayStats(true);
      RefreshTrack(true);
      if(own)
         Say(sym + " : " + (partial ? "cloture partielle, " : "position cloturee, ") + cls + " " + DoubleToString(pr, 2) +
             (r != 0.0 ? " (" + DoubleToString(r, 1) + " R)" : ""));
     }

   //================================================================//
   //   ETAT AFFICHE (tableau, plan)                                 //
   //================================================================//
   string StatusText(CLctZoneEngine &eng, const int e, const bool have, const LctCand &c)
     {
      const string sym = eng.Symbol();
      const int    D   = m_pl.p[e].Dir();
      const int    dg  = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      if(PositionsOn(sym) > 0)
        {
         bool buy, at_be;
         datetime t_open;
         IdeaState(sym, buy, t_open, at_be);
         string s = string("position ") + (buy ? "achat" : "vente") + (at_be ? " a BE" : "");
         if(have)
            s += (c.block != "") ? " | ajout bloque : " + c.block : (c.warn != "" ? " | ajout : " + c.warn : " | ajout " + (m_cfg.Mode == LCT_MODE_AUTO ? "pose" : "signale"));
         return(s);
        }
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         const ulong t = OrderGetTicket(i);
         if(t == 0 || OrderGetInteger(ORDER_MAGIC) != m_cfg.Magic || OrderGetString(ORDER_SYMBOL) != sym)
            continue;
         const long ot = OrderGetInteger(ORDER_TYPE);
         return(string("ordre ") + ((ot == ORDER_TYPE_BUY_LIMIT || ot == ORDER_TYPE_BUY_STOP) ? "achat " : "vente ") +
                DoubleToString(OrderGetDouble(ORDER_PRICE_OPEN), dg) + " (" + KeyShort(KeyFromComment(OrderGetString(ORDER_COMMENT))) + ")");
        }
      if(D == 0)
         return("aucune direction : a choisir (PLAN)");
      if(!have)                                   // 1.3 : l'entonnoir est le reglage (2.5)
         return(m_cfg.Funnel == LCT_FUNNEL_NONE ? "attente d'une zone d'entree M5-H1"
                                                : "attente d'une zone M5-H1 (grande bougie)");
      if(c.block != "")
         return("bloque : " + c.block);
      if(c.warn != "")
         return("signal : " + c.warn);
      if(!Own(e))
         return("entree possible : graphique du marche");   // 1.2 : c'est lui qui la passe
      return(m_cfg.Mode == LCT_MODE_AUTO ? "ordre a poser" : "signal envoye");
     }

   string KeyShort(const string key)
     {
      string f[];
      if(StringSplit(key, '|', f) < 3)
         return((key == "" || key == "MAN") ? "manuel" : key);
      return(f[0] + " " + FDS_PatternShort((int)StringToInteger(f[1])));
     }

   //================================================================//
   //   ALERTES, TELEGRAM, JOURNAL                                   //
   //================================================================//
   // alerte complete : MT5, telephone, Telegram
   void Say(const string msg)
     {
      if(MQLInfoInteger(MQL_TESTER))
        {
         Print("Lancelot - ", msg);
         return;
        }
      if(m_cfg.Alerts)
         Alert("Lancelot - ", msg);
      if(m_cfg.Push)
         SendNotification("Lancelot - " + msg);
      Telegram("Lancelot " + LCT_VERSION_NAME + " - " + msg);
     }

   // information : journal des experts et Telegram, sans fenetre d'alerte
   void Tell(const string msg)
     {
      Print("Lancelot - ", msg);
      if(!MQLInfoInteger(MQL_TESTER))
         Telegram("Lancelot " + LCT_VERSION_NAME + " - " + msg);
     }

   string UrlEncode(const string text)
     {
      uchar b[];
      const int n = StringToCharArray(text, b, 0, WHOLE_ARRAY, CP_UTF8) - 1;
      string out = "";
      for(int i = 0; i < n; i++)
        {
         const uchar c = b[i];
         if((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') ||
            c == '-' || c == '_' || c == '.' || c == '~')
            out += CharToString(c);
         else
            out += StringFormat("%%%02X", c);
        }
      return(out);
     }

   void Telegram(const string msg)
     {
      if(!m_cfg.TgOn || m_tg_dead || MQLInfoInteger(MQL_TESTER))
         return;
      if(m_cfg.TgToken == "" || m_cfg.TgChat == "")
        {
         Print("Lancelot : Telegram active sans jeton ou sans chat_id, desactive.");
         m_tg_dead = true;
         return;
        }
      const int n = ArraySize(m_tg_queue);
      if(n >= 50)
         return;
      ArrayResize(m_tg_queue, n + 1);
      m_tg_queue[n] = msg;
     }

   void TelegramFlush()
     {
      if(ArraySize(m_tg_queue) == 0 || m_tg_dead)
         return;
      const string msg = m_tg_queue[0];
      for(int i = 1; i < ArraySize(m_tg_queue); i++)
         m_tg_queue[i - 1] = m_tg_queue[i];
      ArrayResize(m_tg_queue, ArraySize(m_tg_queue) - 1);
      TelegramSend(msg);
     }

   int TelegramPending() const { return(ArraySize(m_tg_queue)); }

   void TelegramSend(const string msg)
     {
      const string url  = "https://api.telegram.org/bot" + m_cfg.TgToken + "/sendMessage";
      const string body = "chat_id=" + UrlEncode(m_cfg.TgChat) + "&text=" + UrlEncode(msg);
      char data[], result[];
      string rh;
      StringToCharArray(body, data, 0, StringLen(body));
      ResetLastError();
      const int code = WebRequest("POST", url, "Content-Type: application/x-www-form-urlencoded\r\n",
                                  2000, data, result, rh);
      if(code == -1)
        {
         Print("Lancelot : Telegram impossible (erreur ", GetLastError(),
               "). Ajoutez https://api.telegram.org dans Outils > Options > Expert Advisors > WebRequest.");
         m_tg_dead = true;
         return;
        }
      if(code != 200)
        {
         Print("Lancelot : Telegram a repondu ", code, " : ", CharArrayToString(result),
               ". Verifiez le jeton et le chat_id.");
         if(code == 401 || code == 400 || code == 404)
            m_tg_dead = true;
        }
     }

   void TelegramHello(const string symbols)
     {
      Telegram("Lancelot " + LCT_VERSION_NAME + " demarre en mode " + ModeName() + " sur " + symbols + ".");
     }

   void Notify(const int e, const LctCand &c, const string event)
     {
      const string sym = c.sym;
      const int    dg  = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      const string kind = c.market ? " au marche " : " limite ";
      Say(sym + " " + event + " " + (c.buy ? "ACHAT" : "VENTE") + kind + DoubleToString(c.entry, dg) +
          " | stop " + DoubleToString(c.sl, dg) + " | repere " + DoubleToString(c.tp, dg) +
          " | " + (c.rr >= 99.0 ? "route libre" : DoubleToString(c.rr, 1) + " R") +
          " | " + DoubleToString(c.lots, 2) + " lot | zone " + KeyShort(c.key) + (c.warn != "" ? " | " + c.warn : ""));
      // position libre du simulateur : cle "MAN", celle du commentaire de l'ordre (remplissage et
      // cloture s'y rattachent, dernier trade)
      JournalLine(sym, event, c.buy ? "achat" : "vente", c.key == "" ? "MAN" : c.key, c.entry, c.sl, c.tp, MathMin(c.rr, 99.0),
                  c.lots, 0, PlanContext(e) + (c.fun != "" ? " ; " + c.fun : "") + (c.warn != "" ? " ; " + c.warn : ""));
      WritePlan(e, c, event);
     }

   // contexte du plan pour le journal : direction, centre, zone H4
   string PlanContext(const int e)
     {
      if(e < 0 || e >= m_nsym || !m_pl.p[e].made)
         return("pas de plan");
      return("direction " + m_pl.DirName(m_pl.p[e].Dir()) + (m_pl.p[e].man_set ? " (Sola)" : "") + " ; " + m_pl.CentreText(e));
     }

   string CsvSafe(const string t)
     {
      string s = t;
      StringReplace(s, ";", ",");
      return(s);
     }

   //--- plan avant / bilan apres (methode, 20.10) : plan.csv
   int PlanOpen()
     {
      if(!m_cfg.Journal)
         return(INVALID_HANDLE);
      const int h = LctOpenShared(m_prefix + "plan.csv", FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FileFlags());
      if(h == INVALID_HANDLE)
         return(h);
      if(FileSize(h) == 0)
         FileWriteString(h, "heure;symbole;evenement;sens;zone;direction;centre;fondamental;"
                            "entree;stop;repere;ratio;lots;risque;remarque;resultat;classe;R;respecte_le_plan;lecon\r\n");
      FileSeek(h, 0, SEEK_END);
      return(h);
     }

   void WritePlan(const int e, const LctCand &c, const string event)
     {
      const int h = PlanOpen();
      if(h == INVALID_HANDLE)
         return;
      const string sym = c.sym;
      const int    dg  = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      const double risk_money = MoneyAt(sym, c.buy, c.entry, c.sl, c.lots);
      string dir = "", centre = "", fund = "";
      if(e >= 0 && e < m_nsym && m_pl.p[e].made)
        {
         dir    = m_pl.DirName(m_pl.p[e].Dir()) + (m_pl.p[e].man_set ? " (Sola)" : " (Lancelot)");
         centre = m_pl.CentreText(e) + (c.fun != "" ? " ; " + c.fun : "");
         fund   = m_pl.FundText(e);
        }
      FileWriteString(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + ";" + sym + ";PLAN " + event + ";" +
                      (c.buy ? "achat" : "vente") + ";" + (c.key == "" ? "MAN" : c.key) + ";" + CsvSafe(dir) + ";" + CsvSafe(centre) + ";" +
                      CsvSafe(fund) + ";" + DoubleToString(c.entry, dg) + ";" + DoubleToString(c.sl, dg) + ";" +
                      DoubleToString(c.tp, dg) + ";" + DoubleToString(MathMin(c.rr, 99.0), 2) + ";" + DoubleToString(c.lots, 2) + ";" +
                      DoubleToString(risk_money, 2) + ";" + CsvSafe(c.warn) + ";;;;;\r\n");
      FileClose(h);
     }

   void WriteReview(const string sym, const string key, const string cls, const double pr, const double r)
     {
      const int h = PlanOpen();
      if(h == INVALID_HANDLE)
         return;
      FileWriteString(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + ";" + sym + ";BILAN;;" + key +
                      ";;;;;;;;;;;" + DoubleToString(pr, 2) + ";" + cls + ";" +
                      (r != 0.0 ? DoubleToString(r, 2) : "") + ";;\r\n");
      FileClose(h);
     }

   void JournalHeader()
     {
      if(!m_cfg.Journal)
         return;
      const int h = LctOpenShared(m_prefix + "journal.csv", FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FileFlags());
      if(h == INVALID_HANDLE)
         return;
      if(FileSize(h) == 0)
         FileWriteString(h, "heure;symbole;evenement;sens;zone;entree;stop;objectif;ratio;lots;resultat;mode;detail;decision;motif;build\r\n");
      FileClose(h);
     }

   void JournalLine(const string sym, const string event, const string side, const string key,
                    const double entry, const double sl, const double tp, const double rr,
                    const double lots, const double result, const string detail)
     {
      if(!m_cfg.Journal)
         return;
      const int h = LctOpenShared(m_prefix + "journal.csv", FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FileFlags());
      if(h == INVALID_HANDLE)
         return;
      FileSeek(h, 0, SEEK_END);
      const int dg = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      FileWriteString(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + ";" + sym + ";" + event + ";" +
                      side + ";" + key + ";" +
                      (entry > 0 ? DoubleToString(entry, dg) : "") + ";" +
                      (sl > 0 ? DoubleToString(sl, dg) : "") + ";" +
                      (tp > 0 ? DoubleToString(tp, dg) : "") + ";" +
                      (rr > 0 ? DoubleToString(rr, 2) : "") + ";" +
                      (lots > 0 ? DoubleToString(lots, 2) : "") + ";" +
                      (result != 0 ? DoubleToString(result, 2) : "") + ";" +
                      ModeName() + ";" + CsvSafe(detail) + ";;;" + LCT_BUILD + "\r\n");   // decision et motif : a remplir par Sola
      FileClose(h);
     }

   // dernier trade possible (principe 4) : la derniere entree du journal du symbole,
   // lignes du build en cours seulement (1.2), avec son remplissage et sa cloture
   bool LastTrade(const string sym, LctLast &L)
     {
      L.ok = false;
      L.filled = false;
      L.t_fill = 0;
      L.p_fill = 0.0;
      L.closed = false;
      L.result = "";
      L.t_exit = 0;
      L.p_exit = 0.0;
      L.part   = "";
      if(!m_cfg.Journal)
         return(false);
      const int h = FileOpen(m_prefix + "journal.csv", FILE_READ | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE | FileFlags());
      if(h == INVALID_HANDLE)
         return(false);
      while(!FileIsEnding(h))
        {
         string f[];
         if(StringSplit(FileReadString(h), ';', f) < 16 || f[1] != sym || f[15] != LCT_BUILD)
            continue;
         const string ev = f[2];
         if(ev == "ORDRE" || ev == "ORDRE_MARCHE" || ev == "SIGNAL" || ev == "MANUEL_LIMITE" || ev == "MANUEL_MARCHE")
           {
            L.ok     = true;
            L.time   = StringToTime(f[0]);
            L.event  = ev;
            L.buy    = (f[3] == "achat");
            L.key    = f[4];
            L.entry  = StringToDouble(f[5]);
            L.sl     = StringToDouble(f[6]);
            L.tp     = StringToDouble(f[7]);
            L.filled = false;
            L.t_fill = 0;
            L.p_fill = 0.0;
            L.closed = false;
            L.result = "";
            L.t_exit = 0;
            L.p_exit = 0.0;
            L.part   = "";
           }
         else
            if(L.ok && L.key != "" && f[4] == L.key)
              {
               if(ev == "REMPLI" && !L.filled)
                 {
                  L.filled = true;
                  L.t_fill = StringToTime(f[0]);
                  L.p_fill = StringToDouble(f[5]);
                 }
               else
                  if(ev == "CLOTURE")
                    {
                     L.closed = true;
                     L.result = f[12];
                     L.t_exit = StringToTime(f[0]);
                     L.p_exit = StringToDouble(f[5]);
                    }
                  else
                     if(ev == "CLOTURE_PARTIELLE" && L.part == "")
                        L.part = f[12];
              }
        }
      FileClose(h);
      return(L.ok);
     }
  };

#endif // LCT_TRADE_MQH
//+------------------------------------------------------------------+
