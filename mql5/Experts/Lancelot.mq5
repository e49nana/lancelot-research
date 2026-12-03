//+------------------------------------------------------------------+
//|                                          Lancelot.mq5 (Z01)      |
//|                                                 AlgoSphere Quant |
//|                                                                  |
//|  EA de la methode de reference, refonte du 23.10.2026           |
//|  (specification 1.4 du 26.10) : un plan par jour, entree de M5   |
//|  a H1, valeurs tirees de ses trades, une seule decision lue par  |
//|  tous les affichages. Chaque graphique trade le marche qu'il     |
//|  affiche. 1.4 : zone d'entree valable 72 h, route D1, taille par |
//|  le profit reel, reglages optimisables, juge et export (s. 14).  |
//|                                                                  |
//|  Fichiers :                                                      |
//|   Experts/Lancelot.mq5                 inputs, evenements        |
//|   Include/Lancelot/LCT_ZoneEngine.mqh  zones D1, H4, H1 a M5     |
//|   Include/Lancelot/LCT_Plan.mqh        direction, plan du jour   |
//|   Include/Lancelot/LCT_Trade.mqh       decision, ordres, gestion |
//|   Include/Lancelot/LCT_Display.mqh     graphique, panneaux       |
//|   Include/Lancelot/LCT_Simulator.mqh   simulateur de position    |
//|   Include/Lancelot/LCT_Fundamental.mqh fondamental               |
//|   Include/Lancelot/LCT_Theme.mqh       palette, numero du build  |
//+------------------------------------------------------------------+
#property copyright "AlgoSphere Quant"
#property version   "2.00"
#property description "Lancelot Z01, specification 1.4 : plan du jour (direction W1/D1/H4), entree de M5 a H1 sur une zone de moins de 72 h, valeurs tirees des trades de reference, reglages optimisables (section 14). Mode SIGNAL par defaut."

#include <Lancelot\LCT_ZoneEngine.mqh>
#include <Lancelot\LCT_Theme.mqh>
#include <Lancelot\LCT_Plan.mqh>
#include <Lancelot\LCT_Trade.mqh>
#include <Lancelot\LCT_Simulator.mqh>
#include <Lancelot\LCT_Fundamental.mqh>

//--- profondeur du scan par unite [conception] : une zone vaut jusqu'a sa cassure ;
//    1.4 (10.2) : les unites d'entree sont ramenees a l'age maximal (OnInit)
#define LCT_BARS_D1   750      // ~3 ans
#define LCT_BARS_H4   3000     // ~2 ans
#define LCT_BARS_H1   6000     // ~1 an
#define LCT_BARS_M30  6000     // ~6 mois
#define LCT_BARS_M15  6000     // ~3 mois
#define LCT_BARS_M5   6000     // ~3 semaines

input group           "Marches (B1, R13) : nom exact chez le courtier, vide = non suivi"
input string          InpSymEURUSD        = "EURUSD";           // EURUSD
input string          InpSymGold          = "XAUUSD";           // Or
input string          InpSymOil           = "USOIL";            // Petrole (US Oil)
input string          InpSymBTC           = "BTCUSD";           // BTCUSD
input string          InpSymBoom          = "Boom 1000 Index";  // Boom 1000

input group           "Bornes par marche (2.6, 3.3) : valeurs retirees de la version publique"
input string          InpBoundsEURUSD     = ""; // valeur retiree de la version publique
input string          InpBoundsGold       = ""; // valeur retiree de la version publique
input string          InpBoundsOil        = ""; // valeur retiree de la version publique
input string          InpBoundsBTC        = ""; // valeur retiree de la version publique
input string          InpBoundsBoom       = ""; // valeur retiree de la version publique

input group           "Entonnoir (2.5) : le rejeu compare les deux"
input ENUM_LCT_FUNNEL InpFunnel           = LCT_FUNNEL_BIG; // Grande bougie H4/D1 du sens, ou sans entonnoir

input group           "Plan du jour (C2)"
input int             InpPlanHour         = 8;       // Heure du plan, heure du serveur (0 a 23)

input group           "Mode et risque (sections 3 et 5)"
input ENUM_LCT_MODE   InpMode             = LCT_MODE_SIGNAL; // SIGNAL : alertes et journal ; AUTO : ordres
input long            InpMagic            = 7151001; // Numero magique
input double          InpCapital          = 0;       // Capital initial (0 = solde au premier lancement)
input double          InpRiskPct          = 1.0;     // Risque par entree, % du capital initial (R1)
input double          InpIdeaMaxPct       = 2.0;     // Risque maximum par idee, % (R1)
input int             InpMaxIdeas         = 2;       // Idees ouvertes maximum, tous symboles (R2)
input int             InpMaxPending       = 5;       // Ordres en attente maximum, tous symboles (R2)
input double          InpDayStopPct       = 2.0;     // Arret du jour : resultat clos du jour, % du capital initial (R1)
input int             InpMaxLossesDay     = 3;       // Arret du jour : nombre de pertes (n. 16)
input double          InpTargetR          = 3.0;     // Ratio vise sans zone forte sur la route ; dessous : signal seulement (J1, J2)
input bool            InpMarketInZone     = true;    // Prix deja dans la zone : ordre au marche (I1)
input double          InpSpreadMaxPct     = 10.0;    // Spread maximum, % du risque (S5)
input string          InpQuietFrom        = "23:30"; // Aucun nouvel ordre de ... (heure du serveur, S8)
input string          InpQuietTo          = "01:00"; // ... a

input group           "Gestion (section 4)"
input double          InpBeAtR            = 1.0;     // BE a x R (n. 14)
input double          InpPartialAtR       = 3.0;     // Moitie de la position a x R (S4)
input double          InpSecondFrac       = 0.25;    // Seconde entree, a la main : profondeur, x hauteur de zone (S3)
input int             InpMaxAdds          = 2;       // Ajouts maximum par idee, a BE (R12)
input bool            InpFridayClose      = true;    // Fermeture du vendredi des marches fermes le week-end (R11)
input int             InpFridayMinutes    = 60;      // ... minutes avant la fermeture

input group           "Reglages optimisables (1.4, section 14) : par defaut, les valeurs de la specification"
input int             InpZoneMaxAgeH      = 72;      // Zone d'entree : age maximum, heures de marche apres sa figure (2.6 ; 0 = sans limite)
input ENUM_LCT_ROUTE  InpRoute            = LCT_ROUTE_D1;    // Zones qui barrent la route a l'entree (3.7)
input ENUM_LCT_UNITS  InpEntryUnits       = LCT_UNITS_M5_H1; // Unites d'entree (2.6)
input double          InpMarginMult       = 1.0;     // Marge du stop : x la mediane de ses trades (3.3)
input ENUM_LCT_TRAIL  InpTrail            = LCT_TRAIL_ENTRY; // Stop suiveur (4)
input bool            InpExitOpposite     = true;    // Sortie complete a la zone opposee (K5)

input group           "Juge de l'optimisation (section 14)"
input int             InpOptMinTradesYear = 12;      // Trades minimum par an de passe (sinon score tres bas)
input double          InpOptCommLot       = 5.0;     // Commission aller-retour par lot, paires de devises, monnaie du compte (FTMO : 2 x 2,50 $)
input double          InpOptCommPct       = 0.0014;  // Commission aller-retour en % du volume, autres marches (FTMO : 2 x 0,0007 %)

input group           "Direction : parametres des trendlines (valeurs retirees)"
input int             InpLinePivot        = 0; // valeur retiree de la version publique
input int             InpLineContacts     = 0; // valeur retiree de la version publique
input double          InpLineTol          = 0.0; // valeur retiree de la version publique

input group           "Zones : parametres des figures (valeurs retirees)"
input double          InpBigMult          = 0.0; // valeur retiree de la version publique
input int             InpBigBars          = 0; // valeur retiree de la version publique
input int             InpRevBars          = 0; // valeur retiree de la version publique
input int             InpImpBars          = 0; // valeur retiree de la version publique
input double          InpAdjacentTol      = 0.0; // valeur retiree de la version publique
input double          InpHaramiChildRatio = 0.0; // valeur retiree de la version publique
input double          InpEngulfRatio      = 0.0; // valeur retiree de la version publique
input double          InpDblRatio         = 0.0; // valeur retiree de la version publique

