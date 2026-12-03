# Lancelot Z01 — analyse complète du système avant refonte (build 22f, 22.10.2026)

> *Publié le 27.11.2026. Le « trader de référence » est le trader discrétionnaire dont la méthode sert de base à Lancelot ; il n'est pas nommé. Sola est l'auteur. Les citations de ses documents sont résumées.*
>
> *Version publique : les définitions des figures, les seuils, l'algorithme de direction et le placement de l'entrée et du stop sont retirés. Les constats et les mesures restent.*

Ce que fait réellement le code, de la lecture du marché à la gestion du trade, confronté à la méthode du trader de référence. Aucune ligne de code modifiée. Chaque constat a été vérifié dans le code par une relecture indépendante (fichier:ligne). Base de travail pour la refonte.

**D'où vient chaque règle**
- **[R]** Le trader de référence l'a dit : questionnaire du 14.10, séance du 20.10, ses documents, propos rapportés par Sola.
- **[R-obs]** Observé sur ses 40 trades et sur son analyse EURUSD du 13.07 ([`2026-10-21-trades-de-reference.md`](2026-10-21-trades-de-reference.md) ; le détail n'est pas publié).
- **[S]** Décision de Sola.
- **[C]** Déduction, à confirmer.

**Gravité** : **bloquant** (fausse le résultat ou empêche de le juger), **important**, **secondaire**.

## En bref

1. **L'exécution est à peu près conforme et petite.** Ordre limite au bord, stop une hauteur au-delà, pas de TP, BE puis stop suiveur, garde-fous : environ 1 300 lignes sur 9 135, soit un septième du code.
2. **Les problèmes sont en amont, dans l'analyse** :
   - aucune sélection des zones : chaque figure devient une zone, sur 6 unités ;
   - ni fraîcheur ni impulsion exigées pour la zone d'entrée ;
   - une direction qui commande tout, mais dont la règle est la nôtre et en est à sa cinquième version ;
   - une confluence purement géométrique ;
   - un ratio 1:3 mesuré contre ce tapis de zones.
3. **Et dans la conception** :
   - pas de plan établi puis exécuté : tout est recalculé toutes les 5 minutes ;
   - six façons de désigner ou de compter « la zone à trader », si bien que ce qu'on voit n'est pas ce qui est exécuté ;
   - trois couches de réglages, dont une peu visible qui reprend le dessus à chaque démarrage ;
   - un simulateur qui passe de vrais ordres hors des règles ;
   - aucun des 15 changements de décision faits depuis le dernier rejeu n'a été rejoué.
4. **Pour l'idée de Sola** (« seulement l'exécution et le suivi à l'écran ») : l'idée est juste pour l'écran. Mais cacher l'analyse ne la rend pas conforme : c'est elle qu'il faut refaire, puis mesurer.

## 1. La chaîne telle que le code l'exécute

| # | Étape | Ce que fait le code | Quand |
|---|---|---|---|
| 1 | Lecture | 6 unités : D1, H4, H1, M30, M15, plus M5 pour l'entrée. Profondeur : 500 bougies, et au moins 20 jours de 24 h (M5 : 5 760 bougies, environ 4 semaines de cotation). Tout est recalculé de zéro (`Rescan`). | À chaque nouvelle bougie de n'importe quelle unité, donc toutes les 5 min, et toutes les 15 min pour le calendrier (`Poll`, Lancelot.mq5:575-596). |
| 2 | Figures | Harami, avalement, double avalement, sur des bougies adjacentes. Aucun seuil par rapport aux bougies voisines (`InpRawMode`) ; restent les proportions internes à chaque figure. Définitions et boîtes retirées de la version publique. | Idem |
| 3 | États | Vierge → touchée → a réagi → cassée (seuils retirés de la version publique). | Idem |
| 4 | Direction | Trendlines de D1, sinon de H4 (algorithme de 22f retiré de la version publique). Le fondamental est affiché seulement. La direction n'est figée que pendant une position. | Idem |
| 5 | Zone d'entrée | Zone vierge du sens de la direction, la plus intérieure d'une confluence de zones emboîtées (critère retiré de la version publique). | Toutes les 5 s |
| 6 | Ordre | Ordre limite ; stop de la règle (retirée de la version publique). Repère 1:3 vers la zone opposée ≥ H1 la plus proche, sinon 3 R ; sous 1:3, signal seulement. Taille pour 1 % des fonds propres. Seconde entrée plus loin dans la zone, même stop, même taille. | Toutes les 5 s |
| 7 | Garde-fous | Rien pendant une annonce (0 min avant, 15 min après). Places : positions + ordres en attente, tous symboles, au plus min(2, 3 − pertes du jour). Corrélation avec les positions ouvertes. Contraintes du courtier. | Toutes les 5 s |
| 8 | Pose | AUTO : ordres GTC, le plus proche du prix d'abord, retirés seulement si leur zone casse. SIGNAL : une alerte par zone, aucun ordre géré. | Toutes les 5 s |
| 9 | Gestion (AUTO seulement) | BE à 1 R, puis stop sous le dernier pivot de l'unité de la zone d'entrée. Aucun objectif posé. | À chaque tick et chaque seconde |
| 10 | Suivi | journal.csv, plan.csv (une ligne par signal ou ordre, bilan à la clôture), track record, Telegram. | Sur événement |

Autour de cette chaîne : 8 panneaux (dont le simulateur), le module fondamental (F1 à F4), la mesure contre le hasard, les imbalances, les inducements, les sessions et les marqueurs HH/HL. Au total 9 135 lignes et 150 inputs en 26 groupes.

## 2. Ce qui est conforme et peut être gardé

- Ordre limite posé à l'avance [R-obs].
- Stop placé comme dans ses trades, marge et spread compris [R-obs ; R, J1] (détail retiré de la version publique).
- Aucun TP ; sortie par le stop déplacé [R-obs] ; BE à 1 R [S, K2].
- Premier retour sur une zone vierge [R-obs] ; deux entrées sur la même zone [R-obs].
- Jamais de nouvel ordre pendant une annonce, les ordres en place sont gardés [R, N1 ; S].
- Risque de 1 % [R, L1]. Arrêt après 3 pertes, BE à part [R, L3 ; le nombre 3 est rangé parmi les réglages de Sola dans LISEZMOI].
- Ordre gardé tant que la zone n'est pas cassée [S] ; direction figée pendant la position [R, N2 ; S].
- Figures lues selon le schéma du trader de référence [R].
- Contrôles du courtier avant envoi, journal, reprise au redémarrage, mode SIGNAL par défaut.

## 3. Problèmes, de l'analyse à la gestion

### 3.1 Rythme

**P1 — Pas de plan, un recalcul permanent. Important.**
- **Référence** : analyse descendante (W1 → D1 → H4 → H1), puis plan, puis attente [R-obs, 13.07]. Plan avant, bilan après [R, O]. Risque fixé avant chaque entrée [R]. Sola veut l'analyse au rythme d'un humain, pas à chaque bougie [S, 21.10].
- **Code** : aucun objet « plan ». Les 6 unités sont refaites de zéro à chaque nouvelle bougie M5 et toutes les 15 minutes, la décision toutes les 5 secondes. Seuls persistent les trendlines intactes (21f), la direction quand une position est ouverte, et les ordres posés.
- **Problème** : la liste des trades possibles change à chaque bougie M5. Le « plan » de plan.csv est écrit au moment du signal, pas avant la séance. Rien ne sépare la préparation, lente, de l'exécution, rapide.

### 3.2 Les zones

**P2 — Aucune sélection des zones. Bloquant.**
- **Référence** : peu de zones long terme : 8 zones D1 sur 9 mois de son EURUSD [R-obs].
- **Code** : `InpRawMode = true`, défaut repris de PatternScope v11, met à zéro les seuils par rapport au corps moyen des bougies voisines (LCT_ZoneEngine.mqh:1850-1853). Restent la coïncidence et les proportions internes à la figure. Toute paire de bougies adjacentes qui forme une figure devient donc une zone, quelle que soit sa taille dans le marché, sur 6 unités.
- **Problème** : un tapis de zones. Les builds 21i à 22f ont filtré l'affichage (vue essentielle, entonnoir de zoom, dédoublonnage) : l'écran s'est allégé, mais la décision lit toujours toutes les zones. Ce que couvrait la validation du trader de référence sur PatternScope (l'indicateur de zones qui a précédé Lancelot) n'est pas documenté [à confirmer] : le dessin d'une figure, ou aussi le choix des figures à garder.

