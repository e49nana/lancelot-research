# Lancelot Z01 — spécification de la refonte

**Version 1.4 du 26.10.2026, révisée le 27.10. Version publique.**

> *Publié le 27.11.2026, révisé le 29.11. Le « trader de référence » est le trader discrétionnaire dont la méthode sert de base à Lancelot ; il n'est pas nommé. Sola est l'auteur.*
>
> *Version publique : les définitions des figures, l'algorithme de direction, le choix des zones, le placement de l'entrée et du stop, et toutes les valeurs de ces règles sont retirés, comme le tableau des valeurs (section 11) et les zones mesurées (section 12). Restent les principes, le cadre, la gestion, les garde-fous, la validation et l'optimisation (juge, export, protocole, verdict). Les sections retirées en entier sont signalées à leur place.*

- **Sources** : les 98 réponses du questionnaire (questions A1 à O5, arbitrages R1 à R13, valeurs S1 à S11), l'heure du plan fixée le 23.10, et les 40 trades de référence mesurés le 21.10 ([`2026-10-21-trades-de-reference.md`](2026-10-21-trades-de-reference.md)).
- **1.1** : heure du plan ; choix de conception du build 23.10a.
- **1.2** : retours de Sola après le premier lancement du 23.10. Les valeurs se tirent des trades de référence (principe 6) ; entrée de M5 à H1 comme ses trades ; Lancelot sur plusieurs graphiques ; bouton POSER toujours visible ; dernier trade dessiné comme ses captures.
- **1.3** : les valeurs des règles mesurées sur ses zones (boîtes des figures, impulsion, marge et bornes du stop par marché) ; entonnoir au choix par un réglage, le rejeu tranche (Sola, 23.10).
- **1.4** : rejeu du 26.10 ([`2026-10-26-rejeu.md`](2026-10-26-rejeu.md)), décisions de Sola du 26.10.
  - Zone d'entrée valable un temps limité.
  - Route vers l'objectif barrée par les zones D1 seulement.
  - Taille de position par le profit réel du symbole.
  - Lancelot devient optimisable (principe 7, section 14) : les règles que ses trades ne montrent pas deviennent des réglages, avec un juge et un export pour l'optimisation de MT5.
  - 27.10 : juge corrigé après le rejeu de contrôle (build 27b, section 14).
  - 27.10 : test conforme au compte réel après les contrôles EURUSD et or (build 27c, [`2026-10-27-rejeu-controle-2.md`](2026-10-27-rejeu-controle-2.md)) : fin et reprise de séance (3.6), commission FTMO dans le juge (14), clé d'une position lue sur son ouverture (10.4), fermeture du vendredi sur la fin de cotation observée (10.4).
- **Règle de travail** (O5) : tout changement est d'abord écrit ici, puis codé en un seul build.

**Légende**
- **(C1)** : réponse au questionnaire.
- **(n° 11)** : règle tranchée.
- **(R6)** : arbitrage.
- **(S2)** : valeur acceptée.
- **[R-obs]** : observé sur les trades de référence (n = nombre de trades où la valeur se lit).
- **[Sola]** : règle de Sola, que les trades de référence ne montrent pas.
- **[conception]** : conséquence technique des règles, sans nouvelle règle de trading.

## 0. Principes

1. **Répliquer la méthode du trader de référence, dans son ordre** (C1). On repère un centre d'intérêt en long terme, on descend à mi-parcours dans ce centre d'intérêt, puis on y cherche l'entrée. On ne balaie pas tout le marché à chaque bougie. En 1.3, ses trades montrent un autre entonnoir (section 2.5, principe 6).
2. **Un plan par jour, établi par Lancelot** (C1, C2). La direction proposée s'applique d'office ; Sola peut la corriger à tout moment (D5, R3).
3. **Des zones fractales** (A1). La confluence, ce sont des zones plus petites dans des zones plus grandes.
4. **Une seule décision** [conception]. Le plan et les ordres sont calculés à un seul endroit ; graphique, panneaux, simulateur et « dernier trade possible » lisent ce calcul sans le refaire.
5. **L'étalon : les trades de référence** (O2, O3).
6. **Ses trades font foi** (Sola, 23.10). Quand ses explications et ses trades divergent, ses trades l'emportent. Chaque valeur se tire de ses trades quand ils la montrent ; ce qu'ils ne montrent pas reste la règle de Sola.
7. **L'optimisation tranche ce que ses trades ne disent pas** (Sola, 26.10).
   - Les figures restent celles mesurées sur ses trades.
   - La gestion, les filtres et les durées sont cherchés par l'optimisation génétique de MT5.
   - Le juge est fixé d'avance : un profit robuste en R, vérifié sur des données jamais vues (section 14).
   - Les valeurs écrites dans cette spécification sont les valeurs par défaut des réglages.

## 1. Cadre

