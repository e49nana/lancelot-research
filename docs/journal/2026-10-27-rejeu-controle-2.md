# Lancelot — rejeux de contrôle EURUSD et or du 27.10.2026 (build 2026.10.27b, fichiers .ini)

> *Publié tel qu'écrit le 27.10.2026. Le « trader de référence » est le trader discrétionnaire dont la méthode sert de base à Lancelot ; il n'est pas nommé. Sola est l'auteur. Les passages adressés à Sola à la deuxième personne sont mis à la troisième.*

**Rejeux** : MetaQuotes-Demo, M5, du 01.07 au 23.10.2026, « 1 minute OHLC », capital 50 000, levier 1:100, réglages par défaut (harami à la valeur de la spécification), entonnoir « grandes bougies ». Chargés depuis `Lancelot_1_controle_EURUSD.ini` et `Lancelot_1_controle_XAUUSD.ini` (levier corrigé).

**Légende** : [R-obs] observé sur les trades de référence ; [données] mesuré sur les bougies de MetaQuotes-Demo (juin à octobre 2026) ; [conception] conséquence technique ; [à confirmer] non établi.

## 0. En bref

- **La mécanique tient.**
  - Pas de blocage : 109 positions en EURUSD, 139 sur l'or.
  - Taille de l'or juste : pertes de −1,0 R. Le journal signale une fois que la valeur du tick donne 0,10 fois le profit réel, et la taille est calculée sur le profit réel (1.4).
  - Le juge donne le t de l'espérance : −2,60 en EURUSD, 2,16 sur l'or.
- **EURUSD : −28,9 R**, comme au contrôle 27a (harami à 1,0) : la bonne valeur du harami ne change presque rien ici.
- **Or : +57,2 R**, facteur de profit 1,98, que des achats. L'or finit pourtant où il a commencé : 3 998 le 01.07, 4 000 le 23.10, plus haut 4 697.
- **Mais 24,1 R viennent de 14 remplissages dans la première bougie M5 après la pause quotidienne de l'or** (défaut 1). Sans eux : +33,1 R sur 125 positions, t = 1,43, pas significatif.
- **Le test ne compte aucune commission** (défaut 2). Avec celle de FTMO, EURUSD passe de −28,9 à −40,6 R ; l'or ne perd que 1,0 R.
- **Après la moitié à 3 R, la position perd sa clé** (défaut 3) : son stop suiveur passe en H1 au lieu de l'unité de sa zone d'entrée. C'est arrivé 21 fois sur l'or et 2 fois en EURUSD. Les 21 positions de l'or qui ont pris leur moitié font +90,5 R : la moitié du résultat de l'or passe par ce défaut.
- **Ses 8 trades : aucun retrouvé au sens de S11.** Le plus proche, le 22.07, est pris sur une zone M30 voisine (+1,54 R).
- **Ces trois défauts du test sont à corriger avant l'optimisation** : sinon, elle cherchera des gains que le compte réel ne verra pas. La stratégie, elle, ne change pas.

## 1. Résultats (argent du journal, 1 R = 500 $)

| | EURUSD | Or |
|---|---|---|
| Positions | 109 | 139 |
| Somme | −28,9 R | +57,2 R |
| Moyenne | −0,26 R | +0,41 R |
| t (juge) | −2,60 | 2,16 |
| Facteur de profit (R) | 0,54 | 1,98 |
| Drawdown sur la courbe des R | 33,2 R | 9,8 R |
| Gagnantes / pertes / BE | 27 / 62 / 20 | 48 / 59 / 32 |
| Durée médiane d'une perte au stop | 18 min | 15 min |
| Positions par jour de marché (moyenne, max) | 2,7, max 6 | 3,0, max 9 |

| Unité | EURUSD | Or |
|---|---|---|
| M5 | 61 : −17,0 R | 78 : +13,6 R |
| M15 | 27 : −2,1 R | 35 : +19,6 R |
| M30 | 12 : −3,8 R | 19 : +20,2 R |
| H1 | 9 : −6,0 R | 7 : +3,8 R |

| Sortie | EURUSD | Or |
|---|---|---|
| Stop initial | 62 : −62,0 R | 59 : −58,5 R |
| BE | 23 : +4,7 R | 36 : +8,3 R |
| Zone opposée (K5) | 11 : +11,0 R | 14 : +14,1 R |
| Stop suiveur | 11 : +13,4 R | 21 : +53,1 R |
| Stop suiveur en H1 après la moitié (défaut 3) | 1 : +3,2 R | 9 : +40,3 R |
| Vendredi | 1 : +0,8 R | — |

