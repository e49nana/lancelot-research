//+------------------------------------------------------------------+
//|                                                  LCT_Plan.mqh    |
//|                                                       Lancelot   |
//|                                                                  |
//|  Le plan du jour (specification 1.3, section 2).                 |
//|                                                                  |
//|   Etabli chaque jour a l'heure du plan (serveur), il court       |
//|   jusqu'au plan suivant ; ecrit dans un fichier, relu au         |
//|   redemarrage.                                                   |
//|                                                                  |
//|   1 Direction : trendlines des unites superieures ; la direction |
//|     tenue ne change que sur une cassure de structure. Sola peut  |
//|     la corriger jusqu'au plan suivant.                           |
//|   2 Zones long terme significatives et centre d'interet.         |
//|   3 Zones intermediaires dans le centre.                         |
//|   4 Reperes opposes (zones fortes) et imbalances visees.         |
//|   5 Annonces du jour, fondamental lu au moment du plan.          |
//|                                                                  |
//|  Les zones d'entree (M5 a H1) sont cherchees en continu par      |
//|  LCT_Trade.mqh, dans l'entonnoir du reglage (1.3, section 2.5) ; |
//|  les zones D1 et H4 du plan restent affichees et servent de      |
//|  reperes opposes. Plusieurs graphiques (1.2) : seul celui qui    |
//|  trade le marche ecrit le plan dans ses fichiers.                |
//+------------------------------------------------------------------+
#ifndef LCT_PLAN_MQH
#define LCT_PLAN_MQH

#include <Lancelot\LCT_ZoneEngine.mqh>

#define LCT_LINE_MAXC  16

// fichier partage par plusieurs graphiques (1.2 ; journal, plan.csv, plan_du_jour.csv) :
// un autre graphique peut l'avoir ouvert a l'instant ; quelques essais avant d'abandonner
int LctOpenShared(const string name, const int flags)
  {
   for(int i = 0; i < 10; i++)
     {
      const int h = FileOpen(name, flags);
      if(h != INVALID_HANDLE)
         return(h);
      if(MQLInfoInteger(MQL_TESTER))
         break;
      Sleep(20);
     }
   return(INVALID_HANDLE);
  }

//--- fondamental selon le marche (D7, R5)
#define LCT_FUND_PAIR  0     // paire de devises : le fondamental doit confirmer (EURUSD)
#define LCT_FUND_USD   1     // or, petrole : le dollar ne doit pas contredire
#define LCT_FUND_TECH  2     // BTCUSD, Boom 1000, testeur : technique seul

//--- 1.4 (3.7) : zones qui barrent la route des TargetR a l'entree
enum ENUM_LCT_ROUTE
  {
   LCT_ROUTE_D1   = 0,   // zones D1 seulement (1.4)
   LCT_ROUTE_D1H4 = 1,   // zones D1 et H4 (une zone autour de l'entree ne barre pas non plus)
   LCT_ROUTE_NONE = 2    // aucune zone ne barre la route
  };

//--- role d'une zone du plan
#define PZ_LT          0     // zone D1 significative (3 de chaque cote du prix)
#define PZ_H4          1     // zone H4 significative dans le centre d'interet
#define PZ_OPP         2     // zone H4 opposee, entre le prix et la premiere zone D1 opposee

struct LctPlanZone
  {
   int      role;
   int      slot;
   int      type;
   bool     up;
   double   lo;
   double   hi;
   double   level;
   datetime t_start;
   datetime t_form;
   bool     broken;
   datetime t_broken;
  };

struct LctLine
  {
   bool            ok;
   ENUM_TIMEFRAMES tf;
   bool            support;
   int             n;                      // contacts
   datetime        t[LCT_LINE_MAXC];
   double          p[LCT_LINE_MAXC];
   double          slope;                  // prix par bougie de tf
   datetime        t_last;                 // derniere bougie close de tf
   double          p_last;                 // valeur de la ligne sur cette bougie
   long            len;                    // secondes, du premier contact a t_last
  };

struct LctFvgRef
  {
   int      slot;
   bool     bull;
   double   top;
   double   bot;
   datetime t_start;
  };