input group           "Annonces (n. 17, S6)"
input bool            InpNewsEnabled      = true;    // Calendrier MT5 (sans objet pour Boom 1000)
input ENUM_CALENDAR_EVENT_IMPORTANCE InpNewsMinImportance = CALENDAR_IMPORTANCE_MODERATE; // Importance minimale
input int             InpNewsAfter        = 15;      // Aucun nouvel ordre de la publication a N minutes apres

input group           "Fondamental (D7, R5)"
input int             InpFundLookback     = 30;      // Publications prises en compte (jours)
input int             InpFundWeightHigh   = 2;       // Poids d'une annonce a fort impact
input int             InpFundWeightMod    = 1;       // Poids d'une annonce a impact moyen
input bool            InpFundDecay        = true;    // Les publications anciennes pesent moins
input double          InpFundThreshold    = 0.25;    // Ecart de score (EURUSD) ou score du dollar (or, petrole) pour un sens
input string          InpCBTone           = "";      // Ton par devise, ex. "USD=+1;EUR=0" (+1 restrictif, -1 accommodant)
input double          InpCBToneWeight     = 0.0;     // Poids du ton dans le score (0 = affichage seul)
input ENUM_CALENDAR_EVENT_IMPORTANCE InpWeekImportance = CALENDAR_IMPORTANCE_HIGH; // Panneau : annonces de la semaine
input ENUM_TIMEFRAMES InpCorrTF           = PERIOD_H4; // Correlations : unite
input int             InpCorrBars         = 200;     // Correlations : fenetre longue
input int             InpCorrShort        = 30;      // Correlations : fenetre courte (ruptures)
input double          InpCorrStrong       = 0.70;    // Correlation forte
input double          InpCorrBreak        = 0.50;    // Ecart court / long signalant une rupture
input bool            InpCorrGuard        = true;    // Pas deux positions correlees dans le meme risque (L7)
input string          InpRiskProxies      = "XAUUSD=-1;USDJPY=+1;USDCHF=+1"; // Climat : actif=sens quand le marche est optimiste
input int             InpRiskBars         = 5;       // Climat : variation sur N jours

input group           "Alertes et fichiers (N7)"
input bool            InpAlerts           = true;    // Alertes MT5
input bool            InpPush             = false;   // Notifications sur le telephone (MT5 mobile)
input bool            InpTelegram         = false;   // Telegram
input string          InpTgToken          = "";      // Jeton du bot (BotFather)
input string          InpTgChat           = "";      // chat_id
input bool            InpJournal          = true;    // journal.csv, plan.csv, plan_du_jour.csv
input bool            InpFilesCommon      = true;    // Dossier commun (Terminal\Common\Files\Lancelot)

input group           "Affichage (N1 a N3)"
input bool            InpDraw             = true;    // Tracer sur le graphique
input bool            InpShowTable        = true;    // Tableau des symboles
input bool            InpShowPlan         = true;    // Panneau PLAN
input bool            InpShowTrack        = true;    // Panneau TRACK RECORD
input bool            InpShowZones        = true;    // Panneau ZONES (+ zones_<symbole>.csv)
input int             InpZoneLogDays      = 5;       // ZONES : fenetre en jours
input int             InpZoneLogRows      = 12;      // ZONES : lignes affichees
input bool            InpShowSettings     = true;    // Panneau REGLAGES
input bool            InpShowMeasure      = true;    // Panneau MESURE
input bool            InpShowFund         = true;    // Panneau FONDAMENTAL
input int             InpShowPastTrades   = 1;       // Dernier trade possible (journal) : 1 = oui, 0 = non
input bool            InpShowImbalances   = true;    // Imbalances visees (plan) ; toutes en mode analyse
input bool            InpShowMarks        = true;    // Mode analyse : HH / HL / LH / LL de D1 et H4
input bool            InpShowInd          = true;    // Mode analyse : inducements (E7)
input bool            InpIndPairedOnly    = false;   // Mode analyse : inducements apparies seulement
input bool            InpShowBroken       = false;   // Mode analyse : zones deja touchees aussi
input int             InpPanelX           = 12;      // Tableau : position X
input int             InpPanelY           = 22;      // Tableau : position Y
input bool            InpResetPanels      = false;   // Oublier les positions des panneaux et les reglages de l'ecran
input bool            InpFreeScroll       = true;    // Couper le defilement automatique
input bool            InpApplyTheme       = true;    // Theme Lancelot sur le graphique
input bool            InpThemeDark        = true;    // Sombre (false = clair)
input bool            InpSimulator        = true;    // Simulateur de position
input string          InpSimFont          = "Bahnschrift";          // Simulateur : police
input string          InpSimFontBold      = "Bahnschrift SemiBold"; // Simulateur : police des titres

input group           "Inducements (affichage)"
input int             InpPivotStrength    = 3;       // Force du pivot (bougies de chaque cote)
input int             InpIndMinTouches    = 2;       // Extremes egaux minimum
input int             InpIndTolPoints     = 0;       // Tolerance d'egalite (points, 0 = auto)
input double          InpIndTolRatio      = 0.15;    // Auto : x range moyen de la bougie
input int             InpIndMaxGap        = 60;      // Ecart maximal entre extremes (bougies)
input double          InpIndTargetMult    = 4.0;     // Portee de recherche d'une zone (x range moyen)

input group           "Mesure : les figures contre le hasard"
input bool            InpMeasure          = true;    // Calculer la mesure (coupee dans le testeur sans visuel)
input int             InpMeasureCtrl      = 5;       // Zones temoins par zone reelle
input int             InpMeasureSeed      = 7151;    // Graine du tirage
input int             InpNReact           = 5;       // Reaction : fenetre (bougies)
input double          InpDReact           = 0.50;    // Reaction : eloignement (x bougie de reference)

//--------------------------------------------------------------------
CLctZoneEngine  g_eng[];          // un moteur par symbole
int             g_ce = -1;        // moteur du symbole du graphique (-1 = absent de la liste)
CLctTheme       g_theme;
const string    LCT_PREFIX = "LCT_";
int             g_table_bottom = 0;
CLctTrader      g_trader;
datetime        g_last_proc[];
datetime        g_last_retry[];
string          g_plan_sig = "";
string          g_panel_sig = "";
uint            g_panel_tick = 0;
long            g_minute = 0;
CLctSimulator   g_sim;
CLctFundamental g_fund;
long            g_autoscroll_orig = -1;
uint            g_start_tick = 0;  // demarrage de ce graphique (OrphanCheck)
uint            g_own_tick = 0;    // dernier controle de qui trade quoi (Ownership)
datetime        g_t0 = 0;          // 1.4 : debut de la passe (testeur), pour le juge

//--- affichage : utilise les inputs et les globales ci-dessus
#include <Lancelot\LCT_Display.mqh>

//+------------------------------------------------------------------+
//| Marche d'un symbole : nom donne en input, sinon reconnu au nom   |
//+------------------------------------------------------------------+
int MarketKind(const string sym)
  {
   if(sym == InpSymEURUSD) return(LCT_MK_EURUSD);
   if(sym == InpSymGold)   return(LCT_MK_GOLD);
   if(sym == InpSymOil)    return(LCT_MK_OIL);
   if(sym == InpSymBTC)    return(LCT_MK_BTC);
   if(sym == InpSymBoom)   return(LCT_MK_BOOM);
   string u = sym;
   StringToUpper(u);
   if(StringFind(u, "BOOM") >= 0 || StringFind(u, "CRASH") >= 0)
      return(LCT_MK_BOOM);
   if(StringFind(u, "BTC") >= 0 || StringFind(u, "XBT") >= 0)
      return(LCT_MK_BTC);
   if(StringFind(u, "XAU") >= 0 || StringFind(u, "GOLD") >= 0)
      return(LCT_MK_GOLD);
   if(StringFind(u, "OIL") >= 0 || StringFind(u, "WTI") >= 0 || StringFind(u, "XTI") >= 0 ||
      StringFind(u, "BRENT") >= 0 || StringFind(u, "XBR") >= 0)
      return(LCT_MK_OIL);
   if(StringFind(u, "EURUSD") >= 0)
      return(LCT_MK_EURUSD);
   return(LCT_MK_OTHER);
  }

string MarketBounds(const int kind)
  {
   switch(kind)
     {
      case LCT_MK_EURUSD: return(InpBoundsEURUSD);
      case LCT_MK_GOLD:   return(InpBoundsGold);
      case LCT_MK_OIL:    return(InpBoundsOil);
      case LCT_MK_BTC:    return(InpBoundsBTC);
      case LCT_MK_BOOM:   return(InpBoundsBoom);
     }
   return("");
  }

