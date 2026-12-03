# Lancelot — rejeu de contrôle du 27.10.2026 (build 2026.10.27a, spécification 1.4)

> *Publié tel qu'écrit le 27.10.2026. Le « trader de référence » est le trader discrétionnaire dont la méthode sert de base à Lancelot ; il n'est pas nommé. Sola est l'auteur.*

**Rejeu** : MetaQuotes-Demo, EURUSD, M5, du 01.07 au 23.10.2026, modèle « 1 minute OHLC » (468 753 ticks pour 23 616 bougies), entonnoir « grandes bougies », capital 50 000.

**Légende** : [R-obs] observé sur les trades de référence ; [conception] conséquence technique ; [à confirmer] non établi.

## 0. En bref

- **Le blocage est réglé.**
  - 108 positions, contre 14 au rejeu du 26.10.
  - L'attente médiane d'un ordre avant remplissage est de 0,4 h, au plus 74 h.
  - 14 ordres ont été retirés pour l'âge (72 h).
- **22.07 (achat) : un trade très proche du sien.**
  - Lancelot : achat limite à 1,14013, stop 1,13947 (6,6 pips), sur une zone M30, posé à 03:00 et rempli à 04:32. Il sort à 1,14115 à la zone H4 opposée (K5), à +1,55 R.
  - Lui : 1,14002, stop 1,13966, zone M15, niveau visible 1,14161.
  - Ce n'est pas une correspondance au sens de S11 : entrée à 1,1 pip et stop à 1,9 pip des siens, pour une zone d'1 pip.
- **07.08 (achat)** :
  - Lancelot pose à 16:25 un achat limite à 1,15306, stop 1,15256 (0,5 pip au-dessus de son entrée de 1,15301).
  - Le prix ne revient pas : son trade à lui a été rempli plus tôt dans la journée [à confirmer : heure de son remplissage].
  - L'ordre est retiré le 12.08 pour l'âge.
- **16.09 (vente)** : direction de Lancelot en hausse, aucun ordre.
- **Les réglages par défaut perdent.**
  - −14 460,05 $ (−28,9 R), facteur de profit 0,52, drawdown maximal 29,9 %.
  - 2,6 trades par jour de marché, jusqu'à 8.
- **Le testeur tournait encore avec `InpHaramiChildRatio` = 1,0** : le fichier `Lancelot_defauts_1.4.set` n'a pas été chargé.

## 1. Résultats (argent du journal, 1 R = 500 $)

| Découpage | Positions | Somme | Moyenne | Gagnantes |
|---|---|---|---|---|
| M5 | 59 | −24,4 R | −0,41 R | 14 |
| M15 | 29 | +1,9 R | +0,07 R | 8 |
| M30 | 10 | −0,5 R | −0,05 R | 4 |
| H1 | 10 | −6,0 R | −0,60 R | 0 |
| Achats | 63 | −4,0 R | −0,06 R | 21 |
| Ventes | 45 | −24,9 R | −0,55 R | 5 |

| Sortie | Positions | Somme |
|---|---|---|
| Stop initial | 60 | −60,0 R |
| BE | 25 | +4,7 R |
| Zone opposée (K5) | 10 | +8,2 R |
| Stop suiveur | 12 | +17,4 R |
| Vendredi | 1 | +0,8 R |

- **Pertes rapides** : durée médiane d'une perte, 18 minutes. Stops de 3,3 à 7,5 pips (médiane 4,5).
- **Mois par mois** : juillet −11,0 R, août −2,4 R, septembre −0,9 R, octobre −14,6 R.
- **Gains coupés tôt** : aucun gain au-delà de 2,8 R. Le 22.07, après la sortie K5, Lancelot rachète six fois sous la même zone H4. Quatre de ces trades ressortent à la zone (K5), entre +0,15 et +1,0 R ; un touche son stop (−1 R) ; le dernier se clôt le lendemain. Il entre sans regarder les zones H4 (route D1), puis sort à la première d'entre elles (K5).

## 2. Ce que le rejeu ne dit pas

- **Quatre mois et 108 trades ne suffisent pas** pour régler quoi que ce soit à la main : ce serait le piège du surapprentissage. L'optimisation cherche, le verdict juge.
- **Fondamental** :
  - Le testeur est en technique seul : il n'a pas de calendrier.
  - En direct, EURUSD ne trade que si le fondamental confirme (D7).
  - Le 27.10, le score est de −0,03, sous le seuil de 0,25 : « fondamental muet ». Aucun trade EURUSD en direct tant qu'il ne confirme pas.
  - L'optimisation mesure le système technique seul.

## 3. Défaut du juge (spécification 1.4, section 14)

- **Sur ce rejeu** : le score (OnTester) vaut 0, car le drawdown de 29 R dépasse 10 R.
- **Le défaut** : dans l'algorithme génétique, 0 passe avant tout score négatif.
  - Un jeu de réglages qui viole le drawdown ou le nombre de trades est préféré à un jeu simplement perdant.
  - Si la plupart des jeux dépassent 10 R de drawdown sur 5,5 ans, presque tous valent 0 et l'algorithme n'a plus de pente à suivre.
- **Correction proposée (build 27b, à autoriser)** :
  - sous le minimum de trades : score très bas (−100 + 10 × N / minimum), toujours sous un vrai score ;
  - plus de coupure au drawdown : il est écrit dans l'export et jugé au verdict, avec le risque par trade choisi pour tenir la limite de la prop firm.

## 4. À faire

- Rejeu de contrôle de l'or, avec `Lancelot_defauts_1.4.set` chargé et `InpHaramiChildRatio` vérifié à la valeur de la spécification dans l'onglet Paramètres. Il doit confirmer la taille de position (une ligne TAILLE au journal).
- Passe de mesure : EURUSD, M5, année 2025, « 1 minute OHLC » ; noter la durée (onglet Journal du testeur, à la fin).
- Durée du rejeu de contrôle EURUSD et nombre de cœurs du PC.
