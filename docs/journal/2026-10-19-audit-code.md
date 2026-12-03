# Audit Lancelot Z01 — 19.10.2026 (build 2026.10.19b)

> *Publié tel qu'écrit le 19.10.2026. Le « trader de référence » est le trader discrétionnaire dont la méthode sert de base à Lancelot ; il n'est pas nommé. Sola est l'auteur.*

Relecture complète du code sans compilateur. Classement par priorité. Aucune nouvelle règle de trading : les points marqués [à confirmer] attendent le trader de référence.

## A. Critique (mode AUTO)
1. `Lancelot.mq5` OnInit — `Process()` appelé sans `DataReady()`. Au démarrage, scan incomplet ⇒ `SyncOrders` supprime des ordres en attente valables. Correctif : même garde que dans `Poll()`.
2. `LCT_Trade.mqh` Place — pas de contrôle `SYMBOL_TRADE_STOPS_LEVEL` / freeze level / marge / type de remplissage. SL trop proche ⇒ retcode 10016 et zone « refusée » pour la journée ; FOK par défaut ⇒ 10030 chez certains courtiers. Correctif : bloquer avec motif lisible avant l'envoi, `SetTypeFillingBySymbol`, ne pas mettre dans `m_refused` ce qui ne vient pas du courtier.
3. `LotsFor` — zone minuscule ⇒ lots plafonnés à `vmax` (50-100 lots). Correctif : refuser si lot = vmax ou stop sous un plancher en points [à confirmer] ; normaliser sur `SYMBOL_VOLUME_STEP`.
4. Clé de zone sans symbole (`TF|type|t_start`) : les entrées de tous les symboles se cumulent sur D1/H4 ⇒ I3 bloque à tort ; les SIGNAL relus comptent comme entrées en AUTO. Correctif : clé `sym|TF|type|t`.
5. `CountLossesToday` — un break even clôturé compte comme perte (commission) ; clôtures partielles = plusieurs pertes. Correctif : agréger par `DEAL_POSITION_ID` ; seuil [à confirmer : un BE est-il un trade perdant ?].
6. `LCT_ZoneEngine.mqh` — unité déclarée « n/a » pour toute la session après 30 tentatives rapprochées (tick + timer chaque seconde). Correctif : espacer les tentatives, réinitialiser `g_tf_na` périodiquement.
7. Ordres supprimés puis reposés en boucle : (a) biais calculé F2 oscillant autour du seuil ; (b) zone sortie de la fenêtre `InpMaxBars` ; (c) `CorrConflict` symétrique (A bloque B et B bloque A). Correctif : hystérésis / application au changement de jour [à confirmer] ; fenêtre étendue au plus ancien ordre ; garde de corrélation contre les positions seulement.

## B. Logique / robustesse
8. `Place` échoue en silence quand le prix est trop proche : poser `c.block = "prix trop proche"`.
9. Le plan tracé dérive de l'ordre réel (spread recalculé toutes les 5 s) : lire `ORDER_PRICE_OPEN/SL/TP` de l'ordre existant.
10. `Manage` — `PositionModify` retenté à chaque tick si refusé : mémoriser le dernier essai par ticket, respecter le freeze level.
11. `WebRequest` bloquant 5 s dans OnTick/OnTimer/OnTradeTransaction : file de messages vidée par le timer, timeout 2 s.
12. Reconstitution par `DEAL_COMMENT` fragile (courtiers qui réécrivent le commentaire) : relire d'abord le journal.
13. Rien n'est coupé dans le testeur non visuel (objets, alertes, notifications) : sortir de `Render` si `MQL_TESTER && !MQL_VISUAL_MODE`.
14. Marché fermé ⇒ retcode 10018 ⇒ zone « refusée aujourd'hui » : tester `SYMBOL_TRADE_MODE` / sessions ; ne marquer que les refus définitifs.
15. Changement de `InpMagic` / `InpSymbols` ⇒ ordres orphelins : afficher les ordres au magic hors liste.

## C. Performance
16. `Render` : `ObjectsDeleteAll` + recréation complète (500-1500 objets) à chaque bougie et toutes les 40 ms pendant un glisser : séparer graphique / panneaux, mettre à jour en place, ne redessiner que le panneau glissé.
17. Calendrier rechargé par symbole toutes les 300 s sur ~500 jours, et une seconde fois par le module fondamental : cache unique par devise, incrémental (`CalendarValueLast`).
18. Rescan complet forcé par le rafraîchissement du calendrier : ne recalculer que l'attribut `news` des zones.
19. `Process` en O(nz²-nz³) toutes les 5 s : pré-filtrer les zones éligibles, confluence seulement après rescan.
20. `Correlation` : 4 `CopyRates` par paire ; une lecture par symbole suffit.

## D. Ergonomie
21. Tableau central fixé à 1240 px : colonnes « Lancelot » et « Prochaine annonce » coupées sur petit écran ; les remonter en 2e/3e position ou réduire les compteurs.
22. Simulateur : lignes re-sélectionnées à chaque `Draw()` ; sélection à la création seulement.
23. Panneaux empilés couvrent le graphique sur 768 px : bouton « replier » sur Mesure et Fondamental, état mémorisé.

## E. Dette structurelle
24. Quatre analyseurs `"clé=valeur;…"` identiques (biais, sessions, ton, climat) ; pivots dupliqués ; marge calculée dans le simulateur mais pas dans `Place` : utilitaire `LCT_Util.mqh`.
25. Couplage par globales (`g_eng`, `g_trader`, `g_sim`, `g_fund`, membres publics de `CLctTrader`, `g_fds_point`), macros non préfixées : accesseurs, préfixe `LCT_`.

## Bien fait
Séparation détection / décision / affichage ; règles du trader de référence tracées et inconnues marquées ; SIGNAL par défaut ; anti-doublon via journal ; garde « pas de décision sur scan incomplet » dans Poll ; mesure contre témoins ; calendrier et Telegram robustes ; thème restitué ; panneaux persistés.
