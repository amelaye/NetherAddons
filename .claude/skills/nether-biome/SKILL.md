---
name: nether-biome
description: Concevoir, coder ou modifier un biome du mod NetherAddons pour Luanti, ou sa génération de terrain. À utiliser dès qu'il est question de biome, région, étage, mapgen, relief, mares, dunes, geysers, tempêtes, brouillard, minerai, flore ou ressource du Nether, même si le mot « biome » n'est pas prononcé.
---

# Biomes de NetherAddons

Lire `.claude/specs/commun/monde-et-generation.md`, puis la fiche du biome dans `.claude/specs/biomes/`. Vérifier dans `.claude/specs/README.md` que le go est donné avant d'écrire du code ; sinon, travailler la spec.

## Pourquoi la génération est faite ainsi
Le mod `nether` creuse ses cavernes dans un tableau, le passe à `nether.mapgen.decorate_dungeons`, l'écrit, puis place minerais, décorations et lumière. `src/mapgen.lua` peint à la suite de `decorate_dungeons`, dans ce même tableau. Relire le VoxelManip dans une passe à part doublait le coût. `register_mapgen_script` s'exécuterait trop tôt.

## Dans la passe
1. Sortir tôt si le chunk ne contient rien pour nous.
2. Ne remplacer que `nether:rack`. Manteau (`rack_deep`, lave), géodes et briques de donjon ne nous appartiennent pas.
3. N'écrire que dans `minp..maxp`. Le débord touche des chunks voisins peut-être déjà joués.
4. Ne rien allouer par nœud ni par colonne : tampons à plat, réutilisés.
5. Les minerais de `nether` et les arbres de `xnether` cherchent `nether:rack` : ils restent d'eux-mêmes dans le Nether classique.

Le hasard vient toujours de la graine et d'une position (`dice`, `regions:hash`), jamais de `math.random`.

## Définir les blocs
- Terrain naturel : `is_ground_content = true`, sinon les portails refusent de s'y poser.
- Liquides : prévoir `damage_per_second` et `post_effect_color`, et vérifier les bords de mare pour éviter les coulées.
- Sable qui tombe : toujours un bloc plein dessous.
- Une ressource a un usage sans Technic. Technic n'ajoute que des raccourcis.

- Bloc lumineux : `paramtype = "light"`, sinon le mapgen l'ignore et il reste éteint.

## Matières, lacs et textures
- Une nouvelle matière s'ajoute dans la palette de `src/nodes.lua` (lits, filons, étendues, plaques), sans toucher à `mapgen.lua`.
- Les lacs (`src/lakes.lua`) sont placés par calcul, jamais en lisant la carte. Fond et digue sont toujours bouchés : garder le test d'étanchéité.
- Textures : style Minecraft par défaut. 16 × 16, quatre à six teintes proches, paquets de quelques pixels. Ni contour noir, ni relief éclairé, ni détail fin : les deux ont été refusés. Partir d'une recette de `tools/make_textures.py`, puis regarder `.run/textures.png`, qui montre chaque bloc répété 3 × 3.

Après tout changement d'allure, lancer `make apercu` et **regarder** `.run/apercu/planche.png` : les tests ne voient pas qu'une caverne est trop sombre.

## Un biome est fini quand
- on le reconnaît sur une capture en niveaux de gris : terrain sombre, sujets clairs, **jamais de brume** ;
- son danger se comprend avant de blesser ;
- il existe un moyen astucieux de traverser, pas seulement d'encaisser ;
- le mode `/nether_ambiance doux` fonctionne ;
- les tests 1, 3, 4 et 5 de `.claude/specs/commun/plan-et-recette.md` passent.
