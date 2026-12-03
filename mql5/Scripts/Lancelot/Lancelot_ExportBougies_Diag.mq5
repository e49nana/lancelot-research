//+------------------------------------------------------------------+
//|                              Lancelot_ExportBougies_Diag.mq5     |
//|                                                 AlgoSphere Quant |
//|                                                                  |
//|  Diagnostic du verdict EURUSD (09.11.2026) : bougies EURUSD      |
//|  de 2019 au 30.04.2026 (la reserve reste intacte).               |
//|  A lancer une fois : glisser sur n'importe quel graphique.       |
//|  Fichiers : dossier des donnees > MQL5 > Files > Lancelot_bougies|
//|  (un fichier par marche et par unite, plus _resume.csv).         |
//|  Le script ne passe aucun ordre.                                 |
//+------------------------------------------------------------------+
#property copyright   "AlgoSphere Quant"
#property version     "1.10"
#property description "Export des bougies EURUSD 2019-2026 pour le diagnostic du verdict"
#property script_show_inputs

input string   InpSymbols = "EURUSD"; // Marches (nom de base ; le nom exact du courtier est cherche)
input datetime InpFromW1  = D'2015.01.01';   // W1 depuis
input datetime InpFromD1  = D'2018.01.01';   // D1 depuis
input datetime InpFromH4  = D'2018.06.01';   // H4 depuis
input datetime InpFromH1  = D'2018.06.01';   // H1 depuis
input datetime InpFromM30 = D'2026.04.01';   // M30 depuis
input datetime InpFromM15 = D'2026.04.01';   // M15 depuis
input datetime InpFromM5  = D'2018.12.01';   // M5 depuis
input datetime InpTo      = D'2026.05.01'; // Jusqu'a (0 = maintenant) ; 01.05.2026 : la reserve reste intacte

#define EXP_FOLDER "Lancelot_bougies_diag"
#define EXP_DIR    "Lancelot_bougies_diag\\"

//+------------------------------------------------------------------+
string TfName(const ENUM_TIMEFRAMES tf)
  {
   switch(tf)
     {
      case PERIOD_W1:
         return("W1");
      case PERIOD_D1:
         return("D1");
      case PERIOD_H4:
         return("H4");
      case PERIOD_H1:
         return("H1");
      case PERIOD_M30:
         return("M30");
      case PERIOD_M15:
         return("M15");
      case PERIOD_M5:
         return("M5");
     }
   return(EnumToString(tf));
  }

string Upper(const string s)
  {
   string u = s;
   StringToUpper(u);
   return(u);
  }

// autres noms courants chez les courtiers (le premier trouve gagne)
string Aliases(const string base)
  {
   if(base == "USOIL")
      return("USOIL,WTI,XTIUSD,USOUSD,USCRUDE,CRUDEOIL,CRUDE");
   if(base == "XAUUSD")
      return("XAUUSD,GOLD");
   if(base == "XAGUSD")
      return("XAGUSD,SILVER");
   if(base == "BTCUSD")
      return("BTCUSD,BITCOIN,BTCUSDT");
   return(base);
  }

// nom exact du symbole chez le courtier : nom identique d'abord, puis un nom qui
// commence par le nom cherche (suffixes du courtier : EURUSD.r, XAUUSDm, ...)
string FindSymbol(const string base)
  {
   string al[];
   const int na = StringSplit(Aliases(base), ',', al);
   const int total = SymbolsTotal(false);
   for(int a = 0; a < na; a++)
     {
      const string want = Upper(al[a]);
      for(int i = 0; i < total; i++)
        {
         const string s = SymbolName(i, false);
         if(Upper(s) == want)
            return(s);
        }
      for(int i = 0; i < total; i++)
        {
         const string s = SymbolName(i, false);
         if(StringFind(Upper(s), want) == 0)
            return(s);
        }
     }
   return("");
  }

// bougies de from a to ; attend que MT5 telecharge l'historique manquant
int LoadRates(const string sym, const ENUM_TIMEFRAMES tf, const datetime from, const datetime to, MqlRates &r[])
  {
   int got = -1, last = -2, stable = 0;
   for(int k = 0; k < 240 && !IsStopped(); k++)   // 1.10 : jusqu'a 2 minutes (M5 depuis 2019)
     {
      ResetLastError();
      got = CopyRates(sym, tf, from, to, r);
      if(got > 0 && r[0].time <= from + 7 * 86400)
         break;                                  // debut atteint (a un week-end pres)
      if(got == last)
         stable++;
      else
         stable = 0;
      if(got > 0 && stable >= 12)
         break;                                  // plus rien n'arrive : le courtier n'a pas plus ancien
      last = got;
      Sleep(500);
     }
   return(got);
  }

bool WriteCsv(const string file, const MqlRates &r[], const int n, const int dg)
  {
   const int h = FileOpen(file, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE)
      return(false);
   FileWriteString(h, "time;open;high;low;close;tick_volume;spread\r\n");
   for(int i = 0; i < n; i++)
      FileWriteString(h, TimeToString(r[i].time, TIME_DATE | TIME_MINUTES) + ";" +
                      DoubleToString(r[i].open, dg) + ";" + DoubleToString(r[i].high, dg) + ";" +
                      DoubleToString(r[i].low, dg) + ";" + DoubleToString(r[i].close, dg) + ";" +
                      IntegerToString(r[i].tick_volume) + ";" + IntegerToString(r[i].spread) + "\r\n");
   FileClose(h);
   return(true);
  }

