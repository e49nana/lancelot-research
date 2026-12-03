//+------------------------------------------------------------------+
//|                                             LCT_ZoneEngine.mqh   |
//|                                                       Lancelot   |
//|                                                                  |
//|  Moteur de zones de l'EA Lancelot (refonte du 23.10.2026).       |
//|                                                                  |
//|  Detection des figures et des zones (corps retires de la version |
//|  publique), scan des unites, grandes bougies H4/D1 (entonnoir),  |
//|  calendrier, inducements, mesure contre le hasard.               |
//|                                                                  |
//|  Une instance par symbole. Aucun ordre, aucun dessin ici. La     |
//|  direction et le plan du jour sont dans LCT_Plan.mqh.            |
//+------------------------------------------------------------------+
#ifndef LCT_ZONE_ENGINE_MQH
#define LCT_ZONE_ENGINE_MQH

//===================================================================//
//   PARTIE 1 - BLOC DETECTION (copie de FDS_PatternScope.mq5 v11)   //
//===================================================================//

// Point du symbole en cours de scan. Remplace _Point dans FDS_ZoneBounds :
// seule ligne du bloc modifiee, pour que le moteur traite d'autres symboles
// que celui du graphique.
double g_fds_point = 0.0;

enum ENUM_FDS_PATTERN
  {
   FDS_PATTERN_NONE = 0,
   FDS_HARAMI_BULL,
   FDS_HARAMI_BEAR,
   FDS_ENGULF_BULL,
   FDS_ENGULF_BEAR,
   FDS_DENGULF_BULL,
   FDS_DENGULF_BEAR,
   FDS_FVG_BULL,
   FDS_FVG_BEAR,
   FDS_IND_HIGH,
   FDS_IND_LOW
  };

//--- R1 : cycle de vie d'une zone de rejet --------------------------
enum ENUM_FDS_ZSTATE
  {
   FDS_Z_VIERGE  = 0,   // formee, jamais touchee
   FDS_Z_TOUCHEE = 1,   // touchee, rejet non confirme
   FDS_Z_VALIDEE = 2,   // rejet confirme : zone de travail
   FDS_Z_CASSEE  = 3    // le prix a atteint le bord oppose (E5, refonte du 23.10)
  };

//--- R3 : bornes du rectangle ---------------------------------------
enum ENUM_FDS_ZMODE
  {
   FDS_ZONE_EXTREME = 0,   // A : du niveau a l'extreme de la figure
   FDS_ZONE_BODY    = 1,   // B : corps de la bougie de reference
   FDS_ZONE_BAND    = 2    // C : bande autour du niveau
  };

enum ENUM_FDS_MITIG
  {
   FDS_MITIG_TOUCH = 0,
   FDS_MITIG_FULL  = 1
  };

enum ENUM_FDS_CONTAIN
  {
   FDS_CONTAIN_RANGE_IN_RANGE = 0,
   FDS_CONTAIN_RANGE_IN_BODY  = 1,
   FDS_CONTAIN_BODY_IN_BODY   = 2
  };

enum ENUM_FDS_IND_STATE
  {
   FDS_IND_VIERGE = 0,
   FDS_IND_CASSEE = 1,
   FDS_IND_RETEST = 2
  };

enum ENUM_FDS_TREND
  {
   FDS_TREND_RANGE = 0,
   FDS_TREND_UP    = 1,
   FDS_TREND_DOWN  = -1
  };

//--- primitives -----------------------------------------------------
bool FDS_IsBull(const double &o[], const double &c[], const int i)
  {
   return(c[i] > o[i]);
  }

bool FDS_IsBear(const double &o[], const double &c[], const int i)
  {
   return(c[i] < o[i]);
  }

double FDS_BodyTop(const double &o[], const double &c[], const int i)
  {
   return(MathMax(o[i], c[i]));
  }

double FDS_BodyBottom(const double &o[], const double &c[], const int i)
  {
   return(MathMin(o[i], c[i]));
  }

double FDS_BodySize(const double &o[], const double &c[], const int i)
  {
   return(MathAbs(c[i] - o[i]));
  }

double FDS_Range(const double &h[], const double &l[], const int i)
  {
   return(h[i] - l[i]);
  }

//+------------------------------------------------------------------+
//| Moyennes locales : n bougies PRECEDANT i, sans lissage.          |
//+------------------------------------------------------------------+
double FDS_MeanBody(const double &o[], const double &c[], const int i, const int n)
  {
   if(i < 1 || n < 1)
      return(0.0);

   const int first = MathMax(0, i - n);
   const int count = i - first;
   if(count < 1)
      return(0.0);

   double sum = 0.0;
   for(int k = first; k < i; k++)
      sum += MathAbs(c[k] - o[k]);

   return(sum / count);
  }

double FDS_MeanRange(const double &h[], const double &l[], const int i, const int n)
  {
   if(i < 1 || n < 1)
      return(0.0);

   const int first = MathMax(0, i - n);
   const int count = i - first;
   if(count < 1)
      return(0.0);

   double sum = 0.0;
   for(int k = first; k < i; k++)
      sum += (h[k] - l[k]);

   return(sum / count);
  }

//+------------------------------------------------------------------+
//| PIVOTS                                                           |
//|  Large a gauche, strict a droite : un plateau plat ne produit    |
//|  qu'un pivot. Confirmable seulement `strength` bougies apres :   |
//|  ce retard est le prix du non-repaint.                           |
//+------------------------------------------------------------------+
bool FDS_IsPivotHigh(const double &h[], const int i, const int strength,
                     const int first, const int limit)
  {
   if(strength < 1 || i - strength < first || i + strength >= limit)
      return(false);

   for(int k = 1; k <= strength; k++)
     {
      if(h[i] < h[i - k])
         return(false);
      if(h[i] <= h[i + k])
         return(false);
     }
   return(true);
  }

bool FDS_IsPivotLow(const double &l[], const int i, const int strength,
                    const int first, const int limit)
  {
   if(strength < 1 || i - strength < first || i + strength >= limit)
      return(false);

   for(int k = 1; k <= strength; k++)
     {
      if(l[i] > l[i - k])
         return(false);
      if(l[i] >= l[i + k])
         return(false);
     }
   return(true);
  }

//+------------------------------------------------------------------+
//| Cassure par CLOTURE au-dela. Une meche ne suffit pas.            |
//+------------------------------------------------------------------+
int FDS_BreakBar(const double &c[], const int from, const int limit,
                 const double level, const bool above)
  {
   for(int j = from; j < limit; j++)
     {
      if(above)
        {
         if(c[j] > level)
            return(j);
        }
      else
        {
         if(c[j] < level)
            return(j);
        }
     }
   return(-1);
  }

//+------------------------------------------------------------------+
int FDS_LevelTouchBar(const double &h[], const double &l[],
                      const int bar, const int limit, const double level)
  {
   for(int j = bar + 1; j < limit; j++)
      if(l[j] <= level && h[j] >= level)
         return(j);

   return(-1);
  }