**P3 — Ni impulsion ni fraîcheur. Important.**
- **Référence** : la zone d'entrée vient de l'impulsion des heures précédentes ; elle est tradée au premier retour, dans le sens de cette impulsion [R-obs, 40 trades].
- **Code** : `CandEligible` (LCT_Trade.mqh:834-839) ne regarde que l'état (vierge) et le sens, pas l'unité ni l'âge. Une zone M5 de trois semaines vaut une zone formée il y a deux heures. Ce qui a suivi la formation (impulsion ou non) n'est pas regardé.

**P4 — Le harami. Important.**
- **Référence** : le niveau et le sens du rejet attendu sont donnés par son schéma du 21.10 [R] (retirés de la version publique). Où il pose l'ordre et le stop : non dit.
- **Code** :
  - l'ordre est posé au bord le plus éloigné de la boîte : le prix traverse la boîte avant de l'atteindre ;
  - le stop est une déduction [C, 21n] ;
  - la seconde entrée tombe hors de la boîte, entre la boîte et le stop (P13).
- **Mesure** (panneau MESURE, captures 22e), part des zones qui réagissent, contre des zones tirées au hasard :

  | Figure | Zones réelles | Hasard |
  |---|---|---|
  | Harami | 37 % | 40 % |
  | Avalement | 73 % | 66 % |
  | Double avalement | 89 % | 79 % |
  | Total | 57 % | 54 % |

  Cette mesure porte sur D1 à M15 (M5 en est exclu, alors que c'est là que se trouvent la plupart des zones d'entrée) ; pour le harami, le seuil de réaction et la boîte ne portent pas sur la même bougie.