// "zone min;zone max;stop min;stop max;marge" (prix) ; vide = aucune borne ; faux si illisible
bool ParseBounds(const string s, double &b[])
  {
   ArrayResize(b, 5);
   for(int i = 0; i < 5; i++)
      b[i] = 0.0;
   string t = s;
   StringTrimLeft(t);
   StringTrimRight(t);
   if(t == "")
      return(true);
   StringReplace(t, ",", ".");
   string f[];
   if(StringSplit(t, ';', f) != 5)
      return(false);
   for(int i = 0; i < 5; i++)
     {
      string x = f[i];
      StringTrimLeft(x);
      StringTrimRight(x);
      for(int j = 0; j < StringLen(x); j++)
        {
         const ushort ch = StringGetCharacter(x, j);
         if((ch < '0' || ch > '9') && ch != '.')
            return(false);                  // lettre, signe ou separateur inattendu
        }
      b[i] = StringToDouble(x);
     }
   if((b[1] > 0.0 && b[0] > b[1]) || (b[3] > 0.0 && b[2] > b[3]))
      return(false);
   return(true);
  }

// D7, R5 : EURUSD confirme par le fondamental ; or et petrole par le dollar ;
// BTCUSD, Boom 1000 et testeur : technique seul
int MarketFundMode(const int kind, const string sym)
  {
   if(MQLInfoInteger(MQL_TESTER))
      return(LCT_FUND_TECH);
   switch(kind)
     {
      case LCT_MK_EURUSD: return(LCT_FUND_PAIR);
      case LCT_MK_GOLD:   return(LCT_FUND_USD);
      case LCT_MK_OIL:    return(LCT_FUND_USD);
      case LCT_MK_BTC:    return(LCT_FUND_TECH);
      case LCT_MK_BOOM:   return(LCT_FUND_TECH);
     }
   const string b = SymbolInfoString(sym, SYMBOL_CURRENCY_BASE);
   const string q = SymbolInfoString(sym, SYMBOL_CURRENCY_PROFIT);
   if(StringLen(b) == 3 && StringLen(q) == 3 && b != q && b != "XAU" && b != "XAG" && b != "BTC")
      return(LCT_FUND_PAIR);
   return(LCT_FUND_TECH);
  }

string MarketName(const int kind)
  {
   switch(kind)
     {
      case LCT_MK_EURUSD: return("EURUSD");
      case LCT_MK_GOLD:   return("or");
      case LCT_MK_OIL:    return("petrole");
      case LCT_MK_BTC:    return("BTCUSD");
      case LCT_MK_BOOM:   return("Boom 1000");
     }
   return("autre");
  }

// "23:30" -> 1410 minutes ; -1 si illisible
int ParseHM(const string s)
  {
   string p[];
   if(StringSplit(s, ':', p) != 2)
      return(-1);
   const int h = (int)StringToInteger(p[0]);
   const int m = (int)StringToInteger(p[1]);
   if(h < 0 || h > 24 || m < 0 || m > 59)
      return(-1);
   return((h * 60 + m) % 1440);
  }