// Figure contenue dans la bougie precedente [corps retire de la version publique]
bool FDS_Contained(const double &o[], const double &h[], const double &l[], const double &c[],
                   const int i, const ENUM_FDS_CONTAIN mode)
  {
   // [version publique] corps retire : regle de la methode.
   return(false);
  }

// Detection du harami haussier [corps retire de la version publique]
bool FDS_HaramiBull(const double &o[], const double &h[], const double &l[], const double &c[],
                    const int i, const double min_mother_body, const double max_child_ratio,
                    const ENUM_FDS_CONTAIN mode)
  {
   // [version publique] corps retire : regle de la methode.
   return(false);
  }

// Detection du harami baissier [corps retire de la version publique]
bool FDS_HaramiBear(const double &o[], const double &h[], const double &l[], const double &c[],
                    const int i, const double min_mother_body, const double max_child_ratio,
                    const ENUM_FDS_CONTAIN mode)
  {
   // [version publique] corps retire : regle de la methode.
   return(false);
  }

// Detection de l'avalement haussier [corps retire de la version publique]
bool FDS_EngulfBull(const double &o[], const double &c[], const int i,
                    const double min_child_body, const double min_ratio)
  {
   // [version publique] corps retire : regle de la methode.
   return(false);
  }

// Detection de l'avalement baissier [corps retire de la version publique]
bool FDS_EngulfBear(const double &o[], const double &c[], const int i,
                    const double min_child_body, const double min_ratio)
  {
   // [version publique] corps retire : regle de la methode.
   return(false);
  }

// Detection de l'avalement double haussier [corps retire de la version publique]
bool FDS_DoubleEngulfBull(const double &o[], const double &c[], const int i,
                          const double min_block_body, const double min_ratio)
  {
   // [version publique] corps retire : regle de la methode.
   return(false);
  }

// Detection de l'avalement double baissier [corps retire de la version publique]
bool FDS_DoubleEngulfBear(const double &o[], const double &c[], const int i,
                          const double min_block_body, const double min_ratio)
  {
   // [version publique] corps retire : regle de la methode.
   return(false);
  }

//+------------------------------------------------------------------+
//| IMBALANCES                                                       |
//+------------------------------------------------------------------+
bool FDS_FvgBull(const double &o[], const double &h[], const double &l[], const double &c[],
                 const int i, const double min_gap_ratio, const double min_gap_price,
                 const bool require_displacement, double &top, double &bot)
  {
   top = 0.0;
   bot = 0.0;

   if(i < 2 || l[i] <= h[i - 2])
      return(false);

   const double gap = l[i] - h[i - 2];
   if(gap < min_gap_price)
      return(false);

   const double impulse = FDS_Range(h, l, i - 1);
   if(impulse <= 0.0 || gap < impulse * min_gap_ratio)
      return(false);
   if(require_displacement && !FDS_IsBull(o, c, i - 1))
      return(false);

   bot = h[i - 2];
   top = l[i];
   return(true);
  }

//+------------------------------------------------------------------+
bool FDS_FvgBear(const double &o[], const double &h[], const double &l[], const double &c[],
                 const int i, const double min_gap_ratio, const double min_gap_price,
                 const bool require_displacement, double &top, double &bot)
  {
   top = 0.0;
   bot = 0.0;

   if(i < 2 || h[i] >= l[i - 2])
      return(false);

   const double gap = l[i - 2] - h[i];
   if(gap < min_gap_price)
      return(false);

   const double impulse = FDS_Range(h, l, i - 1);
   if(impulse <= 0.0 || gap < impulse * min_gap_ratio)
      return(false);
   if(require_displacement && !FDS_IsBear(o, c, i - 1))
      return(false);

   bot = h[i];
   top = l[i - 2];
   return(true);
  }

//+------------------------------------------------------------------+
int FDS_FvgMitigationBar(const double &h[], const double &l[],
                         const int bar, const int limit,
                         const double top, const double bot, const bool bull,
                         const ENUM_FDS_MITIG mode)
  {
   for(int j = bar + 1; j < limit; j++)
     {
      if(bull)
        {
         if(mode == FDS_MITIG_FULL)
           {
            if(l[j] <= bot)
               return(j);
           }
         else
            if(l[j] <= top)
               return(j);
        }
      else
        {
         if(mode == FDS_MITIG_FULL)
           {
            if(h[j] >= top)
               return(j);
           }
         else
            if(h[j] >= bot)
               return(j);
        }
     }
   return(-1);
  }

// Sens du rejet attendu selon la figure [corps retire de la version publique]
bool FDS_RejectUp(const int type)
  {
   // [version publique] corps retire : regle de la methode.
   return(false);
  }

// Boite et niveau de la zone selon la figure [corps retire de la version publique]
void FDS_ZoneBounds(const double &o[], const double &h[], const double &l[], const double &c[],
                    const int i, const int span, const int type, const double level,
                    const ENUM_FDS_ZMODE mode, const double band_ratio,
                    double &lo, double &hi, double &ref_size)
  {
   // [version publique] corps retire : regle de la methode.
  }

// Etats de la zone : toucher, reaction, cassure [corps retire de la version publique]
void FDS_EvalZone(const double &h[], const double &l[], const double &c[],
                  const int i, const int limit,
                  const double lo, const double hi, const bool up,
                  const double d_react, const int n_react, const bool spend,
                  const bool harami, const int from,
                  int &state, int &reactions, int &touch_bar, int &end_bar, bool &pending,
                  bool &left)
  {
   // [version publique] corps retire : regle de la methode.
  }

//+------------------------------------------------------------------+
string FDS_PatternShort(const int p)
  {
   switch(p)
     {
      case FDS_HARAMI_BULL:
         return("Har H");
      case FDS_HARAMI_BEAR:
         return("Har B");
      case FDS_ENGULF_BULL:
         return("Ava H");
      case FDS_ENGULF_BEAR:
         return("Ava B");
      case FDS_DENGULF_BULL:
         return("Ava2 H");
      case FDS_DENGULF_BEAR:
         return("Ava2 B");
      case FDS_FVG_BULL:
         return("Imb H");
      case FDS_FVG_BEAR:
         return("Imb B");
      case FDS_IND_HIGH:
         return("IDM H");
      case FDS_IND_LOW:
         return("IDM B");
     }
   return("?");
  }

//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| Famille d'affichage. Explicite pour chaque type : un fallback    |
//| ferait passer une imbalance pour un avalement double.            |
//+------------------------------------------------------------------+
int FDS_Family(const int type)
  {
   switch(type)
     {
      case FDS_HARAMI_BULL:
      case FDS_HARAMI_BEAR:
         return(0);
      case FDS_ENGULF_BULL:
      case FDS_ENGULF_BEAR:
         return(1);
      case FDS_DENGULF_BULL:
      case FDS_DENGULF_BEAR:
         return(2);
      case FDS_FVG_BULL:
      case FDS_FVG_BEAR:
         return(3);
      case FDS_IND_HIGH:
      case FDS_IND_LOW:
         return(4);
     }
   return(0);
  }

