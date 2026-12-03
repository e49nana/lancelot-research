# Lancelot — verdict de l'optimisation EURUSD (09.11.2026)

> *Publié tel qu'écrit le 09.11.2026. Le « trader de référence » est le trader discrétionnaire dont la méthode sert de base à Lancelot ; il n'est pas nommé. Sola est l'auteur.*
>
> *Retiré pour la publication : dans « Points ouverts », le détail des fichiers d'un graphique en direct, sans lien avec l'optimisation.*

**Optimisation** : build 2026.10.27c, EURUSD M5, « 1 minute OHLC », algorithme génétique, critère « Custom max » (t de l'espérance après commission FTMO, section 14 de la [spécification](2026-10-27-specification-1.4.md)).
- Période d'optimisation : 01.01.2019 au 28.06.2024. Forward : 01.07.2024 au 29.04.2026.
- Durée : 234 h 40 min, du 27.10 à 09:30 au 06.11 à 04:11, sur le PC de Sola (8 agents). Passe moyenne : 27 min 37 s ; passe forward : 8 min 17 s.
- 3 014 passes d'optimisation, toutes rejouées en forward (MT5 a rejoué toutes les passes, pas seulement le meilleur quart).

**Légende** : [données] mesuré sur l'export ; [conception] conséquence technique ; [à confirmer] non établi.

## 0. En bref

- **Verdict : aucun jeu de réglages ne passe.** Échec à l'épreuve 1 (forward) et à l'épreuve 3 (PBO). Le plateau et la réserve sont sans objet.
- **Aucun des 100 meilleurs réglages de l'optimisation ne gagne en forward, et un seul des 300 meilleurs.** Sur 2 394 réglages rejoués, 42 gagnent en forward (2 %), et 8 seulement gagnent avant et après.
- **Ce n'est pas seulement la commission** : avant commission, les 25 meilleurs perdent aussi en forward (−0,06 R par trade).
- **Le gain de l'optimisation vient surtout de 2022 et 2023.** Les années suivantes sont négatives, y compris le premier semestre 2024, pourtant dans la période d'optimisation.
- **Selon les règles fixées le 26.10** : pour EURUSD, cette famille de règles n'a pas d'avantage mesurable. On change de famille, pas de réglages.

## 1. Les données [données]

- Export `opti_EURUSD_20261027_0930.csv` : 3 014 lignes d'optimisation (toutes) et 2 456 lignes forward sur 3 014.
  - Le traitement des frames s'est arrêté le 05.11 à 17:05 (« optimization frame expert processing stopped ») [cause à confirmer]. Les 558 forward manquants sont répartis à partir du 352e réglage : **les 351 meilleurs ont tous leur forward**, le verdict n'en dépend pas.
  - Les 3 014 réglages de l'export XML du 04.11 sont retrouvés dans le fichier avec la même note.
- **2 949 jeux effectifs** : avec la route « aucune », le ratio visé ne change aucun trade (section 14). Les 54 groupes concernés ont des résultats identiques et comptent pour un.
- Aucune passe sous le minimum de trades en optimisation.

## 2. Épreuve 1 : forward

| Rang | Optimisation : t, R/trade, drawdown | Forward : t, R/trade, drawdown | WFE |
|---|---|---|---|
| 1 | 1,67, +0,084, 57,6 R | −1,74, −0,133, 72,6 R | −2,0 |
| 2 | 1,63, +0,123, 32,6 R | −1,16, −0,128, 56,3 R | −1,4 |
| 3 | 1,61, +0,082, 56,9 R | −1,74, −0,133, 72,6 R | −2,1 |
| 4 | 1,61, +0,078, 69,6 R | −3,19, −0,239, 108,2 R | −4,1 |
| 5 | 1,60, +0,124, 45,1 R | −1,09, −0,129, 70,0 R | −1,3 |

- **WFE des 25 meilleurs : de −0,8 à −5,9**, pour un seuil de +0,5.
- **Le classement ne prédit rien** : corrélation de rang 0,14 entre l'optimisation et le forward. Médiane du forward : −0,125 R par trade pour les 100 meilleurs, −0,128 pour tous.

| Rangs en optimisation | Gagnants en forward | R par trade en forward (médiane) |
|---|---|---|
| 1 à 100 | 0 sur 100 | −0,125 |
| 101 à 300 | 1 sur 200 | −0,115 |
| 301 à 1 000 | 7 sur 617 | −0,119 |
| 1 001 à 3 000 | 34 sur 1 477 | −0,135 |

- **Avant commission**, par trade :

  | | Optimisation | Forward |
  |---|---|---|
  | 25 meilleurs, brut | +0,15 R | −0,06 R |
  | 25 meilleurs, commission | 0,07 R | 0,07 R |
  | Tous les réglages, brut | +0,07 R | −0,04 R |

## 3. Par année [données]

R gagnés dans l'année, médiane, après commission :

| | 2019 | 2020 | 2021 | 2022 | 2023 | 2024 S1 | 2024 S2 | 2025 | 2026 (4 mois) |
|---|---|---|---|---|---|---|---|---|---|
| 100 meilleurs | +31 | −1 | +4 | **+58** | **+41** | −10 | −16 | −9 | −27 |
| Tous | −11 | −32 | −14 | +34 | +11 | −17 | −23 | +2 | −27 |

- Les 2024 S2, 2025 et 2026 sont en forward, jamais vus par l'optimisation.
- 2022 et 2023 sont positives pour les 100 meilleurs sans exception, 2019 pour 94 % d'entre eux ; 2020, 2021 et le premier semestre 2024 sont proches de zéro ou négatifs. L'algorithme a trouvé les réglages qui profitaient le plus de ces années-là ; ils n'ont rien d'exceptionnel ensuite.
- Trois mois sans aucun trade pour **tous** les réglages : novembre 2022, décembre 2024, avril 2025. La direction n'est pas optimisée ; elle était sans doute « aucune » tout le mois, comme en avril 2025 à la passe de mesure [à confirmer].

## 4. Épreuve 3 : PBO (CSCV) [données]

Validation croisée combinatoire sur les R mensuels des 2 949 jeux, 16 blocs de 4 mois environ, 12 870 découpages :

| Critère de sélection | PBO | Seuil |
|---|---|---|
| Ratio mensuel (moyenne ÷ écart-type) | 43 % | < 20 % |
| Somme des R | 82 % | < 20 % |
| Ratio mensuel, mois du forward compris (2 394 jeux, 88 mois) | 55 % | < 20 % |

- Avec le premier critère, le meilleur jeu « appris » tombe dans la moitié basse hors échantillon presque une fois sur deux : le choisir revient à tirer au hasard.

## 5. Ce vers quoi l'algorithme convergeait

- Zones gardées 120 h, stop × 2, ni BE ni stop suiveur, moitié à 2 R, entrées M5 à H1, sans entonnoir, ordre au marché dans la zone.
- Drawdown des meilleurs en optimisation : 30 à 70 R, au risque de 1 % par trade. La limite de FTMO (10 % du capital) correspond à 10 R.

## 6. Ce que le verdict ne dit pas

- Il juge **Lancelot**, la méthode telle qu'on l'a codée, pas le trader de référence. Sur ses 8 trades vérifiables, aucun n'est reproduit exactement.
- Le fondamental n'est pas testé (pas de calendrier dans le testeur).
- L'or n'est pas encore optimisé. Sur l'or, la direction de Lancelot était « hausse » pendant presque tout le contrôle de 2026, et l'or a fortement monté de 2019 à 2026 : un résultat positif en optimisation et en forward pourrait venir de la tendance. La réserve (01.05–23.10.2026, or à plat : 3 998 puis 4 000, sommet 4 697) sert de garde-fou.

## 7. Points ouverts

- Arrêt du traitement des frames le 05.11 à 17:05 [cause à confirmer].
- L'export de l'optimisation est propre (dates de 2019 à 2026, 5 470 lignes cohérentes).

## 8. Suite : diagnostic avant de décider (choix de Sola, 09.11)

Sola a choisi de comprendre l'échec avant d'optimiser l'or ou de changer de famille.

**Premier constat, sur l'export seul** [données]
- **Aucune valeur d'aucun des 11 réglages ne rend le forward positif.** Médiane du forward par valeur : de −0,25 (zones de 12 h) à −0,085 R par trade (BE à 0,5 R). Les réglages déplacent le résultat, sans en changer le signe.
- **Un facteur commun domine** : une seule composante explique 41 % de la variance des R mensuels des 2 394 réglages ; corrélation médiane entre deux réglages : 0,37. Les bons et les mauvais mois sont à peu près les mêmes pour tous.
- Ce qui est commun à tous les réglages, et que l'optimisation ne touchait pas : **la direction du jour, la détection des zones et des figures, et l'entrée elle-même.** C'est là que le diagnostic doit chercher.

**Questions et données**

| Question | Ce qu'il faut |
|---|---|
| 1. La direction du jour prédit-elle le marché ? | Plan du jour 2019–2026 et bougies D1 |
| 2. Les entrées en zone font-elles mieux que des entrées au hasard dans la même direction, avec le même stop ? | Journal 2019–2026 et bougies M5 |
| 3. Où se perd l'argent : achats ou ventes, unités, heures, années, sorties ? | Journal 2019–2026 |

- **Long rejeu** (`Lancelot_4_diagnostic_EURUSD.ini`) : du 01.01.2019 au 30.04.2026, réglages qui laissent passer le plus d'entrées (zones 168 h, aucune zone ne barre la route, sans entonnoir, le reste par défaut).
- **Bougies** (`Lancelot_ExportBougies_Diag.mq5`) : EURUSD W1, D1, H4, H1, M5, jusqu'au 01.05.2026. **La réserve (mai à octobre 2026) reste intacte.**
- Pour la question 2, les entrées de Lancelot et les entrées au hasard sont rejouées avec le même modèle de sortie simplifié (stop et objectif fixes sur les bougies M5), pour comparer à armes égales [conception].

**Ensuite** : selon le diagnostic, optimiser l'or avec les mêmes règles, ou changer de famille de règles pour EURUSD.