string SafeSym(const string sym)
  {
   string s = sym;
   const string bad = "\\/:*?\"<>| ";
   for(int i = 0; i < StringLen(bad); i++)
      StringReplace(s, StringSubstr(bad, i, 1), "_");
   return(s);
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   const bool tester = (bool)MQLInfoInteger(MQL_TESTER);
   g_start_tick = GetTickCount();
   //--- 1.4 : dans le testeur, les variables globales (risque initial, commission, moitie prise
   //    par position) peuvent rester d'une passe a l'autre sur un agent, et les numeros de
   //    position recommencent : on repart de zero (elles sont separees de celles du terminal)
   if(tester)
      GlobalVariablesDeleteAll("LCT_");

   //--- theme : le choix fait au bouton est garde par graphique
   {
      const string tk = "LCT_THEME_" + _Symbol + "_" + IntegerToString(ChartID() % 100000);
      bool dark = InpThemeDark;
      if(GlobalVariableCheck(tk))
         dark = (GlobalVariableGet(tk) > 0.5);
      LctThemeSet(dark);
   }
   if(InpApplyTheme)
      g_theme.Apply(ChartID());

   //--- marches suivis ; dans le testeur, le symbole du graphique seulement (un rejeu par marche)
   string names[];
   if(tester)
     {
      ArrayResize(names, 1);
      names[0] = _Symbol;
     }
   else
     {
      ArrayResize(names, 5);
      names[0] = InpSymEURUSD;
      names[1] = InpSymGold;
      names[2] = InpSymOil;
      names[3] = InpSymBTC;
      names[4] = InpSymBoom;
     }

   LctZoneConfig cfg;
   cfg.Depth[SLOT_D1]     = LCT_BARS_D1;
   cfg.Depth[SLOT_H4]     = LCT_BARS_H4;
   cfg.Depth[SLOT_H1]     = LCT_BARS_H1;
   cfg.Depth[SLOT_M30]    = LCT_BARS_M30;
   cfg.Depth[SLOT_M15]    = LCT_BARS_M15;
   cfg.Depth[SLOT_M5]     = LCT_BARS_M5;
   //--- 1.4 (10.2) : les unites d'entree ne sont scannees que sur l'age maximal, plus
   //    l'impulsion, plus 100 bougies (72 h : M5 984, M15 408, M30 264, H1 192) ; en direct,
   //    au moins la fenetre du panneau ZONES. Une zone plus vieille ne recoit plus d'ordre et
   //    le stop suiveur prend la zone la plus recente : la decision ne change pas.
   if(InpZoneMaxAgeH > 0)
     {
      const int slots[4] = {SLOT_H1, SLOT_M30, SLOT_M15, SLOT_M5};
      const ENUM_TIMEFRAMES tfs[4] = {PERIOD_H1, PERIOD_M30, PERIOD_M15, PERIOD_M5};
      for(int q = 0; q < 4; q++)
        {
         const double sec = (double)PeriodSeconds(tfs[q]);
         int need = (int)MathCeil(InpZoneMaxAgeH * 3600.0 / sec) + MathMax(InpImpBars, 0) + 100;
         if(!tester)
            need = MathMax(need, (int)MathCeil(MathMax(InpZoneLogDays, 1) * 86400.0 / sec) + 100);
         cfg.Depth[slots[q]] = MathMin(cfg.Depth[slots[q]], need);
        }
     }
   cfg.NReact            = InpNReact;
   cfg.DReact            = InpDReact;
   cfg.ContextBars       = 20;
   cfg.AdjacentTol       = InpAdjacentTol;
   cfg.HaramiChildRatio  = InpHaramiChildRatio;
   cfg.EngulfRatio       = InpEngulfRatio;
   cfg.DblRatio          = InpDblRatio;
   cfg.BigMult           = InpBigMult;
   cfg.BigBars           = InpBigBars;
   cfg.RevBars           = InpRevBars;
   cfg.ImpBars           = InpImpBars;
   cfg.SwingBars         = InpLinePivot;
   cfg.PivotStrength     = InpPivotStrength;
   cfg.IndMinTouches     = InpIndMinTouches;
   cfg.IndTolPoints      = InpIndTolPoints;
   cfg.IndTolRatio       = InpIndTolRatio;
   cfg.IndMaxGap         = InpIndMaxGap;
   cfg.IndTargetMult     = InpIndTargetMult;
   cfg.NewsEnabled       = InpNewsEnabled;
   cfg.NewsAfter         = InpNewsAfter;
   cfg.NewsMinImportance = InpNewsMinImportance;
   cfg.MeasureOn         = InpMeasure && (!tester || (bool)MQLInfoInteger(MQL_VISUAL_MODE));
   cfg.MeasureCtrl       = (InpMeasureCtrl > 0) ? InpMeasureCtrl : 0;
   cfg.MeasureSeed       = InpMeasureSeed;

   ArrayResize(g_eng, 0);
   g_ce = -1;
   int kinds[];
   for(int i = 0; i < ArraySize(names); i++)
     {
      string sym = names[i];
      StringTrimLeft(sym);
      StringTrimRight(sym);
      if(StringLen(sym) == 0)
         continue;
      bool dup = false;
      for(int k = 0; k < ArraySize(g_eng); k++)
         if(g_eng[k].Symbol() == sym)
            dup = true;
      if(dup)
         continue;
      if(sym != _Symbol && !SymbolSelect(sym, true))
        {
         Print("Lancelot : symbole inconnu du courtier, ignore : ", sym, " (verifiez le nom dans les inputs Marches).");
         continue;
        }
      if(ArraySize(g_eng) >= LCT_MAX_SYMBOLS)
         break;
      const int kind = MarketKind(sym);
      LctZoneConfig c2 = cfg;
      c2.NewsEnabled = InpNewsEnabled && (kind != LCT_MK_BOOM);   // section 5 : sans objet pour Boom 1000
      const int n = ArraySize(g_eng);
      ArrayResize(g_eng, n + 1);
      ArrayResize(kinds, n + 1);
      g_eng[n].Init(sym, c2);
      kinds[n] = kind;
      if(sym == _Symbol)
         g_ce = n;
     }
   if(ArraySize(g_eng) == 0)
     {
      Print("Lancelot : aucun marche valide dans les inputs Marches.");
      return(INIT_PARAMETERS_INCORRECT);
     }

   //--- capital initial (3.4) : input, sinon le solde au premier lancement (variable globale
   //    reecrite a chaque lancement : MT5 efface celles qu'on n'a pas touchees depuis 4 semaines)
   double capital = InpCapital;
   if(capital <= 0.0)
     {
      const string gv = "LCT_CAPITAL_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN));
      if(GlobalVariableCheck(gv) && GlobalVariableGet(gv) > 0.0)
         capital = GlobalVariableGet(gv);
      else
         capital = AccountInfoDouble(ACCOUNT_BALANCE);
      GlobalVariableSet(gv, capital);
     }

   //--- fichiers : dans le testeur, un jeu par rejeu, refait a chaque lancement
   string prefix = "Lancelot\\";
   if(tester)
     {
      // 1.3 : un jeu par reglage compare (entonnoir 2.5, ordre au marche I1), sinon le
      // second rejeu effacerait le premier
      prefix = "Lancelot\\rejeu_" + SafeSym(_Symbol) + "_" + (InpFunnel == LCT_FUNNEL_NONE ? "aucun" : "bougie") +
               (InpMarketInZone ? "" : "_limite") + "_";
      const int ff = InpFilesCommon ? FILE_COMMON : 0;
      if(!MQLInfoInteger(MQL_OPTIMIZATION))     // 1.4 : les agents partagent le dossier commun
        {
         FileDelete(prefix + "journal.csv", ff);
         FileDelete(prefix + "plan.csv", ff);
         FileDelete(prefix + "plan_du_jour.csv", ff);
        }
     }

   const int qf = ParseHM(InpQuietFrom);
   const int qt = ParseHM(InpQuietTo);
   if(qf < 0 || qt < 0)
     {
      Print("Lancelot : heures de pause illisibles (format 23:30) : ", InpQuietFrom, " / ", InpQuietTo);
      return(INIT_PARAMETERS_INCORRECT);   // S8 : jamais coupee en silence
     }

   LctTradeConfig tc;
   tc.Mode           = InpMode;
   tc.Magic          = InpMagic;
   tc.Capital        = capital;
   tc.RiskPct        = InpRiskPct;
   tc.IdeaMaxPct     = InpIdeaMaxPct;
   tc.MaxIdeas       = InpMaxIdeas;
   tc.MaxPending     = InpMaxPending;
   tc.DayStopPct     = InpDayStopPct;
   tc.MaxLossesDay   = InpMaxLossesDay;
   tc.TargetR        = InpTargetR;
   tc.BeAtR          = InpBeAtR;
   tc.PartialAtR     = InpPartialAtR;
   tc.SecondFrac     = InpSecondFrac;
   tc.MaxAdds        = InpMaxAdds;
   tc.MarketInZone   = InpMarketInZone;
   tc.SpreadMaxPct   = InpSpreadMaxPct;
   tc.QuietFrom      = qf;
   tc.QuietTo        = qt;
   tc.FridayClose    = InpFridayClose;
   tc.FridayMin      = InpFridayMinutes;
   tc.CorrGuard      = InpCorrGuard;
   tc.CorrGuardLevel = InpCorrStrong;
   tc.PlanHour       = InpPlanHour;
   tc.Funnel         = (int)InpFunnel;
   tc.ZoneMaxAgeH    = InpZoneMaxAgeH;
   tc.Route          = (int)InpRoute;
   tc.EntryUnits     = (int)InpEntryUnits;
   tc.MarginMult     = (InpMarginMult > 0.0) ? InpMarginMult : 1.0;
   tc.Trail          = (int)InpTrail;
   tc.ExitOpposite   = InpExitOpposite;
   tc.LinePivot      = InpLinePivot;
   tc.LineContacts   = InpLineContacts;
   tc.LineTol        = InpLineTol;
   tc.Alerts         = InpAlerts;
   tc.Push           = InpPush;
   tc.Journal        = InpJournal && !MQLInfoInteger(MQL_OPTIMIZATION);   // 1.4 : aucun fichier pendant une optimisation
   tc.FilesCommon    = InpFilesCommon;
   tc.TgOn           = InpTelegram;
   tc.TgToken        = InpTgToken;
   tc.TgChat         = InpTgChat;
   if(tester && InpMode == LCT_MODE_SIGNAL)
     {
      tc.Mode = LCT_MODE_AUTO;              // un rejeu sans ordres ne mesure rien
      Print("Lancelot : testeur, mode AUTO force (les trades sont pris et clos pour etre mesures).");
     }
   g_trader.Init(tc, prefix, ArraySize(g_eng));
   for(int e = 0; e < ArraySize(g_eng); e++)
     {
      double b[];
      if(!ParseBounds(MarketBounds(kinds[e]), b))
        {
         Print("Lancelot : bornes illisibles pour ", g_eng[e].Symbol(), " (format zone min;zone max;stop min;stop max;marge) : ",
               MarketBounds(kinds[e]));
         return(INIT_PARAMETERS_INCORRECT);
        }
      g_trader.SetMarket(e, g_eng[e].Symbol(), kinds[e], MarketFundMode(kinds[e], g_eng[e].Symbol()), b[0], b[1], b[2], b[3], b[4]);
     }
   Ownership();                             // 1.2 : ce graphique trade le marche qu'il affiche

   //--- panneaux, reglages de l'ecran et rappel (N6)
   PanLoad();
   if(InpResetPanels)
      PanForget();
   if(!tester)
      SetLoad();
   const string drift = SetDrift();
   if(drift != "")
     {
      Print("Lancelot : reglages de l'ecran differents des inputs : ", drift);
      if(!tester && InpAlerts && TellOnce("reglages " + drift, 300))   // une fenetre, pas une par graphique
         Alert("Lancelot : reglages de l'ecran differents des inputs : ", drift);
     }

   string syms = "";
   for(int e = 0; e < ArraySize(g_eng); e++)
      syms += (e > 0 ? ", " : "") + g_eng[e].Symbol() + " (" + MarketName(kinds[e]) + ")";
   const string owned = g_trader.OwnedList();
   Print("Lancelot ", LCT_BUILD, " : mode ", g_trader.ModeName(), ", marches suivis ", syms, ", trade sur ce graphique : ",
         (owned == "" ? "aucun" : owned), ", plan a ", IntegerToString(InpPlanHour), "h serveur, capital initial ",
         DoubleToString(capital, 2), " ", AccountInfoString(ACCOUNT_CURRENCY), ", fichiers dans ", g_trader.FilesWhere());
   if(g_trader.ModeName() == "AUTO" && !tester && owned != "")
      Print("Lancelot : mode AUTO, des ordres reels seront passes sur ", owned, ".");
   if(InpTelegram && owned != "")
      g_trader.TelegramHello(owned);

   //--- fondamental
   LctFundConfig fc;
   fc.LookbackDays   = InpFundLookback;
   fc.WeightHigh     = InpFundWeightHigh;
   fc.WeightMod      = InpFundWeightMod;
   fc.Decay          = InpFundDecay;
   fc.BiasThreshold  = InpFundThreshold;
   fc.Tone           = InpCBTone;
   fc.ToneWeight     = InpCBToneWeight;
   fc.CorrTF         = InpCorrTF;
   fc.CorrBars       = InpCorrBars;
   fc.CorrShort      = InpCorrShort;
   fc.CorrStrong     = InpCorrStrong;
   fc.CorrBreak      = InpCorrBreak;
   fc.RiskProxies    = InpRiskProxies;
   fc.RiskBars       = InpRiskBars;
   fc.WeekImportance = InpWeekImportance;
   string fsyms[];
   ArrayResize(fsyms, ArraySize(g_eng));
   for(int e = 0; e < ArraySize(g_eng); e++)
      fsyms[e] = g_eng[e].Symbol();
   g_fund.Init(fc, fsyms);
   if(!tester)                              // 1.4 : testeur = technique seul, un seul symbole
     {
      g_fund.RefreshCalendar(true);
      g_fund.RefreshCorrelations();          // tirerait aussi l'or, USDJPY et USDCHF (climat) dans chaque passe
     }
   PushFundamental();

   ArrayResize(g_last_proc, ArraySize(g_eng));
   ArrayResize(g_last_retry, ArraySize(g_eng));
   for(int e = 0; e < ArraySize(g_eng); e++)
     {
      g_last_proc[e]  = 0;
      g_last_retry[e] = 0;
     }

   //--- 1.4 : pas de minuterie d'une seconde dans le testeur sans visuel (il la simule
   //    seconde par seconde) ; tout passe par les ticks, seul le symbole du graphique est suivi
   const bool visual = (bool)MQLInfoInteger(MQL_VISUAL_MODE);
   if(!tester || visual)
      EventSetTimer(1);
   g_t0 = TimeCurrent();
   for(int e = 0; e < ArraySize(g_eng); e++)
     {
      g_eng[e].NewBar();
      g_eng[e].Rescan(true);
      Ownership();                          // le scan complet peut etre long : le battement continue
     }
   for(int e = 0; e < ArraySize(g_eng); e++)
      if(g_eng[e].DataReady())
        {
         g_trader.Process(g_eng[e], e);     // plan du jour s'il manque, puis decision
         g_last_proc[e] = TimeCurrent();
        }
   g_sim.SetFonts(InpSimFont, InpSimFontBold);

   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);
   if(InpFreeScroll)
     {
      g_autoscroll_orig = ChartGetInteger(0, CHART_AUTOSCROLL);
      ChartSetInteger(0, CHART_AUTOSCROLL, false);
     }
   if(InpSimulator && g_ce >= 0 && (!tester || visual))
      g_sim.Reset(g_eng[g_ce], g_trader, g_ce);
   g_trader.IdeaCap();                      // R2 : les idees deja ouvertes au demarrage sont connues, jamais fermees
   g_plan_sig  = PlanSignature();
   g_panel_sig = PanelSignature();
   Render();
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Plusieurs graphiques (1.2) : chaque graphique trade le marche     |
//| qu'il affiche. Deux graphiques du meme marche : le premier lance  |
//| trade, l'autre affiche et prend le relais si le premier s'arrete. |
//| Une variable globale par marche (prise atomique), un battement.  |
//+------------------------------------------------------------------+
string OwnKey(const string sym)
  {
   return("LCT_OWN_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "_" + IntegerToString(InpMagic) + "_" + sym);
  }

string OwnBeatKey(const string sym)
  {
   return("LCT_OBT_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "_" + IntegerToString(InpMagic) + "_" + sym);
  }

double ChartTag()
  {
   return((double)(ChartID() % 1000000000));
  }

bool OwnerAlive(const string sym)
  {
   const string bk = OwnBeatKey(sym);
   return(GlobalVariableCheck(bk) && (double)TimeLocal() - GlobalVariableGet(bk) < 15.0);
  }

// vrai si ce graphique trade ce marche
bool ClaimMarket(const string sym)
  {
   const string k  = OwnKey(sym);
   const double me = ChartTag();
   if(!GlobalVariableCheck(k))
      GlobalVariableTemp(k);             // creee a 0 si absente, sans ecraser la prise d'un autre graphique
   const double cur = GlobalVariableGet(k);
   if(cur == me)
      return(true);
   if(cur != 0.0 && OwnerAlive(sym))
      return(false);                     // un autre graphique de ce marche est vivant
   GlobalVariableSet(OwnBeatKey(sym), (double)TimeLocal());   // vivant avant de prendre : un autre graphique attend
   return(GlobalVariableSetOnCondition(k, me, cur));
  }

// a chaque seconde : qui trade quoi (testeur : le symbole du graphique, seul suivi)
void Ownership()
  {
   g_own_tick = GetTickCount();
   const bool tester = (bool)MQLInfoInteger(MQL_TESTER);
   for(int e = 0; e < ArraySize(g_eng); e++)
     {
      const string sym = g_eng[e].Symbol();
      bool own = tester;
      if(!tester && sym == _Symbol && ClaimMarket(sym))
        {
         own = true;
         GlobalVariableSet(OwnBeatKey(sym), (double)TimeLocal());
        }
      const bool was = g_trader.Own(e);
      g_trader.SetOwn(e, own);
      if(!tester && sym == _Symbol && own != was)
        {
         Print("Lancelot : ", sym, own ? " trade sur ce graphique" : " affiche seulement : un autre graphique le trade");
         if(own)
            g_trader.RebuildSignaled();   // relais : les signaux deja envoyes par l'autre graphique ne repartent pas
        }
     }
  }

// etat d'un marche pour le tableau
string OwnText(const int e)
  {
   if(e < 0 || e >= ArraySize(g_eng))
      return("");
   if(g_trader.Own(e))
      return("trade ici");
   if(MQLInfoInteger(MQL_TESTER))
      return("");
   return(OwnerAlive(g_eng[e].Symbol()) ? "trade ailleurs" : "aucun graphique");
  }

void ReleaseMarkets()
  {
   if(MQLInfoInteger(MQL_TESTER))
      return;
   for(int e = 0; e < ArraySize(g_eng); e++)
      if(g_trader.Own(e))
        {
         const string sym = g_eng[e].Symbol();
         GlobalVariableSetOnCondition(OwnKey(sym), 0.0, ChartTag());
         GlobalVariableDel(OwnBeatKey(sym));
        }
  }

// message commun a tous les graphiques (rupture de correlation) : envoye par un seul
uint LctHash(const string s)
  {
   uint h = 5381;
   const int n = StringLen(s);
   for(int i = 0; i < n; i++)
      h = ((h << 5) + h) + (uint)StringGetCharacter(s, i);
   return(h);
  }

bool TellOnce(const string msg, const int secs = 300)
  {
   if(MQLInfoInteger(MQL_TESTER))
      return(true);
   const string k = "LCT_T_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "_" + IntegerToString((long)LctHash(msg));
   if(!GlobalVariableCheck(k))
      GlobalVariableTemp(k);             // creee a 0 si absente
   const double last = GlobalVariableGet(k);
   const double now  = (double)TimeLocal();
   if(now - last < (double)secs)
      return(false);
   return(GlobalVariableSetOnCondition(k, now, last));   // un seul graphique gagne
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   // AUTO : ordres en attente des marches que ce graphique trade, supprimes quand on l'en retire
   if(reason == REASON_REMOVE && g_trader.ModeName() == "AUTO" && !MQLInfoInteger(MQL_TESTER))
      g_trader.DeletePending();
   ReleaseMarkets();                // un autre graphique du meme marche prend le relais
   for(int i = 0; i < 3 && g_trader.TelegramPending() > 0; i++)
      g_trader.TelegramFlush();
   ObjectsDeleteAll(0, LCT_PREFIX);
   g_sim.Clear();
   Comment("");
   g_theme.Restore();
   if(g_autoscroll_orig >= 0)
      ChartSetInteger(0, CHART_AUTOSCROLL, g_autoscroll_orig);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, false);
   ChartSetInteger(0, CHART_MOUSE_SCROLL, true);
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Les ticks n'arrivent que pour le symbole du graphique : les      |
//| autres symboles sont suivis par le timer (1 s).                  |
//+------------------------------------------------------------------+
void Poll()
  {
   bool changed = false;   // panneaux a rafraichir
   bool chart   = false;   // objets du graphique a redessiner

   //--- fondamental d'abord (photo prise par le plan a son etablissement) ; 1.4 : rien dans le
   //    testeur (technique seul, un seul symbole : ni calendrier, ni correlations, ni climat)
   const bool in_tester = (bool)MQLInfoInteger(MQL_TESTER);
   const int  cver = g_fund.m_corr_ver;
   const bool fund = in_tester ? false : g_fund.RefreshCalendar();
   const string breaks = in_tester ? "" : g_fund.RefreshCorrelations();
   if(breaks != "" && TellOnce("correlation " + breaks))
      g_trader.Tell("rupture de correlation : " + breaks);   // commun aux marches : un seul graphique l'envoie
   if(fund || g_fund.m_corr_ver != cver)
     {
      PushFundamental();
      changed = true;
     }

   for(int e = 0; e < ArraySize(g_eng); e++)
     {
      bool rescanned = false;
      if(InpNewsEnabled && !in_tester && TimeCurrent() - g_eng[e].CalLoaded() >= 900)
        {
         g_eng[e].LoadCalendar();      // annonces relues toutes les 15 min, sans nouveau scan
         changed = true;
        }
      if(g_eng[e].NewBar())
        {
         g_eng[e].Rescan(false);       // seules les unites qui ont une nouvelle bougie
         rescanned = true;
        }
      else
         if(!g_eng[e].DataReady() && TimeCurrent() - g_last_retry[e] >= 3)
           {
            g_last_retry[e] = TimeCurrent();
            g_eng[e].Rescan(false);
            rescanned = true;
           }
      if(rescanned)
        {
         changed = true;
         if(e == g_ce)
            chart = true;
        }
      //--- decision : apres chaque scan, et toutes les 5 s ; jamais sur un scan incomplet
      if(g_eng[e].DataReady() && (rescanned || TimeCurrent() - g_last_proc[e] >= 5 || g_trader.m_pl.Due(e)))
        {
         g_trader.Process(g_eng[e], e);
         g_last_proc[e] = TimeCurrent();
        }
     }

   if(in_tester && !MQLInfoInteger(MQL_VISUAL_MODE))
      return;                           // 1.4 : rien a dessiner, signatures inutiles a chaque tick
   const string sig = PlanSignature();
   if(sig != g_plan_sig)
     {
      // le plan, l'entree retenue ou un ordre ont change : le graphique suit
      g_plan_sig = sig;
      changed = true;
      chart = true;
     }
   const string psig = PanelSignature();
   if(psig != g_panel_sig && GetTickCount() - g_panel_tick >= 2000)
     {
      g_panel_sig  = psig;              // etats affiches : panneaux seulement, au plus toutes les 2 s
      g_panel_tick = GetTickCount();
      changed = true;
     }
   const long minute = (long)(TimeCurrent() / 60);
   if(minute != g_minute)
     {
      g_minute = minute;                // comptes a rebours des annonces : panneaux seulement
      changed = true;
     }
   if(changed)
      Render(chart);
  }

//+------------------------------------------------------------------+
void ManageAll()
  {
   for(int e = 0; e < ArraySize(g_eng); e++)
      if(g_trader.Own(e))
         g_trader.Manage(g_eng[e], e);    // 1.2 : seul le graphique qui trade ce marche le gere
   g_trader.IdeaCap();        // R2 : une idee nouvelle de trop, remplie entre deux passages
  }

// correction de direction faite sur un autre graphique (1.2) : elle vaut ici aussi
void SharedDir()
  {
   for(int e = 0; e < ArraySize(g_eng); e++)
      if(g_trader.ApplySharedDir(g_eng[e], e))
        {
         g_last_proc[e] = 0;              // decision refaite avec la direction corrigee
         g_plan_sig = "";                 // graphique et panneaux suivent
         if(g_trader.Own(e))              // une annonce, par le graphique qui trade ce marche
            g_trader.Tell(g_eng[e].Symbol() + " : direction " +
                          (g_trader.m_pl.p[e].man_set ? "corrigee par Sola : " + g_trader.m_pl.DirName(g_trader.m_pl.p[e].man)
                                                     : "revenue a la proposition de Lancelot (" + g_trader.m_pl.DirName(g_trader.m_pl.p[e].Dir()) + ")") +
                          ", jusqu'au plan suivant (depuis un autre graphique).");
        }
  }

// une position ou un ordre de Lancelot sur un marche qu'aucun graphique ne trade n'est
// plus gere (BE, stop suiveur, vendredi) : alerte, une par marche et par heure [conception]
void OrphanCheck()
  {
   if(MQLInfoInteger(MQL_TESTER) || GetTickCount() - g_start_tick < 60000)
      return;                             // au demarrage du terminal, les graphiques se lancent l'un apres l'autre
   static uint last = 0;
   if(last != 0 && GetTickCount() - last < 30000)
      return;
   last = GetTickCount();
   for(int e = 0; e < ArraySize(g_eng); e++)
     {
      const string sym = g_eng[e].Symbol();
      if(g_trader.Own(e) || OwnerAlive(sym))
         continue;
      bool exposed = (g_trader.PositionsOn(sym) > 0);
      for(int i = OrdersTotal() - 1; i >= 0 && !exposed; i--)
        {
         const ulong t = OrderGetTicket(i);
         exposed = (t != 0 && OrderGetInteger(ORDER_MAGIC) == InpMagic && OrderGetString(ORDER_SYMBOL) == sym);
        }
      if(!exposed)
         continue;
      if(TellOnce("orphelin " + sym, 3600))
         g_trader.Say(sym + " : position ou ordre de Lancelot sans graphique qui le gere. Ouvrir un graphique " + sym +
                      " avec Lancelot.");
     }
  }

void OnTick()
  {
   if(GetTickCount() - g_own_tick >= 1000)
      Ownership();            // un graphique reste bloque plus de 15 s : il a pu perdre la main
   Poll();
   ManageAll();
  }

void OnTimer()
  {
   Ownership();               // qui trade quoi ; battement des marches tenus
   SharedDir();
   if(SetSync())              // reglage change sur un autre graphique (REGLAGES)
     {
      for(int e = 0; e < ArraySize(g_eng); e++)
         g_last_proc[e] = 0;
      g_plan_sig = "";
     }
   if(InpSimulator && g_ce >= 0 && g_sim.ConfirmExpired())
      g_sim.Refresh(g_eng[g_ce], g_trader, g_ce, false, -1);   // CONFIRMER ? redevient GARDE-FOU
   Poll();
   ManageAll();               // positions des autres symboles : pas de tick ici
   OrphanCheck();
   g_trader.TelegramFlush();  // un message par seconde, hors du fil des ticks
  }

//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
   if(trans.type == TRADE_TRANSACTION_DEAL_ADD)
      g_trader.OnDeal(trans.deal);        // journal et alertes : le graphique qui trade ce marche
  }

//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_MOUSE_MOVE)
     {
      PanMouse((int)lparam, (int)dparam, (int)StringToInteger(sparam));
      return;
     }
   if(id == CHARTEVENT_OBJECT_CLICK && PanClick(sparam))
      return;
   if(InpSimulator && g_ce >= 0)
      g_sim.OnEvent(id, sparam, g_eng[g_ce], g_trader, g_ce);
  }

