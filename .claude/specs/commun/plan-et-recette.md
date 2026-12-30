# Plan et recette

Chaque lot est jouable et validé avant le suivant.

| Lot | Contenu | Validé quand |
|---|---|---|
| 0. Socle ✔ | Mod vide, réglages, `/na_ou`, monde de test | Il charge sans erreur avec et sans Technic |
| 1. Régions ✔ | Six biomes repeints, sans relief | Même graine, même carte dans deux ordres d'exploration |
| 2. Marais complet (à valider en jeu) | Relief, geysers, gaz, 4 créatures, 3 petites structures | Une heure de jeu agréable, portails sûrs |
| 3. L'Alambic Noyé (à valider en jeu) | Assemblage, autel, moteur de boss, Dame Vitriol | Combat à 1 et à 4 joueurs |
| 4. Titans (à valider en jeu) | Biome, Nef des Côtes, L'Inachevé | Idem |
| 5. Désert (à valider en jeu) | Biome, tempêtes, Palais Renversé, Le Souffleur | Idem |
| 6. Mécanique (à valider en jeu) | Biome, Horloge Zéro, Contremaître Zéro, et le Manège Rouillé avancé du lot 10 | Aucun joueur bloqué ni écrasé en 100 changements |
| 7. Abysses | Biome, dose, Crâne du Réacteur, Criticalis, pistolet laser | Jouable avec et sans Technic et `3d_armor` |
| 8. Passerelle Technic | Générateur, déchets, vitrification, décontamination | Bilan d'énergie validé, aucune boucle gratuite |
| 9. Entrailles | Biome, alerte, Castel-Cœur, Cœur-Roi | Voie discrète et voie de force finissables |
| 10. Merveilles, Arbre Renversé et Roi Parti | Six merveilles de biome, quatre lieux du Nether classique, signes et apparitions | Chacune visitable sans combat, effets réversibles, aucun bloc de joueur touché |
| 11. Équilibrage | Butin, économie, performances, traductions | Budgets d'[architecture](architecture.md) tenus |

Les lots 2 et 3 forment une **tranche complète** : tout ce qui sera réutilisé ensuite y est éprouvé.

Une merveille peut être avancée dans le lot de son biome si le temps le permet : c'est un bon premier essai d'assemblage, sans boss.

## Reprise
Lots 2 à 6 codés le 30 décembre 2026.
- **À faire :** les jouer (`NA_SURVIE=1 tools/server.sh start`, puis `/na_visite horloge`, `palais`, `nef` ou `alambic`). Rien n'a encore été vu dans un vrai client graphique, ni les sons écoutés.
- **Lot 6, à regarder de près dans un vrai client :** la rotation du manège et des planètes, le sens des montures, les aiguilles, la taille des ordres de Zéro à l'écran. Les tests ne voient que le serveur.
- **Lot 6, à vérifier :** la force du Magnétare. Sa mesure dans `make itest` (partie `mecanique`) a passé puis échoué ; le test vient d'être réécrit et n'a pas été relancé jusqu'au bout.
- **Ensuite :** lot 7, les Abysses, après un nouveau go.

## Tests automatiques
- Fonctions pures (régions, tirages, placement) testables avec `luajit`, sans le jeu.
- `luacheck` sans avertissement nouveau.
- Démarrage d'un serveur sur un monde jetable, génération d'une zone par étage, analyse des logs.

## Tests en jeu
1. **Déterminisme :** générer une zone d'ouest en est, puis l'inverse sur une copie, et comparer les blocs.
2. **Coutures :** un grand site à cheval sur 8 chunks, visité depuis chaque côté.
3. **Non-écrasement :** miner et vider un coffre au bord d'un chunk, générer le voisin, vérifier que rien n'est revenu.
4. **Portails :** 50 arrivées par biome, aucune dans l'acide, le sable ou une arène.
5. **Manteau :** aucune fuite de lave dans les sites.
6. **Boss :** mort du joueur, déconnexion, déchargement de zone, redémarrage serveur en plein combat.
7. **Butin :** quatre joueurs, un coffre chacun, pas de doublon après redémarrage.
8. **Radiation :** dose identique avant et après reconnexion ; mesurer le temps serveur avec 20 joueurs dans les Abysses.
9. **Énergie :** aucun cycle de recettes ne rend plus d'EU ou d'uranium qu'il n'en consomme.
10. **Cohabitation :** avec et sans `technic`, `climate_api`, `3d_armor`.

Tests uniquement sur un monde jetable ou une copie. Jamais sur le monde du serveur.