- **EURUSD par sens** : achats 61 positions, −7,2 R ; ventes 48, −21,7 R. Direction changée 5 fois.
- **Or par sens** : 139 achats. La direction reste « hausse » tout le rejeu (support W1 depuis le 11.05.2025), y compris pendant la baisse de 4 697 à 4 000.
- **Mois par mois** :
  - EURUSD : juillet −10,3 R, août −2,7 R, septembre −4,6 R, octobre −11,4 R.
  - Or : juillet −0,8 R, août +42,7 R, septembre +13,6 R, octobre +1,8 R.
- **Gains de l'or concentrés** : les 2 plus gros font 26,5 R (19.08, stop suiveur : +15,1 et +11,4 R) ; les 5 plus gros, 46,9 R.
- **Refus du courtier** : 5 ordres EURUSD refusés pour marge (retcode 10019) au levier 1:100, quand deux idées et leurs ajouts occupaient déjà la marge.

## 2. Ses 8 trades

| Son trade | Direction de Lancelot | Ce que fait Lancelot |
|---|---|---|
| 22.07 EURUSD achat | hausse ✓ | Achat limite 1,14013 sur une zone M30 (lui : 1,14002, zone M15), rempli à 04:32, sortie K5 à +1,54 R. Pas de correspondance S11 |
| 07.08 EURUSD achat | hausse ✓ | Achat limite 1,15306 posé à 16:25, après son trade ; jamais rempli, retiré le 12.08 pour l'âge |
| 16.09 EURUSD vente | hausse ✗ | Rien |
| 15.07 or achat | hausse ✓ | Bloqué : un achat limite à 4 004,29 attendait depuis le 14.07 à 10:00 (rempli le 16.07) |
| 03.09 or achat | hausse ✓ | Bloqué : un achat limite à 4 291,57, posé le 02.09 à 06:50, attendait 130 $ sous son entrée ; retiré pour l'âge le 07.09 |
| 29.09 or achat | hausse ✓ | Achat sur une zone M5 à 4 130,43 (lui : 4 140,5), +0,48 R |
| 02.10 or achat | hausse ✓ | Bloqué : un achat limite à 4 158,73 attendait depuis 05:50 (rempli à 17:54, −1 R) ; sa zone M30 est née à 14:00 |
| 07.10 or achat | hausse ✓ | Sa zone est un avalement D1 du 09.07, hors des unités d'entrée ; Lancelot prend 4 zones M5 à M30 plus haut (3 stops, +0,34 R) |

- **« Une idée par symbole » (L4, [conception, à confirmer])** : 3 de ses 5 trades d'or tombent pendant qu'un autre ordre d'entrée de Lancelot attend. L'âge de 72 h de marché borne cette attente à environ 3 jours de cotation, week-end non compris. Pas de changement proposé : à trancher après le verdict.

## 3. Défaut 1 : la bougie de réouverture de l'or [données]

- **Les bougies** : l'or s'arrête chaque jour de 23:00 à 01:00 (heure du serveur). La première bougie M5 après la pause est anormale 44 fois sur 104 réouvertures (amplitude au moins 5 fois la normale), presque toujours par une mèche basse :
  - amplitude médiane ×4,1, spread médian 43 points contre 8 ;
  - la deuxième bougie est normale (×0,8, aucune sur 104 au-delà de 5 fois) ;
  - les dernières bougies avant la pause sont normales.
- **Exemple, 17.08** : clôture du vendredi 4 376 ; lundi 01:00, ouverture 4 375, plus bas 4 276, clôture 4 372, dans la même bougie de 5 minutes. Deux achats limites de Lancelot sont remplis à 4 322 et 4 327 ; vingt secondes plus tard, la moitié est prise à +5 et +8 R.
- **Pourquoi c'est faux** [conception] : en « 1 minute OHLC », le testeur donne un seul spread à chaque bougie. Une chute du prix de vente devient une chute du prix d'achat, et les achats limites sont remplis. Sur un vrai compte, à la réouverture, l'écart s'ouvre : le prix de vente tombe sans que le prix d'achat suive, et un ordre d'achat n'est pas rempli là [à confirmer avec les ticks réels].
- **Poids** : 14 positions remplies dans ces bougies, +24,1 R (6 pertes à −1 R, 2 nulles, 6 gains de +1,9 à +7,3 R). Sans elles : +33,1 R, t = 1,43.
- **EURUSD n'est pas touché** : pas de pause quotidienne sur ce serveur, et la bougie de réouverture du lundi est normale (1 fois sur 20).
- **Risque pour l'optimisation** : sur 2019–2026, l'algorithme favoriserait les réglages qui laissent des achats limites loin sous le prix à la réouverture.

## 4. Défaut 2 : les coûts

- **MetaQuotes-Demo ne prend aucune commission**, et son historique EURUSD a un spread de 0 (médiane). Le juge compte donc des trades gratuits.
- **Chez FTMO** (mise à jour du 25.09.2025 [à confirmer : tarif actuel]) :
  - forex : 2,50 $ par lot et par côté, soit 5 $ par lot aller-retour ;
  - métaux : 0,0007 % du volume par côté, soit environ 5,60 $ par lot aller-retour à 4 000 $ l'once.