- **Problème** : le harami, tel qu'il est codé, ne fait pas mieux que le hasard sur les unités mesurées, et sa règle d'ordre est une déduction.

**P5 — Le double avalement : l'ordre n'est pas au niveau dessiné. Important.**
- **Référence** : un niveau précis de la figure [R, 1.4] (retiré de la version publique).
- **Code** : le niveau tombe en général à l'intérieur de la boîte. L'ordre est posé au bord de la boîte, pas au niveau, alors que le graphique trace la ligne au niveau.
- **Problème** : pour cette figure, l'ordre et la ligne affichée ne coïncident pas.

**P6 — Définitions instables. Important.**
Entre le 20.10 et le 21.10 :
- la boîte a changé trois fois (20.10, 21h, 21l), et une quatrième fois pour le harami (21m) ;
- le niveau du harami a changé une fois (21m → 21n) ;
- la règle d'inclusion du harami a changé deux fois (21h → 21n → 21q) ;
- la tolérance de coïncidence a pris trois valeurs (21o, 21p, 21r).

Aucune de ces versions n'a été rejouée (P17).

### 3.3 La direction

**P7 — La règle qui commande tout est la moins sûre. Bloquant.**
- **Référence** : trendlines D1, H4 si D1 est muet [R] ; son analyse EURUSD du 13.07 en donne un exemple [R-obs].
- **Code** : cinq versions en trois jours (21a, 21d, 21f, 21s, 22f), la dernière étant une déduction [C] (`BuildHullLine`, `TrendFromLines` ; algorithmes retirés de la version publique). W1 n'est pas lu.
- **Sans direction, aucun trade.** Au rejeu 21d, D1 n'avait une ligne que 11 jours sur 45. Les captures 22e affichent « aucune direction ».
- **Comportement de l'enveloppe 22f.**
  - En baisse, le premier creux plus haut confirmé après le plus bas crée un support dont l'extrême est plus récent que celui de la résistance : le verdict passe à la hausse, même sous une résistance descendante intacte. En hausse, symétriquement, le premier sommet plus bas confirmé donne la baisse au-dessus d'un support montant intact. L'autre ligne est ignorée.
  - Une ligne enveloppe cassée est recalculée à chaque scan (la règle « les lignes durent » de 21f ne vaut que pour les lignes intactes).
  - Une ligne cassée peut décider de la direction, mais la vue essentielle masque les lignes cassées : la ligne qui décide peut ne pas être à l'écran.
  - À comparer avec sa lecture.