//===================================================================//
//   PARTIE 2 - DONNEES, CALENDRIER, SCAN                            //
//===================================================================//

// Long terme D1, intermediaire H4 ; entree de M5 a H1 comme ses trades (specification 1.2).
// La direction (W1, D1, H4) est lue par LCT_Plan.mqh, pas ici.
#define TF_SLOTS   6
#define SLOT_D1    0
#define SLOT_H4    1
#define SLOT_H1    2
#define SLOT_M30   3
#define SLOT_M15   4
#define SLOT_M5    5

// unites d'entree (2.6) : M5, M15, M30, H1
bool LCT_IsEntrySlot(const int s)
  {
   return(s == SLOT_H1 || s == SLOT_M30 || s == SLOT_M15 || s == SLOT_M5);
  }
#define FAM_N      3     // harami, avalement, avalement double
#define TF_MAX_TRY 30

struct LctZoneConfig
  {
   int              Depth[TF_SLOTS];  // profondeur du scan par unite (bougies)
   int              NReact;           // mesure : fenetre de la reaction (bougies)
   double           DReact;           // mesure : eloignement (x bougie de reference)
   int              ContextBars;      // moyennes locales (bougies)
   double           AdjacentTol;      // parametre des figures
   double           HaramiChildRatio; // parametre des figures
   double           EngulfRatio;      // parametre des figures
   double           DblRatio;         // parametre des figures
   double           BigMult;          // zones significatives
   int              BigBars;          // zones significatives
   int              RevBars;          // zones significatives
   int              ImpBars;          // impulsion
   int              SwingBars;        // sommets et creux
   int              PivotStrength;    // inducements et marqueurs HH/HL (affichage)
   int              IndMinTouches;
   int              IndTolPoints;
   double           IndTolRatio;
   int              IndMaxGap;
   double           IndTargetMult;
   bool             NewsEnabled;      // faux pour Boom 1000 (pas d'annonce, section 5)
   int              NewsAfter;        // minutes apres la publication (S6)
   ENUM_CALENDAR_EVENT_IMPORTANCE NewsMinImportance;
   bool             MeasureOn;
   int              MeasureCtrl;
   int              MeasureSeed;
  };

struct FdsZone
  {
   int      type;
   int      slot;
   double   level;      // niveau de la figure
   double   lo;         // boite (section 3.3)
   double   hi;
   bool     up;         // zone d'achat (rejet haussier attendu)
   int      state;      // ENUM_FDS_ZSTATE, sur les bougies closes
   int      reactions;
   bool     pending;    // dernier toucher non encore resolvable (mesure)
   bool     news;       // toucher pendant une fenetre d'annonce (mesure)
   bool     big;        // S1 : grande bougie dans la figure
   bool     rev;        // S1 : point de retournement
   bool     imp;        // S1, G4 : impulsion dans les ImpBars bougies
   bool     sig;        // significative : big ou rev ou imp
   bool     left;       // le prix a quitte la boite apres la figure (bougies closes)
   datetime t_start;    // premiere bougie de la figure
   datetime t_form;     // derniere bougie de la figure
   datetime t_imp;      // bougie qui confirme l'impulsion (0 = aucune)
   datetime t_end;      // cassure (0 = non cassee)
   datetime t_touch;    // premier toucher (0 = vierge)
   double   ref;        // taille de la bougie de reference (mesure)
  };

// entonnoir (2.5, 1.3) : corps d'une grande bougie H4 ou D1, jamais casse depuis sa cloture
struct LctBig
  {
   int      slot;
   bool     up;         // bougie haussiere (zone d'achat)
   double   lo;         // corps
   double   hi;
   datetime t;          // ouverture de la bougie
   double   ratio;      // corps / moyenne des corps precedents
  };

struct FdsFvg
  {
   int      slot;
   double   top;
   double   bot;
   bool     bull;
   bool     spent;
   datetime t_start;
   datetime t_end;      // mitigation (0 = fraiche)
  };

struct FdsInd
  {
   int      slot;
   double   price;
   int      touches;
   bool     is_high;
   int      state;
   bool     paired;
   double   target;
   int      target_slot;
   datetime t_start;
   datetime t_break;
   datetime t_end;      // retest (0 = pas de retest)
  };

// marqueur de structure (HH / HL / LH / LL) sur D1 et H4
struct LctMark
  {
   int      slot;
   datetime time;
   double   price;
   bool     is_high;
   string   label;
  };

struct FdsNews
  {
   datetime time;
   string   currency;
   string   name;
  };

//+------------------------------------------------------------------+
//| Cache du calendrier, partage par tous les moteurs : une lecture   |
//| MT5 par devise et par quart d'heure, les evenements resolus une   |
//| seule fois (CalendarEventById est lent).                          |
//+------------------------------------------------------------------+
struct LctCalItem
  {
   datetime time;
   int      importance;
   string   name;
  };

