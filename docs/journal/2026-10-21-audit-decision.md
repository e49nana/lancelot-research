# Audit profond de la logique de décision — Lancelot Z01, build 2026.10.21a (21.10.2026)

> *Publié tel qu'écrit le 21.10.2026. Sola est l'auteur.*

Relecture indépendante de LCT_Trade.mqh, LCT_ZoneEngine.mqh (décision) et Lancelot.mq5, après la découverte du bug de HeldBias. Aucun build produit : liste à valider par Sola.

## Vérifié correct de bout en bout
SetTech/SetAuto/SetContext remplis et retrouvés ; ordre Poll → rescan → SetTech → Process ; m_bias[e] = direction de SyncOrders ; clés I3 `sym|key` partout ; Outcome lit tout avant de changer la sélection d'historique ; signe de R ; BE sur le SL d'origine ; stop de structure jamais reculé, bougie en formation exclue ; pivots confirmés après PivotStrength bougies ; g_tl construit avant TrendFromLines ; t_end d'une zone cassée = bougie de cassure ; TrendOf = 2 sur 3 sans contraire ; zone M5 peut porter l'entrée sans compter dans ntf ; un ordre dont le candidat passe en warn est conservé.

## A — règle non appliquée / comportement faux
- A1 HeldBias (Trade ~1208) : `m_dir_sym[i]` jamais assigné → aucune tenue de direction, tableaux qui grossissent de 3 cases toutes les 5 s. Correctif : `m_dir_sym[i] = sym;`.
- A2 FDS_EvalZone (Engine ~654-722) : une cassure survenant pendant un contact prolongé (> n_react bougies) ou juste après une réaction n'est pas détectée : la bougie est sautée sans test de clôture au-delà du bord. Zone cassée comptée ouverte → confluence, candidate, objectif, TrendFromBreak en retard. Correctif : tester la cassure dans la boucle de saut.
- A3 SyncOrders (Trade ~1125) : la conservation « fallback » (20n) garde un ordre même quand le candidat est bloqué par une règle (garde de corrélation F4, 2 entrées, refus, marge). Correctif : ne garder que si la clé est absente des candidats, pas si elle est bloquée.
- A4 Zones emboîtées : HasOrder/HasPosition comparent la clé exacte ; une zone plus fine formée dans la zone d'un ordre/position reçoit un second ordre → deux entrées sur la même idée. Correctif : refuser un candidat contenu dans (ou contenant) la zone d'un ordre/position existant de même sens.

## B — fragile
- B1 La direction tenue n'est visible que dans Process : plan.csv, panneau PLAN, fondamental et simulateur lisent BiasFor → « neutre (manuel) » et pastille rouge pendant une tenue. Correctif : lecture `HeldBiasOf(sym)` sans effet de bord.
- B2 Stop d'achat : spread compté deux fois (entrée à l'ASK + stop lo − spread) ; vente une fois. Risque asymétrique selon le sens.
- B3 Stop de structure posé exactement sur le pivot, sans marge : un retest de mèche sort la position.
- B4 Fenêtre de scan en bougies (500) : une zone M5/M15 de plus de 41 h / 5 jours disparaît du scan → ordre annulé « zone plus candidate » alors que la zone n'est pas remplie.
- B5 Avec technique + fondamental, « direction contraire » n'est atteinte que si le fondamental confirme aussi le contraire : la tenue peut durer indéfiniment. À décider.
- B6 Conservation fondée sur le commentaire d'ordre (courtiers qui le réécrivent) : prévoir une table ticket → clé.
- B7 Avec BiasRequired = false, le fallback exige bias ≠ 0 : retour aux annulations.
- B8 g_tf_piv/tl/brk non remis à zéro quand un scan échoue : TrendText périmé.
- B9 Cassure par gap (bougie entièrement au-delà, sans contact) non détectée.

## C — mineur
- C1 warn « stop sous le minimum » écrasé par le warn ratio ; en AUTO seuls les warns « ratio » sont signalés.
- C2 Signal « sous 1:3 » en AUTO ignore la fenêtre d'annonce.
- C3 Identifiant du refus passager sans date : « une fois pour toujours ».
- C4 Test de FREEZE_LEVEL mal posé (distance entrée–marché, pas entrée–stop).
- C5 p == 0 classé « gain ».
- C6 PivotLean en retard de PivotStrength bougies (3 jours sur D1) : source du clignotement, la tenue en est la parade.
- C7 Test `rising` redondant dans TrendFromLines.
- C8 « (manuel) » écrit quand il n'y a aucune direction.

## Ordre de correction suggéré
A1 → A2 → A3/A4 → B1/B2/B3 → B4.