- **Réglage mal rangé** : le groupe d'inputs « Trendlines (affichage seulement) » commande la direction ; `InpTrendAll = false` supprime toutes les lignes, donc toute direction et tout trade.
- **Écart assumé** : le fondamental ne confirme plus (`InpBiasSource = TECH`, 21f), alors que le trader de référence dit qu'il doit confirmer [R, N3 ; S]. Le panneau PLAN écrit pourtant encore « (doit confirmer) ».

**P8 — La direction, les ordres et les positions. Important.**
- **Code** : la direction n'est figée que si une position est ouverte (`UpdateBias`, LCT_Trade.mqh:1394). Quand la direction est nulle, elle prend le sens de n'importe quelle position au numéro magique (:1384-1393), y compris une position ouverte depuis le simulateur.
- **Problème** : un ordre posé dans l'ancienne direction reste en place (règle 21d) ; s'il occupe les places (P14), il bloque le nouveau plan. Et un trade manuel peut fixer la direction du plan.

### 3.4 La zone d'entrée et la confluence

**P9 — Une confluence géométrique. Important.**
- **Référence** : direction sur une grande unité, zone sur une intermédiaire, entrée sur une petite [R] ; la confluence est faite de zones emboîtées [R, E2/E3 ; S]. Ses zones d'entrée sont emboîtées près du prix [R-obs].
- **Code** :
  - la zone d'entrée doit être contenue dans des zones de même sens non cassées (touchées et « a réagi » comprises), toutes comprises dans la plus large d'entre elles ;
  - le décompte des unités ne traite pas les zones M5 comme les autres ;
  - aucune limite d'âge ni de distance ne s'applique aux zones englobantes.
- **Problème** : avec le tapis de zones (P2), un grand corps D1 ou H4 contient souvent des zones de plusieurs unités. Le critère risque donc de laisser passer presque toute zone vierge située dans un grand corps [à mesurer au rejeu : part des zones vierges M5 à M30 qui passent]. Il ne traduit pas « grande unité = direction, intermédiaire = zone ».

**P10 — Le choix entre candidats. Secondaire.**
Toute zone vierge la plus intérieure d'un groupe devient candidate, quelle que soit son unité. En AUTO, la plus proche du prix est posée en premier (`SyncOrders`, LCT_Trade.mqh:1310-1343), sans classement par profondeur d'emboîtement, fraîcheur ou unité.

**P11 — Six façons de désigner ou de compter « la zone à trader ». Bloquant pour la lecture.**
1. `CLctTrader::Process` : la décision réelle (même sens, la plus intérieure, au moins 3 unités).
2. `CLctZoneEngine::Confluence` : le nombre de groupes de la colonne « Confl. » du tableau. Il ignore le sens des zones (LCT_ZoneEngine.mqh:2271-2305) et exclut M5.
3. `ZoomCompute` et `ZoneEssential` (Display) : ce qui est dessiné. Trois zones vierges par unité dans un couloir, sans tenir compte du sens, M5 compris, sur 3 jours en M30 et moins et 10 jours en H1, plus les zones des candidats et celles qui portent un ordre ou une position.
4. `CLctSimulator::Reset` : sans candidat, « la zone la plus probable » selon ses propres critères (la mieux emboîtée, puis la plus proche), sans exiger la plus intérieure ni le minimum d'unités, dans les deux sens s'il n'y a pas de direction. Il ne tourne qu'au démarrage et sur les boutons RÈGLES et SIMULATEUR : il ne suit pas les scans.
5. `CLctSimulator::ShowOne` (trades passés) :
   - la direction d'aujourd'hui est appliquée au passé ;
   - des zones englobantes cassées comptent, le minimum de zones n'est pas vérifié, la zone la plus intérieure et le ratio non plus ;
   - un toucher vaut remplissage (faux pour un harami) ;
   - le résultat est compté au premier atteint de « stop » ou « 3 R », alors que l'EA sortirait par BE puis stop suiveur.