- **Effet sur ce rejeu** :
  - EURUSD : 10,9 lots par trade (médiane), stops de 4,5 pips : 54 $ par trade, soit 0,11 R. Total −11,7 R : −40,6 R au lieu de −28,9, t = −3,64.
  - Or : 0,66 lot par trade, 3,8 $, soit 0,008 R. Total −1,0 R.
- **Risque pour l'optimisation** : sans coûts, l'algorithme préfère les stops serrés et les trades nombreux, que le compte réel paie 0,1 R chacun en EURUSD.
- **Reste non compté** : le spread réel d'EURUSD chez FTMO, que le testeur met à 0 [à confirmer : quelques centièmes de R par trade].

## 5. Défaut 3 : la clé de la position après la moitié [conception, défaut]

- **Ce qui se passe** : après la clôture partielle (moitié à 3 R), le testeur rend la position restante sans son commentaire. Lancelot y lit la clé de la zone d'entrée (`KeyFromComment`) ; sans elle, la position est traitée comme « libre ».
- **Effets** :
  - le stop suiveur se règle en H1 (« position libre : suivi en H1 ») au lieu de l'unité de la zone d'entrée (`InpTrail` = unité d'entrée) : 21 lignes STOP_SUIVEUR sans clé sur l'or, 2 en EURUSD (et 2 au contrôle 27a) ;
  - les lignes du journal de cette position n'ont plus de zone (STOP_SUIVEUR, SORTIE_ZONE).
- **Poids** : sur l'or, les 21 positions qui ont pris leur moitié font +90,5 R ; les 118 autres, −33,3 R. Le réglage du stop suiveur et celui de la moitié, tous deux optimisés, passent par ce défaut.
- **Sur un compte réel** : le serveur peut garder ou effacer ce commentaire [à confirmer]. La correction ne dépend pas de lui.

## 6. Proposition : build 27c (à autoriser par Sola)

1. **Réouverture de séance** : Lancelot retire ses ordres d'entrée et d'ajout en attente avant chaque fermeture de séance du symbole (pause quotidienne, week-end), et n'en pose aucun pendant les 5 premières minutes de la séance suivante. Les ordres posés à la main, seconde entrée comprise, restent. La règle vaut aussi en direct. Proposé à 5 minutes avant la fermeture, codé à 15 après relecture : dans le testeur, seul un tick déclenche le retrait.
2. **Coûts dans le juge** : chaque position paie la commission de FTMO (5 $ par lot aller-retour sur le forex, 0,0014 % du volume aller-retour sur les autres marchés, réglables). Le score et l'export en tiennent compte ; le rapport de MT5 ne change pas.
3. **Clé de la position** : lue sur la transaction d'ouverture de la position, qui ne change jamais, au lieu de son commentaire.
4. **Fermeture du vendredi** (ajoutée en codant, accord de Sola le 27.10) : au contrôle de l'or, aucune ligne VENDREDI, et une position gardée du vendredi 14.08 au lundi 17.08 (fermée à la bougie de réouverture). La séance déclarée par MetaQuotes-Demo ne colle pas à la dernière cotation, à 23:00 [à confirmer]. R11 prend désormais la fin de cotation observée avant le week-end, si elle vient plus tôt.

La stratégie ne change pas : ces quatre points rendent le test conforme au compte réel et au réglage choisi. Build 27c autorisé par Sola le 27.10.

## 7. À faire

- Passe de mesure (EURUSD, année 2025) : elle ne dépend pas du build 27c, elle peut tourner tout de suite. Noter sa durée (fin de l'onglet Journal du testeur) et le nombre de cœurs du PC.
- Après accord : build 27c, puis rejeu de contrôle de l'or pour vérifier deux choses : aucun ordre rempli dans les 5 premières minutes d'une séance, et aucune ligne du journal sans zone après une moitié.
- Puis l'optimisation.

## 8. Passe de mesure (build 27c, 27.10)

**Rejeu** : EURUSD, M5, du 01.01 au 31.12.2025, « 1 minute OHLC » (1 468 712 ticks), réglages par défaut, levier 1:100. Chargé depuis `Lancelot_2_mesure_EURUSD_2025.ini`.

- **Durée : 1 min 20 s pour un an**, sur un agent. Le PC a 8 agents (Intel Core i5-1145G7 : 4 cœurs, 8 fils).
- **27c vérifié sur EURUSD** :
  - aucune ligne du journal sans zone (70 lignes de stop suiveur, toutes avec leur zone) ;
  - 13 retraits « fin de séance » le vendredi à 23:45, avant le week-end ;
  - 2 fermetures du vendredi à 23:00 (R11) ;
  - 6 retraits en semaine à des heures sans pause (mardi 10:45, lundi 16:10, jeudi 19:55) : des trous de plus de 30 minutes dans l'historique 2025 de MetaQuotes-Demo comptent comme des pauses. L'ordre est retiré 15 minutes, puis reposé. Sans effet sur le résultat [conception].
- **Résultat aux réglages par défaut** : 200 positions, +13,9 R avant commission, **−7,1 R après la commission FTMO** (21,0 R de commission, t = −0,31 ; juge du testeur : −0,28).
  - Achats +15,6 R (158), ventes −1,6 R (42).
  - Stop initial 99 fois (−99 R), stop suiveur +62,6 R (29), zone opposée +36,1 R (14), BE +4,8 R (56), vendredi +9,4 R (2).
  - Drawdown sur la courbe des R : 11,8 R (avant commission).
- **Direction « aucune » 116 jours sur 313** (37 %), dont du 05.03 au 05.05 et du 09.05 au 11.06, pendant la hausse d'EURUSD de 1,05 à 1,15. Sans direction, Lancelot attend la réponse de Sola (R4) : le testeur ne la donne pas, donc pas de trade.
- **Marge** : niveau de marge au plus bas 99 %, 6 ordres refusés pour marge (retcode 10019). Avec des stops de 3 à 8 pips, chaque position fait environ 10 lots ; deux idées et leurs ajouts occupent toute la marge au levier 1:100.

**Durée de l'optimisation (estimation)**
- Une passe couvre 5,5 ans (01.01.2019 au 01.07.2024) : environ 7,3 minutes sur un agent.
- MT5 teste population × générations : 64 à 256 individus, au moins 20 générations. Avec 4,2 millions de combinaisons, la population sera sans doute de 256 : entre 5 000 et 10 500 passes environ [à confirmer au lancement : MT5 affiche le total prévu].
- **Sur le PC** : 8 agents sur 4 cœurs, environ 3,5 à 4 agents pleins sous charge, soit environ 700 passes par jour : **1 à 2 semaines par marché**, PC allumé en continu.
- **MQL5 Cloud** : 0,08 $ l'heure pour un agent d'indice 100. Une passe coûte l'indice du processeur × sa durée : 0,015 à 0,025 $ pour un indice de 150 à 250 [à confirmer]. **Environ 75 à 260 $ par marché**, en quelques heures.

## 9. Contrôle de l'or sur 27c (27.10)

**Rejeu** : XAUUSD, M5, du 01.07 au 23.10.2026, « 1 minute OHLC », réglages par défaut, levier 1:100, `Lancelot_1_controle_XAUUSD.ini`.

- **Les corrections de 27c tiennent sur l'or** :
  - aucun remplissage dans la première bougie M5 après une pause (14 en 27b) ;
  - aucune position gardée un week-end (une en 27b) ;
  - 46 retraits « fin de séance » à 22:45, chaque soir de semaine où un ordre attendait, et un le lundi 14.09 à 21:15 (fermeture anticipée du lundi 07.09, jour férié aux États-Unis, reportée une semaine comme prévu) ;
  - 2 fermetures du vendredi : 14.08 à 22:00, et 10.07 à 19:05, une heure plus tôt que nécessaire, à cause de la fermeture anticipée du 03.07 (prévu en 10.4) ;
  - aucune ligne du journal sans zone, stop suiveur compris (76 lignes).
- **Résultat aux réglages par défaut** : 151 positions, toutes des achats. **+35,4 R avant commission, +34,4 R après** (1,1 R de commission). t = 1,64 (juge du testeur : 1,64), facteur de profit 1,58, drawdown sur la courbe des R de 11,1 R.
  - En 27b : +57,2 R. La bougie de réouverture valait donc environ 22 R. L'estimation du 27.10 sans ces remplissages était de +33,1 R.
  - Par mois : juillet −3,6 R, août +27,1 R, septembre +12,3 R, octobre −0,4 R. Les 2 plus gros gains, le 19.08, font 16,9 R (stop suiveur sur l'unité d'entrée : +9,6 et +7,3 R, contre +15,1 et +11,4 R en H1 en 27b).
  - t = 1,64 n'est pas une preuve : une seule hausse, quatre mois, des gains concentrés. L'optimisation et le verdict jugeront sur 2019–2026.
- **Ses 5 trades d'or** : toujours aucun retrouvé au sens de S11. Le 15.07, le 03.09 et le 02.10, un ordre de Lancelot de 27 à 100 $ sous le prix occupe la journée (une idée par symbole, L4). Le 07.10, Lancelot pose à 17:00 un achat à 4 080,54, dans sa zone D1 de 4 078 à 4 092, mais le retire à 22:45 sans qu'il soit rempli.
- **Feu vert** : l'or est prêt pour son optimisation, après celle d'EURUSD.