class CLctCalCache
  {
private:
   string     m_cur[];
   datetime   m_loaded[];
   datetime   m_from[];
   LctCalItem m_items[];
   int        m_start[];
   int        m_count[];
   ulong      m_ev_id[];
   int        m_ev_imp[];
   string     m_ev_name[];

   bool Event(const ulong id, int &imp, string &name)
     {
      for(int i = 0; i < ArraySize(m_ev_id); i++)
         if(m_ev_id[i] == id)
           { imp = m_ev_imp[i]; name = m_ev_name[i]; return(true); }
      MqlCalendarEvent ev;
      if(!CalendarEventById(id, ev))
         return(false);
      const int n = ArraySize(m_ev_id);
      ArrayResize(m_ev_id, n + 1); ArrayResize(m_ev_imp, n + 1); ArrayResize(m_ev_name, n + 1);
      m_ev_id[n] = id; m_ev_imp[n] = (int)ev.importance; m_ev_name[n] = ev.name;
      imp = m_ev_imp[n]; name = m_ev_name[n];
      return(true);
     }

   int Block(const string cur)
     {
      for(int i = 0; i < ArraySize(m_cur); i++)
         if(m_cur[i] == cur)
            return(i);
      return(-1);
     }

   bool Load(const int b, const datetime from, const datetime to)
     {
      MqlCalendarValue vals[];
      ResetLastError();
      CalendarValueHistory(vals, from, to, NULL, m_cur[b]);
      const int nv = ArraySize(vals);          // le nombre se lit dans le tableau
      if(nv <= 0)
         return(false);
      LctCalItem fresh[];
      for(int v = 0; v < nv; v++)
        {
         int imp; string name;
         if(!Event(vals[v].event_id, imp, name))
            continue;
         const int n = ArraySize(fresh);
         ArrayResize(fresh, n + 1, 256);
         fresh[n].time = vals[v].time; fresh[n].importance = imp; fresh[n].name = name;
        }
      LctCalItem rest[];
      int starts[]; ArrayResize(starts, ArraySize(m_cur));
      for(int i = 0; i < ArraySize(m_cur); i++)
        {
         starts[i] = ArraySize(rest);
         if(i == b)
            continue;
         const int base = ArraySize(rest);
         ArrayResize(rest, base + m_count[i]);
         for(int k = 0; k < m_count[i]; k++)
            rest[base + k] = m_items[m_start[i] + k];
        }
      const int base = ArraySize(rest);
      ArrayResize(rest, base + ArraySize(fresh));
      for(int k = 0; k < ArraySize(fresh); k++)
         rest[base + k] = fresh[k];
      for(int i = 0; i < ArraySize(m_cur); i++)
         if(i != b)
            m_start[i] = starts[i];
      m_start[b]  = base;
      m_count[b]  = ArraySize(fresh);
      m_loaded[b] = TimeCurrent();
      m_from[b]   = from;
      ArrayResize(m_items, ArraySize(rest));
      for(int k = 0; k < ArraySize(rest); k++)
         m_items[k] = rest[k];
      return(true);
     }

public:
   bool Get(const string cur, const datetime from, const datetime to, const int min_imp,
            FdsNews &out[])
     {
      int b = Block(cur);
      if(b < 0)
        {
         b = ArraySize(m_cur);
         ArrayResize(m_cur, b + 1); ArrayResize(m_loaded, b + 1); ArrayResize(m_from, b + 1);
         ArrayResize(m_start, b + 1); ArrayResize(m_count, b + 1);
         m_cur[b] = cur; m_loaded[b] = 0; m_from[b] = 0; m_start[b] = ArraySize(m_items); m_count[b] = 0;
        }
      const bool stale = (TimeCurrent() - m_loaded[b] >= 900) || (from < m_from[b]);
      if(stale && !Load(b, MathMin(from, m_from[b] == 0 ? from : m_from[b]), to))
         if(m_count[b] == 0)
            return(false);
      for(int k = 0; k < m_count[b]; k++)
        {
         const LctCalItem it = m_items[m_start[b] + k];
         if(it.time < from || it.time > to || it.importance < min_imp)
            continue;
         const int n = ArraySize(out);
         ArrayResize(out, n + 1, 256);
         out[n].time = it.time; out[n].currency = cur; out[n].name = it.name;
        }
      return(true);
     }
  };

CLctCalCache g_cal_cache;   // un seul cache pour tous les symboles