6. La colonne « Emboît. » du panneau ZONES (`ZoneNested`, LCT_Display.mqh:353) : encore un autre décompte.

Ce qui est vu n'est donc pas ce qui est exécuté : d'où « je ne comprends pas laquelle est quoi ».

### 3.5 L'ordre

**P12 — Le 1:3 mesuré contre le tapis. Important.**
- **Référence** : 1:3 exigé [R, Q10]. Il ne pose aucun TP ; les niveaux des zones opposées lui servent de repère [R-obs]. Le niveau contre lequel il mesure le 1:3 n'est pas dit.
- **Code** : le repère est la zone opposée non cassée la plus proche, d'unité H1 ou plus, de tout âge, touchée ou non ; à défaut, 3 R. Sous 1:3 : signal seulement, pas d'ordre [S, K1, à confirmer] (`Build`, LCT_Trade.mqh:1104-1141).
- **Problème** : avec le tapis de zones H1, H4 et D1, une zone opposée est souvent proche.
  - Rejeu lu le 21.10 (build 21a) : 229 candidats sous 1:3 à cause de micro-zones opposées.
  - Rejeu 21d, avec le stop derrière la zone la plus large (21c) : ratio médian 0,85 ([`2026-10-21-trades-de-reference.md`](2026-10-21-trades-de-reference.md)).

  Ses repères sont quelques zones choisies, pas toutes les figures H1.

**P13 — La seconde entrée double le risque. Important.**
- **Référence** : deux entrées sur la même zone dans 8 cas sur 40 [R-obs] ; 1 à 2 % par position [R, L1].
- **Code** : seconde entrée 0,25 hauteur plus loin, même stop, même taille (LCT_Trade.mqh:1330-1341), posée seulement s'il reste une place.
  - Avalement : l'idée porte environ 1,9 % de risque.
  - Harami : environ 1,75 %, et la seconde entrée sort de la boîte, au-delà du bord dont la clôture casse la zone (P4).
- **À confirmer** : partage-t-il son risque entre les deux entrées, ou le double-t-il ?

### 3.6 Garde-fous et pose

**P14 — Les places et la durée de vie des ordres. Bloquant en AUTO.**
- **Référence** : 2 positions [R, L2]. Combien de temps un ordre attend : non dit.
- **Code** :
  - les places comptent positions et ordres en attente, sur tous les symboles : min(2, 3 − pertes du jour) (LCT_Trade.mqh:1291-1300). Une zone avec sa seconde entrée prend les deux places ; après 2 pertes, il n'en reste qu'une ;
  - les ordres sont GTC, retirés seulement si leur zone casse (LCT_Trade.mqh:1254-1283). Ils sont gardés si leur unité manque au scan, et indéfiniment si leur zone sort du scan ;
  - au retrait de l'EA, les ordres ne sont supprimés que si l'input dit AUTO (Lancelot.mq5:531).
- **Problème** :
  - un ordre lointain peut bloquer toute nouvelle prise de position, sur tous les symboles, pendant des jours ;
  - un ordre de l'ancienne direction bloque le nouveau plan (P8) ;
  - les symboles sont servis dans l'ordre de la liste ;
  - la garde de corrélation ne regarde que les positions ouvertes : deux ordres corrélés peuvent être posés et remplis ensemble.

### 3.7 Gestion

**P15 — Le stop suiveur. Important.**
- **Référence** : stop déplacé au-delà de l'entrée, puis de creux en creux. Ses trades font de 3 à 15 R, un seul atteint 35 R [R-obs]. L'unité et le rythme du déplacement ne sont pas dits.
- **Code** :
  - avant 1 R, rien ;
  - à 1 R, stop à l'entrée [S] ;
  - ensuite, stop sous le dernier pivot confirmé de l'unité de la zone d'entrée, lu sur ses 200 dernières bougies [C] (`Manage`, LCT_Trade.mqh:1608-1628). La force du pivot (3 bougies de chaque côté) vient de `InpPivotStrength`, rangé dans le groupe « Inducement » et partagé avec le moteur.
