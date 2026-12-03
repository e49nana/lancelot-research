# Lancelot — trades de référence et rejeux (21.10.2026)

> *Publié le 27.11.2026. Le « trader de référence » est le trader discrétionnaire dont la méthode sert de base à Lancelot ; il n'est pas nommé. Sola est l'auteur.*
>
> *Retiré pour la publication : le relevé trade par trade des 40 captures (dates, prix, zones, stops), l'analyse EURUSD du 13.07 du trader de référence, et le placement de l'entrée et du stop avec les distances mesurées. Restent les constats agrégés, les écarts avec Lancelot, les rejeux et la proposition qui en découle.*

## 0. Quarante trades réels mesurés (captures publiées, juillet → octobre 2026)

Lecture : entrée = prix de l'ordre ; zone = boîte ou ligne tracée sur le graphique d'entrée ; « trailé » = le stop visible a déjà été déplacé au-delà de l'entrée. Les distances de stop, les tailles de zone et les marges mesurées sont retirées de la version publique.

### Ce que ces quarante trades disent, sans interprétation

1. **Entrée** : ordre limite, posé des heures avant le remplissage. Marchés : BTC, or, argent, pétrole, DXY, EURUSD, GBPUSD, USDJPY, USDCAD, AUDUSD. Graphique d'entrée : M15 ou M30 le plus souvent, H1 et M5 régulièrement.
2. **Stop** : lié à la **zone d'entrée**, jamais derrière une grande zone H4/D1 (placement retiré de la version publique). Les stops de 21b étaient dans la bonne échelle ; il leur manquait la marge.
3. **Sortie** : **aucun TP posé dans MT5** sur quarante captures. Les niveaux des zones opposées servent de repère. Sortie par le **stop déplacé** : au-delà de l'entrée puis de creux en creux (14 captures montrent un stop déjà au-delà de l'entrée). Trades de 3 R à 15 R, un à 35 R.
4. **Deux entrées sur la même zone** : 8 cas sur 40, dont un avec trois ventes.
5. **Zone fraîche** : formée par l'impulsion des heures précédentes, tradée au premier retour, dans le sens de cette impulsion.

### Écarts avec Lancelot 21f

| Point | Trader de référence (40 trades) | Lancelot 21f |
|---|---|---|
| Stop | lié à la zone d'entrée | derrière la zone la plus large de la confluence (21c) |
| Sortie | pas de TP ; stop de structure jusqu'au bout | TP à la zone opposée ≥ la plus large ; trailing désactivé (21d) |
| Entrées par zone | 2 en même temps, fréquent | 1 (Occupied bloque la seconde) |
| Unité d'entrée | M5 à H1 | zone la plus intérieure, M5 compris : même échelle |

## 1. Rejeux et versions

- **20k (+7 055 USD, 01.01 → 19.10, 96 ordres, 9 remplis : 4 G / 3 BE / 2 P)** : stop court derrière la zone d'entrée, seulement si ≥ 50 points ; objectif = zone opposée la plus proche de toute unité d'analyse ; trailing M15 actif ; direction 2-sur-3 ; 87 annulations. Durée moyenne 58 min, trois quarts du gain le 23.03. Ressemblait au trader de référence par le stop court derrière la zone d'entrée et le trailing.
- **21b** : stops courts sans marge → 3 pertes en minutes ; 26/29 ordres annulés à minuit (renommage de zone).
- **21d** : stop derrière la zone la plus large → ratio médian 0,85, 266 signaux / 15 ordres ; direction prise 19 jours / 45 sans trendline ; 4 pertes groupées le 14.09.

## 2. Proposition pour 21g (d'après les quarante trades)

1. **Stop** rapproché de la zone d'entrée, avec une marge réglable (`InpStopZoneMult`) ; formule retirée de la version publique. « Zone la plus large » reste disponible pour comparer.
2. **Sortie** : trailing de structure réactivé sur l'unité d'entrée (sa pratique sur 14 captures) ; BE à 1 R conservé (règle de Sola) ; TP à la zone opposée des unités ≥ H1 conservé comme filet, 1:3 exigé à l'entrée (trader de référence, Q10).
3. **Deux entrées sur la même zone** autorisées en même temps (`InpMaxEntriesZone` = 2 ; Occupied ne bloque plus la seconde), 2 positions au total.
4. Le reste inchangé (ordre tenu jusqu'à cassure, direction trendlines figée en position, pertes bornées, fondamental affiché).

## 3. Questions pour le trader de référence

1. Le stop : combien au-delà de la zone (une hauteur de zone ? le dernier creux ?) ; en forex, 3–8 pips est bien la norme ?
2. Pose-t-il un objectif, ou sort-il uniquement par le stop déplacé ? Selon quoi déplace-t-il le stop ?
3. Deux entrées sur la même zone : la seconde est-elle posée en même temps ou ajoutée après confirmation ?
4. Comment choisit-il les zones D1 à tracer ; trendlines sur quelle unité, combien de contacts ?
5. Un ordre limite attend combien de temps ; retire-t-il un ordre pour autre chose qu'une cassure ?