//+------------------------------------------------------------------+
//| Moteur de zones d'un symbole.                                    |
//|                                                                  |
//|  Chaque unite (D1, H4, H1, M30, M15, M5) n'est rescannee qu'a sa |
//|  nouvelle bougie : une bougie M5 ne refait pas le scan D1. Les    |
//|  zones sont                                                      |
//|  evaluees sur les bougies closes ; la bougie en formation est     |
//|  lue par BrokenNow / TouchedThisBar (cassure au toucher, E5).    |
//+------------------------------------------------------------------+
class CLctZoneEngine
  {
private:
   LctZoneConfig   m_cfg;
   string          m_symbol;
   double          m_point;
   datetime        m_bar_seen[TF_SLOTS];
   bool            m_dirty[TF_SLOTS];      // nouvelle bougie : unite a rescanner

   int             g_news_n;
   bool            g_cal_ok;
   string          g_cal_note;
   datetime        g_cal_loaded;
   string          g_cal_cur;

   //--- pivots de l'unite en cours de scan (inducements, marqueurs)
   int             g_ph_bar[];
   double          g_ph_px[];
   int             g_pl_bar[];
   double          g_pl_px[];
   int             g_nph;
   int             g_npl;
   //--- dernier sommet / creux de cloture confirme a chaque bougie (impulsion)
   int             m_sh_last[];
   int             m_sl_last[];

   bool            g_tf_ready[TF_SLOTS];
   int             g_tf_try[TF_SLOTS];
   bool            g_tf_na[TF_SLOTS];
   datetime        g_tf_na_at[TF_SLOTS];
   datetime        g_tf_last_try;

   double          g_chart_range;
   bool            g_data_ready;

public:
   FdsZone         g_zones[];
   LctBig          g_big[];      // entonnoir : grandes bougies H4/D1 jamais cassees
   FdsFvg          g_fvg[];
   FdsInd          g_ind[];
   FdsNews         g_news[];
   LctMark         g_marks[];

   //--- mesure : [unite][famille] reussites (reaction) et echecs (cassure)
   int             m_rs[TF_SLOTS][FAM_N];
   int             m_rf[TF_SLOTS][FAM_N];
   int             m_cs[TF_SLOTS][FAM_N];
   int             m_cf[TF_SLOTS][FAM_N];

   ENUM_TIMEFRAMES g_tf[TF_SLOTS];
   bool            g_tf_used[TF_SLOTS];
   int             g_tf_found[TF_SLOTS];
   int             g_tf_bars[TF_SLOTS];

   CLctZoneEngine() : m_symbol(""), m_point(0.0), g_news_n(0), g_cal_ok(false), g_cal_note("cal ?"),
                      g_cal_loaded(0), g_cal_cur(""), g_nph(0), g_npl(0),
                      g_tf_last_try(0), g_chart_range(0.0), g_data_ready(true)
     {
      for(int s = 0; s < TF_SLOTS; s++)
        {
         g_tf[s] = PERIOD_CURRENT; g_tf_used[s] = false; g_tf_ready[s] = false;
         g_tf_found[s] = 0; g_tf_bars[s] = 0; g_tf_try[s] = 0; g_tf_na[s] = false; g_tf_na_at[s] = 0;
         m_bar_seen[s] = 0; m_dirty[s] = true;
        }
      for(int s = 0; s < TF_SLOTS; s++)
         ResetStats(s);
     }

   void Init(const string symbol, const LctZoneConfig &cfg)
     {
      m_symbol = symbol;
      m_point  = SymbolInfoDouble(symbol, SYMBOL_POINT);
      m_cfg    = cfg;
      g_tf[SLOT_D1]  = PERIOD_D1;
      g_tf[SLOT_H4]  = PERIOD_H4;
      g_tf[SLOT_H1]  = PERIOD_H1;
      g_tf[SLOT_M30] = PERIOD_M30;
      g_tf[SLOT_M15] = PERIOD_M15;
      g_tf[SLOT_M5]  = PERIOD_M5;
      for(int s = 0; s < TF_SLOTS; s++)
        {
         g_tf_used[s] = true;
         m_dirty[s]   = true;
        }
      LoadCalendar();
     }

   string   Symbol()     const { return m_symbol; }
   bool     DataReady()  const { return g_data_ready; }
   bool     CalOk()      const { return g_cal_ok; }
   string   CalNote()    const { return g_cal_note; }
   datetime CalLoaded()  const { return g_cal_loaded; }
   bool     TfReady(const int s) const { return g_tf_ready[s]; }
   bool     TfNa(const int s)    const { return g_tf_na[s]; }
   bool     NewsOn()     const { return m_cfg.NewsEnabled; }

   // une nouvelle bougie sur l'une des unites ? (l'unite est marquee a rescanner)
   bool NewBar()
     {
      bool any = false;
      for(int s = 0; s < TF_SLOTS; s++)
        {
         if(!g_tf_used[s])
            continue;
         const datetime t = iTime(m_symbol, g_tf[s], 0);
         if(t != 0 && t != m_bar_seen[s])
           {
            m_bar_seen[s] = t;
            m_dirty[s] = true;
            any = true;
           }
        }
      return(any);
     }

   void ResetStats(const int s)
     {
      for(int f = 0; f < FAM_N; f++)
        { m_rs[s][f] = 0; m_rf[s][f] = 0; m_cs[s][f] = 0; m_cf[s][f] = 0; }
     }

   // slot < 0 : toutes les unites ; fam < 0 : toutes les familles
   void Stat(const int slot, const int fam, int &rs, int &rf, int &cs, int &cf)
     {
      rs = 0; rf = 0; cs = 0; cf = 0;
      for(int s = 0; s < TF_SLOTS; s++)
        {
         if(slot >= 0 && s != slot)
            continue;
         for(int f = 0; f < FAM_N; f++)
           {
            if(fam >= 0 && f != fam)
               continue;
            rs += m_rs[s][f]; rf += m_rf[s][f];
            cs += m_cs[s][f]; cf += m_cf[s][f];
           }
        }
     }

   string TfName(const ENUM_TIMEFRAMES tf)
     {
      string s = EnumToString(tf);
      StringReplace(s, "PERIOD_", "");
      return(s);
     }

   string SlotName(const int s) { return((s >= 0 && s < TF_SLOTS) ? TfName(g_tf[s]) : "?"); }

   string DM(const datetime t)
     {
      MqlDateTime d;
      TimeToStruct(t, d);
      return(StringFormat("%02d.%02d", d.day, d.mon));
     }

   // cle stable d'une zone : "M30|3|1729584000" (commentaire des ordres)
   string ZoneKey(const int k)
     {
      return(TfName(g_tf[g_zones[k].slot]) + "|" + IntegerToString(g_zones[k].type) + "|" +
             IntegerToString((long)g_zones[k].t_start));
     }

   int FindZone(const int slot, const int type, const datetime t_start)
     {
      for(int k = 0; k < ArraySize(g_zones); k++)
         if(g_zones[k].slot == slot && g_zones[k].type == type && g_zones[k].t_start == t_start)
            return(k);
      return(-1);
     }

   // 1.4 : la cle est lue une fois, puis la zone cherchee sur des entiers (FindKey etait
   //    appele a chaque passage pour chaque ordre, et refaisait la cle de chaque zone)
   int FindKey(const string key)
     {
      string f[];
      if(StringSplit(key, '|', f) != 3)
         return(-1);
      int slot = -1;
      for(int s = 0; s < TF_SLOTS && slot < 0; s++)
         if(TfName(g_tf[s]) == f[0])
            slot = s;
      if(slot < 0)
         return(-1);
      return(FindZone(slot, (int)StringToInteger(f[1]), (datetime)StringToInteger(f[2])));
     }

   int SlotOf(const ENUM_TIMEFRAMES tf)
     {
      for(int s = 0; s < TF_SLOTS; s++)
         if(g_tf[s] == tf)
            return(s);
      return(-1);
     }

   //================================================================//
   //   ETAT EN TEMPS REEL : la bougie en formation de l'unite        //
   //================================================================//
   bool CurBar(const int slot, double &hh, double &ll)
     {
      hh = iHigh(m_symbol, g_tf[slot], 0);
      ll = iLow(m_symbol, g_tf[slot], 0);
      return(hh > 0.0 && ll > 0.0);
     }

   // E5 : cassee si le prix a atteint le bord oppose, bougies closes ou bougie en cours
   bool BrokenPrice(const int slot, const bool up, const double lo, const double hi)
     {
      double hh, ll;
      if(!CurBar(slot, hh, ll))
         return(false);
      return(up ? (ll <= lo) : (hh >= hi));
     }

   bool IsHarami(const int k) const
     {
      return(g_zones[k].type == FDS_HARAMI_BULL || g_zones[k].type == FDS_HARAMI_BEAR);
     }

   bool BrokenNow(const int k)
     {
      if(g_zones[k].state == FDS_Z_CASSEE)
         return(true);
      if(IsHarami(k) && !g_zones[k].left)
         return(false);                 // harami avant le depart : cassure a la cloture seulement
      return(BrokenPrice(g_zones[k].slot, g_zones[k].up, g_zones[k].lo, g_zones[k].hi));
     }

   // la bougie en formation a-t-elle touche la boite, une fois la zone formee ?
   bool TouchedThisBar(const int k)
     {
      if(!g_zones[k].imp && !g_zones[k].left)
         return(false);                 // zone pas encore formee
      double hh, ll;
      if(!CurBar(g_zones[k].slot, hh, ll))
         return(false);
      return(ll <= g_zones[k].hi && hh >= g_zones[k].lo);
     }

   // zone encore valable (E4 : jusqu'a sa cassure, meme touchee)
   bool ZoneOpen(const int k) { return(g_zones[k].state != FDS_Z_CASSEE); }

   //================================================================//
   //   CALENDRIER (n. 17, S6)                                        //
   //================================================================//
   string NewsCurrencies()
     {
      const string b = SymbolInfoString(m_symbol, SYMBOL_CURRENCY_BASE);
      const string q = SymbolInfoString(m_symbol, SYMBOL_CURRENCY_PROFIT);
      if(StringLen(b) < 1)
         return(q);
      if(StringLen(q) < 1 || b == q)
         return(b);
      return(b + "," + q);
     }

   datetime NewsFrom()
     {
      long back = 0;
      for(int s = 0; s < TF_SLOTS; s++)
         if(g_tf_used[s])
            back = MathMax(back, (long)PeriodSeconds(g_tf[s]) * m_cfg.Depth[s]);
      if(back > 63072000)         // 2 ans
         back = 63072000;
      return((datetime)(TimeCurrent() - back));
     }

   void LoadCalendar()
     {
      g_cal_loaded = TimeCurrent();
      g_news_n = 0;
      ArrayResize(g_news, 0, 256);
      if(!m_cfg.NewsEnabled)
        {
         g_cal_ok = false;
         g_cal_note = "sans annonces";
         return;
        }
      if(MQLInfoInteger(MQL_TESTER))
        {
         g_cal_ok = false;
         g_cal_note = "cal indispo (testeur)";
         return;
        }
      g_cal_cur = NewsCurrencies();
      if(StringLen(g_cal_cur) < 3)
        {
         g_cal_ok = false;
         g_cal_note = "cal : devise inconnue";
         return;
        }
      string cur[];
      const int nc = StringSplit(g_cal_cur, ',', cur);
      const datetime from = NewsFrom();
      const datetime to   = (datetime)(TimeCurrent() + 7 * 86400);
      bool any = false;
      for(int c = 0; c < nc; c++)
        {
         string code = cur[c];
         StringTrimLeft(code);
         StringTrimRight(code);
         if(StringLen(code) < 3)
            continue;
         if(g_cal_cache.Get(code, from, to, (int)m_cfg.NewsMinImportance, g_news))
            any = true;
        }
      g_news_n = ArraySize(g_news);
      if(!any && g_news_n == 0)
        {
         g_cal_ok = false;
         g_cal_note = "cal indispo";
         return;
        }
      for(int a = 1; a < g_news_n; a++)
        {
         FdsNews tmp = g_news[a];
         int b = a - 1;
         while(b >= 0 && g_news[b].time > tmp.time)
           {
            g_news[b + 1] = g_news[b];
            b--;
           }
         g_news[b + 1] = tmp;
        }
      g_cal_ok   = true;
      g_cal_note = "cal " + IntegerToString(g_news_n);
     }

   // S6 : de la publication a NewsAfter minutes apres
   bool InNewsWindow(const datetime t)
     {
      if(!g_cal_ok || g_news_n < 1)
         return(false);
      const int after = m_cfg.NewsAfter * 60;
      for(int k = 0; k < g_news_n; k++)
        {
         if(t < g_news[k].time)
            return(false);          // liste triee : plus rien au-dela
         if(t <= g_news[k].time + after)
            return(true);
        }
      return(false);
     }

   string NextNewsText()
     {
      if(!g_cal_ok)
         return(g_cal_note);
      const datetime now = TimeCurrent();
      for(int k = 0; k < g_news_n; k++)
        {
         if(g_news[k].time <= now)
            continue;
         const long d = (long)(g_news[k].time - now);
         const int  h = (int)(d / 3600);
         const int  m = (int)((d % 3600) / 60);
         string nm = g_news[k].name;
         if(StringLen(nm) > 26)
            nm = StringSubstr(nm, 0, 25) + ".";
         return(g_news[k].currency + " " + nm + "  " +
                IntegerToString(h) + "h" + (m < 10 ? "0" : "") + IntegerToString(m));
        }
      return("aucune annonce a venir");
     }

   //================================================================//
   //   SCAN                                                         //
   //================================================================//
   // force : toutes les unites ; sinon seulement celles qui ont une
   // nouvelle bougie ou qui n'ont pas encore pu etre lues
   void Rescan(const bool force = false)
     {
      g_fds_point  = m_point;   // FDS_ZoneBounds lit le point du symbole en cours
      ChartRange();
      g_data_ready = true;
      bool any = false;

      for(int s = 0; s < TF_SLOTS; s++)
        {
         if(g_tf_na[s] && TimeCurrent() - g_tf_na_at[s] >= 600)
           {
            g_tf_na[s]  = false;    // unite abandonnee : nouvel essai toutes les 10 min
            g_tf_try[s] = 0;
           }
         if(!g_tf_used[s] || g_tf_na[s])
           {
            g_tf_ready[s] = false;
            continue;
           }
         if(!force && !m_dirty[s] && g_tf_ready[s])
            continue;               // rien de neuf sur cette unite

         DropSlot(s);
         ResetStats(s);
         MathSrand(m_cfg.MeasureSeed + s);   // meme tirage a chaque scan de l'unite
         g_tf_found[s] = 0;
         g_tf_bars[s]  = 0;
         g_tf_ready[s] = ScanTimeframe(s, g_tf[s]);
         any = true;
         if(g_tf_ready[s])
           {
            g_tf_try[s] = 0;
            m_dirty[s]  = false;
            continue;
           }
         if(TimeCurrent() - g_tf_last_try >= 3)
            g_tf_try[s]++;
         if(g_tf_try[s] >= TF_MAX_TRY)
           {
            g_tf_na[s]    = true;
            g_tf_na_at[s] = TimeCurrent();
            PrintFormat("Lancelot : %s %s indisponible apres %d tentatives", m_symbol, TfName(g_tf[s]), TF_MAX_TRY);
           }
         else
            g_data_ready = false;
        }
      if(!g_data_ready)
         g_tf_last_try = TimeCurrent();
      if(any)
         PairInducements();
     }

   // retire les zones, imbalances, inducements et marqueurs d'une unite
   void DropSlot(const int s)
     {
      int w = 0;
      for(int k = 0; k < ArraySize(g_zones); k++)
         if(g_zones[k].slot != s)
           {
            if(w != k)
               g_zones[w] = g_zones[k];
            w++;
           }
      ArrayResize(g_zones, w, 4096);
      w = 0;
      for(int k = 0; k < ArraySize(g_fvg); k++)
         if(g_fvg[k].slot != s)
           {
            if(w != k)
               g_fvg[w] = g_fvg[k];
            w++;
           }
      ArrayResize(g_fvg, w, 1024);
      w = 0;
      for(int k = 0; k < ArraySize(g_ind); k++)
         if(g_ind[k].slot != s)
           {
            if(w != k)
               g_ind[w] = g_ind[k];
            w++;
           }
      ArrayResize(g_ind, w, 512);
      w = 0;
      for(int k = 0; k < ArraySize(g_marks); k++)
         if(g_marks[k].slot != s)
           {
            if(w != k)
               g_marks[w] = g_marks[k];
            w++;
           }
      ArrayResize(g_marks, w);
      w = 0;
      for(int k = 0; k < ArraySize(g_big); k++)
         if(g_big[k].slot != s)
           {
            if(w != k)
               g_big[w] = g_big[k];
            w++;
           }
      ArrayResize(g_big, w, 256);
     }

   //--- range moyen des 100 dernieres bougies de l'unite du graphique (inducements)
   void ChartRange()
     {
      double h[], l[];
      const int n = CopyHigh(m_symbol, (ENUM_TIMEFRAMES)_Period, 0, 102, h);
      if(n < 3 || CopyLow(m_symbol, (ENUM_TIMEFRAMES)_Period, 0, n, l) != n)
         return;
      ArraySetAsSeries(h, false);
      ArraySetAsSeries(l, false);
      const int limit = n - 1;
      g_chart_range = FDS_MeanRange(h, l, limit, MathMin(100, limit - 1));
     }

   bool ScanTimeframe(const int slot, const ENUM_TIMEFRAMES tf)
     {
      const int floor_bars = m_cfg.ContextBars + 16;
      const int depth      = MathMax(m_cfg.Depth[slot], floor_bars);
      const int want       = depth + m_cfg.ContextBars + 10;

      datetime t[];
      double   o[], h[], l[], c[];
      const int n = CopyTime(m_symbol, tf, 0, want, t);
      if(n <= floor_bars)
         return(false);
      if(CopyOpen(m_symbol,  tf, 0, n, o) != n)
         return(false);
      if(CopyHigh(m_symbol,  tf, 0, n, h) != n)
         return(false);
      if(CopyLow(m_symbol,   tf, 0, n, l) != n)
         return(false);
      if(CopyClose(m_symbol, tf, 0, n, c) != n)
         return(false);
      ArraySetAsSeries(t, false);
      ArraySetAsSeries(o, false);
      ArraySetAsSeries(h, false);
      ArraySetAsSeries(l, false);
      ArraySetAsSeries(c, false);

      const int limit = n - 1;          // la bougie en formation est exclue
      int first = 4;
      if(limit - depth > first)
         first = limit - depth;
      if(first < m_cfg.PivotStrength + 1)
         first = m_cfg.PivotStrength + 1;
      g_tf_bars[slot] = MathMax(0, limit - first);

      CollectPivots(first, limit, h, l, m_cfg.PivotStrength);
      if(slot == SLOT_D1 || slot == SLOT_H4)
         CollectMarks(slot, t);
      SwingIndex(limit, c);
      ScanArrays(slot, first, limit, t, o, h, l, c);
      if(slot == SLOT_D1 || slot == SLOT_H4)
         CollectBig(slot, first, limit, t, o, h, l, c);
      BuildIndLines(slot, true,  first, limit, h, l, c, t);
      BuildIndLines(slot, false, first, limit, h, l, c, t);
      return(true);
     }

   // Grandes bougies H4/D1 de l'entonnoir [corps retire de la version publique]
   void CollectBig(const int slot, const int first, const int limit, const datetime &t[],
                   const double &o[], const double &h[], const double &l[], const double &c[])
     {
      // [version publique] corps retire : regle de la methode.
     }

   // Grande bougie qui contient une zone d'entree [corps retire de la version publique]
   int BigContaining(const double lo, const double hi, const bool up)
     {
      // [version publique] corps retire : regle de la methode.
      return(0);
     }

   // nombre de grandes bougies H4/D1 du sens encore intactes
   int BigCount(const bool up)
     {
      int n = 0;
      for(int k = 0; k < ArraySize(g_big); k++)
         if(g_big[k].up == up && !BrokenPrice(g_big[k].slot, up, g_big[k].lo, g_big[k].hi))
            n++;
      return(n);
     }

   //--- derniers pivots de l'unite, etiquetes par rapport au precedent
   void CollectMarks(const int slot, const datetime &t[])
     {
      const int keep = 8;
      for(int k = MathMax(1, g_nph - keep); k < g_nph; k++)
        {
         const int n = ArraySize(g_marks);
         ArrayResize(g_marks, n + 1);
         g_marks[n].slot = slot; g_marks[n].time = t[g_ph_bar[k]]; g_marks[n].price = g_ph_px[k];
         g_marks[n].is_high = true;
         g_marks[n].label = (g_ph_px[k] > g_ph_px[k - 1]) ? "HH" : "LH";
        }
      for(int k = MathMax(1, g_npl - keep); k < g_npl; k++)
        {
         const int n = ArraySize(g_marks);
         ArrayResize(g_marks, n + 1);
         g_marks[n].slot = slot; g_marks[n].time = t[g_pl_bar[k]]; g_marks[n].price = g_pl_px[k];
         g_marks[n].is_high = false;
         g_marks[n].label = (g_pl_px[k] > g_pl_px[k - 1]) ? "HL" : "LL";
        }
     }

   void CollectPivots(const int first, const int limit,
                      const double &h[], const double &l[], const int strength)
     {
      ArrayResize(g_ph_bar, limit);
      ArrayResize(g_ph_px,  limit);
      ArrayResize(g_pl_bar, limit);
      ArrayResize(g_pl_px,  limit);
      g_nph = 0;
      g_npl = 0;
      for(int i = first; i < limit; i++)
        {
         if(FDS_IsPivotHigh(h, i, strength, first, limit))
           {
            g_ph_bar[g_nph] = i;
            g_ph_px[g_nph]  = h[i];
            g_nph++;
           }
         if(FDS_IsPivotLow(l, i, strength, first, limit))
           {
            g_pl_bar[g_npl] = i;
            g_pl_px[g_npl]  = l[i];
            g_npl++;
           }
        }
     }

   //--- sommets et creux de CLOTURE (SwingBars de chaque cote) : m_sh_last[i] est
   //    le dernier sommet deja confirme a la bougie i (confirme = SwingBars bougies
   //    closes apres lui), -1 sinon. Bougie en formation exclue.
   void SwingIndex(const int limit, const double &c[])
     {
      const int sb = MathMax(1, m_cfg.SwingBars);
      ArrayResize(m_sh_last, limit + 1);
      ArrayResize(m_sl_last, limit + 1);
      int lh = -1, ll = -1;
      for(int i = 0; i <= limit; i++)
        {
         const int p = i - sb;
         if(i < limit && p >= sb)
           {
            bool is_h = true, is_l = true;
            for(int k = 1; k <= sb && (is_h || is_l); k++)
              {
               if(c[p] < c[p - k] || c[p] <= c[p + k])
                  is_h = false;
               if(c[p] > c[p - k] || c[p] >= c[p + k])
                  is_l = false;
              }
            if(is_h)
               lh = p;
            if(is_l)
               ll = p;
           }
         m_sh_last[i] = lh;
         m_sl_last[i] = ll;
        }
     }

   // Balayage des figures sur une unite [corps retire de la version publique]
   void ScanArrays(const int slot, const int first, const int limit,
                   const datetime &time[], const double &open[], const double &high[],
                   const double &low[], const double &close[])
     {
      // [version publique] corps retire : regle de la methode.
     }

   // Bougies qui se touchent [corps retire de la version publique]
   bool Adjacent(const double &open[], const double &close[], const int b, const int a)
     {
      // [version publique] corps retire : regle de la methode.
      return(false);
     }

   // Creation d'une zone a partir d'une figure [corps retire de la version publique]
   void PushZone(const int type, const int slot, const double level,
                 const int i, const int span, const int first, const int limit,
                 const datetime &time[], const double &open[], const double &high[],
                 const double &low[], const double &close[])
     {
      // [version publique] corps retire : regle de la methode.
     }

   // Zone significative : grande bougie, retournement, impulsion [corps retire de la version publique]
   void Significance(const bool up, const int i, const int span, const int limit,
                     const double &o[], const double &h[], const double &l[], const double &c[],
                     bool &big, bool &rev, bool &imp, int &ib)
     {
      // [version publique] corps retire : regle de la methode.
     }

   //+---------------------------------------------------------------+
   //| MESURE : les zones reagissent-elles mieux que le hasard ?     |
   //|  Zone reelle resolue : REUSSITE si elle a reagi, ECHEC si     |
   //|  elle a casse sans reagir. Zones temoins : meme geometrie,    |
   //|  placee sur une bougie tiree au hasard dans la meme serie.    |
   //+---------------------------------------------------------------+
   int Outcome(const int state, const int reactions, const int touch, const bool pending,
               const datetime &time[])
     {
      if(touch < 0 || pending)
         return(0);
      if(InNewsWindow(time[touch]))
         return(0);
      if(reactions > 0)
         return(1);
      if(state == FDS_Z_CASSEE)
         return(-1);
      return(0);
     }

   void Measure(const int slot, const int fam, const int i, const int first, const int limit,
                const double level, const double lo, const double hi, const bool up, const bool harami,
                const double ref_size, const int state, const int reactions,
                const int touch, const bool pending,
                const datetime &time[], const double &high[], const double &low[],
                const double &close[])
     {
      if(fam < 0 || fam >= FAM_N)
         return;
      const int out = Outcome(state, reactions, touch, pending, time);
      if(out > 0)
         m_rs[slot][fam]++;
      if(out < 0)
         m_rf[slot][fam]++;

      const int span = limit - 1 - first;
      const double mr_i = FDS_MeanRange(high, low, i, m_cfg.ContextBars);
      if(span < 2 || mr_i <= 0.0)
         return;
      for(int k = 0; k < m_cfg.MeasureCtrl; k++)
        {
         const int r = first + (int)(((long)MathRand() * 32768 + MathRand()) % span);
         const double mr_r = FDS_MeanRange(high, low, r, m_cfg.ContextBars);
         if(mr_r <= 0.0)
            continue;
         const double sc  = mr_r / mr_i;
         const double lvl = close[r] + (level - close[i]) * sc;
         const double clo = lvl + (lo - level) * sc;
         const double chi = lvl + (hi - level) * sc;
         int  st = 0, rc = 0, tb = -1, eb = -1;
         bool pd = false, lf = false;
         FDS_EvalZone(high, low, close, r, limit, clo, chi, up,
                      ref_size * sc * m_cfg.DReact, m_cfg.NReact, false, harami, -1,
                      st, rc, tb, eb, pd, lf);
         const int co = Outcome(st, rc, tb, pd, time);
         if(co > 0)
            m_cs[slot][fam]++;
         if(co < 0)
            m_cf[slot][fam]++;
        }
     }

   //================================================================//
   //   INDUCEMENTS (affichage, E7)                                  //
   //================================================================//
   void BuildIndLines(const int slot, const bool is_high,
                      const int first, const int limit,
                      const double &high[], const double &low[], const double &close[],
                      const datetime &time[])
     {
      const int np = is_high ? g_nph : g_npl;
      if(np < m_cfg.IndMinTouches || np < 2)
         return;
      const double mr  = FDS_MeanRange(high, low, limit, MathMin(100, limit - 1));
      double       tol = (m_cfg.IndTolPoints > 0) ? (m_cfg.IndTolPoints * m_point) : (mr * m_cfg.IndTolRatio);
      if(tol <= 0.0)
         tol = m_point;
      int g = 0;
      while(g < np)
        {
         int    last  = g;
         double level = is_high ? g_ph_px[g] : g_pl_px[g];
         int    count = 1;
         for(int k = g + 1; k < np; k++)
           {
            const int    kb = is_high ? g_ph_bar[k] : g_pl_bar[k];
            const int    lb = is_high ? g_ph_bar[last] : g_pl_bar[last];
            const double kp = is_high ? g_ph_px[k]  : g_pl_px[k];
            if((kb - lb) > m_cfg.IndMaxGap)
               break;
            if(MathAbs(kp - level) > tol)
               break;
            level = is_high ? MathMax(level, kp) : MathMin(level, kp);
            last  = k;
            count++;
           }
         if(count >= m_cfg.IndMinTouches)
           {
            const int lb   = is_high ? g_ph_bar[last] : g_pl_bar[last];
            const int gb   = is_high ? g_ph_bar[g]    : g_pl_bar[g];
            const int bbar = FDS_BreakBar(close, lb + 1, limit, level, is_high);
            const int rbar = (bbar >= 0) ? FDS_LevelTouchBar(high, low, bbar, limit, level) : -1;
            const int n = ArraySize(g_ind);
            ArrayResize(g_ind, n + 1, 512);
            g_ind[n].slot        = slot;
            g_ind[n].price       = level;
            g_ind[n].touches     = count;
            g_ind[n].is_high     = is_high;
            g_ind[n].t_start     = time[gb];
            g_ind[n].t_break     = (bbar >= 0) ? time[bbar] : 0;
            g_ind[n].paired      = false;
            g_ind[n].target      = 0.0;
            g_ind[n].target_slot = -1;
            if(rbar >= 0)
              {
               g_ind[n].state = FDS_IND_RETEST;
               g_ind[n].t_end = time[rbar];
              }
            else
              {
               g_ind[n].state = (bbar >= 0) ? FDS_IND_CASSEE : FDS_IND_VIERGE;
               g_ind[n].t_end = 0;
              }
            g_tf_found[slot]++;
           }
         g = (count > 1) ? (last + 1) : (g + 1);
        }
     }

   void PairInducements()
     {
      const int ni = ArraySize(g_ind);
      if(ni < 1)
         return;
      double band = g_chart_range * m_cfg.IndTargetMult;
      if(band <= 0.0)
         band = 100 * m_point;
      const int nz = ArraySize(g_zones);
      for(int k = 0; k < ni; k++)
        {
         g_ind[k].paired      = false;
         g_ind[k].target      = 0.0;
         g_ind[k].target_slot = -1;
         const double line = g_ind[k].price;
         const bool   up   = g_ind[k].is_high;
         const double lo = up ? line : (line - band);
         const double hi = up ? (line + band) : line;
         double best_d = band * 2.0;
         double best_p = 0.0;
         int    best_s = -1;
         for(int j = 0; j < nz; j++)
           {
            if(!ZoneOpen(j))
               continue;
            const double p = up ? g_zones[j].lo : g_zones[j].hi;
            if(p < lo || p > hi)
               continue;
            const double d = MathAbs(p - line);
            if(d <= 0.0 || d >= best_d)
               continue;
            best_d = d;
            best_p = p;
            best_s = g_zones[j].slot;
           }
         if(best_s >= 0)
           {
            g_ind[k].paired      = true;
            g_ind[k].target      = best_p;
            g_ind[k].target_slot = best_s;
           }
        }
     }
  };

#endif // LCT_ZONE_ENGINE_MQH
//+------------------------------------------------------------------+