| | |
|---|---|
| Marchés | EURUSD, or (XAUUSD), pétrole (US Oil), BTCUSD, Boom 1000 (B1, R13). Le nom exact de chaque symbole est un input, car il varie selon le courtier. |
| Compte | Démo (B2). Les règles d'une prop firm s'ajouteront le jour venu (B3). |
| Mode | AUTO à terme (B4). Parcours : rejeu (O1 à O3), puis un mois de SIGNAL sur démo (O4), puis AUTO sur démo. |
| Fréquence visée | 1 configuration par semaine et par marché, 5 au plus par semaine (B5). |
| Style | Long terme D1, intermédiaire H4, entrée de M5 à H1 comme ses trades. La direction est lue sur les unités supérieures. |
| Graphiques | Lancelot tourne sur plusieurs graphiques ; chacun ne trade que son marché (section 6). |

## 2. Le plan du jour

### 2.1 Rythme

- **Établissement** : chaque jour à 08:00, heure du serveur (C2). L'heure est un input. Au démarrage, s'il n'y a pas de plan pour la journée en cours, il est établi tout de suite [conception].
- **Durée** : le plan court jusqu'au plan suivant (C5, D8).
- **Entre deux plans** :
  - une zone du plan cassée en sort ;
  - l'arrêt du jour bloque les nouveaux ordres (C5) ;
  - les nouvelles zones d'entrée qui se forment dans l'entonnoir choisi sont retenues (C4).
- **Conservation** : le plan est écrit dans un fichier quand il est établi ; un redémarrage le relit au lieu de le recalculer [conception].

### 2.2 Contenu (C3)

- Direction.
- Zones long terme retenues (D1).
- Zones intermédiaires (H4).
- Zones d'entrée surveillées (M5 à H1).
- Ordres prévus (entrée, stop, taille).
- Repères opposés (lignes jaunes) et imbalances visées.
- Annonces du jour.
- Risque du jour.

### 2.3 Étape 1 : la direction

*Règles de la direction et algorithme (S10) : retirés de la version publique.* Restent :

- **Confirmation** (R3) : la proposition de Lancelot s'applique d'office. Telegram l'annonce chaque jour. Sola peut la corriger à tout moment depuis le panneau PLAN ; la correction tient jusqu'au plan suivant.
- **Aucune direction** (R4) : Lancelot demande à Sola de choisir (alerte et Telegram). Sans réponse, aucun nouvel ordre.
- **Trade manuel** : quand il n'y a pas de direction, un trade manuel la fixe (N5).
- **Fondamental** (D7, R5) : pour EURUSD, il doit confirmer la direction technique, sinon pas de trade ; pour l'or et le pétrole, le dollar ne doit pas la contredire ; BTCUSD, Boom 1000 et le testeur sont en technique seul.

Le plan montre la ligne retenue et ses contacts.

### 2.4 Étape 2 : les zones long terme (D1)

*Figures, critères de zone significative, cassure, nombre de zones et choix du centre d'intérêt : retirés de la version publique.*

- **Imbalances** : affichées. Une imbalance non comblée dans le sens du trade est un repère d'objectif et ne barre pas la route (E6, R8).
- **Inducements** : affichés seulement (E7).

### 2.5 Étape 3 : les zones intermédiaires (H4) et l'entonnoir

- **Rôle en 1.3** : les zones D1 et H4 du plan restent affichées et servent de repères opposés (ratio, sortie K5). Elles ne décident plus de l'entrée.
- **Entonnoir** (1.3, Sola) : avec l'emboîtement D1 → H4 → entrée de la version 1.1, Lancelot n'aurait pris aucun de ses 8 trades mesurés (section 12). Un réglage choisit donc l'entonnoir, et le rejeu tranche. Le critère retenu par défaut couvre 7 de ses 8 zones [R-obs], mais une boîte posée au hasard près du prix le satisfait aussi dans 58 % des cas : indice faible. Définition retirée de la version publique.

### 2.6 Étape 4 : les zones d'entrée (M5 à H1)

- **Unités** : M5, M15, M30 et H1, comme ses trades [R-obs, n = 35 captures : M15 14, M30 11, H1 7, M5 3]. Réglage (1.4) : M5 à H1 (défaut), M15 à H1, ou M15 et M30.
- *Figures, impulsion exigée et bornes de taille par marché : retirées de la version publique.*
- **Âge** (1.4) [R-obs, n = 8 ; Sola, 26.10] : une zone d'entrée ne reçoit un ordre que pendant un nombre d'heures de marché ouvert après sa figure. Au-delà, elle n'en reçoit plus et son ordre est retiré (3.6).
  - Ses 8 zones mesurées sont remplies au premier retour du prix, de 1,2 à 22,5 h après la figure, 7 fois sur 8 ; le 03.09 fait 65 h [à confirmer].
  - Au rejeu du 26.10, sans limite, un ordre sur une zone de 275 jours a bloqué l'or 113 jours sur 114.
  - Réglage optimisable, de 12 à 168 h.