//+------------------------------------------------------------------+
//| Plan d'un symbole                                                |
//+------------------------------------------------------------------+
class CLctPlan
  {
public:
   string          sym;
   bool            made;        // plan etabli pour la borne t_plan
   datetime        t_plan;      // borne du plan (jour, heure du plan)
   datetime        t_made;      // heure de calcul
   int             prop;        // proposition de Lancelot : +1, -1, 0
   int             algo;        // direction tenue par l'algorithme
   ENUM_TIMEFRAMES algo_tf;     // unite de la ligne qui la porte (structure lue en H4 si H4, sinon D1)
   bool            man_set;     // correction de Sola, jusqu'au plan suivant
   int             man;
   datetime        algo_since;  // moment ou la direction tenue a ete prise
   int             structure;   // derniere cassure de structure lue : +1, -1, 0
   datetime        struct_t;    // bougie de cette cassure
   string          why;         // explication de la direction
   LctLine         line;        // ligne la plus longue des trois unites
   LctLine         hold;        // ligne qui porte la direction tenue (tracee)
   int             fund_mode;
   int             fund;        // fondamental lu au moment du plan : +1, -1, 0
   double          fund_val;
   bool            fund_ok;     // calendrier disponible
   LctPlanZone     z[];
   int             centre;      // indice du centre d'interet dans z (-1 : aucun)
   LctFvgRef       f[];
   datetime        news_t[];
   string          news_txt[];
   bool            asked;       // demande "aucune direction" deja envoyee
   string          note;        // donnees manquantes, etc.
   int             tries;       // essais de calcul (historique en cours de chargement)
   bool            writer;      // ce graphique trade ce marche : il ecrit le plan (1.2)

                     CLctPlan() : sym(""), made(false), t_plan(0), t_made(0), prop(0), algo(0), algo_tf(PERIOD_D1),
                                  man_set(false), man(0), algo_since(0), structure(0), struct_t(0), why(""),
                                  fund_mode(LCT_FUND_TECH), fund(0), fund_val(0.0), fund_ok(false), centre(-1),
                                  asked(false), note(""), tries(0), writer(true)
     {
      line.ok = false;
      line.n  = 0;
      line.len = 0;
      hold.ok = false;
      hold.n  = 0;
      hold.len = 0;
     }

   // direction appliquee : la correction de Sola, sinon celle de Lancelot
   int Dir() const { return(man_set ? man : algo); }
  };

