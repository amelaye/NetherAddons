---
name: nether-structure
description: Imaginer, dessiner, assembler ou placer une structure du mod NetherAddons (château, donjon, ruine, palais, usine, nef, petite cabane), ses salles, énigmes, coffres, nids et arènes. À utiliser pour tout ce qui touche aux structures, schématiques .mts, plans de salles, loot de coffre ou décor bâti dans le Nether, y compris une demande vague comme « fais-moi un beau truc à explorer ».
---

# Structures de NetherAddons

L'exigence première est la beauté et la surprise. Une structure correcte mais banale est à refaire. Lire `.claude/specs/commun/structures.md` et la fiche du biome dans `.claude/specs/biomes/`, et `.claude/specs/commun/architecture.md` avant de coder. Pas de code tant que le go n'est pas donné dans `.claude/specs/README.md`.

## Concevoir, dans cet ordre
1. **L'idée en une phrase.** En proposer trois, garder celle qu'on aurait envie de raconter. « Un château avec un boss » n'est pas une idée ; « un château dont les fenêtres sont des paupières » en est une.
2. **La silhouette.** Croquis ASCII de profil. Lisible sans légende, sinon recommencer.
3. **Le retournement.** Ce qui change sous les yeux du joueur.
4. **Le parcours.** Approche, seuil, montée, pause calme, révélation, boss, sortie rapide.
5. **Le secret,** trouvable en observant.
6. **L'après.** Ce que la victoire change dans le lieu.
7. Seulement ensuite : plans, blocs, butin.

S'inspirer de YUNG's Better Dungeons (assemblage varié) et When Dungeons Arise (échelle, verticalité) pour les principes. Ne reprendre ni plan, ni nom, ni texture.

## Construire beau
- Trois matières au plus et une lumière signature qui guide.
- Pas de mur plat de plus de 7 nœuds ; jouer sur deux ou trois profondeurs.
- Alterner volumes serrés et vastes : une nef impressionne parce qu'on sort d'une gorge.
- Raccorder le bâti à la caverne par racines, chaînes, éboulis ou contreforts.
- Vieillir avec logique : l'eau use le bas, le feu noircit le haut.

## Grand site ou merveille ?
- **Grand site :** un boss, un parcours, jusqu'à 128 nœuds.
- **Merveille :** aucun combat, au plus 64 nœuds, un geste simple qui transforme le lieu, un souvenir à emporter. Le serveur est pacifique : ces lieux comptent autant que les autres.
- Une référence au lore d'AIM se propose, elle ne s'impose pas : l'administratrice valide.

## Taille
Les cavernes limitent l'échelle. Part des régions où l'emprise tient (simulation) : 80×56×80, 85 % ; 112×48×112, 77 % ; 96×56×96, 80 % ; 80×80×80, 71 % ; 64×48×64, 97 % ; 128×64×128, 52 % ; 176×64×176, 16 %. Au-delà de 128, le site devient presque introuvable.

## Placer
- Position calculée par une fonction pure de (graine, étage, région), sans lire la carte.
- Rejeter l'emprise si le bruit de caverne y descend sous 0,42 : l'océan de lave est derrière.
- Un site couvre plusieurs chunks. Chaque chunk pose sa tranche, dans `minp..maxp` seulement. `place_schematic_on_vmanip` déborde : lire avec `core.read_schematic` et copier la partie utile.
- Pas de `prob` dans les plans : deux chunks tireraient des résultats différents.
- Blocs bâtis : `is_ground_content = false`.

## Équité sur un serveur
Coffre de boss par joueur, arène protégée jusqu'à la victoire, nids aux vagues limitées, aucun mécanisme qui enferme ou écrase un joueur. Une porte mobile vérifie qu'elle est libre avant de bouger.
