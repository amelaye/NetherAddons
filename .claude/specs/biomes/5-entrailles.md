# Les entrailles du Nether

| Fiche | |
|---|---|
| Étage | III |
| Ressource | Fibre organique infernale |
| Grand site | Le Castel-Cœur, au plus 128 × 64 × 128 |
| Boss | Le Cœur-Roi (700 PV, armure 70) |
| Teintes | `#7E2438` `#B85A6A` `#F0D9D4` `#3A0F1E` |
| Lumière signature | `#FF8FB0` rose pulsé |

## Biome
**En une phrase :** vous n'explorez pas ce biome, vous l'infectez.

| Élément | Contenu |
|---|---|
| Ambiance | Rouge sombre et rose nacré, vue 50 nœuds, battement de cœur sourd |
| Roche, sol | `living_flesh`, `dark_flesh`, `pale_flesh`, sol de `villi`, `sinew_wall`, filons de `nacre`, `membrane` (translucide, laisse filtrer la lumière) |
| Lumière | `biolume_node`, bulbes qui pulsent avec le cœur |
| Liquide | `ichor_source`, en lacs bordés de nacre : ralentit, soigne les créatures du biome |
| Flore | Racines-veines, villosités, plantes carnivores |
| Relief | Boyaux étroits ouvrant sur de vastes poches, ponts de tendons, valves |

**Réponse immunitaire.** Miner la chair ou frapper les parois augmente un niveau d'alerte de zone, qui redescend avec le temps :

| Alerte | Effet |
|---|---|
| 0 à 29 | Calme, les créatures patrouillent |
| 30 à 69 | Le battement accélère, les Globulards convergent |
| 70 à 100 | Les valves se ferment 30 s, une vague arrive |

Avancer sans rien abîmer est donc une vraie stratégie. Les plaies se referment : la chair minée hors structure et zone protégée repousse en 10 à 20 min.

**Ressource : fibre organique infernale** (`infernal_fiber`), sur les racines-veines. La couper avec des cisailles ne déclenche pas d'alerte, la miner si.

**Ton :** étrange et organique, sans gore réaliste. Référence : corail, nacre et anatomie fantastique.

## Créatures
| Créature | PV | Dégâts | Comportement | Butin |
|---|---|---|---|---|
| **Globulard**, cellule blanche géante | 40 | 3/s | Lent. Englobe sa cible, qui se libère en 3 coups. Attiré par les plaies du biome | Plasma nacré |
| **Pendeloque**, ver-lustre de plafond | 22 | 5 | Imite une lampe. Son ombre au sol le trahit | Soie nerveuse |
| **Dionéante**, plante carnivore | 35 | 8 | Immobile, claque si on touche deux cils. Un objet jeté la déclenche à vide | Graine carnivore |
| **Synapses**, paire d'étincelles | 2 × 14 | 4 | Un arc électrique les relie. Tuer l'une affole l'autre ; mieux vaut les séparer | Filament |

## Grand site : Le Castel-Cœur
Place trouvée 52 %, tirage 100 %, ~16 sites attendus. Méthode et définitions dans [les règles de structures](../commun/structures.md).

**L'idée :** un château géant, avec douves, donjon et salle du trône. Mais il a poussé, il est vivant, et il vous regarde arriver.

**Silhouette :** sept tours torsadées comme des coquillages, nacre et pourpre, dont les fenêtres sont des yeux clos. Tout le château s'éclaire à chaque battement.

```
        ◠      ⌂      ◠
       ( )    ▟█▙    ( )       tours-coquillages, fenêtres-paupières
    ◠  ( )◠◠◠▟███▙◠◠◠( )  ◠
   ( )▗▄▄▄▄▄▄█ ♥ █▄▄▄▄▄▄▖( )   donjon : le Cœur-Roi
   ( )▐ cour ▟███▙ galerie ▌( )
 ≈≈≈≈≈▐▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▌≈≈≈ douves d'ichor
      ╰─ langue pont-levis
```

- **Approche :** à 40 nœuds, une première paupière s'ouvre. À 15, elles sont toutes ouvertes. La langue se déroule sur les douves.
- **Parcours :** cour des côtes, salle de bal des villosités, bibliothèque de membranes où l'on lit des ombres en transparence, cuisines-estomac, chambres-alvéoles. Les portes sont des valves : elles s'ouvrent sur un battement, toutes les 4 s.
- **Le choix :** suivre les artères en silence, ou tout couper et affronter la réponse immunitaire. Deux façons de jouer, deux coffres différents.
- **Retournement :** en haut du donjon, le trône est vide. Le plafond bat : la salle du trône est *à l'intérieur* du Cœur.
- **Secret :** une tour ne bat pas en rythme. Elle abrite un autre voyageur, avalé il y a longtemps, devenu marchand.
- **Après la victoire :** le battement cesse. Dix secondes de silence. Puis un autre, minuscule, très doux : un bourgeon de cœur, à emporter.

## Boss : Le Cœur-Roi
La salle elle-même. Un cœur couronné au plafond, relié par quatre artères, défendu par son champion : le **Chevalier Sternum**, armure de côtes et lance de nerf (160 PV).
1. **Systole :** chaque battement envoie une onde au sol. On saute en rythme. Le Chevalier se bat entre deux battements.
2. **Artères :** en couper une ouvre une fenêtre de 10 s sur le Cœur et accélère le rythme. L'ordre est libre.
3. **Arythmie :** à 25 %, le rythme devient irrégulier. La lumière du sol l'annonce, 0,8 s avant.
4. **Dernier battement :** le Chevalier, s'il vit encore, s'agenouille et vous laisse passer.

## Merveille : La Goutte
**L'idée :** une goutte géante, translucide, tombée du plafond il y a une éternité et qui n'a jamais touché le sol. On peut y entrer.

- **Au loin :** une lune rose pâle suspendue au bout d'un fil.
- **On découvre :** en traversant la membrane, le battement du biome s'éteint. À l'intérieur, tout flotte : la gravité est légère, des lueurs dérivent comme des méduses, un jardin de nacre pousse dans tous les sens.
- **Le jeu :** on nage dans l'air de lueur en lueur. Les toucher dans l'ordre de leur battement les fait chanter ensemble.
- **Surprise :** le chœur complet, la Goutte devient transparente. On découvre alors tout le biome autour de soi, vu d'en haut, et l'on comprend **que ses galeries dessinent une créature endormie**.
- **Butin :** une perle de légèreté, qui adoucit les chutes.
- **Sûreté :** aucune créature hostile, aucune dose, aucun dégât. C'est le lieu de repos de l'étage le plus dur.

## Petites structures

| Structure | L'idée |
|---|---|
| Perle | Une huître de 15 nœuds qui se ferme si l'on court |
| Nid-chapelle | Alvéoles autour d'un bourgeon chantant |
| Navire avalé | Une coque entière, digérée à moitié, sa cargaison intacte |

## Butin propre au biome
- **Fabrication clé :** Baume de fibre. Rend 8 PV en 8 s, recharge partagée de 45 s.
- **Trophée :** Bourgeon de cœur. Bloc à poser : régénération douce à 8 nœuds, pulse la nuit.
