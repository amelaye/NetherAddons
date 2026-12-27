# Le serveur AIM

*Amelaye in Minerland*. Faits relevés dans les dépôts voisins `../chester` et `../Awards`, tous deux **en lecture seule** pour ce projet.

| Fait | Source | Conséquence |
|---|---|---|
| Luanti 5.15.1, minetest_game | `chester/CLAUDE.md` | Coder et tester pour cette version |
| Nether de -5000 à -10000 | Administratrice, 27/12/2026 | Base de calcul des étages |
| Mod `nether` de minetest-mods, « quasi certain » | `Awards/docs/MOD_AUDIT.md` | Même variante que ces specs |
| `mobs_redo`, `3d_armor`, `technic`, `hazmat_suit` présents | Relevé du 17/11/2026 | La passerelle Technic a tout ce qu'il lui faut |
| `xnether` et `livingnether` présents | Relevé | Cohabitation décrite dans [architecture](architecture.md) |
| `rangedweapons` et `pvp_areas` présents, sources non auditées | Relevé | Pistolet laser à aligner, PvP à respecter |
| `areas` et `protector` présents | Relevé | Tout passe par `core.is_protected` |
| `climate_api` absent | Relevé | Ciel géré par le mod |
| Serveur pacifique et semi-roleplay | `chester/CLAUDE.md` | Voir ci-dessous |

Un dossier présent dans le relevé n'est pas forcément activé dans `world.mt`.

## Ce que « pacifique » implique
- **Aucun boss n'attaque de lui-même.** Il dort jusqu'à ce qu'un joueur le réveille par un geste volontaire.
- Les merveilles, au moins une par biome, se visitent sans combattre.
- Des solutions sans violence existent partout où l'histoire le permet.
- Les créatures hostiles restent dans les biomes du Nether et ne suivent personne par les portails.

## Cohabiter avec les autres projets d'AIM
- **Quêtes (`minerland_quests`) :** le chapitre 20 demande de creuser `nether:rack`. Le Nether classique garde donc 40 % de l'étage d'arrivée. Le mod exposera une petite interface (`boss vaincu`, `merveille découverte`) pour de futures quêtes. On ne modifie pas ce mod d'ici.
- **Chester :** à la livraison, fournir une fiche joueur par biome au format de sa base de connaissances, sans révéler les secrets.
- **Lore :** il appartient au serveur. Toute référence nouvelle est validée par l'administratrice.

## Règles de travail reprises de `chester`
- Ne jamais modifier un mod tiers, `../Awards`, `../chester`, un monde ou une sauvegarde.
- Aucune action sur le serveur de production. L'installation est faite par l'administratrice.
- `core.*`, Lua 5.1 / LuaJIT, tabulations, 120 colonnes, une seule globale (`netheraddons`).
- Textes joueurs en français dans le code avec `S()`, traduction anglaise dans `locale/`.
- Une décision technique non triviale laisse une ligne datée dans [le plan](plan-et-recette.md).
- Ne jamais annoncer un résultat de test qui n'a pas été exécuté.