## Décisions
- 2026-12-27 : le Nether déjà exploré est conservé.
- 2026-12-27 : modèles 3D simples d'abord, remplacés ensuite sans changer le code.
- 2026-12-27 : specs rangées dans `.claude/specs/`, un fichier par biome.
- 2026-12-27 : le Nether s'étend de -5000 à -10000.
- 2026-12-27 : la Cour du Roi Parti est validée ; le Roi hante encore le serveur, comme une présence sans combat.
- 2026-12-27 : lot 0 terminé. La carte des biomes est calculée sans lire le monde, et testée identique dans le moteur 5.15.1 et avec luajit.
- 2026-12-27 : la signature de la carte est gardée dans le monde ; un réglage changé après coup est signalé dans le journal.
- 2026-12-27 : lot 1 terminé. Coût mesuré : environ un quart à un tiers du temps de `nether` par chunk peint, sur le poste de développement.
- 2026-12-27 : peinture branchée sur `nether.mapgen.decorate_dungeons` plutôt que dans une passe séparée, deux fois plus coûteuse.
- 2026-12-27 : lacs ajoutés dès le lot 1 (Abysses, marais, Entrailles) et matières doublées, après retour sur l'aperçu.
- 2026-12-27 : textures en style Minecraft par défaut, 16 × 16. Deux essais écartés : contours noirs (« trop dessinées »), puis reliefs éclairés (« trop détaillées »).
- 2026-12-27 : lacs et matières compris, la peinture coûte 28 à 34 % du temps de `nether` par chunk, pour une cible de 30 %. À remesurer sur le serveur.
- 2026-12-27 : combinaison antiradiation fournie par `hazmat_suit`, pas de doublon dans le mod.
- 2026-12-30 : un vrai client se connecte sans fenêtre (`video_driver = null`). `make itest` s'en sert pour mesurer envols, dégâts, brouillard et mécanismes.
- 2026-12-30 : petites structures dessinées en Lua plutôt qu'en `.mts` : elles varient, se relisent et se testent. Aucun mécanisme n'écrit sur la carte, tout se recalcule depuis le lieu.
- 2026-12-30 : lacs, terrasses et lieux évitent la roche profonde (bruit sous 0,5), où `nether` cache des sources de lave. La place des lacs a donc changé depuis le lot 1 : un monde commencé avant le signale dans son journal.
- 2026-12-30 : boue ralentie par `speed_walk`, réglage distinct de celui de `3d_armor`.
- 2026-12-30 : recherche des lieux découpée en tranches (coroutine) et faite d'avance ; quatre fois plus d'essais, donc plus de lieux. Leur place a changé une dernière fois. Peinture par paires de blocs essayée, plus lente, abandonnée.
- 2026-12-30 : un grand site remplace la roche profonde de son emprise, jamais là où le bruit passe sous 0,42 ; toute paroi ouverte est doublée de roche soufrée, car cette roche cache des sources de lave.
- 2026-12-30 : l'Alambic est écrit en Lua, comme les petits lieux. Les sirops des serpentins sont des blocs pleins, pas un liquide : rien ne peut couler.
- 2026-12-30 : combat testé avec un puis quatre vrais clients, et arrêt du serveur en plein combat.
- 2026-12-30 : toute brume retirée du mod, marais compris. Terrain des Titans assombri pour que les os ressortent.
- 2026-12-30 : L'Inachevé a deux fins, chacune avec son trophée ; le moteur de boss accepte donc plusieurs issues.
- 2026-12-30 : tempêtes du désert sans brume, contrairement à la première fiche : la cendre, le vent et l'usure suffisent.
- 2026-12-30 : le Palais Renversé est suspendu en l'air plutôt que posé au sol, en équilibre sur la pointe de son reflet. Le palais du dessous se voit ainsi de l'extérieur.
- 2026-12-30 : un plan refuse désormais tout bloc posé entre deux cases : une porte du palais était restée murée pour cette raison.
- 2026-12-30 : un lieu doit tenir entier dans son étage, sinon sa tranche hors de l'étage n'était pas posée. Quelques lieux des lots 2 à 4 ont pu changer de place.
- 2026-12-30 : le plan d'un grand site se dessine par tranches de quelques millisecondes à l'approche d'un joueur, au lieu de figer le serveur une demi-seconde.
- 2026-12-30 : coût mesuré après le lot 5, sur 36 chunks : 25 % du temps de `nether`, 28 % avant le lot dans les mêmes conditions.
- 2026-12-30 : grandes pièces mobiles (aiguilles, planètes, rouages, manège) en entités non sauvegardées, que le client fait tourner seul (`automatic_rotate`, animation en boucle). `src/structures/upkeep.lua` remet chaque seconde ce qui manque.
- 2026-12-30 : l'heure des Horloges vient du temps du serveur, midi du bloc du soleil. Deux dispositions de portes suffisent : aucune n'isole un pavillon, vérifié par un marcheur simulé.
- 2026-12-30 : Zéro a une fin sans combat, avec son propre trophée, la Montre du dimanche.
- 2026-12-30 : un rivet fait 3 de dégâts et non 4 : une salve de six tuait un joueur immobile en pleine santé.
- 2026-12-30 : une boucle de jeu ne lit les lieux que si `structures.is_ready` : sinon la recherche s'achevait d'une traite et figeait le serveur.
- 2026-12-30 : fréquence de l'Horloge mesurée sur 120 régions : 41 %. Coût par chunk inchangé depuis le lot 5 (61 ms contre 61, même commande, 62 chunks).
- 2026-12-30 : le manège se pose sur un sol lu sur son tour et en son milieu, et son socle s'arrête au-dessus du manteau (`round`, `kit.footing`). Mesuré dans le moteur sur deux graines et 415 régions mécaniques : 33 % en ont un, contre 12 % avant, avec beaucoup moins de sol au-dessus du vide ou sous une butte. La place des lieux mécaniques a donc changé : version 6 de la carte.
- 2026-12-30 : `structures.is_ready` n'attend plus que les régions dont un lieu peut toucher le joueur, cherchées en premier. Après un redémarrage, le boss revient en 2 secondes au lieu de plus de 18. Elle plantait aussi dans la croûte du Nether, où il n'y a pas d'étage : corrigé et testé.
- 2026-12-30 : une coulée de lave dans le manteau (bruit sous 0,42) ne compte plus comme un défaut dans `make itest`. Ce sont les puits des donjons de `nether`, vérifiés identiques sans aucun de nos lieux.
