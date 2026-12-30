# Règles des structures

## Ce qui les rend belles
Règles valables pour toutes, petites comprises.

1. **Une idée qu'on raconte en une phrase.** Si on ne peut pas la dire à un ami, la structure est à revoir.
2. **Une silhouette lisible de loin.** Reconnaissable en ombre chinoise à 80 nœuds.
3. **Une approche mise en scène.** On l'aperçoit, on la perd de vue, on la retrouve en grand.
4. **Un retournement.** Chaque grand site change une fois sous les yeux du joueur.
5. **Trois matières au plus, une lumière signature.** La lumière montre le chemin, jamais une flèche.
6. **Du relief.** Aucun mur plat de plus de 7 nœuds : contreforts, niches, corniches, brèches.
7. **Une histoire sans texte.** Une table mise, une machine arrêtée en plein geste.
8. **Après le boss, le lieu change.** La victoire se voit.

Ce qu'on retient des inspirations : de **YUNG's Better Dungeons**, des donjons à thème faits de pièces assemblées, jamais deux fois le même plan ; de **When Dungeons Arise**, l'échelle, la verticalité et l'envie de grimper au sommet. Aucun plan n'est repris.

## Les six grands sites

| Site | Biome | Emprise max (l × h × p) | Place trouvée* | Tirage | Sites attendus** |
|---|---|---|---|---|---|
| L'Alambic Noyé | Marais | 80 × 56 × 80 | 85 % | 50 % | ~18 |
| La Nef des Côtes | Titans | 116 × 52 × 116 | 77 % | 40 % | ~17 |
| Le Palais Renversé | Désert | 107 × 126 × 107 | 77 % | 60 % | ~18 |
| L'Horloge Zéro | Mécanique | 109 × 67 × 109 | 41 % mesuré, tirage compris | 90 % | ~17 |
| Le Castel-Cœur | Entrailles | 128 × 64 × 128 | 52 % | 100 % | ~16 |
| Le Crâne du Réacteur | Abysses | 96 × 56 × 96 | 80 % | 45 % | ~18 |

\* Part des régions où l'emprise tient sans toucher au manteau de lave. Simulation du bruit de caverne du mod `nether`, 90 essais par taille : ordre de grandeur, à confirmer en jeu.
\*\* Dans la zone atteinte par les portails.

Les petites structures : deux ou trois visées par région, au plus 38 × 24 × 38, sans boss. Mesuré sur 43 régions de marais : 2,2 en moyenne, 86 % des régions en ont deux ou trois. Deux lieux sont toujours à 70 nœuds l'un de l'autre au moins.

## Les merveilles
Des lieux moyens, sans boss, faits pour être contemplés, joués ou réparés. Une région qui n'a pas reçu de grand site peut recevoir la merveille de son biome.

| Merveille | Biome | Emprise max | Place trouvée* | Tirage | Attendues** |
|---|---|---|---|---|---|
| L'Orgue des Geysers | Marais | 48 × 48 × 48 | 98 % | 60 % | ~15 |
| Le Berceau | Titans | 64 × 48 × 64 | 97 % | 40 % | ~15 |
| Le Sablier | Désert | 48 × 48 × 48 | 98 % | 60 % | ~15 |
| Le Manège Rouillé | Mécanique | 64 × 32 × 64 | 72 % (mesuré) | 82 % | ~15 |
| La Goutte | Entrailles | 48 × 48 × 48 | 98 % | 100 % | ~14 |
| La Serre Blanche | Abysses | 64 × 32 × 64 | 98 % | 50 % | ~15 |

Le Nether classique a les siennes : [Temple des Chats, Terminus, Cour du Roi Parti, Arbre Renversé](../biomes/0-nether-classique.md).

**Règles propres aux merveilles :** pas de créature hostile à l'intérieur, un geste simple qui transforme le lieu, un souvenir à emporter plutôt qu'un trésor. L'état « réparé » dure 7 jours, puis le lieu se rendort pour les visiteurs suivants. Chaque joueur reçoit son souvenir une fois.

## Assemblage
- **Grands sites :** une ossature fixe (façade, axe, arène) et des salles à emplacements variables. Au moins 3 variantes par emplacement, et deux sites voisins ne partagent jamais la même combinaison.
- **Taille des pièces :** 16 à 32 nœuds de côté, connecteurs standardisés de 3 × 4 nœuds.
- **Finitions :** passe de vieillissement déterministe (fissures, manques, mousse), puis passe de lumière.
- **Ancrage :** aucun bord flottant. Racines, chaînes, éboulis ou contreforts relient toujours le site à la caverne.

## Règles de jeu
- **Arène protégée** jusqu'à la défaite du boss, pour éviter de creuser vers le coffre. Le reste du site est cassable.
- **Nids** (`nest_*`) plutôt que générateurs infinis : nombre de vagues limité, puis le nid s'éteint. On peut le détruire.
- **Coffre de boss par joueur :** chacun ouvre le sien, une fois par site et par renaissance du boss. Pas de course au butin sur le serveur.
- **Renaissance du boss :** 7 jours réels, réglable, jamais avec un joueur à moins de 64 nœuds.
- **Toujours une sortie** après le combat, sans refaire le parcours.