- **Problème** : pour une zone d'entrée M5, le stop suit des pivots M5, soit 15 minutes de chaque côté. C'est très serré au regard de ses gains, et rien n'a été mesuré.

### 3.8 Suivi et mesure

**P16 — Rien ne compare la règle aux trades de référence. Important.**
- MESURE compte les zones qui repartent d'au moins 0,5 corps en 5 bougies avant de casser, contre des zones tirées au hasard. Elle exclut M5 et les touchers pendant une annonce. Elle ne mesure pas la règle de trade : entrée, stop, 1:3, BE, stop suiveur, direction, confluence.
- Le track record et le critère du testeur comptent les trades clos, mais seulement ceux que l'EA a pris : rien ne les confronte aux 40 trades de référence.

**P17 — Rien de ce qui décide n'a été rejoué. Bloquant pour la méthode.**
- **Dernier rejeu** : 21d, lu dans le build 21e. Il tournait avec d'anciens réglages du testeur (plancher de stop à 50 points, stop suiveur actif), donc pas même avec ses propres défauts.
- **Depuis** : 28 builds (21e à 22f), dont 15 ont changé la décision (direction, stop, ordre, boîtes, harami, coïncidence, places). Aucun n'a été rejoué.
- **Seul résultat positif** (20k, +7 055 USD) : il repose sur 9 trades remplis, dont les trois quarts du gain en une journée, avec une autre logique (ordres posés seulement si le stop faisait au moins 50 points, objectif à la zone opposée de toute unité, stop suiveur M15, direction 2 sur 3).
- **Limites du testeur** : pas de calendrier, donc filtre d'annonces et fondamental muets ; il ne lit que les inputs, alors qu'en direct le panneau RÉGLAGES s'y ajoute (P18). Un rejeu ne reproduit donc pas forcément le comportement en direct.

## 4. Problèmes transverses

**P18 — Trois couches de réglages, dont une peu visible. Bloquant pour la fiabilité.**
1. **Les défauts du build.**
2. **Les valeurs d'inputs que MT5 garde sur le graphique** d'une version à l'autre. Sur les captures 22e, c'est ce qui donnait « aucune direction » et le stop de 19,7 pips (`InpBiasSource` et `InpStopOnWidest` restés aux valeurs d'un ancien build), et les niveaux en pointillés (`InpShowRecentPast` resté à oui, et deux trades passés en tirets au lieu d'un).
3. **Le panneau RÉGLAGES.** Ses 13 réglages (dont SIGNAL/AUTO, origine de la direction, ratio, confluence, risque et positions) agissent dès le clic. Ils sont gardés en variables globales du terminal, par symbole, et réappliqués à chaque `OnInit` (Lancelot.mq5:451), même après une modification des inputs, pour tous les symboles de la liste. Le panneau affiche la valeur en vigueur, mais il est replié par défaut et rien n'est signalé au démarrage. Conséquences :
   - un seul clic sur AUTO suffit pour que l'EA redémarre en AUTO alors que l'input dit SIGNAL ; changer l'input ne suffit pas, seul « oublier » (ou `InpResetPanels`) efface ces réglages ;
   - l'avertissement « mode AUTO » au démarrage et la suppression des ordres au retrait lisent l'input, pas le mode en vigueur ;
   - le testeur a ses propres variables globales et ne voit jamais ces réglages.

S'y ajoutent la position et le pliage des panneaux, le thème et le masquage. L'avertissement de 22f ne compare que 12 inputs à leurs défauts.

**P19 — 150 inputs. Important.**
150 inputs en 26 groupes, dont une dizaine sans effet par défaut :
- `InpShowVirgin` : jamais lu ;
- `InpHaramiMotherMult`, `InpEngulfMult`, `InpDblMult`, `InpImbalanceMinGap` : neutralisés par `InpRawMode` ;
- `InpZoneBandRatio` : utile en mode BAND seulement ;
- `InpEssentialNear` : lu par une fonction jamais appelée ;
- `InpSpendAfterReaction` : sans effet avec la source de confluence par défaut ;
- `InpFundNeutralOk` : n'agit qu'avec la direction « technique + fondamental ».

