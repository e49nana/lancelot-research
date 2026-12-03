//+------------------------------------------------------------------+
//|                                            LCT_Fundamental.mqh   |
//|                                                       Lancelot   |
//|                                                                  |
//|  Analyse fondamentale : calendrier, score par devise,            |
//|  correlations entre marches.                                     |
//|                                                                  |
//|   F1 CALENDRIER   annonces de la semaine par devise suivie :     |
//|                   precedent, prevision, compte a rebours         |
//|   F2 SURPRISES    score par devise : publications recentes,      |
//|                   favorables ou defavorables a la devise selon   |
//|                   MT5 (impact_type), ponderees par importance.   |
//|                   Biais d'une paire = score base - score cotation|
//|   F3 TAUX         derniere decision de taux par devise, ecart    |
//|                   de taux d'une paire ; ton des banques          |
//|                   centrales saisi a la main                      |
//|   F4 CORRELATIONS correlation glissante entre symboles,          |
//|                   ruptures, climat de marche (prudent/optimiste) |
//|                                                                  |
//|  Refonte du 23.10 (D7, R5) : AssetBias() donne la lecture par    |
//|  marche ; le plan du jour en garde une photo. EURUSD : l'ecart   |
//|  de score doit confirmer ; or et petrole : le score du dollar ne |
//|  doit pas contredire ; BTCUSD, Boom 1000, testeur : sans objet.  |
//|  Pas de chiffres dans la methode (N3) : seuils en inputs.        |
//+------------------------------------------------------------------+
#ifndef LCT_FUNDAMENTAL_MQH
#define LCT_FUNDAMENTAL_MQH

#define FND_MAX_CUR   16
#define FND_MAX_SYM   32
#define FND_WEEK_MAX  8

struct LctFundConfig
  {
   int             LookbackDays;    // F2 : fenetre des publications prises en compte
   int             WeightHigh;      // F2 : poids d'une annonce a fort impact
   int             WeightMod;       // F2 : poids d'une annonce a impact moyen
   bool            Decay;           // F2 : les publications anciennes pesent moins
   double          BiasThreshold;   // F2 : ecart de score minimal pour un biais
   string          Tone;            // F3 : "USD=+1;EUR=0;JPY=-1" (restrictif +1, accommodant -1)
   double          ToneWeight;      // F3 : poids du ton dans le score (0 = affichage seul)
   ENUM_TIMEFRAMES CorrTF;          // F4
   int             CorrBars;        // F4 : fenetre longue
   int             CorrShort;       // F4 : fenetre courte (detection de rupture)
   double          CorrStrong;      // F4 : seuil de correlation forte (cours : 0,70)
   double          CorrBreak;       // F4 : ecart court / long qui signale une rupture
   string          RiskProxies;     // F4 : "XAUUSD=-1;USDJPY=+1" (+1 = monte quand le marche est optimiste)
   int             RiskBars;        // F4 : nombre de bougies D1 pour le climat
   ENUM_CALENDAR_EVENT_IMPORTANCE WeekImportance; // F1
  };

struct LctFundCur
  {
   string   code;
   double   score;      // F2 : -1 (defavorable) a +1 (favorable)
   int      n_events;   // publications prises en compte
   string   last_txt;   // derniere publication marquante
   double   rate;       // F3 : taux directeur (EMPTY_VALUE si inconnu)
   double   rate_prev;
   datetime rate_time;
   int      tone;       // F3 : ton saisi
  };

struct LctFundEvent
  {
   datetime time;
   string   cur;
   string   name;
   string   forecast;
   string   previous;
   int      importance;
  };