//+------------------------------------------------------------------+
//| Fondamental lu maintenant (F2) et correlations (F4)               |
//+------------------------------------------------------------------+
void PushFundamental()
  {
   for(int e = 0; e < ArraySize(g_eng); e++)
     {
      const string sym = g_eng[e].Symbol();
      double v = 0.0;
      bool   ok = false;
      const int f = g_fund.AssetBias(sym, g_trader.FundMode(e), v, ok);
      g_trader.SetFund(e, f, v, ok);
      for(int k = e + 1; k < ArraySize(g_eng); k++)
         g_trader.SetCorr(sym, g_eng[k].Symbol(), g_fund.CorrOf(sym, g_eng[k].Symbol()));
     }
  }

//+------------------------------------------------------------------+
//| Signature de ce que le graphique montre : plan, entree, ordres   |
//+------------------------------------------------------------------+
// texte sans ses nombres : la raison d'un blocage reste, le spread ou le R qui bouge s'en va
string NoDigits(const string t)
  {
   string r = "";
   const int n = StringLen(t);
   for(int i = 0; i < n; i++)
     {
      const ushort ch = StringGetCharacter(t, i);
      if((ch >= '0' && ch <= '9') || ch == '.' || ch == ',' || ch == '-' || ch == '+')
         continue;
      r += ShortToString(ch);
     }
   return(r);
  }