D'autres sont mal rangés : le groupe « Trendlines (affichage seulement) » commande la direction (P7) ; `InpPivotStrength`, dans « Inducement », règle le stop suiveur (P15). Du code mort trompe la lecture : `NearWall`, `ZoneColor`, le champ `fav`. Chaque input est une source d'écart de plus (P18).

**P20 — Le simulateur passe de vrais ordres hors des règles. Important.**
- Le bouton POSER (`ManualOrder`, LCT_Trade.mqh:186-217) envoie de vrais ordres quel que soit le mode : deux ordres limites par défaut (seconde entrée active), soit environ 2 % de risque en un clic ; AU MARCHÉ envoie un ordre au marché. Aucun contrôle de direction, de pertes du jour, de places ni d'annonce.
- En SIGNAL, rien ne gère ni ne retire ces ordres : `Manage` et `SyncOrders` ne tournent qu'en AUTO (LCT_Trade.mqh:1569, 1003-1006). Pas de BE, pas de stop suiveur, pas de retrait sur cassure, pas de suppression au retrait de l'EA. Le commentaire du code annonce pourtant « mêmes gestion (BE, stop de structure) ».
- Un ordre sans zone reçoit le commentaire « LCT|MAN » : pas de stop suiveur, même en AUTO.
- En AUTO, ces ordres prennent les places de Lancelot. Quand la direction est nulle, une position ainsi ouverte fixe la direction du plan (P8).
- L'en-tête du simulateur, le commentaire de `InpSimulator` et LISEZMOI disent encore « aucun ordre ».

**P21 — Le document est en retard sur le code. Secondaire.**
LISEZMOI.md affirme encore, à tort :
- que la direction est un vote « 2 sur 3 » confirmé par le fondamental (et que le PLAN montre « trois signaux ») ;
- qu'en AUTO les ordres sont supprimés quand la zone n'est plus candidate, à l'annonce ou après 3 pertes : le code ne les retire que sur cassure ;
- que les ordres sont retirés hors session : ils sont gardés ;
- que les ordres en attente sont supprimés au retrait : seulement si l'input dit AUTO ;
- que le simulateur ne passe aucun ordre ;
- qu'il y a cinq panneaux, un simulateur « score sur 6 » (il en a 8 ailleurs dans le même document), un stop « derrière la plus large » (J1).