- **Plusieurs zones conviennent** : la plus proche du prix (G7).
- **Retour** (R6) : l'ordre posé à la formation de la zone reste jusqu'à sa cassure, ou jusqu'à la fin de son âge (1.4). Une zone déjà touchée ne reçoit pas de nouvel ordre.

## 3. L'ordre

### 3.1 Quand

Dès que la zone d'entrée est formée, si les garde-fous le permettent (section 5).

### 3.2 Type

Ordre limite. Si le prix est déjà dans la zone, ordre au marché (I1). Un réglage active ou coupe l'ordre au marché, pour comparer les deux au rejeu ; il est actif par défaut.

### 3.3 Prix d'entrée et stop

*Retiré de la version publique : la boîte, le prix d'entrée et le stop de chaque figure, la marge du stop par marché et les bornes du stop.* Le stop tient compte du spread ; à l'achat, l'entrée aussi (I4, n° 12). Réglage optimisable (1.4) : un multiplicateur de la marge, de 0,5 à 2.

### 3.4 Taille

- **Risque** : 1 % du capital initial par entrée (R1, L2).
- **Capital initial** : un input ; s'il est vide, le solde au premier lancement [conception].
- **Calcul** (1.4) [conception] : la perte au stop se calcule avec le profit réel du symbole (`OrderCalcProfit`), comme dans le testeur et le simulateur.
  - Au rejeu du 26.10, la valeur du tick donnait 10 fois moins que le profit réel de l'or : chaque trade sur l'or risquait environ 10 % du capital.
  - Pas d'ordre si le profit réel est illisible, ou si la taille tombe sous le minimum du courtier.
  - La taille est arrondie vers le bas : la perte au stop ne dépasse jamais le risque visé. Un contrôle refuse quand même l'ordre au-delà de + 10 %, en filet.
  - Si la valeur du tick du symbole s'écarte de plus de 10 % du profit réel, Lancelot le signale une fois, sans bloquer.
  - Le même calcul sert au risque par idée (R1) et à la commission du BE (K1).

### 3.5 Seconde entrée

Pas de seconde entrée automatique (R9). Sola la pose à la main depuis le simulateur, plus à l'intérieur de la zone, avec le même stop et la même gestion. Ses trades ont deux entrées sur la même zone dans 8 cas sur 40 [R-obs]. L'idée porte alors 2 % (R1). Elle deviendra automatique quand le rejeu aura montré une condition mesurable.

### 3.6 Durée de vie

Un ordre reste jusqu'à la cassure de sa zone (I11), jusqu'à ce que sa zone dépasse l'âge maximal (1.4, 2.6), ou jusqu'à la fin de la séance (27c). Il n'y a pas d'autre raison de le retirer (I12), même si le prix touche la zone sans le remplir (I13). Une annonce ne retire rien (n° 17).

