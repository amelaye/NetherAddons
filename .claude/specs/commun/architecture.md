# Architecture technique

Vérifié dans les sources de `nether` (5480dba) et `technic` (856ee6a), versions retenues par l'audit du serveur, dans `mobs_redo` (20261224, un peu plus récent que l'audit) et dans la documentation de Luanti **5.15.1**, la version de production. Voir [le serveur AIM](serveur-aim.md).

## Arborescence prévue
```
netheraddons/
  mod.conf  init.lua  settingtypes.txt  locale/
  src/biomes.lua         identifiants, noms, poids par défaut
  src/config.lua         réglages, avec contrôle
  src/regions.lua        étage, région, biome d'une position (fonctions pures)
  src/worldgen_guard.lua prévient si la carte change sur un monde commencé
  src/commands.lua       commandes admin
  src/mapgen.lua         la passe unique
  src/cave.lua           lire les cavernes par le calcul, sans la carte
  src/terraces.lua       cascades de vasques
  src/storms.lua         tempêtes de cendres du désert
  src/relics.lua         grands ossements et reliefs de verre ; src/bonecraft.lua : formes d'os partagées
  src/biomes/<biome>/    ce qui est propre à un biome : décors, dangers, objets
  src/players.lua        une seule boucle par joueur, à laquelle les autres s'inscrivent
  src/structures/        placement, plans (en Lua), coffres, mécanismes ; un fichier par petit lieu
  src/structures/upkeep.lua  entretien des lieux qui bougent (aiguilles, wagon, jardinier, manège)
  src/mobs/              une créature par fichier, bosses/, moteur de boss
  src/ambiance.lua       bruits des biomes, option de confort
  src/radiation.lua      dose, compteur Geiger, décontamination
  src/technic/           passerelle, chargée seulement si Technic est là
  src/nodes.lua          blocs de terrain, liquides, palette des biomes
  src/lakes.lua          place, forme et creusement des lacs
  src/bosses/            moteur de boss, un fichier par boss, trophées
  schematics/ textures/ models/ sounds/  tests/
```

`mod.conf` : `depends = default, stairs, nether, mobs` et `optional_depends = technic, climate_api, 3d_armor`. La dépendance dure à `nether` garantit que notre `register_on_generated` est enregistré après le sien.

Si `nether.NETHER_REALM_ENABLED` ou `nether.useBiomes` est faux (monde en v6), le mod enregistre ses blocs, coupe sa génération et l'écrit dans les logs.

## Contraintes vérifiées

| Constat | Conséquence |
|---|---|
| `nether` creuse dans le thread principal, puis passe ses données à `nether.mapgen.decorate_dungeons` avant de les écrire | Notre passe s'y branche : aucune copie du chunk, une seule écriture. Un contrôle prévient si une autre version ne le fait plus |
| Les callbacks partagent le même VoxelManip, sa zone déborde de `minp..maxp` | N'écrire que dans `minp..maxp` |
| `place_schematic_on_vmanip` écrit aussi dans le débord | Lire les plans avec `core.read_schematic` et copier nous-mêmes la partie utile |
| `nether` calcule la lumière après nous | Nos lampes sont prises en compte, à condition d'avoir `paramtype = "light"` |
| Un portail refuse un volume contenant un bloc sans `is_ground_content` | `is_ground_content = true` sur le terrain naturel, `false` sur les structures |
| `find_nether_ground_y` devine le sol par le bruit, sans lire nos reliefs | Tester l'arrivée des portails dans les dunes et les mares |
| `xnether` pose arbres et herbes sur `nether:rack` et `nether:rack_deep` | Rien à faire : nous peignons avant ses décorations, qui ne trouvent plus de `nether:rack` dans nos biomes |
| `livingnether` fait apparaître ses créatures sur les blocs du Nether classique | Rien à faire : nos sols sont différents, les deux bestiaires ne se mélangent pas |
| Avec `remove_far_mobs` (actif par défaut), un `monster` non apprivoisé n'est pas sauvegardé | L'état du combat vit dans l'autel, pas dans le boss |
| `mob_active_limit` peut supprimer une créature à l'activation | L'autel détecte l'absence du boss et se remet en veille |
| Technic lance chaque seconde un calcul sur **chaque bloc** du groupe `radioactive` | La roche et les boues des Abysses n'ont jamais ce groupe : la dose se calcule par joueur |
| `mobs:boom` détruit des blocs | Les boss utilisent des dégâts de zone maison |

