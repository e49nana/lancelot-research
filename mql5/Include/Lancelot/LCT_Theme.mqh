//+------------------------------------------------------------------+
//|                                                 LCT_Theme.mqh    |
//|                                                       Lancelot   |
//|                                                                  |
//|  Theme visuel : palette blanc / or / vert / rouge du Lancelot.   |
//|  Couleurs uniquement. La couleur code l'ETAT ou la NATURE de     |
//|  l'objet, plus l'unite de temps (celle-ci est dans l'infobulle). |
//+------------------------------------------------------------------+
#ifndef LCT_THEME_MQH
#define LCT_THEME_MQH

#define LCT_VERSION_NAME "Z01"      // version de Lancelot en cours de finition
#define LCT_BUILD        "2026.10.27c"
#define LCT_BUILD_TITLE  "spec 1.4 : optimisable"   // titre du build, affiche dans l'en-tete

//--- palette : variables, pas des constantes, pour basculer sombre / clair
//    a l'execution (21i). Les roles (zone, confluence, trendline...) sont des
//    alias et ne changent pas.
color LCT_COL_NIGHT      = C'8,12,24';       // fond des panneaux et du graphique
color LCT_COL_ARMOR      = C'240,242,245';   // texte principal, bougie haussiere
color LCT_COL_GOLD       = C'212,175,55';    // liseres, titres, axes
color LCT_COL_GOLD_DIM   = C'58,48,18';      // grille
color LCT_COL_MVS        = C'214,40,57';     // rouge : bougie baissiere, blocage
color LCT_COL_MVS_DIM    = C'120,30,40';     // rouge sombre : zone cassee
color LCT_COL_BLAZE      = C'0,200,120';     // vert : zone validee, conforme
color LCT_COL_BLAZE_DIM  = C'0,110,70';      // vert sombre : zone en attente
color LCT_COL_WINGS      = C'120,255,170';   // vert clair : confluence
color LCT_COL_VARIS      = C'150,200,255';   // bleu pale : imbalance
color LCT_COL_INDIGO     = C'78,70,160';     // plaques indigo
color LCT_COL_INDIGO_DIM = C'26,24,62';      // fond du bloc analyse
color LCT_COL_PANEL      = C'16,21,40';      // fond des tuiles
color LCT_COL_STEEL      = C'140,148,166';   // libelles discrets
color LCT_COL_ZONE_FILL  = C'22,34,70';      // remplissage des zones (vue essentielle)
color LCT_COL_ZONE_ENTRY = C'40,70,120';     // remplissage des zones d'entree
color LCT_COL_BTN_TEXT   = C'240,242,245';   // texte sur plaque indigo / rouge / verte (les deux themes)
color LCT_COL_FVG_UP     = C'18,60,52';      // imbalance haussiere fraiche (remplie)
color LCT_COL_FVG_DN     = C'70,26,34';      // imbalance baissiere fraiche (remplie)
color LCT_COL_SIM_BUY    = C'30,144,255';    // simulateur : ordre d'achat (bleu, comme MT5)
color LCT_COL_SIM_SELL   = C'232,65,65';     // simulateur : ordre de vente
color LCT_COL_SIM_SL     = C'230,126,34';    // simulateur : SL (orange, comme MT5)
color LCT_COL_SIM_TGT    = C'236,204,48';    // simulateur : zones opposees et repere (jaune)
color LCT_COL_SIM_ZONE   = C'64,68,80';      // simulateur : boite grise de la zone
bool  LCT_DARK           = true;

void LctThemeSet(const bool dark)
  {
   LCT_DARK = dark;
   if(dark)
     {
      LCT_COL_NIGHT = C'8,12,24';      LCT_COL_ARMOR = C'240,242,245'; LCT_COL_GOLD = C'212,175,55';
      LCT_COL_GOLD_DIM = C'58,48,18';  LCT_COL_MVS = C'214,40,57';     LCT_COL_MVS_DIM = C'120,30,40';
      LCT_COL_BLAZE = C'0,200,120';    LCT_COL_BLAZE_DIM = C'0,110,70'; LCT_COL_WINGS = C'120,255,170';
      LCT_COL_VARIS = C'150,200,255';  LCT_COL_INDIGO = C'78,70,160';  LCT_COL_INDIGO_DIM = C'26,24,62';
      LCT_COL_PANEL = C'16,21,40';     LCT_COL_STEEL = C'140,148,166';
      LCT_COL_ZONE_FILL = C'22,34,70'; LCT_COL_ZONE_ENTRY = C'40,70,120';
      LCT_COL_FVG_UP = C'18,60,52';    LCT_COL_FVG_DN = C'70,26,34';
      LCT_COL_SIM_BUY = C'30,144,255'; LCT_COL_SIM_SELL = C'232,65,65'; LCT_COL_SIM_SL = C'230,126,34';
      LCT_COL_SIM_TGT = C'236,204,48'; LCT_COL_SIM_ZONE = C'64,68,80';
     }
   else
     {
      // clair : fond blanc, zones bleu nuit 
      LCT_COL_NIGHT = C'250,250,252';  LCT_COL_ARMOR = C'24,28,40';    LCT_COL_GOLD = C'120,90,20';
      LCT_COL_GOLD_DIM = C'205,190,150'; LCT_COL_MVS = C'200,40,50';   LCT_COL_MVS_DIM = C'190,120,130';
      LCT_COL_BLAZE = C'0,140,80';     LCT_COL_BLAZE_DIM = C'120,170,140'; LCT_COL_WINGS = C'0,110,60';
      LCT_COL_VARIS = C'90,130,200';   LCT_COL_INDIGO = C'60,60,140';  LCT_COL_INDIGO_DIM = C'232,232,244';
      LCT_COL_PANEL = C'240,240,246';  LCT_COL_STEEL = C'110,116,130';
      LCT_COL_ZONE_FILL = C'222,228,244'; LCT_COL_ZONE_ENTRY = C'196,208,238';
      LCT_COL_FVG_UP = C'214,238,226';  LCT_COL_FVG_DN = C'246,220,222';
      LCT_COL_SIM_BUY = C'20,110,220'; LCT_COL_SIM_SELL = C'200,40,40'; LCT_COL_SIM_SL = C'210,105,30';
      LCT_COL_SIM_TGT = C'190,150,0';  LCT_COL_SIM_ZONE = C'206,209,216';
     }
  }