//+------------------------------------------------------------------+
class CLctFundamental
  {
private:
   LctFundConfig m_cfg;
   string        m_syms[];
   datetime      m_cal_time;
   datetime      m_corr_bar;
   string        m_alerted[];   // ruptures deja signalees aujourd'hui
   bool          m_corr_fail;   // historique incomplet : nouveau calcul dans 60 s
   ulong            m_ev_id[];  // cache des evenements du calendrier
   MqlCalendarEvent m_ev[];
   datetime      m_corr_try;
   bool          m_cal_ok;      // le calendrier a pu etre lu (F1, F2)

public:
   LctFundCur    m_cur[];
   LctFundEvent  m_week[];
   double        m_corr[FND_MAX_SYM][FND_MAX_SYM];
   double        m_corr_s[FND_MAX_SYM][FND_MAX_SYM];
   int           m_nsym;
   double        m_climate;     // -1 prudent .. +1 optimiste
   int           m_climate_n;   // proxies disponibles
   int           m_corr_ver;    // incremente a chaque nouveau calcul des correlations

   //+---------------------------------------------------------------+
   void Init(const LctFundConfig &cfg, const string &syms[])
     {
      m_cfg      = cfg;
      m_cal_time = 0;
      m_corr_bar = 0;
      m_corr_try = 0;
      m_corr_ver = 0;
      m_corr_fail = false;
      m_cal_ok   = false;
      m_climate  = 0.0;
      m_climate_n = 0;
      ArrayResize(m_alerted, 0);
      m_nsym = MathMin(ArraySize(syms), FND_MAX_SYM);
      ArrayResize(m_syms, m_nsym);
      for(int i = 0; i < m_nsym; i++)
         m_syms[i] = syms[i];
      for(int a = 0; a < FND_MAX_SYM; a++)
         for(int b = 0; b < FND_MAX_SYM; b++)
           { m_corr[a][b] = 0.0; m_corr_s[a][b] = 0.0; }

      //--- devises suivies : base et cotation de chaque symbole
      ArrayResize(m_cur, 0);
      for(int i = 0; i < m_nsym; i++)
        {
         AddCur(SymbolInfoString(m_syms[i], SYMBOL_CURRENCY_BASE));
         AddCur(SymbolInfoString(m_syms[i], SYMBOL_CURRENCY_PROFIT));
        }
      AddCur("USD");                 // or et petrole : confirmes par le dollar (R5)
     }

   void AddCur(const string c)
     {
      if(StringLen(c) != 3 || ArraySize(m_cur) >= FND_MAX_CUR)
         return;
      for(int i = 0; i < ArraySize(m_cur); i++)
         if(m_cur[i].code == c)
            return;
      const int n = ArraySize(m_cur);
      ArrayResize(m_cur, n + 1);
      m_cur[n].code      = c;
      m_cur[n].score     = 0.0;
      m_cur[n].n_events  = 0;
      m_cur[n].last_txt  = "";
      m_cur[n].rate      = EMPTY_VALUE;
      m_cur[n].rate_prev = EMPTY_VALUE;
      m_cur[n].rate_time = 0;
      m_cur[n].tone      = ParseTone(c);
     }

   int CurIndex(const string c)
     {
      for(int i = 0; i < ArraySize(m_cur); i++)
         if(m_cur[i].code == c)
            return(i);
      return(-1);
     }

   int SymIndex(const string s)
     {
      for(int i = 0; i < m_nsym; i++)
         if(m_syms[i] == s)
            return(i);
      return(-1);
     }

   int ParseTone(const string c)
     {
      string items[];
      const int n = StringSplit(m_cfg.Tone, ';', items);
      for(int i = 0; i < n; i++)
        {
         string kv[];
         if(StringSplit(items[i], '=', kv) != 2)
            continue;
         string k = kv[0], v = kv[1];
         StringTrimLeft(k); StringTrimRight(k);
         StringTrimLeft(v); StringTrimRight(v);
         if(k != c)
            continue;
         if(StringGetCharacter(v, 0) == '+')
            v = StringSubstr(v, 1);
         const long t = StringToInteger(v);
         return(t > 0 ? 1 : (t < 0 ? -1 : 0));
        }
      return(0);
     }

   //================================================================//
   //   F1 + F2 + F3 : lecture du calendrier (toutes les 15 min)     //
   //================================================================//
   // evenements resolus une seule fois (CalendarEventById est lent)
   bool EventCached(const ulong id, MqlCalendarEvent &ev)
     {
      for(int i = 0; i < ArraySize(m_ev_id); i++)
         if(m_ev_id[i] == id)
           { ev = m_ev[i]; return(true); }
      if(!CalendarEventById(id, ev))
         return(false);
      const int n = ArraySize(m_ev_id);
      ArrayResize(m_ev_id, n + 1);
      ArrayResize(m_ev, n + 1);
      m_ev_id[n] = id;
      m_ev[n] = ev;
      return(true);
     }

   bool IsRateDecision(const MqlCalendarEvent &ev)
     {
      string code = ev.event_code, name = ev.name;
      StringToLower(code);
      StringToLower(name);
      return(StringFind(code, "interest-rate-decision") >= 0 ||
             StringFind(name, "interest rate decision") >= 0 ||
             StringFind(name, "rate decision") >= 0);
     }

   string Num(const double v, const int digits)
     {
      return(DoubleToString(v, MathMax(0, MathMin(digits, 3))));
     }

   bool RefreshCalendar(const bool force = false)
     {
      if(MQLInfoInteger(MQL_TESTER))
         return(false);
      if(!force && TimeCurrent() - m_cal_time < 900)
         return(false);
      m_cal_time = TimeCurrent();

      const datetime now  = TimeCurrent();
      const datetime from = now - (datetime)(MathMax(m_cfg.LookbackDays, 120) * 86400);
      const datetime to   = now + 7 * 86400;
      ArrayResize(m_week, 0);
      bool read = false;

      for(int c = 0; c < ArraySize(m_cur); c++)
        {
         MqlCalendarValue vals[];
         CalendarValueHistory(vals, from, to, NULL, m_cur[c].code);
         const int nv = ArraySize(vals);       // le nombre se lit dans le tableau
         if(nv > 0)
            read = true;

         double sum = 0.0, wsum = 0.0;
         int    used = 0;
         datetime last_t = 0;
         m_cur[c].last_txt = "";         // une publication sortie de la fenetre ne reste pas affichee

         for(int v = 0; v < nv; v++)
           {
            MqlCalendarEvent ev;
            if(!EventCached(vals[v].event_id, ev))
               continue;

            //--- F3 : derniere decision de taux publiee
            if(IsRateDecision(ev) && vals[v].time <= now && vals[v].HasActualValue() &&
               vals[v].time >= m_cur[c].rate_time)
              {
               m_cur[c].rate      = vals[v].GetActualValue();
               m_cur[c].rate_prev = vals[v].HasPreviousValue() ? vals[v].GetPreviousValue() : EMPTY_VALUE;
               m_cur[c].rate_time = vals[v].time;
              }

            //--- F1 : annonces a venir de la semaine
            if(vals[v].time > now && ev.importance >= m_cfg.WeekImportance)
              {
               const int n = ArraySize(m_week);
               ArrayResize(m_week, n + 1);
               m_week[n].time       = vals[v].time;
               m_week[n].cur        = m_cur[c].code;
               m_week[n].name       = ev.name;
               m_week[n].forecast   = vals[v].HasForecastValue() ? Num(vals[v].GetForecastValue(), (int)ev.digits) : "-";
               m_week[n].previous   = vals[v].HasPreviousValue() ? Num(vals[v].GetPreviousValue(), (int)ev.digits) : "-";
               m_week[n].importance = (int)ev.importance;
               continue;
              }

            //--- F2 : publication passee, dans la fenetre, avec un sens
            if(vals[v].time > now || vals[v].time < now - (datetime)(m_cfg.LookbackDays * 86400))
               continue;
            if(vals[v].impact_type == CALENDAR_IMPACT_NA)
               continue;
            int w = 0;
            if(ev.importance == CALENDAR_IMPORTANCE_HIGH)
               w = m_cfg.WeightHigh;
            else
               if(ev.importance == CALENDAR_IMPORTANCE_MODERATE)
                  w = m_cfg.WeightMod;
            if(w <= 0)
               continue;

            double wt = w;
            if(m_cfg.Decay && m_cfg.LookbackDays > 0)
               wt *= 1.0 - 0.5 * (double)(now - vals[v].time) / (m_cfg.LookbackDays * 86400.0);

            // Regle de la methode (20.10) : on compare l'actuel au consensus et au
            // precedent, en chiffres. MT5 dit si "actuel > consensus" est bon
            // ou mauvais pour la devise (impact_type) ; on en deduit le sens
            // de lecture de l'indicateur, puis on juge aussi l'actuel contre
            // le precedent. Surprise + dynamique, chacune -1 / 0 / +1.
            if(!vals[v].HasActualValue() || !vals[v].HasForecastValue())
               continue;
            const double act = vals[v].GetActualValue();
            const double fc  = vals[v].GetForecastValue();
            if(act == fc)
               continue;
            const double impact  = (vals[v].impact_type == CALENDAR_IMPACT_POSITIVE) ? 1.0 : -1.0;
            const double reading = impact * (act > fc ? 1.0 : -1.0);   // +1 : "plus" est bon pour la devise
            const double surprise = impact;
            double momentum = 0.0;
            if(vals[v].HasPreviousValue())
              {
               const double prev = vals[v].GetPreviousValue();
               if(act != prev)
                  momentum = reading * (act > prev ? 1.0 : -1.0);
              }
            const double sgn = (surprise + momentum) / 2.0;
            sum  += sgn * wt;
            wsum += wt;
            used++;
            if(vals[v].time >= last_t && ev.importance == CALENDAR_IMPORTANCE_HIGH)
              {
               last_t = vals[v].time;
               m_cur[c].last_txt = ev.name + " " + Num(act, (int)ev.digits) + " (cons. " + Num(fc, (int)ev.digits) +
                                   (vals[v].HasPreviousValue() ? ", prec. " + Num(vals[v].GetPreviousValue(), (int)ev.digits) : "") + ")" +
                                   (sgn > 0 ? " +" : (sgn < 0 ? " -" : " ="));
              }
           }

         m_cur[c].score    = (wsum > 0.0) ? sum / wsum : 0.0;
         m_cur[c].n_events = used;
        }

      m_cal_ok = read;
      //--- F1 : tri chronologique
      for(int a = 1; a < ArraySize(m_week); a++)
        {
         LctFundEvent tmp = m_week[a];
         int b = a - 1;
         while(b >= 0 && m_week[b].time > tmp.time)
           { m_week[b + 1] = m_week[b]; b--; }
         m_week[b + 1] = tmp;
        }
      return(true);
     }

   //================================================================//
   //   BIAIS SUGGERE D'UN SYMBOLE                                   //
   //================================================================//
   double CurScore(const string c)
     {
      const int i = CurIndex(c);
      if(i < 0)
         return(0.0);
      return(m_cur[i].score + m_cfg.ToneWeight * m_cur[i].tone);
     }

   // +1 achat, -1 vente, 0 neutre ou non applicable
   int SuggestedBias(const string sym, double &diff)
     {
      const string b = SymbolInfoString(sym, SYMBOL_CURRENCY_BASE);
      const string q = SymbolInfoString(sym, SYMBOL_CURRENCY_PROFIT);
      diff = 0.0;
      if(b == q)                     // indice, action : pas de paire de devises
         return(0);
      diff = CurScore(b) - CurScore(q);
      if(MathAbs(diff) < m_cfg.BiasThreshold)
         return(0);
      return(diff > 0 ? 1 : -1);
     }

   bool CalOk() const { return(m_cal_ok); }

   //--- D7, R5 : lecture du fondamental selon le marche, au moment du plan.
   //    mode 0 (paire) : sens suggere par l'ecart de score des deux devises ;
   //    mode 1 (or, petrole) : inverse du dollar : un dollar fort (score >=
   //    seuil) donne -1 (contredit un achat), un dollar faible +1 ;
   //    mode 2 : technique seul (0). ok : calendrier lu.
   int AssetBias(const string sym, const int mode, double &val, bool &ok)
     {
      val = 0.0;
      ok  = m_cal_ok && !MQLInfoInteger(MQL_TESTER);
      if(mode == 2 || !ok)
         return(0);
      if(mode == 0)
         return(SuggestedBias(sym, val));
      val = CurScore("USD");
      if(val >= m_cfg.BiasThreshold)
         return(-1);
      if(val <= -m_cfg.BiasThreshold)
         return(1);
      return(0);
     }

   // ecart de taux base - cotation (EMPTY_VALUE si inconnu)
   double RateDiff(const string sym)
     {
      const int b = CurIndex(SymbolInfoString(sym, SYMBOL_CURRENCY_BASE));
      const int q = CurIndex(SymbolInfoString(sym, SYMBOL_CURRENCY_PROFIT));
      if(b < 0 || q < 0 || m_cur[b].rate == EMPTY_VALUE || m_cur[q].rate == EMPTY_VALUE)
         return(EMPTY_VALUE);
      return(m_cur[b].rate - m_cur[q].rate);
     }

   //================================================================//
   //   F4 : CORRELATIONS (a chaque nouvelle bougie de CorrTF)       //
   //================================================================//
   // rendements logarithmiques alignes sur les heures communes
   double Correlation(const string a, const string b, const int bars)
     {
      MqlRates ra[], rb[];
      ArraySetAsSeries(ra, false);
      ArraySetAsSeries(rb, false);
      const int na = CopyRates(a, m_cfg.CorrTF, 1, bars + 40, ra);
      const int nb = CopyRates(b, m_cfg.CorrTF, 1, bars + 40, rb);
      if(na < 20 || nb < 20)
        {
         m_corr_fail = true;
         return(0.0);
        }

      double xa[], xb[];
      ArrayResize(xa, 0, bars);
      ArrayResize(xb, 0, bars);
      int i = 0, j = 0;
      double pa = 0.0, pb = 0.0;
      bool have = false;
      while(i < na && j < nb)
        {
         if(ra[i].time < rb[j].time)
           { i++; continue; }
         if(ra[i].time > rb[j].time)
           { j++; continue; }
         if(have && pa > 0.0 && pb > 0.0 && ra[i].close > 0.0 && rb[j].close > 0.0)
           {
            const int n = ArraySize(xa);
            ArrayResize(xa, n + 1, bars);
            ArrayResize(xb, n + 1, bars);
            xa[n] = MathLog(ra[i].close / pa);
            xb[n] = MathLog(rb[j].close / pb);
           }
         pa = ra[i].close;
         pb = rb[j].close;
         have = true;
         i++;
         j++;
        }

      int n = ArraySize(xa);
      const int start = MathMax(0, n - bars);
      n -= start;
      if(n < 10)
         return(0.0);

      double ma = 0.0, mb = 0.0;
      for(int k = start; k < start + n; k++)
        { ma += xa[k]; mb += xb[k]; }
      ma /= n; mb /= n;
      double sab = 0.0, saa = 0.0, sbb = 0.0;
      for(int k = start; k < start + n; k++)
        {
         sab += (xa[k] - ma) * (xb[k] - mb);
         saa += (xa[k] - ma) * (xa[k] - ma);
         sbb += (xb[k] - mb) * (xb[k] - mb);
        }
      if(saa <= 0.0 || sbb <= 0.0)
         return(0.0);
      return(sab / MathSqrt(saa * sbb));
     }

   // retourne la liste des ruptures nouvellement detectees (vide sinon)
   string RefreshCorrelations()
     {
      if(m_nsym < 1)
         return("");
      const datetime bar = iTime(m_syms[0], m_cfg.CorrTF, 0);
      if(bar == 0 || (bar == m_corr_bar && !(m_corr_fail && TimeCurrent() - m_corr_try >= 60)))
         return("");
      m_corr_bar  = bar;
      m_corr_try  = TimeCurrent();
      m_corr_fail = false;
      m_corr_ver++;

      string news = "";
      for(int a = 0; a < m_nsym; a++)
         for(int b = a + 1; b < m_nsym; b++)
           {
            const double cl = Correlation(m_syms[a], m_syms[b], m_cfg.CorrBars);
            const double cs = Correlation(m_syms[a], m_syms[b], m_cfg.CorrShort);
            m_corr[a][b] = cl;  m_corr[b][a] = cl;
            m_corr_s[a][b] = cs; m_corr_s[b][a] = cs;

            if(IsBreak(a, b))
              {
               const string id = m_syms[a] + "|" + m_syms[b] + "|" + TimeToString(TimeCurrent(), TIME_DATE);
               bool seen = false;
               for(int k = 0; k < ArraySize(m_alerted); k++)
                  if(m_alerted[k] == id)
                     seen = true;
               if(!seen)
                 {
                  const int n = ArraySize(m_alerted);
                  ArrayResize(m_alerted, n + 1);
                  m_alerted[n] = id;
                  news += (news == "" ? "" : " ; ") + m_syms[a] + "/" + m_syms[b] +
                          " " + DoubleToString(cl, 2) + " -> " + DoubleToString(cs, 2);
                 }
              }
           }

      RefreshClimate();
      return(news);
     }

   bool IsBreak(const int a, const int b)
     {
      return(MathAbs(m_corr[a][b]) >= m_cfg.CorrStrong &&
             MathAbs(m_corr_s[a][b] - m_corr[a][b]) >= m_cfg.CorrBreak);
     }

   double CorrOf(const string a, const string b)
     {
      const int ia = SymIndex(a), ib = SymIndex(b);
      if(ia < 0 || ib < 0 || ia == ib)
         return(0.0);
      return(m_corr[ia][ib]);
     }

   //--- climat : chaque actif refuge ou risque vote selon sa variation
   void RefreshClimate()
     {
      m_climate   = 0.0;
      m_climate_n = 0;
      string items[];
      const int n = StringSplit(m_cfg.RiskProxies, ';', items);
      for(int i = 0; i < n; i++)
        {
         string kv[];
         if(StringSplit(items[i], '=', kv) != 2)
            continue;
         string s = kv[0], v = kv[1];
         StringTrimLeft(s); StringTrimRight(s);
         StringTrimLeft(v); StringTrimRight(v);
         if(StringGetCharacter(v, 0) == '+')
            v = StringSubstr(v, 1);
         const long dir = StringToInteger(v);
         if(dir == 0 || !SymbolSelect(s, true))
            continue;
         double c[];
         if(CopyClose(s, PERIOD_D1, 1, m_cfg.RiskBars + 1, c) != m_cfg.RiskBars + 1 || c[0] <= 0.0)
            continue;
         // CopyClose renvoie du plus ancien au plus recent
         const double ch = (c[m_cfg.RiskBars] - c[0]) / c[0];
         m_climate += (ch > 0 ? 1.0 : (ch < 0 ? -1.0 : 0.0)) * (dir > 0 ? 1.0 : -1.0);
         m_climate_n++;
        }
      if(m_climate_n > 0)
         m_climate /= m_climate_n;
     }

   string Sym(const int i) { return((i >= 0 && i < m_nsym) ? m_syms[i] : ""); }

   string ClimateText()
     {
      if(m_climate_n == 0)
         return("climat : aucun indicateur disponible");
      if(m_climate >= 0.34)
         return("climat : OPTIMISTE (risk-on)");
      if(m_climate <= -0.34)
         return("climat : PRUDENT (risk-off)");
      return("climat : mitige");
     }
  };

#endif // LCT_FUNDAMENTAL_MQH
//+------------------------------------------------------------------+