string PlanSignature()
  {
   // champs stables seulement : les textes de blocage contiennent des nombres vivants
   // (spread, R) qui feraient tout redessiner a chaque tick ; leur raison compte
   string s = "";
   for(int i = 0; i < ArraySize(g_trader.m_cand); i++)
      s += IntegerToString(g_trader.m_cand[i].e) + g_trader.m_cand[i].key + "b" + NoDigits(g_trader.m_cand[i].block) +
           "w" + NoDigits(g_trader.m_cand[i].warn) + (g_trader.m_cand[i].market ? "m" : "") + ";";
   for(int e = 0; e < ArraySize(g_eng) && e < LCT_MAX_SYMBOLS; e++)
     {
      if(e < ArraySize(g_trader.m_pl.p))
        {
         s += IntegerToString((long)g_trader.m_pl.p[e].t_made) + (g_trader.m_pl.p[e].man_set ? "m" + IntegerToString(g_trader.m_pl.p[e].man) : "a");
         int nb = 0;
         for(int i = 0; i < ArraySize(g_trader.m_pl.p[e].z); i++)
            if(g_trader.m_pl.p[e].z[i].broken)
               nb++;
         s += "b" + IntegerToString(nb) + "|";
        }
     }
   s += IntegerToString(OrdersTotal()) + "/" + IntegerToString(PositionsTotal());
   return(s);
  }