- **Fin et reprise de séance** (27.10, build 27c) [données, n = 104 réouvertures de l'or] :
  - 15 minutes avant chaque fermeture de séance du symbole (pause quotidienne, week-end), Lancelot retire ses ordres d'entrée et d'ajout en attente. Accordé à 5 minutes, porté à 15 en codant : dans le testeur, seul un tick déclenche le retrait, et le dernier tick d'un jour peut venir avant la dernière bougie habituelle.
  - Après la réouverture, il les repose si la zone est toujours valable, mais pas pendant les 5 premières minutes.
  - Raison : sur MetaQuotes-Demo, la première bougie M5 après la pause de l'or est anormale 44 fois sur 104 (mèche basse géante, spread ×5) ; la suivante est normale. Le testeur y remplissait les achats limites : 24 des 57 R du contrôle de l'or ([`2026-10-27-rejeu-controle-2.md`](2026-10-27-rejeu-controle-2.md)).
- **Ordres posés à la main** (simulateur, seconde entrée) [conception] : ni l'âge ni la fin de séance ne les retirent, car c'est la décision de Sola. La cassure de leur zone les retire, comme avant.
  - Lancelot les reconnaît de deux façons : une variable globale du terminal posée avec l'ordre, et les lignes `MANUEL_LIMITE` ou `MANUEL_AJOUT` du journal, de tous les builds.
  - Marché fermé : rien n'est retiré, l'ordre attend la réouverture.

### 3.7 Ratio

- **Cible** : un ratio fixe, à condition qu'aucune zone forte ne barre la route (J1). Réglage optimisable (1.4) : de 1,5 à 5 R.
- **Zone forte** (R10) : une zone D1 ou H4 du plan, du sens opposé, non cassée ; ce sont les repères jaunes. En 1.4, elle sert à la sortie complète (K5).
- **Zone qui barre la route à l'entrée** (1.4) [R-obs, n = 8 ; Sola, 26.10] : une zone du plan, du sens opposé, non cassée, entièrement au-delà de l'entrée. Une zone qui contient l'entrée ne barre pas la route.
  - Avec les zones D1 et H4, 2 ou 3 de ses 8 trades passaient ; avec les zones D1 seulement, ses 8 passent (le 16.09 [à confirmer]).
  - Réglage optimisable : D1 (défaut), D1 et H4, ou aucune.
- **Imbalance non comblée** : elle ne barre pas la route (R8).
- **Sous le ratio visé** : signal seulement, Sola décide (J2).

### 3.8 Ajouts

Sur une nouvelle zone d'entrée du sens du trade, seulement quand la position est à BE (I14, R12). Chaque ajout porte le risque d'une entrée (1 %) ; 2 ajouts au plus par idée.

## 4. Gestion

- **Sorties** : aucun objectif n'est posé chez le courtier ; Lancelot gère les sorties (n° 13).
- **BE** : à 1 R (n° 14), à l'entrée + spread + commission (K1). Réglage optimisable (1.4) : aucun, 0,5, 1, 1,5 ou 2 R.
- **Stop suiveur** : dès le BE (K4), sur l'unité de la zone d'entrée (K2). À chaque nouvelle zone du sens du trade formée sur cette unité, le stop passe derrière elle, comme le stop initial (K3, S7).
  - Réglage optimisable (1.4) : unité d'entrée (défaut), H1, ou aucun.
  - Sans BE, il part dès la première zone du sens formée après l'ouverture, s'il améliore le stop [conception].
- **Gain partiel** : la moitié de la position à 3 R (J3, S4). Réglage optimisable (1.4) : aucun, ou de 1 à 4 R.
- **Sortie complète** : quand le prix atteint la zone opposée (K5), c'est-à-dire une zone D1 ou H4 du plan, du sens opposé, non cassée (R10). Réglage optimisable (1.4) : oui (défaut) ou non.
- **Week-end** (R11, S8) :
  - EURUSD, or et pétrole : positions fermées le vendredi, une heure avant la fermeture du marché ;
  - BTCUSD (s'il cote le week-end) et Boom 1000 : restent ouverts ;
  - ordres en attente : retirés 15 minutes avant la fermeture, reposés après la réouverture s'ils sont toujours valables (3.6, 27c).
- **Annonces** : pas de sortie avant une annonce (K6, n° 17).

## 5. Garde-fous et limites

- **Risque** : 1 % par entrée, 2 % au plus par idée, seconde entrée manuelle comprise (R1).
- **Idées et ordres** : 2 idées ouvertes au plus, ajouts compris, et 5 ordres en attente au plus, tous symboles (R2). Pas de limite par symbole (L4).
- **Arrêt du jour** : à −2 % du capital initial en pertes closes (R1, L6), ou après 3 pertes (n° 16), selon ce qui arrive en premier. Il court jusqu'à minuit du serveur (L8).
- **Corrélation** : positions seulement (L7).
- **Annonces** : aucun nouvel ordre de la publication à 15 minutes après (n° 17, M1, S6). Sans objet pour Boom 1000.
- **Spread** : pas de nouvel ordre si le spread dépasse 10 % du risque, c'est-à-dire de la distance entrée–stop (M2, S5).
- **Minuit** : aucun nouvel ordre de 23:30 à 01:00, heure du serveur (M3, S8).
- **Fin et reprise de séance** (27c) : aucun nouvel ordre dans les 15 dernières minutes avant une fermeture de séance du symbole, ni dans les 5 premières minutes après la réouverture (3.6).
- **Sessions** : aucune session interdite (n° 18).

## 6. Écran et outils

- **Graphique** (N1) : direction et sa ligne ; plan du jour et zones du plan ; ordre ou position en cours (zone, entrée, SL, repère) ; état des garde-fous ; imbalances ; dernier trade possible ; tableau des symboles.
- **Dernier trade possible** : le dernier ordre ou signal du journal de Lancelot, donc la même décision que l'exécution [conception, principe 4]. Seules les lignes écrites par le build en cours comptent. Il est dessiné comme ses captures (1.2, Sola) : boîte grise sur la zone ; ligne d'entrée en tirets, bleue à l'achat, rouge à la vente ; SL en tirets orange ; repère en pointillé jaune ; flèches d'entrée et de sortie reliées par un pointillé ; un ordre jamais rempli est marqué « non rempli », une sortie sans clôture au journal est marquée « estimation ».
- **Plusieurs graphiques** (1.2, Sola) : Lancelot tourne sur autant de graphiques que Sola veut.
  - Chaque graphique ne trade que le marché qu'il affiche : ordres, gestion, alertes, Telegram et journal de ce marché.
  - Deux graphiques du même marché : le premier lancé trade, l'autre affiche ; si le premier est fermé, l'autre prend le relais.
  - Les limites communes (2 idées, 5 ordres, arrêt du jour) se lisent sur le compte : elles valent pour l'ensemble.
  - Une position ou un ordre de Lancelot sur un marché qu'aucun graphique ne trade n'est plus géré : alerte, une par marché et par heure [conception].
- **Panneaux** (N2) : tableau des symboles, PLAN, journal des zones, track record, réglages, mesure, fondamental, simulateur. Le panneau PLAN reçoit des boutons pour corriger la direction (R3, R4).
- **Analyse complète** (toutes les zones, toutes les unités) : un mode « analyse » derrière un bouton (N3).
- **Simulateur** : ses ordres suivent les mêmes règles et la même gestion, en SIGNAL comme en AUTO (N4). C'est lui qui pose la seconde entrée (R9). Le bouton POSER reste visible ; quand un garde-fou bloque, un premier clic le change en « CONFIRMER ? » pendant 10 secondes, un second clic envoie l'ordre. Certaines règles ne se lèvent jamais : une zone, une entrée ; la taille minimale ; deux idées ouvertes ; la fenêtre du vendredi.
- **Réglages** : au démarrage, un rappel liste ce qui diffère des inputs, mode compris (N6). Les inputs sans effet sont retirés.
- **Alertes** : MT5 et Telegram (N7). Telegram envoie aussi la direction proposée chaque jour (R3) et la demande de choix quand il n'y a pas de direction (R4).

## 7. Validation

- **Rejeu** : sur un an et 5 marchés (O1), en couvrant juillet à octobre 2026. Le serveur de Sola (MetaQuotes-Demo) n'a ni BTCUSD ni pétrole ; ce rejeu-là ne vérifie que 8 des 22 trades (EURUSD, or). BTC et pétrole demandent un autre courtier.
- **Entonnoir** : le rejeu compare les deux réglages (2.5). Chaque réglage a ses fichiers, et le journal note l'entonnoir de chaque entrée.
- **Étalon** : 22 trades de référence tombent sur nos marchés avec un graphique d'entrée de M5 à H1 [R-obs] :
  - EURUSD : 22.07, 07.08, 16.09 ;
  - BTCUSD : 11.07, 13.07, 14.07, 20.07, 22.07, 26.07, 24.08, 19.09, 22.09, 04.10 ;
  - pétrole : 28.07, 07.09, 08.09, 22.09 ;
  - or : 15.07, 03.09, 29.09, 02.10, 07.10.
- **Correspondance** : un trade de Lancelot correspond à l'un des siens s'il a le même jour, le même sens et la même zone, avec une entrée et un stop à une hauteur de sa zone près (O2, S11). Lancelot journalise ses trades ; la comparaison se fait hors de MT5.
- **Seuils de passage** :
  1. au moins 5 de ces trades retrouvés (O3 ; la liste est passée de 11 à 22 [à confirmer : 5 suffit-il ?]) ;
  2. puis un mois de SIGNAL sur démo (O4) ;
  3. puis AUTO sur démo.
- **Dans le testeur** : la direction technique s'applique d'office, sans fondamental (R5). L'ordre au marché est comparé activé et coupé (I1).
- **Optimisation** (1.4) : voir la section 14. Sur MetaQuotes-Demo, ses 8 trades tombent dans la réserve (mai à octobre 2026) : ils servent de contrôle, pas de cible.

## 8 et 9. Changements et contenu du build 23.10a

*Retirés de la version publique : ils détaillent les règles. Le [CHANGELOG](../../CHANGELOG.md) résume chaque build.*

## 10. Choix de conception

*10.1 (plan et direction) et 10.2 (zones) : retirés de la version publique.*

### 10.3 Ordres

- **Une idée par symbole** [à confirmer, L4] : un nouvel ordre d'entrée seulement s'il n'y a ni position ni ordre d'entrée sur le symbole.
- **Âge d'une zone** (1.4) : il se compte en bougies M5 cotées depuis la dernière bougie de la figure. Le week-end et les pauses ne comptent pas. Si l'historique M5 manque, l'âge est inconnu : pas de nouvel ordre, et rien n'est retiré.
- **Ordres à la main** (1.4) : le ticket de chaque ordre posé par le simulateur est gardé (variable globale du terminal), et l'âge ne le retire pas (3.6).
- **Fin et reprise de séance** (27c) [conception] :
  - Une fin de séance se lit de deux façons, et la plus proche compte : les séances du courtier (une fin suivie d'au moins 30 minutes sans séance) et les pauses de cotation des deux dernières semaines, jour par jour (deux bougies M5 séparées de plus de 30 minutes).
  - Le relevé des pauses se fait une fois par jour et par marché. Après un jour férié de fermeture anticipée, le même jour de la semaine retire ses ordres à la même heure pendant deux semaines au plus.
  - La réouverture est la première bougie M5 après une pause de plus de 30 minutes.
  - Un ordre retiré à la fin de séance est noté `ANNULE` au journal, avec la raison.
- **Une zone, un ordre** : une zone déjà jouée ou refusée ne reçoit pas d'autre ordre, simulateur compris.
- **Prix** : entrée et stop arrondis au pas de cotation du symbole ; le stop BE est arrondi du côté qui protège.
- **Calendrier indisponible** (n° 17) : hors testeur, aucun nouvel ordre sur les marchés soumis aux annonces.
- **Vendredi** : aucun nouvel ordre dans la fenêtre de fermeture du vendredi (il serait fermé aussitôt).
- **Compte netting** : ni ajout ni seconde entrée, puisque le compte ne tient qu'une position par symbole.
- **R2** [à confirmer, I12] : quand 2 idées sont ouvertes, les ordres d'entrée des autres symboles sont suspendus, puis reposés si la zone est encore vierge. Une troisième idée remplie quand même est fermée aussitôt. Une idée déjà ouverte n'est jamais fermée par cette règle.
- **Arrêt du jour** [à confirmer] : résultat clos du jour (commissions et swaps compris) à −2 % du capital initial, ou 3 pertes, jour du serveur. Une moitié prise à 3 R est un gain ; une sortie à moins de 0,05 R du prix d'ouverture est un BE, pas une perte.
- **Capital initial** : sans input, il est gardé en variable globale du terminal, réécrite à chaque lancement (MT5 efface une variable globale restée 4 semaines sans être touchée).

### 10.4 Gestion

- **BE** : prix d'ouverture ± commission aller-retour. Le spread est déjà compté : un achat s'ouvre à l'ask et se ferme au bid.
- **Clé d'une position** (27c) : la zone et la nature (entrée, ajout, seconde entrée) d'une position se lisent sur la transaction qui l'a ouverte, et non sur son commentaire. Après une clôture partielle, le testeur efface le commentaire de la position : au contrôle du 27.10, le stop suiveur passait alors en H1 au lieu de l'unité d'entrée (21 fois sur l'or, 2 en EURUSD), et le journal perdait la zone.
- **Moitié** : arrondie au pas de volume ; rien si la moitié est sous le volume minimum ; une seule fois.
- **Vendredi** : 60 minutes avant la fin de la dernière séance du vendredi, pour les symboles sans séance le samedi, ou avant la fin de cotation observée si elle vient plus tôt (27c). Au contrôle de l'or du 27.10, une position avait été gardée du 14.08 au lundi 17.08 : la séance déclarée par MetaQuotes-Demo ne colle pas à la dernière cotation [à confirmer].
- **Marché fermé** : la gestion attend la réouverture ; rien n'est envoyé au courtier marché fermé.

### 10.5 Testeur et fichiers

- **Plusieurs graphiques** (1.2) : le premier graphique d'un marché le prend dans une variable globale du terminal et la garde vivante chaque seconde ; s'il se tait 15 secondes, un autre graphique du même marché prend le relais. Journal et plans sont des fichiers partagés : quelques essais si un autre graphique écrit au même instant.
- **Heures de pause illisibles** (S8) : Lancelot refuse de démarrer plutôt que de couper la pause en silence.
- **Testeur** :
  - il suit le symbole du graphique seulement (un rejeu par marché) ;
  - ses fichiers s'appellent `rejeu_<symbole>_<bougie|aucun>_…` selon l'entonnoir et sont refaits à chaque lancement ;
  - pas de minuterie d'une seconde (1.4) : le testeur la simule seconde par seconde et elle ralentissait chaque passe ; tout passe par les ticks ;
  - pendant une optimisation (1.4), aucun fichier n'est écrit, car les agents partagent le dossier commun. Seul le terminal écrit l'export (section 14) ;
  - le critère du testeur est le juge de la section 14 ;
  - au lancement d'une passe (1.4), les variables globales de Lancelot sont remises à zéro : d'une passe à l'autre, un agent pourrait garder le risque initial ou la moitié prise d'une position au même numéro ;
  - ni calendrier, ni corrélations, ni climat dans le testeur (1.4) : le testeur est en technique seul.
- **Deux terminaux sur le même PC** [limite connue] : le dossier commun `Terminal\Common\Files\Lancelot` est partagé. Si un second terminal fait tourner Lancelot, mettre `InpFilesCommon = false` sur l'un des deux.

## 11. Les valeurs et leur source

*Retiré de la version publique.*

## 12. Mesure de ses zones

- **But** : remplacer les valeurs « à mesurer » par celles des zones que le trader de référence a réellement tradées.
- **Données** : les bougies du courtier de Sola, du 1er juin au 23 octobre 2026, de D1 à M5.
- **Règle** (corrigée en 1.3) : un seuil qui manque l'une de ses zones est relâché juste assez pour la retrouver. Un seuil que toutes ses zones respectent déjà reste tel quel : 8 trades sont trop peu pour le resserrer (la valeur la plus stricte tomberait exactement sur l'un d'eux).
- **Résultats (23.10)** :
  - MetaQuotes-Demo n'a pas BTCUSD, et le « WTI » trouvé est l'action W&T Offshore (3 à 5 $), pas le pétrole : BTC et pétrole ne sont pas mesurés.
  - 15 de ses trades ont une zone tracée sur les autres marchés ; 8 sont reproduites par une figure de son unité d'entrée (recouvrement ≥ 60 %). Les 7 autres viennent d'une autre unité, d'une figure plus ancienne ou d'un simple niveau.
  - Avant son entrée, 7 de ces 8 zones n'avaient pas été touchées (corrigé en 1.4).
  - *Le tableau des 8 zones (unités, figures, boîtes) est retiré de la version publique.*

## 13. Ce que contient le build 1.4

1. **Taille de position** : profit réel du symbole, contrôle de la perte au stop, écart de la valeur du tick signalé (3.4).
2. **Âge de la zone d'entrée** : au-delà, l'ordre est retiré, sauf s'il a été posé à la main (2.6, 3.6, 10.3).
3. **Route** : à l'entrée, seules les zones D1 entièrement au-delà de l'entrée la barrent (3.7).
4. **Réglages optimisables** : âge, route, ratio, entonnoir, ordre au marché, unités d'entrée, marge, BE, stop suiveur, moitié, sortie à la zone opposée (section 14).
5. **Juge et export** pour l'optimisation de MT5 (section 14).
6. **Testeur allégé** : scan des unités d'entrée limité à l'âge, pas de minuterie, ni calendrier ni climat, aucun fichier pendant une optimisation, variables globales remises à zéro à chaque passe.
7. **Build 27c** (27.10), un test conforme au compte réel ; la stratégie ne change pas : fin et reprise de séance, commission FTMO dans le juge et l'export, clé d'une position lue sur son ouverture, fermeture du vendredi sur la fin de cotation observée.

## 14. Optimisation (1.4)

**Objectif** (Sola, 26.10) : un profit robuste en R. L'imitation de ses trades n'est pas la cible. Ses 8 trades vérifiables sur MetaQuotes-Demo servent de contrôle sur la réserve.

**Réglages cherchés.**

| Réglage | Input | Plage |
|---|---|---|
| Âge maximal de la zone d'entrée (2.6) | `InpZoneMaxAgeH` | 12 à 168 h, pas de 12 |
| Zones qui barrent la route (3.7) | `InpRoute` | D1 / D1 et H4 / aucune (une zone autour de l'entrée ne barre jamais) |
| Ratio visé (3.7) | `InpTargetR` | 1,5 à 5, pas de 0,5 |
| Entonnoir (2.5) | `InpFunnel` | actif / aucun |
| Ordre au marché dans la zone (3.2) | `InpMarketInZone` | oui / non |
| Unités d'entrée (2.6) | `InpEntryUnits` | M5 à H1 / M15 à H1 / M15 et M30 |
| Marge du stop (3.3) | `InpMarginMult` | 0,5 à 2, pas de 0,25 |
| BE (4) | `InpBeAtR` | 0 (aucun) à 2, pas de 0,5 |
| Stop suiveur (4) | `InpTrail` | unité d'entrée / H1 / aucun |
| Moitié (4) | `InpPartialAtR` | 0 (aucune) à 4, pas de 1 |
| Sortie à la zone opposée (K5) | `InpExitOpposite` | oui / non |

**Ce qui reste fixe** : les figures et l'impulsion (mesurées sur ses trades), la direction, les bornes de zone et de stop, le risque et les garde-fous.

**Juge** (`OnTester`, critère « Custom max » du testeur)
- Le R d'une position close est son résultat net (profit, commission et swap) divisé par le risque visé (1 % du capital initial).
- N est le nombre de positions closes de Lancelot pendant la passe.
- Score = moyenne des R ÷ écart-type des R × √N. C'est le t de Student de l'espérance : à quel point on est sûr que le gain moyen par trade est positif.
- Sous 12 trades par an de passe (`InpOptMinTradesYear`), le score vaut −100 + 10 × N ÷ minimum (27.10, build 27b) : il reste toujours sous un vrai score et pousse l'algorithme vers plus de trades. En 27a, ce score valait 0, qui passait avant tout score négatif.
- Le drawdown n'entre pas dans le score (27.10, build 27b) ; en 27a, au-delà de 10 R, le score valait 0. Au rejeu de contrôle, les réglages par défaut faisaient 29 R de drawdown en 4 mois : presque toutes les passes auraient valu 0, et l'algorithme n'aurait plus eu de pente à suivre.
- Le drawdown, mesuré sur la courbe des R cumulés dans l'ordre des clôtures, est écrit dans l'export et jugé à l'issue.
- **Coûts** (27.10, build 27c) : MetaQuotes-Demo ne prend aucune commission. Quand le compte du testeur n'en prend pas, chaque position paie dans le juge la commission de FTMO, sur le volume ouvert :
  - paires de devises : 5 $ par lot aller-retour (`InpOptCommLot`, 2 × 2,50 $) ;
  - autres marchés, or compris : 0,0014 % du volume aller-retour (`InpOptCommPct`, 2 × 0,0007 %).
  - Tarif FTMO du 25.09.2025 [à confirmer]. Au contrôle du 27.10, la commission coûte 0,11 R par trade EURUSD (−11,7 R sur 109 trades) et 0,008 R sur l'or.
  - Le spread d'EURUSD, à 0 dans l'historique de MetaQuotes-Demo, n'est pas compté [à confirmer : quelques centièmes de R par trade].
  - Le rapport de MT5 ne change pas ; le score, l'export (colonne `couts_R`) et la ligne de fin de rejeu comptent la commission.

**Export** (frames de MT5) [conception]
- Chaque passe envoie au terminal : N, la somme des R, l'espérance, l'écart-type, le facteur de profit, le drawdown en R, les coûts en R ; la part des mois positifs, le score ; les dates de début et de fin ; les R mois par mois.
- Le terminal écrit `Lancelot\opti_<symbole>_<date>_<heure>.csv` dans le dossier commun : une ligne par passe, avec ses réglages. Le fichier est écrit au fil des passes.
  - Limite constatée le 28.10 : le fichier est ouvert sans lecture partagée, et Windows refuse de le copier tant que l'optimisation tourne. Pendant le calcul, l'export XML du tableau des résultats de MT5 sert de contrôle. Au prochain build : ouverture en lecture partagée (`FILE_SHARE_READ`).
- Une passe déjà calculée et reprise du cache du testeur n'envoie rien (MT5 ne la refait pas) : avant le lancement officiel, on vide le cache du testeur ; après une interruption, on garde tous les fichiers `opti_*.csv` du lancement.

**Protocole**
1. Une passe de mesure, aux réglages par défaut, pour connaître la durée d'une passe.
2. Optimisation génétique, critère « Custom max », modèle « 1 minute OHLC » :
   - période du 01.01.2019 au 30.04.2026, à ajuster à l'historique M1 disponible ;
   - forward personnalisé au 01.07.2024 ;
   - un lancement pour EURUSD, un pour l'or.
3. Réserve : du 01.05.2026 au 23.10.2026, jamais dans une optimisation.
4. Les finalistes sont confirmés avec le modèle « Chaque tick basé sur les ticks réels ».

**Verdict** (règles fixées avant le lancement). Un jeu de réglages est retenu s'il passe les quatre épreuves :
1. **Forward** : l'espérance par trade, divisée par son écart-type, garde au moins la moitié de sa valeur d'optimisation (WFE ≥ 0,5), sur chaque marché.
2. **Plateau** : ses voisins gardent au moins 70 % de son score. Les voisins sont les jeux décalés d'un cran sur un seul réglage ; ils sont testés par une petite optimisation complète autour du candidat.
   - **Réglage sans effet** (constaté le 04.11 sur l'export) [conception] : quand aucune zone ne barre la route (`InpRoute` = aucune), le ratio visé (`InpTargetR`) ne change aucun trade. Les 54 groupes de passes qui ne diffèrent que par lui ont des résultats identiques.
   - Au verdict, ces passes comptent pour un seul jeu de réglages : pour le plateau, pour la PBO et pour le nombre de jeux testés.
3. **PBO** inférieure à 20 %, calculée par validation croisée combinatoire (CSCV) sur les R mensuels de toutes les passes.
4. **Réserve** : espérance positive sur chaque marché.
   - Même test sur GBPUSD, avec les bornes d'EURUSD : pour ce rejeu, `InpSymEURUSD` = GBPUSD.
   - Ses 8 trades : on compte combien Lancelot en retrouve.
   - Argent et USDJPY : Lancelot n'a pas de bornes pour eux [à décider].

**Issue**
- **Si tout passe** : le risque par trade est choisi pour que le plus grand drawdown en R (optimisation, forward, réserve) tienne la limite de la prop firm. Puis un mois de SIGNAL sur démo (O4), et AUTO.
- **Sinon** : cette famille de règles n'a pas d'avantage sur ces marchés. On change de famille, pas de réglages.

**Durée et coût** [conception]
- MT5 teste de 1 300 à 10 000 passes environ : population de 64 à 256, au moins 15 générations. Il reprend où il en était après une interruption.
- Sur le MQL5 Cloud, une heure d'agent coûte 0,08 $ à l'indice de performance 100.
- **Mesure du 27.10** (build 27c) : 1 min 20 s pour un an d'EURUSD sur un agent, soit environ 7 minutes par passe de 5,5 ans. Le PC de Sola a 8 agents sur 4 cœurs : environ 700 passes par jour, 1 à 2 semaines par marché pour 5 000 à 10 500 passes [estimation]. Le MQL5 Cloud aurait pris quelques heures pour environ 75 à 260 $ par marché.
- **Choix de Sola (27.10)** : l'optimisation tourne sur son PC, EURUSD d'abord, puis l'or, sans le MQL5 Cloud.
