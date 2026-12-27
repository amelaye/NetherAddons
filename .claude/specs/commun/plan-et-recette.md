# Plan et recette

Chaque lot est jouable et validé avant le suivant.

| Lot | Contenu | Validé quand |
|---|---|---|
| 0. Socle ✔ | Mod vide, réglages, `/na_ou`, monde de test | Il charge sans erreur avec et sans Technic |
| 1. Régions ✔ | Six biomes repeints, sans relief | Même graine, même carte dans deux ordres d'exploration |
| 2. Marais complet | Relief, geysers, gaz, 4 créatures, 3 petites structures | Une heure de jeu agréable, portails sûrs |
| 3. L'Alambic Noyé | Assemblage, autel, moteur de boss, Dame Vitriol | Combat à 1 et à 4 joueurs |
| 4. Titans | Biome, Nef des Côtes, L'Inachevé | Idem |
| 5. Désert | Biome, tempêtes, Palais Renversé, Le Souffleur | Idem |
| 6. Mécanique | Biome, Horloge Zéro, Contremaître Zéro | Aucun joueur bloqué ni écrasé en 100 changements |
| 7. Abysses | Biome, dose, Crâne du Réacteur, Criticalis, pistolet laser | Jouable avec et sans Technic et `3d_armor` |
| 8. Passerelle Technic | Générateur, déchets, vitrification, décontamination | Bilan d'énergie validé, aucune boucle gratuite |
| 9. Entrailles | Biome, alerte, Castel-Cœur, Cœur-Roi | Voie discrète et voie de force finissables |
| 10. Merveilles, Arbre Renversé et Roi Parti | Six merveilles de biome, quatre lieux du Nether classique, signes et apparitions | Chacune visitable sans combat, effets réversibles, aucun bloc de joueur touché |
| 11. Équilibrage | Butin, économie, performances, traductions | Budgets d'[architecture](architecture.md) tenus |

Les lots 2 et 3 forment une **tranche complète** : tout ce qui sera réutilisé ensuite y est éprouvé.

Une merveille peut être avancée dans le lot de son biome si le temps le permet : c'est un bon premier essai d'assemblage, sans boss.

## Reprise
Arrêté le 27 décembre 2026 après le lot 1.
- **À faire d'abord :** relancer `make itest` et `make apercu`. Le dernier test complet réussi date d'avant le passage aux textures 16 × 16 ; celui d'après a été interrompu. Seuls les textures et leur affichage ont changé entre les deux.
- **À demander :** l'avis sur les textures en style Minecraft.
- **Ensuite :** lot 2, le marais complet.
- **Jamais testé :** la connexion d'un vrai joueur, et l'arrivée réelle d'un portail (seul le calcul de sa position au-dessus des lacs l'est).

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
