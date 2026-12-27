# Le Nether classique et ses merveilles

Le Nether d'origine garde 20 à 40 % de chaque étage, avec les arbres de `xnether` et les créatures de `livingnether`. On ne change ni son sol, ni ses ressources, ni les quêtes qui s'y déroulent. On y ajoute seulement des lieux rares, liés à l'histoire et aux habitudes d'*Amelaye in Minerland*.

Aucun n'a de boss. Aucun n'attaque.

## Le Temple des Chats
**L'idée :** le lore raconte que les Dieux punirent la Princesse par une invasion de chats. Il fallait bien qu'ils viennent de quelque part.

```
        ▲       ▲
       ▟█▙▄▄▄▄▄▟█▙        une tête de chat de 30 nœuds
       ███ ◉ ◉ ███        deux fenêtres rondes, éclairées
       ████ ▼ ████
        ▜█▄▄▄▄▄█▛
     ▁▁▁▁▁▁▟ ▙▁▁▁▁▁▁      l'entrée : une chatière géante
```

- **Emprise :** 64 × 48 × 64.
- **On découvre :** des colonnes griffées, une salle des coussins, une bibliothèque où tous les livres ont été poussés par terre, et au fond la Salle du Carton : un carton immense, vide, éclairé comme une relique.
- **Le jeu :** les statues ne bougent jamais. Sauf quand on tourne le dos : l'une d'elles a changé de place. Celles qui se rapprochent montrent le chemin du secret.
- **Surprise :** poser un poisson sur l'autel. Toute la salle se met à **ronronner**, assez fort pour faire vibrer les lampes, et la tête ferme lentement les yeux.
- **Butin :** la Clochette des Dieux. En la portant, on entend parfois un miaulement qui vient d'une direction : celle du prochain lieu remarquable.

## Le Terminus
**L'idée :** la dernière gare de la ligne. Aucun rail n'y mène, et pourtant un train est à quai.

- **Emprise :** 64 × 32 × 64.
- **On découvre :** une grande halle Art déco de brique du Nether et de verre, une horloge arrêtée, des bancs, un buffet où le café est chaud, une locomotive d'obsidienne aux phares allumés.
- **Surprise :** le tableau des arrivées affiche **les joueurs connectés**, comme des trains : « AMELAYE, à l'heure », « TURRICAN, retard 12 min ». Le vôtre indique : « à quai ».
- **Le jeu :** le contrôleur, un manteau sans personne dedans, composte ce qu'on lui tend. Un billet composté dans six gares différentes devient une plaque de collection.
- **Limites :** décor seulement. Pas de rails `advtrains`, pas de circuit, donc rien qui dépende des autorisations de trains du serveur. Seuls les noms déjà visibles dans la liste des connectés sont affichés, avec un réglage pour couper.

## La Cour du Roi Parti
**L'idée :** le lore dit que le Roi abdiqua et « partit conquérir un nouveau monde ». Il a campé ici. Et il n'est jamais tout à fait reparti.

- **Emprise :** 48 × 24 × 48.
- **On découvre :** un campement royal. Des tentes brodées, une carte du Nether épinglée à une table, un trône pliant. Tout devrait être en ruine depuis longtemps. Pourtant les bougies sont neuves, et le thé est chaud.
- **La partie d'échecs :** un échiquier attend, les blancs à jouer. On déplace une pièce. **La réponse vient le lendemain**, sans que personne ait vu qui a joué. Mat en trois coups, une seule partie par campement, ouverte à tout le monde. Mauvais coup : le lendemain, la pièce est revenue à sa place.
- **Surprise :** au mat, le roi noir est retrouvé couché sur l'échiquier. Une lampe s'allume au loin, puis une autre : elles mènent à une petite tente et à une lettre adressée « à la Princesse ».
- **La lettre :** son texte reste vide ici. **C'est à l'administratrice de l'écrire**, ou de décider qu'elle reste scellée.

*Technique :* une position de fin de partie écrite d'avance, tirée parmi six, avec une réponse prévue pour chaque bon coup. Aucune intelligence d'échecs à programmer.

## Le Roi qui hante
Le Roi Parti est une présence, pas une créature : ni points de vie, ni combat, ni dégâts. **On ne voit jamais son visage et il ne parle jamais.** On constate seulement qu'il vient de passer.

| Où | Ce qu'on remarque |
|---|---|
| Ses campements | Des pas dans la poussière qui s'arrêtent net. Un trône encore chaud |
| Le Terminus | De temps en temps, une ligne de plus au tableau : « LE ROI, attendu depuis 2020 » |
| Le Temple des Chats | Une statue porte une petite couronne. Jamais la même |
| Les merveilles | Une bougie allumée là où personne n'était venu |
| L'Arbre Renversé | Tout en bas de l'écorce, sous les vainqueurs, une couronne gravée. Elle y était déjà |
| La surface, très rarement | La nuit, une silhouette couronnée au loin, immobile. Elle s'efface dès qu'on approche à 30 nœuds |

**Règles**
- Une apparition au plus par joueur et par semaine, deux signes au plus par jour. La rareté fait le mystère.
- Il ne touche à rien : aucun bloc, coffre ou objet de joueur n'est déplacé. Les signes n'existent que dans les lieux du mod, sauf la silhouette, qui n'est qu'une image.
- Jamais de sursaut, de cri ni de message dans le chat. Mélancolique, pas effrayant.
- Aucune apparition pendant un combat, ni dans une zone protégée.
- Réglages : `netheraddons_roi_surface` pour couper la silhouette en surface, `/nether_ambiance doux` pour s'en passer à titre personnel.
- Aucun indice ne dit ce qu'il cherche. Aux joueurs d'en faire des histoires.
- C'est un personnage de fiction, comme tout le lore d'AIM : il ne représente aucune vraie personne.

## L'Arbre Renversé (unique au monde)
**L'idée :** un seul exemplaire pour tout le serveur. Un arbre de 96 nœuds qui pousse du plafond, racines en l'air, branches vers le vide. Personne ne sait où il est.

```
   ═══╦╦═╦═══╦═╦╦═══   racines dans la voûte
       ╲╲║   ║╱╱
         ║███║         tronc creux, escalier en spirale
        ╱║███║╲
      ◌╱ ◌ ║ ◌ ╲◌      six branches éteintes
          ◌ ◌
           ·           la cime, au-dessus du vide
```

- **Emprise :** 96 × 96 × 96, étage II, entre 800 et 2 500 nœuds du centre. Le générateur garde le meilleur emplacement parmi les régions possibles.
- **Le principe :** chaque branche correspond à un boss. La première victoire **du serveur** sur ce boss l'allume, pour toujours, à la couleur du biome. Le nom des vainqueurs est gravé dans l'écorce.
- **Surprise :** la sixième branche allumée, l'arbre fleurit en une nuit. Des pétales tombent dans tous les biomes du mod pendant une journée, et le tronc s'ouvre sur la Salle du Premier Souffle.
- **Pourquoi :** cela donne à toute la communauté un projet commun, sans compétition.
- **La Salle du Premier Souffle** reste en réserve : son contenu sera décidé plus tard. D'ici là, le tronc s'ouvre sur une chambre calme, avec vue.

## Fréquence

| Lieu | Tirage par région classique | Attendus* |
|---|---|---|
| Temple des Chats | 15 % | ~15 |
| Terminus | 12 % | ~12 |
| Cour du Roi Parti | 8 % | ~8 |
| Arbre Renversé | – | 1 |

\* Dans la zone atteinte par les portails, si elle n'est pas déjà explorée. Le Nether existant est conservé, donc le vrai nombre sera plus bas.
