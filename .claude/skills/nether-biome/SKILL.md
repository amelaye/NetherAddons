---
name: nether-biome
description: Concevoir, coder ou modifier un biome du mod NetherAddons pour Luanti, ou sa génération de terrain. À utiliser dès qu'il est question de biome, région, étage, mapgen, relief, mares, dunes, geysers, tempêtes, brouillard, minerai, flore ou ressource du Nether, même si le mot « biome » n'est pas prononcé.
---

# Biomes de NetherAddons

Lire `.claude/specs/commun/monde-et-generation.md`, puis la fiche du biome dans `.claude/specs/biomes/`. Vérifier dans `.claude/specs/README.md` que le go est donné avant d'écrire du code ; sinon, travailler la spec.

## Pourquoi la génération est faite ainsi
Le mod `nether` creuse ses cavernes dans le thread principal et réécrit la roche et l'air. Tout ce qui est posé avant lui disparaît. Notre `register_on_generated` passe donc après, ce que garantit `depends = nether`. Ne pas utiliser `register_mapgen_script`, qui s'exécute plus tôt.

## Dans la passe
1. Sortir tôt si le chunk ne contient rien pour nous : c'est le meilleur gain de performance.
2. Récupérer le VoxelManip par `core.get_mapgen_object("voxelmanip")`, avec un tampon réutilisé.
3. Remplacer `nether:rack`, `nether:sand`, `nether:glowstone`. Laisser `nether:rack_deep`, `nether:geode`, `nether:lava_source`, `nether:lava_crust` et les briques : ils appartiennent au manteau, aux géodes et aux donjons.
4. N'écrire que dans `minp..maxp`. Le débord touche des chunks voisins peut-être déjà joués.
5. Ne pas rappeler `generate_ores` ni `generate_decorations` : cela doublerait ceux de `nether`.
6. `set_data`, `calc_lighting`, `update_liquids`, `write_to_map`, une fois chacun. Métadonnées ensuite.

Le hasard vient toujours de la graine du monde et d'une position, jamais de `math.random` : le résultat ne doit pas dépendre de l'ordre d'exploration.

## Définir les blocs
- Terrain naturel : `is_ground_content = true`, sinon les portails refusent de s'y poser.
- Liquides : prévoir `damage_per_second` et `post_effect_color`, et vérifier les bords de mare pour éviter les coulées.
- Sable qui tombe : toujours un bloc plein dessous.
- Une ressource a un usage sans Technic. Technic n'ajoute que des raccourcis.

## Un biome est fini quand
- on le reconnaît sur une capture en niveaux de gris ;
- son danger se comprend avant de blesser ;
- il existe un moyen astucieux de traverser, pas seulement d'encaisser ;
- le mode `/nether_ambiance doux` fonctionne ;
- les tests 1, 3, 4 et 5 de `.claude/specs/commun/plan-et-recette.md` passent.