//+------------------------------------------------------------------+
void OnStart()
  {
   const datetime to = (InpTo > 0) ? InpTo : TimeCurrent() + 60;
   const ENUM_TIMEFRAMES tfs[7] = {PERIOD_W1, PERIOD_D1, PERIOD_H4, PERIOD_H1, PERIOD_M30, PERIOD_M15, PERIOD_M5};
   datetime frm[7];
   frm[0] = InpFromW1;
   frm[1] = InpFromD1;
   frm[2] = InpFromH4;
   frm[3] = InpFromH1;
   frm[4] = InpFromM30;
   frm[5] = InpFromM15;
   frm[6] = InpFromM5;

   string bases[];
   const int nb = StringSplit(InpSymbols, ',', bases);
   if(nb <= 0)
     {
      Print("Lancelot export : aucun marche dans l'input Marches.");
      return;
     }

   FolderCreate(EXP_FOLDER);
   const string sum_name = EXP_DIR + "_resume.csv";
   const int hs = FileOpen(sum_name, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(hs == INVALID_HANDLE)
     {
      Print("Lancelot export : impossible d'ecrire ", sum_name, " (erreur ", GetLastError(), ")");
      return;
     }
   // decalage de l'heure du serveur sur GMT, arrondi a la demi-heure (pour caler les heures des captures)
   const double gmt = MathRound((double)(TimeTradeServer() - TimeGMT()) / 1800.0) / 2.0;
   FileWriteString(hs, "# courtier;" + AccountInfoString(ACCOUNT_COMPANY) + "\r\n");
   FileWriteString(hs, "# serveur;" + AccountInfoString(ACCOUNT_SERVER) + "\r\n");
   FileWriteString(hs, "# heure serveur - GMT (h);" + DoubleToString(gmt, 1) + "\r\n");
   FileWriteString(hs, "# export;" + TimeToString(TimeCurrent(), TIME_DATE | TIME_MINUTES) + "\r\n");
   FileWriteString(hs, "marche;symbole;unite;bougies;premiere;derniere;complet;digits;point;tick_size;contrat;spread_moyen;fichier\r\n");

   int    files = 0, missing = 0, partial = 0;
   string miss = "";
   for(int b = 0; b < nb && !IsStopped(); b++)
     {
      string base = bases[b];
      StringTrimLeft(base);
      StringTrimRight(base);
      if(base == "")
         continue;
      const string ub  = Upper(base);
      const string sym = FindSymbol(ub);
      if(sym == "")
        {
         missing++;
         miss += (miss == "" ? "" : ", ") + base;
         FileWriteString(hs, ub + ";absent chez le courtier;;;;;;;;;;;\r\n");
         continue;
        }
      SymbolSelect(sym, true);
      const int    dg = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      const double pt = SymbolInfoDouble(sym, SYMBOL_POINT);
      const double ts = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
      const double cs = SymbolInfoDouble(sym, SYMBOL_TRADE_CONTRACT_SIZE);
      for(int t = 0; t < 7 && !IsStopped(); t++)
        {
         Comment("Lancelot export : ", sym, " ", TfName(tfs[t]), " (marche ", b + 1, " sur ", nb, ")");
         MqlRates r[];
         const int    n    = LoadRates(sym, tfs[t], frm[t], to, r);
         const string file = EXP_DIR + ub + "_" + TfName(tfs[t]) + ".csv";
         if(n <= 0)
           {
            partial++;
            FileWriteString(hs, ub + ";" + sym + ";" + TfName(tfs[t]) + ";0;;;non;" + IntegerToString(dg) + ";;;;;\r\n");
            continue;
           }
         double spr = 0.0;
         for(int i = 0; i < n; i++)
            spr += r[i].spread;
         spr /= n;
         const bool full = (r[0].time <= frm[t] + 7 * 86400);
         if(!full)
            partial++;
         if(WriteCsv(file, r, n, dg))
            files++;
         FileWriteString(hs, ub + ";" + sym + ";" + TfName(tfs[t]) + ";" + IntegerToString(n) + ";" +
                         TimeToString(r[0].time, TIME_DATE | TIME_MINUTES) + ";" +
                         TimeToString(r[n - 1].time, TIME_DATE | TIME_MINUTES) + ";" +
                         (full ? "oui" : "non") + ";" + IntegerToString(dg) + ";" + DoubleToString(pt, dg) + ";" +
                         DoubleToString(ts, dg) + ";" + DoubleToString(cs, 2) + ";" + DoubleToString(spr, 1) + ";" +
                         file + "\r\n");
        }
     }
   FileClose(hs);
   Comment("");

   const string where = "dossier des donnees > MQL5 > Files > " + EXP_FOLDER;
   Print("Lancelot export : ", files, " fichiers dans ", where,
         (missing > 0 ? " ; absents : " + miss : ""), (partial > 0 ? " ; incomplets : " + IntegerToString(partial) : ""));
   MessageBox("Export termine : " + IntegerToString(files) + " fichiers.\n" + where +
              (missing > 0 ? "\nAbsents chez le courtier : " + miss : "") +
              (partial > 0 ? "\nIncomplets : " + IntegerToString(partial) + " (voir _resume.csv)" : "") +
              "\n\nCompresse le dossier " + EXP_FOLDER + " pour l'analyse.",
              "Lancelot", MB_OK | MB_ICONINFORMATION);
  }
//+------------------------------------------------------------------+