//--- role de chaque couleur -----------------------------------------
#define LCT_COL_ZONE_VALID  LCT_COL_BLAZE      // zone validee
#define LCT_COL_ZONE_IDLE   LCT_COL_BLAZE_DIM  // zone touchee (tirets) ou vierge (pointilles)
#define LCT_COL_ZONE_BROKEN LCT_COL_MVS_DIM    // zone cassee
#define LCT_COL_CONFLUENCE  LCT_COL_WINGS      // zone validee dans un groupe de confluence
#define LCT_COL_INDUCEMENT  LCT_COL_GOLD       // ligne d'inducement
#define LCT_COL_IMBALANCE   LCT_COL_VARIS      // imbalance
#define LCT_COL_TRENDLINE   LCT_COL_ARMOR      // trendline

//+------------------------------------------------------------------+
//| Applique la palette au graphique et sait la retirer : les        |
//| couleurs d'origine sont memorisees puis restituees.              |
//+------------------------------------------------------------------+
class CLctTheme
  {
private:
   bool  m_saved;
   long  m_chart;
   int   m_props[12];
   long  m_orig[12];
   long  m_mode;
   long  m_grid;

public:
   CLctTheme() : m_saved(false), m_chart(0), m_mode(0), m_grid(0)
     {
      m_props[0]  = CHART_COLOR_BACKGROUND;
      m_props[1]  = CHART_COLOR_FOREGROUND;
      m_props[2]  = CHART_COLOR_GRID;
      m_props[3]  = CHART_COLOR_CHART_UP;
      m_props[4]  = CHART_COLOR_CHART_DOWN;
      m_props[5]  = CHART_COLOR_CANDLE_BULL;
      m_props[6]  = CHART_COLOR_CANDLE_BEAR;
      m_props[7]  = CHART_COLOR_CHART_LINE;
      m_props[8]  = CHART_COLOR_BID;
      m_props[9]  = CHART_COLOR_ASK;
      m_props[10] = CHART_COLOR_VOLUME;
      m_props[11] = CHART_COLOR_STOP_LEVEL;
      for(int i = 0; i < 12; i++)
         m_orig[i] = 0;
     }

   void Apply(const long chart)
     {
      m_chart = chart;
      if(!m_saved)
        {
         for(int i = 0; i < 12; i++)
            m_orig[i] = ChartGetInteger(chart, (ENUM_CHART_PROPERTY_INTEGER)m_props[i]);
         m_mode  = ChartGetInteger(chart, CHART_MODE);
         m_grid  = ChartGetInteger(chart, CHART_SHOW_GRID);
         m_saved = true;
        }

      color cols[12];
      cols[0]  = LCT_COL_NIGHT;      // fond
      cols[1]  = LCT_COL_GOLD;       // axes, textes
      cols[2]  = LCT_COL_GOLD_DIM;   // grille
      const color up = LCT_DARK ? LCT_COL_ARMOR : (color)C'38,166,154';   // clair : sarcelle / rouge
      cols[3]  = up;                 // contour bougie haussiere
      cols[4]  = LCT_COL_MVS;        // contour bougie baissiere
      cols[5]  = up;                 // corps haussier
      cols[6]  = LCT_COL_MVS;        // corps baissier
      cols[7]  = LCT_COL_ARMOR;      // graphique en ligne
      cols[8]  = LCT_COL_GOLD;       // bid
      cols[9]  = LCT_COL_GOLD;       // ask
      cols[10] = LCT_COL_BLAZE_DIM;  // volumes
      cols[11] = LCT_COL_MVS;        // niveaux de stop

      for(int i = 0; i < 12; i++)
         ChartSetInteger(chart, (ENUM_CHART_PROPERTY_INTEGER)m_props[i], cols[i]);
      ChartSetInteger(chart, CHART_MODE, CHART_CANDLES);
      ChartSetInteger(chart, CHART_SHOW_GRID, false);
     }

   void Restore()
     {
      if(!m_saved)
         return;
      for(int i = 0; i < 12; i++)
         ChartSetInteger(m_chart, (ENUM_CHART_PROPERTY_INTEGER)m_props[i], m_orig[i]);
      ChartSetInteger(m_chart, CHART_MODE, m_mode);
      ChartSetInteger(m_chart, CHART_SHOW_GRID, m_grid);
      m_saved = false;
     }
  };

#endif // LCT_THEME_MQH
//+------------------------------------------------------------------+