//+------------------------------------------------------------------+
//| Les plans de tous les symboles                                   |
//+------------------------------------------------------------------+
class CLctPlanner
  {
private:
   int    m_hour;        // heure du plan, serveur
   int    m_pivot;       // parametre des trendlines (valeur retiree)
   int    m_contacts;    // parametre des trendlines (valeur retiree)
   double m_tol;         // parametre des trendlines (valeur retiree)
   bool   m_persist;     // etat ecrit et relu (pas dans le testeur)
   int    m_flags;       // FILE_COMMON ou 0
   string m_prefix;      // "Lancelot\\" ou "Lancelot\\rejeu_<symbole>_"
   bool   m_log;         // plan_du_jour.csv

public:
   CLctPlan p[];

   void Init(const int hour, const int pivot, const int contacts, const double tol,
             const bool persist, const int flags, const string prefix, const bool log_on)
     {
      m_hour     = MathMax(0, MathMin(23, hour));
      m_pivot    = MathMax(1, pivot);
      m_contacts = MathMax(2, contacts);
      m_tol      = MathMax(0.01, tol);
      m_persist  = persist;
      m_flags    = flags;
      m_prefix   = prefix;
      m_log      = log_on;
     }

   int Hour() const { return(m_hour); }

   void Resize(const int n)
     {
      ArrayResize(p, n);
     }

   // borne du plan en cours : le dernier passage a l'heure du plan
   datetime Boundary(const datetime now)
     {
      const datetime day = now - (now % 86400);
      datetime b = day + m_hour * 3600;
      if(now < b)
         b -= 86400;
      return(b);
     }

   datetime NextBoundary(const datetime now) { return(Boundary(now) + 86400); }

   bool Due(const int e)
     {
      if(e < 0 || e >= ArraySize(p))
         return(false);
      return(!p[e].made || p[e].t_plan != Boundary(TimeCurrent()));
     }

   // Trendlines valables d'une unite [corps retire de la version publique]
   bool Lines(const string sym, const ENUM_TIMEFRAMES tf, const int bars, LctLine &sup, LctLine &res)
     {
      // [version publique] corps retire : regle de la methode.
      return(false);
     }

   // Meilleure ligne parmi les pivots [corps retire de la version publique]
   void BestLine(const bool support, const int &pv[], const datetime &t[], const double &c[],
                 const int n, const double tol, const ENUM_TIMEFRAMES tf, LctLine &best)
     {
      // [version publique] corps retire : regle de la methode.
     }

   // Direction proposee par les trendlines [corps retire de la version publique]
   int Propose(const string sym, LctLine &chosen, string &missing)
     {
      // [version publique] corps retire : regle de la methode.
      return(0);
     }

   // Cassure de structure qui change la direction [corps retire de la version publique]
   int Structure(const string sym, const ENUM_TIMEFRAMES tf, const int bars, datetime &t_break)
     {
      // [version publique] corps retire : regle de la methode.
      return(0);
     }

   string TfShort(const ENUM_TIMEFRAMES tf)
     {
      string s = EnumToString(tf);
      StringReplace(s, "PERIOD_", "");
      return(s);
     }

   string DirName(const int d) { return(d > 0 ? "hausse" : (d < 0 ? "baisse" : "aucune")); }

   string LineText(const LctLine &l)
     {
      if(!l.ok)
         return("aucune ligne valable");
      return((l.support ? "support " : "resistance ") + TfShort(l.tf) + ", " + IntegerToString(l.n) +
             " contacts depuis le " + TimeToString(l.t[0], TIME_DATE));
     }

   //================================================================//
   //   ETABLISSEMENT DU PLAN                                        //
   //================================================================//
   // false : historique incomplet, nouvel essai plus tard. msg : annonce du jour
   bool Build(CLctZoneEngine &eng, const int e, const int fund_mode, const int fund,
              const double fund_val, const bool fund_ok, string &msg)
     {
      msg = "";
      if(e < 0 || e >= ArraySize(p))
         return(false);
      const string sym = eng.Symbol();
      p[e].sym = sym;

      LctLine L;
      string  missing;
      const int prop = Propose(sym, L, missing);
      if(missing != "" && p[e].tries < 20)
        {
         p[e].tries++;
         return(false);                         // historique en cours de chargement
        }
      p[e].tries = 0;

      //--- direction tenue : ne change que sur une cassure de structure contre elle,
      //    survenue apres le moment ou elle a ete prise (un evenement, pas un etat)
      const ENUM_TIMEFRAMES stf = (p[e].algo_tf == PERIOD_H4) ? PERIOD_H4 : PERIOD_D1;
      datetime tb = 0;
      const int S = Structure(sym, stf, (stf == PERIOD_H4) ? 600 : 500, tb);
      int D = p[e].algo;
      string why = "";
      if(D == 0)
        {
         D = prop;
         if(prop != 0)
           {
            p[e].algo_tf    = L.tf;
            p[e].algo_since = TimeCurrent();
            p[e].hold       = L;
           }
         why = (prop != 0) ? LineText(L) : "aucune ligne valable";
        }
      else
         if(prop == D)
           {
            p[e].algo_tf = L.tf;
            p[e].hold    = L;
            why = LineText(L);
           }
         else
           {
            // la cassure compte si sa bougie s'est close apres la prise de la direction
            // (tb est l'ouverture de la bougie : une bougie ouverte avant le plan et close apres compte)
            const bool against = ((D > 0 && S < 0) || (D < 0 && S > 0)) && tb + PeriodSeconds(stf) > p[e].algo_since;
            if(against)
              {
               why = "cassure de structure " + TfShort(stf) + " le " + TimeToString(tb, TIME_DATE) + " contre la " +
                     DirName(D) + " ; " + (prop != 0 ? LineText(L) : "aucune ligne valable");
               D = prop;
               p[e].algo_since = TimeCurrent();
               if(prop != 0)
                 {
                  p[e].algo_tf = L.tf;
                  p[e].hold    = L;
                 }
               else
                  p[e].hold.ok = false;
              }
            else
               why = DirName(D) + " tenue : pas de cassure de structure " + TfShort(stf) + " depuis le " +
                     TimeToString(p[e].algo_since, TIME_DATE) + " (ligne la plus longue : " + DirName(prop) + ")";
           }

      p[e].prop      = prop;
      p[e].algo      = D;
      p[e].structure = S;
      p[e].struct_t  = tb;
      p[e].why       = why;
      p[e].line      = L;
      p[e].man_set   = false;               // la correction tient jusqu'au plan suivant
      p[e].man       = 0;
      p[e].asked     = false;
      p[e].fund_mode = fund_mode;
      p[e].fund      = fund;
      p[e].fund_val  = fund_val;
      p[e].fund_ok   = fund_ok;
      p[e].note      = (missing != "") ? "historique indisponible : " + missing : "";
      p[e].t_plan    = Boundary(TimeCurrent());
      p[e].t_made    = TimeCurrent();
      p[e].made      = true;

      Zones(eng, e);
      News(eng, e);
      Save(e);
      Log(e, "PLAN");

      msg = "Plan " + sym + " du " + TimeToString(p[e].t_plan, TIME_DATE | TIME_MINUTES) + " : direction " +
            DirName(p[e].Dir()) + " (" + why + ")" + FundText(e) + " ; " + CentreText(e) + ".";
      return(true);
     }

   // correction de Sola (R3, R4) : tient jusqu'au plan suivant ; les zones sont refaites
   void SetManual(CLctZoneEngine &eng, const int e, const int dir)
     {
      if(e < 0 || e >= ArraySize(p) || !p[e].made)
         return;
      p[e].man_set = true;
      p[e].man     = (dir > 0) ? 1 : (dir < 0 ? -1 : 0);
      Zones(eng, e);
      Save(e);
      Log(e, "CORRECTION");
     }

   void ClearManual(CLctZoneEngine &eng, const int e)
     {
      if(e < 0 || e >= ArraySize(p) || !p[e].made)
         return;
      p[e].man_set = false;
      p[e].man     = 0;
      Zones(eng, e);
      Save(e);
      Log(e, "PROPOSITION");
     }

   //--- zones du plan selon la direction appliquee
   void AddZone(const int e, const int role, CLctZoneEngine &eng, const int k)
     {
      const int n = ArraySize(p[e].z);
      ArrayResize(p[e].z, n + 1);
      p[e].z[n].role     = role;
      p[e].z[n].slot     = eng.g_zones[k].slot;
      p[e].z[n].type     = eng.g_zones[k].type;
      p[e].z[n].up       = eng.g_zones[k].up;
      p[e].z[n].lo       = eng.g_zones[k].lo;
      p[e].z[n].hi       = eng.g_zones[k].hi;
      p[e].z[n].level    = eng.g_zones[k].level;
      p[e].z[n].t_start  = eng.g_zones[k].t_start;
      p[e].z[n].t_form   = eng.g_zones[k].t_form;
      p[e].z[n].broken   = false;
      p[e].z[n].t_broken = 0;
     }

   // Choix des zones long terme et intermediaires du plan [corps retire de la version publique]
   void Zones(CLctZoneEngine &eng, const int e)
     {
      // [version publique] corps retire : regle de la methode.
     }

   //--- annonces du jour du plan (jusqu'au plan suivant)
   void News(CLctZoneEngine &eng, const int e)
     {
      ArrayResize(p[e].news_t, 0);
      ArrayResize(p[e].news_txt, 0);
      const datetime from = p[e].t_plan;
      const datetime to   = p[e].t_plan + 86400;
      for(int k = 0; k < ArraySize(eng.g_news) && ArraySize(p[e].news_t) < 8; k++)
        {
         if(eng.g_news[k].time < from || eng.g_news[k].time >= to)
            continue;
         const int n = ArraySize(p[e].news_t);
         ArrayResize(p[e].news_t, n + 1);
         ArrayResize(p[e].news_txt, n + 1);
         p[e].news_t[n]   = eng.g_news[k].time;
         p[e].news_txt[n] = eng.g_news[k].currency + " " + eng.g_news[k].name;
        }
     }

   //--- E5 entre deux plans : une zone du plan cassee en sort (C5)
   bool Update(CLctZoneEngine &eng, const int e)
     {
      if(e < 0 || e >= ArraySize(p) || !p[e].made)
         return(false);
      bool ch = false;
      for(int i = 0; i < ArraySize(p[e].z); i++)
        {
         if(p[e].z[i].broken)
            continue;
         const int k = eng.FindZone(p[e].z[i].slot, p[e].z[i].type, p[e].z[i].t_start);
         const bool brk = (k >= 0) ? eng.BrokenNow(k)
                          : eng.BrokenPrice(p[e].z[i].slot, p[e].z[i].up, p[e].z[i].lo, p[e].z[i].hi);
         if(brk)
           {
            p[e].z[i].broken   = true;
            p[e].z[i].t_broken = TimeCurrent();
            ch = true;
           }
        }
      if(ch)
        {
         Save(e);
         Log(e, "CASSURE");
        }
      return(ch);
     }

   //================================================================//
   //   LECTURES POUR LA DECISION ET L'AFFICHAGE                     //
   //================================================================//
   bool CentreOk(const int e)
     {
      return(e >= 0 && e < ArraySize(p) && p[e].made && p[e].centre >= 0 && !p[e].z[p[e].centre].broken);
     }

   int H4Count(const int e)
     {
      int n = 0;
      if(!CentreOk(e))
         return(0);
      for(int i = 0; i < ArraySize(p[e].z); i++)
         if(p[e].z[i].role == PZ_H4 && !p[e].z[i].broken)
            n++;
      return(n);
     }

   // zone H4 du plan qui contient [lo, hi] (-1 : aucune)
   int H4Containing(const int e, const double lo, const double hi)
     {
      if(!CentreOk(e))
         return(-1);
      for(int i = 0; i < ArraySize(p[e].z); i++)
         if(p[e].z[i].role == PZ_H4 && !p[e].z[i].broken && lo >= p[e].z[i].lo && hi <= p[e].z[i].hi)
            return(i);
      return(-1);
     }

   // R10 : zone forte pour un trade = zone D1 ou H4 du plan, du sens oppose, non cassee
   bool Strong(const int e, const int i, const bool buy)
     {
      return(!p[e].z[i].broken && p[e].z[i].up != buy);
     }

   // 1.4 (3.7) : bord de la premiere zone qui barre la route a l'entree (0 : aucune). Zone du
   // sens oppose, non cassee, entierement au-dela de l'entree : une zone qui contient l'entree
   // ne barre pas. route : D1 seulement (defaut), D1 et H4 (1.3), ou aucune.
   double EntryWall(const int e, const bool buy, const double from, const int route)
     {
      if(route == LCT_ROUTE_NONE || e < 0 || e >= ArraySize(p) || !p[e].made)
         return(0.0);
      double best = 0.0;
      for(int i = 0; i < ArraySize(p[e].z); i++)
        {
         if(!Strong(e, i, buy))
            continue;
         if(route == LCT_ROUTE_D1 && p[e].z[i].slot != SLOT_D1)
            continue;
         if(buy)
           {
            if(p[e].z[i].lo <= from)
               continue;                       // derriere l'entree ou autour d'elle
            if(best == 0.0 || p[e].z[i].lo < best)
               best = p[e].z[i].lo;
           }
         else
           {
            if(p[e].z[i].hi >= from)
               continue;
            if(best == 0.0 || p[e].z[i].hi > best)
               best = p[e].z[i].hi;
           }
        }
      return(best);
     }

   // une zone du plan barre-t-elle la route a l'entree selon le reglage (simulateur) ?
   bool EntryBlocks(const int e, const int i, const bool buy, const double from, const int route)
     {
      if(route == LCT_ROUTE_NONE || e < 0 || e >= ArraySize(p) || i < 0 || i >= ArraySize(p[e].z))
         return(false);
      if(!Strong(e, i, buy) || (route == LCT_ROUTE_D1 && p[e].z[i].slot != SLOT_D1))
         return(false);
      return(buy ? (p[e].z[i].lo > from) : (p[e].z[i].hi < from));
     }

   // bord de la premiere zone forte sur la route d'un trade, au-dela de `from` (0 : aucune).
   // beyond = false (ratio a l'entree) : une zone qui contient `from` barre la route a 0 R ;
   // beyond = true (sortie d'une position, K5) : seules les zones entierement au-dela comptent
   double FirstWall(const int e, const bool buy, const double from, const bool beyond = false)
     {
      if(e < 0 || e >= ArraySize(p) || !p[e].made)
         return(0.0);
      double best = 0.0;
      for(int i = 0; i < ArraySize(p[e].z); i++)
        {
         if(!Strong(e, i, buy))
            continue;
         if(buy)
           {
            if(beyond ? (p[e].z[i].lo <= from) : (p[e].z[i].hi <= from))
               continue;                       // derriere l'entree
            const double edge = MathMax(p[e].z[i].lo, from);
            if(best == 0.0 || edge < best)
               best = edge;
           }
         else
           {
            if(beyond ? (p[e].z[i].hi >= from) : (p[e].z[i].lo >= from))
               continue;
            const double edge = MathMin(p[e].z[i].hi, from);
            if(best == 0.0 || edge > best)
               best = edge;
           }
        }
      return(best);
     }

   // fondamental illisible au moment du plan (calendrier pas encore charge) : la
   // premiere lecture valable de la journee le complete
   bool RefreshFund(const int e, const int fund, const double val, const bool ok)
     {
      if(e < 0 || e >= ArraySize(p) || !p[e].made || p[e].fund_ok || !ok || p[e].fund_mode == LCT_FUND_TECH)
         return(false);
      p[e].fund     = fund;
      p[e].fund_val = val;
      p[e].fund_ok  = true;
      Save(e);
      Log(e, "FONDAMENTAL");
      return(true);
     }

   string ZoneText(const LctPlanZone &z, const int digits)
     {
      return(TfShort(SlotTf(z.slot)) + " " + FDS_PatternShort(z.type) + " " + DoubleToString(z.lo, digits) + "-" +
             DoubleToString(z.hi, digits));
     }

   ENUM_TIMEFRAMES SlotTf(const int slot)
     {
      switch(slot)
        {
         case SLOT_D1:  return(PERIOD_D1);
         case SLOT_H4:  return(PERIOD_H4);
         case SLOT_H1:  return(PERIOD_H1);
         case SLOT_M30: return(PERIOD_M30);
         case SLOT_M15: return(PERIOD_M15);
         case SLOT_M5:  return(PERIOD_M5);
        }
      return(PERIOD_CURRENT);
     }

   string CentreText(const int e)
     {
      if(e < 0 || e >= ArraySize(p) || !p[e].made)
         return("pas de plan");
      if(p[e].Dir() == 0)
         return("pas de centre d'interet sans direction");
      if(p[e].centre < 0)
         return("aucune zone D1 significative dans le sens");
      const int dg = (int)SymbolInfoInteger(p[e].sym, SYMBOL_DIGITS);
      return("centre " + ZoneText(p[e].z[p[e].centre], dg) + (p[e].z[p[e].centre].broken ? " (cassee)" : "") +
             ", " + IntegerToString(H4Count(e)) + " zone(s) H4");
     }

   string FundModeName(const int m)
     {
      return(m == LCT_FUND_PAIR ? "paire" : (m == LCT_FUND_USD ? "dollar" : "technique seul"));
     }

   // le fondamental permet-il un trade dans le sens `dir` ? (D7, R5)
   bool FundAllows(const int e, const int dir, string &why)
     {
      why = "";
      if(e < 0 || e >= ArraySize(p) || !p[e].made || dir == 0)
         return(false);
      if(p[e].fund_mode == LCT_FUND_TECH)
         return(true);
      if(!p[e].fund_ok)
        {
         why = "fondamental indisponible";
         return(false);
        }
      if(p[e].fund_mode == LCT_FUND_PAIR)
        {
         if(p[e].fund == dir)
            return(true);
         why = (p[e].fund == 0) ? "fondamental muet : ne confirme pas" : "fondamental contraire";
         return(false);
        }
      // or, petrole : un dollar fort contredit un achat, un dollar faible une vente
      // (p.fund = sens suggere pour l'actif, inverse du dollar)
      if(p[e].fund != 0 && p[e].fund != dir)
        {
         why = (dir > 0) ? "dollar fort : contredit l'achat" : "dollar faible : contredit la vente";
         return(false);
        }
      return(true);
     }

   string FundText(const int e)
     {
      if(p[e].fund_mode == LCT_FUND_TECH)
         return(" ; technique seul");
      if(!p[e].fund_ok)
         return(" ; fondamental indisponible");
      if(p[e].Dir() == 0)
         return(" ; fondamental " + DirName(p[e].fund));
      string w = "";
      if(!FundAllows(e, p[e].Dir(), w))
         return(" ; " + w);
      string out = " ; fondamental : ";
      if(p[e].fund_mode == LCT_FUND_PAIR)
         out += "confirme";
      else
         out += (p[e].fund == 0) ? "dollar neutre" : "dollar d'accord";
      return(out);
     }

   //================================================================//
   //   FICHIERS : etat (relu au redemarrage) et plan_du_jour.csv    //
   //================================================================//
   string SafeName(const string sym)
     {
      string s = sym;
      const string bad = "\\/:*?\"<>| ";
      for(int i = 0; i < StringLen(bad); i++)
         StringReplace(s, StringSubstr(bad, i, 1), "_");
      return(s);
     }

   string StateFile(const string sym) { return(m_prefix + "etat_plan_" + SafeName(sym) + ".txt"); }

   void Save(const int e)
     {
      if(!m_persist || e < 0 || e >= ArraySize(p) || !p[e].made || !p[e].writer)
         return;                             // seul le graphique qui trade ce marche ecrit son plan
      const int h = LctOpenShared(StateFile(p[e].sym), FILE_WRITE | FILE_TXT | FILE_ANSI | m_flags);   // un autre graphique peut le lire
      if(h == INVALID_HANDLE)
         return;
      FileWriteString(h, "version=1\r\n");
      FileWriteString(h, "sym=" + p[e].sym + "\r\n");
      FileWriteString(h, "t_plan=" + IntegerToString((long)p[e].t_plan) + "\r\n");
      FileWriteString(h, "t_made=" + IntegerToString((long)p[e].t_made) + "\r\n");
      FileWriteString(h, "prop=" + IntegerToString(p[e].prop) + "\r\n");
      FileWriteString(h, "algo=" + IntegerToString(p[e].algo) + "\r\n");
      FileWriteString(h, "algo_tf=" + IntegerToString((int)p[e].algo_tf) + "\r\n");
      FileWriteString(h, "man_set=" + (p[e].man_set ? "1" : "0") + "\r\n");
      FileWriteString(h, "man=" + IntegerToString(p[e].man) + "\r\n");
      FileWriteString(h, "structure=" + IntegerToString(p[e].structure) + "\r\n");
      FileWriteString(h, "struct_t=" + IntegerToString((long)p[e].struct_t) + "\r\n");
      FileWriteString(h, "algo_since=" + IntegerToString((long)p[e].algo_since) + "\r\n");
      FileWriteString(h, "why=" + p[e].why + "\r\n");
      FileWriteString(h, "fund_mode=" + IntegerToString(p[e].fund_mode) + "\r\n");
      FileWriteString(h, "fund=" + IntegerToString(p[e].fund) + "\r\n");
      FileWriteString(h, "fund_val=" + DoubleToString(p[e].fund_val, 4) + "\r\n");
      FileWriteString(h, "fund_ok=" + (p[e].fund_ok ? "1" : "0") + "\r\n");
      FileWriteString(h, "asked=" + (p[e].asked ? "1" : "0") + "\r\n");
      FileWriteString(h, "note=" + p[e].note + "\r\n");
      FileWriteString(h, "centre=" + IntegerToString(p[e].centre) + "\r\n");
      SaveLine(h, "line", p[e].line);
      SaveLine(h, "hold", p[e].hold);
      for(int i = 0; i < ArraySize(p[e].z); i++)
         FileWriteString(h, "zone=" + IntegerToString(p[e].z[i].role) + ";" + IntegerToString(p[e].z[i].slot) + ";" +
                         IntegerToString(p[e].z[i].type) + ";" + (p[e].z[i].up ? "1" : "0") + ";" +
                         DoubleToString(p[e].z[i].lo, 8) + ";" + DoubleToString(p[e].z[i].hi, 8) + ";" +
                         DoubleToString(p[e].z[i].level, 8) + ";" + IntegerToString((long)p[e].z[i].t_start) + ";" +
                         IntegerToString((long)p[e].z[i].t_form) + ";" + (p[e].z[i].broken ? "1" : "0") + ";" +
                         IntegerToString((long)p[e].z[i].t_broken) + "\r\n");
      for(int i = 0; i < ArraySize(p[e].f); i++)
         FileWriteString(h, "fvg=" + IntegerToString(p[e].f[i].slot) + ";" + (p[e].f[i].bull ? "1" : "0") + ";" +
                         DoubleToString(p[e].f[i].top, 8) + ";" + DoubleToString(p[e].f[i].bot, 8) + ";" +
                         IntegerToString((long)p[e].f[i].t_start) + "\r\n");
      for(int i = 0; i < ArraySize(p[e].news_t); i++)
        {
         string txt = p[e].news_txt[i];
         StringReplace(txt, "\r", " ");
         StringReplace(txt, "\n", " ");
         FileWriteString(h, "news=" + IntegerToString((long)p[e].news_t[i]) + ";" + txt + "\r\n");
        }
      FileClose(h);
     }

   void SaveLine(const int h, const string tag, const LctLine &L)
     {
      if(!L.ok)
         return;
      FileWriteString(h, tag + "=" + IntegerToString((int)L.tf) + ";" + (L.support ? "1" : "0") + ";" +
                      DoubleToString(L.slope, 10) + ";" + IntegerToString((long)L.t_last) + ";" +
                      DoubleToString(L.p_last, 8) + ";" + IntegerToString(L.len) + "\r\n");
      for(int q = 0; q < L.n; q++)
         FileWriteString(h, tag + "_c=" + IntegerToString((long)L.t[q]) + ";" + DoubleToString(L.p[q], 8) + "\r\n");
     }

   // ligne relue : "line=..." puis ses contacts "line_c=..."
   void ReadLine(LctLine &L, const string k, const string v, const string tag)
     {
      string f[];
      if(k == tag && StringSplit(v, ';', f) >= 6)
        {
         L.ok      = true;
         L.tf      = (ENUM_TIMEFRAMES)StringToInteger(f[0]);
         L.support = (f[1] == "1");
         L.slope   = StringToDouble(f[2]);
         L.t_last  = (datetime)StringToInteger(f[3]);
         L.p_last  = StringToDouble(f[4]);
         L.len     = StringToInteger(f[5]);
         L.n       = 0;
        }
      else
         if(k == tag + "_c" && StringSplit(v, ';', f) >= 2 && L.n < LCT_LINE_MAXC)
           {
            L.t[L.n] = (datetime)StringToInteger(f[0]);
            L.p[L.n] = StringToDouble(f[1]);
            L.n++;
           }
     }

   // relit l'etat ecrit ; le plan est repris s'il est de la borne en cours, sinon seule la
   // direction tenue (algo) sert de point de depart au prochain plan
   void Load(const int e, const string sym)
     {
      if(e < 0 || e >= ArraySize(p))
         return;
      p[e].sym = sym;
      if(!m_persist)
         return;
      if(!FileIsExist(StateFile(sym), m_flags & FILE_COMMON))
         return;
      const int h = LctOpenShared(StateFile(sym), FILE_READ | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | m_flags);
      if(h == INVALID_HANDLE)
         return;
      datetime t_plan = 0;
      LctLine  L, H;
      L.ok = false;
      L.n = 0;
      L.len = 0;
      H.ok = false;
      H.n = 0;
      H.len = 0;
      ArrayResize(p[e].z, 0);
      ArrayResize(p[e].f, 0);
      ArrayResize(p[e].news_t, 0);
      ArrayResize(p[e].news_txt, 0);
      int centre = -1;
      while(!FileIsEnding(h))
        {
         const string line = FileReadString(h);
         const int eq = StringFind(line, "=");
         if(eq <= 0)
            continue;
         const string k = StringSubstr(line, 0, eq);
         const string v = StringSubstr(line, eq + 1);
         string f[];
         if(k == "t_plan")      t_plan = (datetime)StringToInteger(v);
         else if(k == "t_made") p[e].t_made = (datetime)StringToInteger(v);
         else if(k == "prop")   p[e].prop = (int)StringToInteger(v);
         else if(k == "algo")   p[e].algo = (int)StringToInteger(v);
         else if(k == "algo_tf") p[e].algo_tf = (ENUM_TIMEFRAMES)StringToInteger(v);
         else if(k == "man_set") p[e].man_set = (v == "1");
         else if(k == "man")    p[e].man = (int)StringToInteger(v);
         else if(k == "structure") p[e].structure = (int)StringToInteger(v);
         else if(k == "struct_t") p[e].struct_t = (datetime)StringToInteger(v);
         else if(k == "algo_since") p[e].algo_since = (datetime)StringToInteger(v);
         else if(k == "why")    p[e].why = v;
         else if(k == "fund_mode") p[e].fund_mode = (int)StringToInteger(v);
         else if(k == "fund")   p[e].fund = (int)StringToInteger(v);
         else if(k == "fund_val") p[e].fund_val = StringToDouble(v);
         else if(k == "fund_ok") p[e].fund_ok = (v == "1");
         else if(k == "asked")  p[e].asked = (v == "1");
         else if(k == "note")   p[e].note = v;
         else if(k == "centre") centre = (int)StringToInteger(v);
         else if(k == "line" || k == "line_c")
            ReadLine(L, k, v, "line");
         else if(k == "hold" || k == "hold_c")
            ReadLine(H, k, v, "hold");
         else if(k == "zone" && StringSplit(v, ';', f) >= 11)
           {
            const int n = ArraySize(p[e].z);
            ArrayResize(p[e].z, n + 1);
            p[e].z[n].role     = (int)StringToInteger(f[0]);
            p[e].z[n].slot     = (int)StringToInteger(f[1]);
            p[e].z[n].type     = (int)StringToInteger(f[2]);
            p[e].z[n].up       = (f[3] == "1");
            p[e].z[n].lo       = StringToDouble(f[4]);
            p[e].z[n].hi       = StringToDouble(f[5]);
            p[e].z[n].level    = StringToDouble(f[6]);
            p[e].z[n].t_start  = (datetime)StringToInteger(f[7]);
            p[e].z[n].t_form   = (datetime)StringToInteger(f[8]);
            p[e].z[n].broken   = (f[9] == "1");
            p[e].z[n].t_broken = (datetime)StringToInteger(f[10]);
           }
         else if(k == "fvg" && StringSplit(v, ';', f) >= 5)
           {
            const int n = ArraySize(p[e].f);
            ArrayResize(p[e].f, n + 1);
            p[e].f[n].slot    = (int)StringToInteger(f[0]);
            p[e].f[n].bull    = (f[1] == "1");
            p[e].f[n].top     = StringToDouble(f[2]);
            p[e].f[n].bot     = StringToDouble(f[3]);
            p[e].f[n].t_start = (datetime)StringToInteger(f[4]);
           }
         else if(k == "news")
           {
            const int sc = StringFind(v, ";");
            if(sc > 0)
              {
               const int n = ArraySize(p[e].news_t);
               ArrayResize(p[e].news_t, n + 1);
               ArrayResize(p[e].news_txt, n + 1);
               p[e].news_t[n]   = (datetime)StringToInteger(StringSubstr(v, 0, sc));
               p[e].news_txt[n] = StringSubstr(v, sc + 1);
              }
           }
        }
      FileClose(h);
      p[e].line = L;
      p[e].hold = H;
      p[e].centre = (centre >= 0 && centre < ArraySize(p[e].z)) ? centre : -1;
      if(t_plan == Boundary(TimeCurrent()))
        {
         p[e].t_plan = t_plan;
         p[e].made   = true;            // meme jour : le plan est repris tel quel
        }
      else
        {
         p[e].made    = false;          // plan d'un jour passe : seule la direction tenue sert
         p[e].man_set = false;
         p[e].man     = 0;
        }
     }

   void Log(const int e, const string event)
     {
      if(!m_log || e < 0 || e >= ArraySize(p) || !p[e].writer)
         return;
      const string name = m_prefix + "plan_du_jour.csv";
      const int h = LctOpenShared(name, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | m_flags);
      if(h == INVALID_HANDLE)
         return;
      if(FileSize(h) == 0)
         FileWriteString(h, "heure;symbole;evenement;plan;direction;source;proposition;ligne;structure;fondamental;centre;zones_h4;opposees;imbalances;annonces;remarque\r\n");
      FileSeek(h, 0, SEEK_END);
      const int dg = (int)SymbolInfoInteger(p[e].sym, SYMBOL_DIGITS);
      string opp = "", h4 = "", imb = "", nws = "";
      for(int i = 0; i < ArraySize(p[e].z); i++)
        {
         if(p[e].z[i].broken)
            continue;
         if(p[e].z[i].role == PZ_H4)
            h4 += (h4 == "" ? "" : " / ") + ZoneText(p[e].z[i], dg);
         if((p[e].z[i].role == PZ_OPP || p[e].z[i].role == PZ_LT) && p[e].Dir() != 0 && p[e].z[i].up != (p[e].Dir() > 0))
            opp += (opp == "" ? "" : " / ") + ZoneText(p[e].z[i], dg);
        }
      for(int i = 0; i < ArraySize(p[e].f); i++)
         imb += (imb == "" ? "" : " / ") + DoubleToString(p[e].f[i].bot, dg) + "-" + DoubleToString(p[e].f[i].top, dg);
      for(int i = 0; i < ArraySize(p[e].news_t); i++)
         nws += (nws == "" ? "" : " / ") + TimeToString(p[e].news_t[i], TIME_MINUTES) + " " + p[e].news_txt[i];
      string centre = (p[e].centre >= 0) ? ZoneText(p[e].z[p[e].centre], dg) + (p[e].z[p[e].centre].broken ? " cassee" : "") : "";
      string why = p[e].why;
      StringReplace(why, ";", ",");
      StringReplace(nws, ";", ",");
      string ftxt = FundText(e);
      StringReplace(ftxt, ";", ",");
      FileWriteString(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + ";" + p[e].sym + ";" + event + ";" +
                      TimeToString(p[e].t_plan, TIME_DATE | TIME_MINUTES) + ";" + DirName(p[e].Dir()) + ";" +
                      (p[e].man_set ? "Sola" : "Lancelot") + ";" + DirName(p[e].algo) + ";" + LineText(p[e].line) + ";" +
                      DirName(p[e].structure) + ";" + ftxt + ";" + centre + ";" + h4 + ";" + opp + ";" + imb + ";" + nws + ";" +
                      why + "\r\n");
      FileClose(h);
     }
  };

#endif // LCT_PLAN_MQH
//+------------------------------------------------------------------+