// etats affiches dans les panneaux (redessin des panneaux seulement)
string PanelSignature()
  {
   string s = "";
   for(int e = 0; e < ArraySize(g_eng) && e < LCT_MAX_SYMBOLS; e++)
      s += g_trader.m_status[e] + "|" + OwnText(e) + "|";      // 1.2 : qui trade quoi
   for(int i = 0; i < ArraySize(g_trader.m_cand); i++)
      s += g_trader.m_cand[i].block + g_trader.m_cand[i].warn + ";";
   return(s);
  }

//+------------------------------------------------------------------+
//| 1.4 (section 14) : le juge de l'optimisation (critere Custom max) |
//| et l'export des passes. Le R d'une position close est son         |
//| resultat net (profit, commission, swap) divise par le risque vise |
//| (1 % du capital initial). Score = moyenne des R / ecart-type des  |
//| R x racine(N) : le t de Student de l'esperance. Sous              |
//| InpOptMinTradesYear trades par an de passe : -100 + 10 x N / min, |
//| toujours sous un vrai score (27b ; 0 passait avant tout score     |
//| negatif). Le drawdown (courbe des R cumules, dans l'ordre des     |
//| clotures) n'entre pas dans le score : il est exporte (27b).       |
//| 27c : quand le compte du testeur ne prend pas de commission       |
//| (MetaQuotes-Demo), chaque position paie celle de FTMO sur son     |
//| volume ouvert (InpOptCommLot, InpOptCommPct).                     |
//+------------------------------------------------------------------+
#define LCT_OPT_HEAD   13          // chiffres avant les R mensuels dans une frame
#define LCT_OPT_MONTHS 120         // au plus 10 ans de R mensuels par passe

// mois d'une date, compte depuis l'an 0 (annee x 12 + mois - 1)
int LctMonthIndex(const datetime t)
  {
   MqlDateTime d;
   TimeToStruct(t, d);
   return(d.year * 12 + d.mon - 1);
  }

// 27c : paire de devises (commission par lot) ; sinon commission en % du volume
bool LctFxPair(const string sym)
  {
   const long cm = SymbolInfoInteger(sym, SYMBOL_TRADE_CALC_MODE);
   if(cm != SYMBOL_CALC_MODE_FOREX && cm != SYMBOL_CALC_MODE_FOREX_NO_LEVERAGE)
      return(false);
   const string fiat = " USD EUR GBP JPY CHF CAD AUD NZD SEK NOK DKK PLN HUF CZK ZAR MXN SGD HKD TRY CNH ILS ";
   const string b = SymbolInfoString(sym, SYMBOL_CURRENCY_BASE);
   const string p = SymbolInfoString(sym, SYMBOL_CURRENCY_PROFIT);
   return(b != p && StringFind(fiat, " " + b + " ") >= 0 && StringFind(fiat, " " + p + " ") >= 0);
  }

// 27c (section 14) : commission FTMO aller-retour d'une position, en monnaie du compte
double LctCost(const string sym, const double lots, const double price)
  {
   if(lots <= 0.0 || price <= 0.0)
      return(0.0);
   if(LctFxPair(sym))
      return(InpOptCommLot * lots);
   double notional = lots * SymbolInfoDouble(sym, SYMBOL_TRADE_CONTRACT_SIZE) * price;   // monnaie de cotation
   const string prof = SymbolInfoString(sym, SYMBOL_CURRENCY_PROFIT);
   const string acc  = AccountInfoString(ACCOUNT_CURRENCY);
   if(prof != "" && prof != acc)
     {
      double rate = 0.0;
      if(SymbolInfoDouble(prof + acc, SYMBOL_BID, rate) && rate > 0.0)
         notional *= rate;
      else
         if(SymbolInfoDouble(acc + prof, SYMBOL_BID, rate) && rate > 0.0)
            notional /= rate;
     }
   return(InpOptCommPct / 100.0 * notional);
  }

