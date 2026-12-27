# Monde et génération

## Le Nether du serveur
Sur AIM, le Nether s'étend **de -5000 à -10000** (indiqué par l'administratrice). Le mod `nether` descend par défaut à -11000 : `minetest.conf` doit donc contenir

```
nether_depth_ymin = -10000
```

Tout est calculé à partir de `nether.DEPTH_CEILING` et `nether.DEPTH_FLOOR` : si les réglages diffèrent, les étages suivent.

| Altitude | Contenu |
|---|---|
| -5000 à -5128 | Croûte pleine (128 nœuds) |
| -5128 à -5256 | Transition, les cavernes apparaissent |
| -5256 à -9744 | Cavernes |
| -9744 à -9872 | Transition |
| -9872 à -10000 | Socle plein |

Un portail neuf cherche son sol à partir d'une altitude tirée entre -5500 et -6500, puis vers le bas. L'étage I est donc la porte d'entrée. Avec le voyage rapide ×8, les portails de surface débouchent tous dans |x|, |z| ≤ 3 862 : c'est la zone de jeu réelle, et elle sert de base aux calculs de densité.

## Trois étages : descendre, c'est monter en difficulté

| Étage | Altitude | Nether classique | Marais | Titans | Désert | Mécanique | Entrailles | Abysses |
|---|---|---|---|---|---|---|---|---|
| I | -5128 à -6700 | 40 % | 35 % | 25 % | | | | |
| II | -6700 à -8300 | 25 % | | 20 % | 25 % | 15 % | | 15 % |
| III | -8300 à -9872 | 20 % | | | 10 % | 20 % | 25 % | 25 % |

Les limites entre étages sont calculées : chacun prend un tiers de la hauteur utile.

Le Nether classique garde toujours une place, pour préserver ses ressources et le contraste.

## Régions
- Chaque étage est découpé en régions d'environ 700 nœuds : une grille dont les centres sont décalés au hasard, avec des frontières ondulées par un bruit.
- Le biome est tiré d'après la graine du monde, l'étage et la cellule, selon les poids ci-dessus.
- Frontière entre régions : mélange tramé sur 12 nœuds. Entre étages : limite ondulée de ±24 nœuds.
- Il y a environ 122 régions par étage dans la zone de jeu.
- **Chaque région a un cœur** : son centre est le point de recherche de la grande structure (voir [structures](structures.md)).

Pourquoi pas les biomes du moteur ? Pour utiliser leurs décorations et minerais, il faudrait relancer `generate_ores` et `generate_decorations`, ce qui doublerait ceux du mod `nether`. Notre propre découpage évite cela et résiste aux mods qui effacent puis réenregistrent les biomes.

## Passe de génération
Le mod `nether` creuse ses cavernes dans un tableau, le passe en dernier à `nether.mapgen.decorate_dungeons`, l'écrit, puis place minerais et décorations et calcule la lumière. Notre passe se branche juste après `decorate_dungeons`, dans ce même tableau. Un script de mapgen dans un thread séparé passerait trop tôt et serait effacé.

Ordre dans un mapchunk :
1. Sortie immédiate si le chunk est hors du Nether, ou entièrement classique et sans structure.
2. Repeindre `nether:rack` selon le biome : roche, sol, second matériau, lampes. Ne pas toucher `rack_deep`, `geode`, la lave du manteau ni les briques des donjons.
3. Modeler le relief : mares, dunes, piliers, côtes, tuyaux.
4. Poser les ressources, puis la flore.
5. Poser les structures (voir [structures](structures.md)).
6. `nether` prend la suite : ses minerais et les arbres de `xnether` ne trouvent leur roche que dans le Nether classique, puis il calcule la lumière et écrit **une seule fois**.
7. Dans notre `register_on_generated`, après l'écriture : métadonnées des coffres, autels et nids.

On n'écrit que dans `minp..maxp`. Le tampon déborde sur les voisins : y écrire pourrait restaurer des blocs déjà minés ou remplir des coffres déjà vidés.

## Monde existant
**Décision : on garde le Nether déjà exploré.** Un chunk n'est généré qu'une fois, donc les biomes et les structures n'apparaissent que dans les zones jamais visitées. Aucune commande d'effacement n'est prévue. Une couture peut se voir à la limite entre ancien et nouveau.

## Ambiance
- Brouillard et ciel par joueur, mis à jour toutes les 2 s, avec transition d'environ 3 s.
- `climate_api` n'est pas sur le serveur : on utilise `set_sky` et `set_lighting`, en restaurant l'état précédent à la sortie. S'il est ajouté un jour, passer par lui.
- Option joueur `/nether_ambiance doux` : moins de brouillard, pas de pulsation lumineuse ni de secousse.