Il se contredit aussi lui-même (« rien n'est annulé » d'un côté, ordres supprimés de l'autre). La source de vérité n'est plus le document.

**P22 — Le calcul. Secondaire.**
Toutes les 5 secondes et pour chaque symbole, `Process` repasse sur toutes les zones trois fois pour chaque zone vierge, plus la recherche du repère. Le rescan crée en plus 5 zones témoins par zone réelle. C'est l'un des postes les plus coûteux, non mesuré (audit du 19.10, point 19, toujours ouvert).

## 5. Exécution, suivi, analyse : qui a besoin de quoi

| Partie | Rôle | Utilisée par la décision ? |
|---|---|---|
| Direction du plan, zone retenue, prix, stop, taille, seconde entrée | **Exécution** | Oui |
| Annonce en cours, pertes du jour, places, contraintes du courtier, corrélation | **Exécution** (garde-fous) | Oui |
| BE, stop suiveur, retrait sur cassure | **Suivi** (gestion) | Oui, en AUTO seulement |
| Journal, bilan, alertes | **Suivi** | Non (trace) |
| Figures, bornes, états, confluence, trendlines | **Analyse** | Oui : c'est là que se trouvent P2 à P12 |
| Imbalances, inducements, marqueurs HH/HL, sessions | **Analyse affichée** | Non (inducement : option coupée) |
| Calendrier du moteur ; fondamental F1 à F4 | **Analyse** | Le calendrier du moteur sert la garde d'annonce ; F4 (corrélations) sert le garde-fou ; F1 à F3 sont affichés (F2 décide seulement si `InpBiasSource` = technique + fondamental) |
| Mesure, track record, panneau ZONES, trades passés, simulateur | **Contrôle** | Non, mais le simulateur passe des ordres (P20) |
| Thème, panneaux, RÉGLAGES | **Interface** | RÉGLAGES : oui, et par-dessus les inputs (P18) |

En volume :
- environ 1 300 à 1 450 lignes de LCT_Trade décident, posent et gèrent ;
- environ 800 lignes du moteur détectent et classent (figures, bornes, états, direction) ;
- environ 3 200 lignes affichent (Display, Simulator, Theme) ;
- le reste mesure, journalise, lit le calendrier et calcule le fondamental.

## 6. Ce que la refonte doit trancher

Chaque point dit qui tranche.

1. **Séparer le plan de l'exécution** [S]. Le plan contient la direction, les zones long terme retenues, les zones d'entrée surveillées et les repères opposés. Il est établi à un rythme fixé (par jour, par séance, à la clôture H4 ?), affiché, et éventuellement validé par Sola. L'exécution ne fait qu'appliquer le plan : poser, gérer, journaliser.
2. **La direction** [R, sinon S]. Trois possibilités :
   - la règle du trader de référence, si on l'obtient : unité, sommets, nombre de contacts ;
   - à défaut, une saisie à la main dans le plan (`InpBias` existe déjà) ;
   - ou une règle rejouée et validée avant usage.
3. **Les zones qui comptent** [R, ou mesure]. Un critère pour les zones D1 et H4, vérifié contre ses 8 zones D1.
4. **La zone d'entrée** [mesure sur ses 40 trades]. Un âge maximal, une impulsion minimale après la formation, et les unités admises.
5. **Le harami et le double avalement** [R, ou mesure]. Garder le harami ou non pour l'entrée ; pour chaque figure, où se posent l'ordre et le stop (au niveau ou au bord de la boîte).
6. **Le 1:3** [R]. Mesuré contre quoi : un repère choisi dans le plan, ou 3 R fixes ?
7. **Le risque d'une idée** [R/S]. Seconde entrée partagée ou doublée ; places comptées en positions seules ou en positions plus ordres ; durée de vie d'un ordre.
8. **Le stop suiveur** [R, ou mesure]. Sur quelle unité, à quel rythme.
9. **Une seule décision** [conception]. Un seul calcul de « la zone à trader » : tableau, graphique, simulateur et trades passés le lisent, sans le refaire.
10. **Les réglages** [conception]. Une poignée d'inputs, aucun réglage gardé hors des inputs, et le réglage en vigueur affiché.
11. **Un écran d'exécution minimal** [S]. Direction, plan du jour, ordre ou position en cours (zone, entrée, SL, repère), état des garde-fous. Le reste (zones de toutes les unités, imbalances, inducements, mesure, fondamental) va hors de ce graphique.
12. **Les ordres manuels** [S]. Soit ils passent par les mêmes règles et la même gestion que Lancelot, soit le simulateur ne passe aucun ordre.
13. **La mesure** [conception]. Rejouer la règle complète et la comparer à ses 40 trades (mêmes dates, mêmes marchés) avant tout passage en AUTO.

## 7. Questions ouvertes pour le trader de référence

À obtenir de lui ; sinon, à trancher par la mesure sur ses captures.

1. Comment choisissez-vous les zones D1 et H4 que vous gardez ?
2. Vos trendlines de direction : sur quelle unité, à partir de quels sommets, avec combien de contacts ?
3. Une zone d'entrée doit-elle être récente ? Jusqu'à quel âge reste-t-elle bonne ?
4. Pour un harami, où posez-vous l'ordre et le stop ?
5. Pour un double avalement, posez-vous l'ordre au niveau ou au bord de la boîte ?
6. Le 1:3 : jusqu'à quel niveau le mesurez-vous ?
7. Avec deux entrées sur une zone, le risque est-il partagé ou doublé ?
8. Combien de temps laissez-vous un ordre limite ? Le retirez-vous pour autre chose qu'une cassure ?
9. Selon quoi déplacez-vous le stop : quelle unité, quels creux ?