## Placement des grands sites
Fonction pure de (graine, étage, région), en cache :
1. Tirage de présence.
2. Recherche autour du centre (±200 nœuds) avec le bruit de `nether.mapgen.get_cave_perlin_at`, à graine fixe.
3. Rejet si un point de l'emprise a un bruit < 0,42 : le manteau de lave commence en dessous de 0,4.
4. Meilleur candidat : le plus d'air déjà présent. Aucun candidat, aucun site.
5. Chaque chunk qui coupe l'emprise pose sa tranche. Pas de `prob` aléatoire dans les plans.

La recherche peut être coûteuse : au plus 1 500 échantillons grossiers, affinés sur les 10 meilleurs. L'écart avec le taux de placement simulé (4 000 essais) est à mesurer.

## Moteur de boss
`src/bosses/engine.lua`. Un nouveau boss est une table (voir l'en-tête du fichier et `lady_vitriol.lua`).
- **État** en mod storage, par lieu : `sleep`, `fight`, `defeated`, date de renaissance, vainqueurs. `dirty` et `rebuild` font reprendre des travaux interrompus.
- **Phases** déclarées en table (part de PV, entrée, attaques) ; **attaques** : annonce d'au moins 0,8 s, refusée au chargement sinon.
- **Fin du combat** par `on_die` uniquement. Arène vide 30 s, créature disparue ou arrêt du serveur : elle se rendort et l'arène est nettoyée.
- **Plusieurs corps** possibles (`fight.parts`) : la barre de vie en fait la somme, sauf les membres (`limb`). Une phase `peace` arrête les attaques, `M.win(fight, pos, fin)` permet une autre issue, avec son trophée.
- **Coffre par joueur** : clé (site, renaissance, joueur), réservé à ceux qui ont combattu.
- **Arène protégée** : `core.is_protected` surchargé, l'ancienne fonction toujours appelée, privilège `protection_bypass` respecté.
- **Renaissance** : jamais avec un joueur à moins de 64 nœuds ; ce qu'un joueur a bâti dans l'arène est épargné.

## Mécanismes de site
- **Horloge Zéro :** `tend`, une fois par seconde près d'un joueur, compare les huit portes à l'heure voulue ; une porte occupée attend. Rien à reprendre après un arrêt.
- **Castel-Cœur :** le battement est surtout sonore et visuel par joueur. Seules les valves changent d'état, et seulement avec un joueur à moins de 32 nœuds.
- **Respiration de la Nef :** événement unique, étalé sur plusieurs pas serveur.

## Budgets
Valeurs cibles, à mesurer sur la machine du serveur :

| Poste | Cible |
|---|---|
| Surcoût moyen par mapchunk du Nether | ≤ 30 % du temps de `nether` seul |
| Pire chunk (tranche de grand site) | ≤ 2 × le temps de `nether` seul |
| Créatures actives par joueur | ≤ 12 |
| Dose de radiation | ≤ 0,5 ms par pas à 20 joueurs |
| Ambiance et tempêtes | ≤ 1 ms par pas à 20 joueurs |

Mesuré le 30 décembre 2026 sur le poste de développement, 36 chunks voisins répartis sur les six biomes et le Nether classique : 25 à 27 % du temps de `nether`, 28 à 31 % dans le marais seul. À remesurer sur le serveur. La recherche des lieux d'une région (0,1 s en moyenne) se fait d'avance, par tranches de quelques millisecondes, dès qu'un joueur est dans une région voisine ; à une arrivée par portail, le premier chunk peut encore l'attendre.

ABM : à éviter. Préférer les minuteurs de nœud ; sinon, borner `min_y` et `max_y` au Nether.

## Réglages (`netheraddons_*`)
En place : poids de chaque biome par étage, taille des régions, délai de renaissance, multiplicateur de PV des boss. À venir : présence des grands sites, tempêtes, réponse immunitaire, vitesse de la dose, usure du Rouillard.

## Commandes admin
`/na_ou`, `/na_cherche <biome>`, `/na_visite [alambic|nef|palais|horloge]` (aller au grand site le plus proche), `/na_tempete` (phase suivante de la tempête du désert), `/na_boss <etat|reset|renaissance>`. Privilège `server`.