// st[] : score, N, somme des R, esperance, ecart-type, facteur de profit, drawdown en R,
// part des mois positifs, debut, fin, annees, nombre de mois, couts en R (27c), puis les
// R mois par mois
double LctJudge(double &st[])
  {
   ArrayResize(st, LCT_OPT_HEAD);
   ArrayInitialize(st, 0.0);
   const double risk = g_trader.RiskMoney();
   const datetime t1 = TimeCurrent();
   ulong    pid[];
   double   net[];
   datetime tcl[];
   double   vin[];                // 27c : volume ouvert de la position
   double   pin[];                // 27c : prix de sa premiere entree
   double   com[];                // 27c : commission prise par le compte
   string   psy[];                // 27c : symbole
   // dans le testeur, chaque transaction d'achat ou de vente est celle de Lancelot (les
   // clotures de fin de rejeu aussi, quel que soit leur numero magique)
   if(risk > 0.0 && HistorySelect(0, t1 + 86400))
     {
      const int nd = HistoryDealsTotal();
      for(int i = 0; i < nd; i++)
        {
         const ulong d = HistoryDealGetTicket(i);
         if(d == 0)
            continue;
         const long ty = HistoryDealGetInteger(d, DEAL_TYPE);
         if(ty != DEAL_TYPE_BUY && ty != DEAL_TYPE_SELL)
            continue;
         const ulong p = (ulong)HistoryDealGetInteger(d, DEAL_POSITION_ID);
         int k = -1;
         for(int j = ArraySize(pid) - 1; j >= 0 && k < 0; j--)
            if(pid[j] == p)
               k = j;
         if(k < 0)
           {
            k = ArraySize(pid);
            ArrayResize(pid, k + 1);
            ArrayResize(net, k + 1);
            ArrayResize(tcl, k + 1);
            ArrayResize(vin, k + 1);
            ArrayResize(pin, k + 1);
            ArrayResize(com, k + 1);
            ArrayResize(psy, k + 1);
            pid[k] = p;
            net[k] = 0.0;
            tcl[k] = 0;
            vin[k] = 0.0;
            pin[k] = 0.0;
            com[k] = 0.0;
            psy[k] = HistoryDealGetString(d, DEAL_SYMBOL);
           }
         net[k] += HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_COMMISSION) +
                   HistoryDealGetDouble(d, DEAL_SWAP);
         com[k] += HistoryDealGetDouble(d, DEAL_COMMISSION);
         const long en = HistoryDealGetInteger(d, DEAL_ENTRY);
         if(en == DEAL_ENTRY_IN)
           {
            vin[k] += HistoryDealGetDouble(d, DEAL_VOLUME);
            if(pin[k] <= 0.0)
               pin[k] = HistoryDealGetDouble(d, DEAL_PRICE);
           }
         if(en == DEAL_ENTRY_OUT || en == DEAL_ENTRY_OUT_BY || en == DEAL_ENTRY_INOUT)
           {
            const datetime tt = (datetime)HistoryDealGetInteger(d, DEAL_TIME);
            if(tt > tcl[k])
               tcl[k] = tt;
           }
        }
     }
   //--- positions closes, dans l'ordre des clotures
   double   r[];
   datetime rt[];
   double   costs = 0.0;          // 27c : commissions ajoutees, en argent
   for(int k = 0; k < ArraySize(pid); k++)
     {
      if(tcl[k] <= 0)
         continue;
      if(MathAbs(com[k]) < 1e-9)  // 27c : le compte ne prend rien, la position paie celle de FTMO
        {
         const double c = LctCost(psy[k], vin[k], pin[k]);
         net[k] -= c;
         costs  += c;
        }
      const int n = ArraySize(r);
      ArrayResize(r, n + 1);
      ArrayResize(rt, n + 1);
      int j = n;
      while(j > 0 && rt[j - 1] > tcl[k])
        {
         r[j]  = r[j - 1];
         rt[j] = rt[j - 1];
         j--;
        }
      r[j]  = net[k] / risk;
      rt[j] = tcl[k];
     }
   const int N = ArraySize(r);
   double sum = 0.0, gp = 0.0, gl = 0.0, cum = 0.0, peak = 0.0, dd = 0.0;
   for(int i = 0; i < N; i++)
     {
      sum += r[i];
      if(r[i] > 0.0)
         gp += r[i];
      else
         gl -= r[i];
      cum += r[i];
      if(cum > peak)
         peak = cum;
      if(peak - cum > dd)
         dd = peak - cum;
     }
   const double mean = (N > 0) ? sum / N : 0.0;
   double var = 0.0;
   for(int i = 0; i < N; i++)
      var += (r[i] - mean) * (r[i] - mean);
   const double sd = (N > 1) ? MathSqrt(var / (N - 1)) : 0.0;
   const double pf = (gl > 0.0) ? gp / gl : (gp > 0.0 ? 99.0 : 0.0);
   //--- R mois par mois, du debut a la fin de la passe
   const datetime t0 = (g_t0 > 0) ? g_t0 : (N > 0 ? rt[0] : t1);
   const int m0 = LctMonthIndex(t0);
   const int nm = MathMax(1, MathMin(LCT_OPT_MONTHS, LctMonthIndex(t1) - m0 + 1));
   double mon[];
   ArrayResize(mon, nm);
   ArrayInitialize(mon, 0.0);
   bool act[];
   ArrayResize(act, nm);
   ArrayInitialize(act, false);
   for(int i = 0; i < N; i++)
     {
      const int m = LctMonthIndex(rt[i]) - m0;
      if(m >= 0 && m < nm)
        {
         mon[m] += r[i];
         act[m] = true;
        }
     }
   int na = 0, np = 0;
   for(int m = 0; m < nm; m++)
      if(act[m])
        {
         na++;
         if(mon[m] > 0.0)
            np++;
        }
   const double years = MathMax((double)(t1 - t0) / (365.25 * 86400.0), 1.0 / 12.0);
   const double nmin  = MathMax(2.0, InpOptMinTradesYear * years);
   double score = 0.0;
   if(N < nmin)
      score = -100.0 + 10.0 * N / nmin;     // 27b : toujours sous un vrai score, pousse vers plus de trades
   else
      if(sd > 1e-9)
         score = mean / sd * MathSqrt((double)N);
   st[0]  = score;
   st[1]  = N;
   st[2]  = sum;
   st[3]  = mean;
   st[4]  = sd;
   st[5]  = pf;
   st[6]  = dd;
   st[7]  = (na > 0) ? (double)np / na : 0.0;
   st[8]  = (double)t0;
   st[9]  = (double)t1;
   st[10] = years;
   st[11] = nm;
   st[12] = (risk > 0.0) ? costs / risk : 0.0;   // 27c
   ArrayResize(st, LCT_OPT_HEAD + nm);
   for(int m = 0; m < nm; m++)
      st[LCT_OPT_HEAD + m] = mon[m];
   return(score);
  }

double OnTester()
  {
   double st[];
   const double score = LctJudge(st);
   if(MQLInfoInteger(MQL_OPTIMIZATION))
      FrameAdd("LCT", 14, score, st);        // le terminal l'ecrit dans l'export (OnTesterPass)
   else
      Print("Lancelot : rejeu termine, ", (int)st[1], " trades, somme ", DoubleToString(st[2], 1), " R (commission comprise : ",
            DoubleToString(st[12], 1), " R), esperance ", DoubleToString(st[3], 3), " R, drawdown ", DoubleToString(st[6], 1),
            " R, score ", DoubleToString(score, 3), " (section 14), fichiers dans ", g_trader.FilesWhere());
   return(score);
  }

//--- export (terminal, mode frames : ni OnInit ni OnTick n'y tournent)
int    g_opt_h    = INVALID_HANDLE;
string g_opt_name = "";
bool   g_opt_head = false;
string g_opt_keys[] = {"InpZoneMaxAgeH", "InpRoute", "InpTargetR", "InpFunnel", "InpMarketInZone", "InpEntryUnits",
                       "InpMarginMult", "InpBeAtR", "InpTrail", "InpPartialAtR", "InpExitOpposite", "InpHaramiChildRatio"};

void OnTesterInit()
  {
   MqlDateTime d;
   TimeToStruct(TimeLocal(), d);
   g_opt_name = StringFormat("Lancelot\\opti_%s_%04d%02d%02d_%02d%02d.csv", SafeSym(_Symbol), d.year, d.mon, d.day, d.hour, d.min);
   g_opt_h    = FileOpen(g_opt_name, FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON);
   g_opt_head = false;
   if(g_opt_h == INVALID_HANDLE)
      Print("Lancelot : export impossible (", g_opt_name, ", erreur ", GetLastError(), ")");
   else
      Print("Lancelot : export des passes dans Terminal\\Common\\Files\\", g_opt_name);
  }

// valeur d'un input dans la liste "nom=valeur" d'une passe
string LctParam(const string &par[], const uint np, const string key)
  {
   const string k = key + "=";
   for(uint i = 0; i < np; i++)
      if(StringFind(par[i], k) == 0)
         return(StringSubstr(par[i], StringLen(k)));
   return("");
  }

void LctOptFlush()
  {
   if(g_opt_h == INVALID_HANDLE)
      return;
   ulong  pass;
   string name;
   long   id;
   double value;
   double data[];
   while(FrameNext(pass, name, id, value, data))
     {
      if(name != "LCT" || ArraySize(data) < LCT_OPT_HEAD)
         continue;
      string par[];
      uint   np = 0;
      if(!FrameInputs(pass, par, np))
         np = 0;
      if(!g_opt_head)
        {
         string h = "passe;score;trades;somme_R;esperance_R;ecart_type_R;facteur_profit;drawdown_R;mois_positifs;debut;fin;annees;couts_R";
         for(int q = 0; q < ArraySize(g_opt_keys); q++)
            h += ";" + g_opt_keys[q];
         FileWriteString(g_opt_h, h + ";R_par_mois\r\n");
         g_opt_head = true;
        }
      string line = IntegerToString((long)pass) + ";" + DoubleToString(value, 4) + ";" + IntegerToString((int)data[1]) + ";" +
                    DoubleToString(data[2], 2) + ";" + DoubleToString(data[3], 4) + ";" + DoubleToString(data[4], 4) + ";" +
                    DoubleToString(data[5], 3) + ";" + DoubleToString(data[6], 2) + ";" + DoubleToString(data[7], 3) + ";" +
                    TimeToString((datetime)data[8], TIME_DATE) + ";" + TimeToString((datetime)data[9], TIME_DATE) + ";" +
                    DoubleToString(data[10], 2) + ";" + DoubleToString(data[12], 2);
      for(int q = 0; q < ArraySize(g_opt_keys); q++)
         line += ";" + LctParam(par, np, g_opt_keys[q]);
      line += ";";
      const int nm = MathMin((int)data[11], ArraySize(data) - LCT_OPT_HEAD);
      for(int m = 0; m < nm; m++)
         line += (m > 0 ? "|" : "") + DoubleToString(data[LCT_OPT_HEAD + m], 2);
      FileWriteString(g_opt_h, line + "\r\n");
     }
   FileFlush(g_opt_h);
  }

void OnTesterPass()
  {
   LctOptFlush();
  }

void OnTesterDeinit()
  {
   LctOptFlush();
   if(g_opt_h != INVALID_HANDLE)
      FileClose(g_opt_h);
   g_opt_h = INVALID_HANDLE;
   Print("Lancelot : optimisation terminee, export dans Terminal\\Common\\Files\\", g_opt_name);
  }
//+------------------------------------------------------------------+
