# Les Abysses irradiés

| Fiche | |
|---|---|
| Étage | II et III |
| Ressources | Uranium, radiolite, cristaux instables |
| Grand site | Le Crâne du Réacteur, au plus 96 × 56 × 96 |
| Boss | Criticalis (600 PV, armure 65) |
| Teintes | `#0B0F0A` `#17331A` `#2F7A2B` `#8E1218` |
| Lumière signature | `#C8FF1A` jaune-vert fluorescent |
| Références | [la forêt](../references/abysses-foret.png), [l'industrie](../references/abysses-industrie.png) |

## Biome
**En une phrase :** la centrale a fondu, la forêt a poussé dessus, et c'est la forêt qui éclaire.

Tout le biome tient dans ce contraste : une **nature** sombre et féerique (image de la forêt), posée sur une **industrie** dégoulinante de tuyaux, volants et manomètres (image de l'industrie). Point de départ : les Toxic Caves d'Alex's Caves, sans reprendre leurs créatures ni leurs blocs.

| Élément | Contenu |
|---|---|
| Ambiance | Presque noir, vue 70 nœuds, spores vertes en suspension, crépitement lointain |
| Roche, sol | `abyss_rock` noire, `abyss_rock_veined` veinée de vert fluorescent, `mutant_rock`, `abyss_moss`, `blood_lichen`, `cracked_concrete` des anciennes installations, plafonds de `root_mat`, rives de `radioactive_crust` |
| Lumière | La flore d'abord. Un halo discret si le client le permet |
| Liquides | De **vrais lacs**, de 20 à 60 nœuds, avec îlots : `radioactive_sludge` (épaisse, ralentit, très lumineuse) deux fois sur trois, sinon `toxic_pool` (2 PV/s). En attendant la dose, la boue inflige 1 PV/s |
| Relief | Coussins de mousse en gradins, troncs pétrifiés géants, tuyaux éventrés d'où coule la boue |

**Flore**
- **Crosses-lueur :** fougères en spirale de 2 à 5 nœuds, bordées de points lumineux. Elles se déroulent lentement quand on passe.
- **Quenouilles-lampes :** tiges droites à bulbes, en bosquets. Récoltables, elles servent de lampes.
- **Chapeaux-sang :** champignons rouges de 8 à 14 nœuds de large. La seule grande tache rouge du biome, donc le repère pour s'orienter. **Sous leur chapeau, la dose ne monte pas.**
- **Racines-néon :** elles courent toujours vers la source radioactive la plus proche. Les suivre mène au minerai, ou au danger.

**Minerais**

| Minerai | Où | Particularité |
|---|---|---|
| Uranium (`abyss_uranium_ore`) | Veines dans la roche noire | Donne `technic:uranium_lump` si Technic est là |
| Radiolite (`radiolite_crystal`) | Bords des bassins, bout des racines | Combustible et cellules de recharge |
| Cristal instable (`unstable_crystal`) | Près des sites, rare | Clignote 3 s puis éclate (6 PV, aucun bloc détruit) si on le mine sans la pince isolante |

## Mécanique : la dose de radiation
Une jauge de 0 à 100 par joueur, conservée à la déconnexion.

| Source | Effet par seconde |
|---|---|
| Être dans le biome | +0,15 (plein en 11 min environ) |
| Minerai, fût ou cristal à moins de 4 nœuds | +0,5, sans cumul au-delà de +1,5 |
| Dans la boue ou un bassin | +3 |
| Sous un Chapeau-sang, ou en zone décontaminée | 0 |
| Hors du biome | -0,2 |
| Douche de décontamination | -10 |

| Dose | Ce qui se passe |
|---|---|
| 0 à 24 | Rien, le compteur crépite doucement |
| 25 à 49 | Picotements : léger voile, compteur nerveux. Aucun dégât |
| 50 à 74 | 1 PV toutes les 10 s. **Votre peau luit : les Radiorats vous prennent pour l'un des leurs** |
| 75 à 99 | 1 PV toutes les 4 s, vitesse -20 % |
| 100 | 1 PV/s jusqu'à redescendre sous 75 |

Rester volontairement entre 50 et 74 est une vraie tactique, coûteuse mais utile. Une mort remet la dose à 0.

**Équipement**
- **Compteur Geiger :** à garder dans l'inventaire. Il affiche la dose, et son crépitement indique la proximité d'une source. En main, il en donne la direction.
- **Combinaison antiradiation :** celle du mod `hazmat_suit`, déjà sur le serveur. La dose est multipliée par le groupe d'armure `radiation` du joueur : toute armure qui protège de Technic protège donc aussi ici. Sans `3d_armor`, la dose monte deux fois moins vite.
- **Pastille d'iode :** -25 de dose, réutilisable après 2 min.
- **Pince isolante :** récolte les cristaux instables sans explosion.

## Créatures

| Créature | PV | Dégâts | Comportement | Butin |
|---|---|---|---|---|
| **Radiorat**, rat mutant luminescent | 14 | 3 | En bande de 4 à 6. Ignore les joueurs dont la dose dépasse 50, et les guide alors vers un cristal | Poil luisant |
| **Glutox**, masse de boue radioactive ambulante | 45 | 3/s | Grossit dans la boue, rétrécit au sec. L'attirer loin des bassins le rend minuscule | Boue concentrée |
| **Uranivore**, pangolin cuirassé de minerai | 55 | 7 | Neutre. Mange l'uranium et s'en fait des plaques ; furieux si on mine devant lui. Un morceau lancé le détourne ou l'apprivoise 5 min | Écaille d'uranium |
| **Crosselin**, petite fougère qui marche | 8 | 0 | Paisible. Sa lueur baisse quand le danger monte : un compteur Geiger vivant. Il cherche les zones saines | Spore claire |

Un Uranivore rassasié creuse vers la veine suivante. Le suivre est la meilleure prospection du biome (il ne traverse ni les structures ni les zones protégées).

## Grand site : Le Crâne du Réacteur
Place trouvée 80 %, tirage 45 %, ~18 sites attendus. Méthode et définitions dans [les règles de structures](../commun/structures.md).

**L'idée :** une ancienne centrale dont le cœur a fondu en coulant le long du mur. En refroidissant, la coulée a pris la forme d'un crâne. Tout le monde croit à un hasard.

**Silhouette :** un crâne vert de 24 nœuds, suspendu dans un filet de tuyaux, bavant sur des rangées de cuves. Autour, la forêt entre par le toit crevé.

```
   ♣ ♣    toit crevé, fougères et lianes      ♣
 ┌──╨──────────────┐        ┌──────────────╨──┐
 │ salle de        ╞═╤════╤═╡  galerie des    │
 │ commande   ◔ ◔  │ ▟████▙ │  volants  ⊛ ⊛   │
 ├─────────────────┤▐█◉██◉█▌├─────────────────┤
 │ laboratoire 7   │ ▜█▼▼█▛ │ turbines        │
 │  ▯ ▯ ▯ ▯  cuves │  ┊┊┊┊  │  ◎   ◎          │
 ├─────────────────┴──┴┴┴┴──┴─────────────────┤
 │    piscine du réacteur (arène)             │
 └──────── tunnels de service, douches ───────┘
```

- **Approche :** une lumière verte pulse entre les troncs. On suit une route avalée par la mousse, puis un portail de sécurité où une douche fonctionne encore. C'est le premier abri.
- **Parcours :** laboratoire 7 et ses cuves de spécimens (Radiorat, embryon de Glutox, une cuve brisée *de l'intérieur*), galerie des volants, turbines, salle de commande. Il faut remettre en place **trois barres de contrôle**, chacune gardée par une énigme de tuyaux : ouvrir les bons volants pour vider le passage de sa boue.
- **Détail qui met mal à l'aise :** les aiguilles des manomètres n'indiquent pas la pression. Elles pointent toutes vers vous.
- **Retournement :** la troisième barre s'enclenche, les lumières reviennent, le bourdonnement s'arrête. Et le crâne **ouvre les yeux**.
- **Secret :** la cuve 12 est restée propre. Une unique fougère blanche y pousse, avec le journal de la dernière botaniste. On peut en prendre une bouture.
- **Après la victoire :** le vert malade s'éteint. Dix secondes de noir, puis les fougères se rallument une à une en blanc doux. La dose ne monte plus dans le site.

## Boss : Criticalis
L'ancien réacteur devenu vivant : le crâne de corium pour tête, des tuyaux pour pattes, un cœur bleu visible derrière les dents.

Une **jauge de criticité** (0 à 100) monte toute seule. À 100, il libère une impulsion : 12 PV et +25 de dose, sauf derrière un des murs de plomb. Elle est annoncée 3 s avant par la sirène.

1. **Régulation, 100 à 60 % :** il reste accroché au mur, balaie avec ses tuyaux et crache de la boue. Pousser une barre de contrôle fait baisser la criticité.
2. **Fusion, 60 à 25 % :** il se décroche et marche. Il arrache les barres et s'en sert de lances ; on peut les ramasser et les remettre. Deux Glutox naissent de ses flaques.
3. **Excursion, 25 à 0 % :** toutes les lumières meurent. On ne voit plus que son cœur bleu et les fougères. Le compteur Geiger aide à le situer.

**À apprendre :** *retirer* une barre fait bondir la criticité, mais son armure s'ouvre pendant 8 s. Le combat se gagne vite en jouant avec le feu, ou lentement en restant prudent.

Les flaques et la boue du combat disparaissent à la fin. Rien n'est détruit autour de l'arène.

## Merveille : La Serre Blanche
**L'idée :** une serre de verre victorienne, intacte, au cœur de la forêt radioactive. Quelqu'un l'a protégée jusqu'au bout.

- **Au loin :** la seule lumière blanche de tout le biome.
- **On découvre :** une verrière à trois nefs, des allées, des arrosoirs encore pleins, et les fougères d'avant. C'est ici que travaillait la botaniste dont le journal dort dans la cuve 12 du Crâne du Réacteur.
- **Le geste :** quatre bassins sont à sec. On peut les remplir à la main, ou rebrancher les pompes sur un réseau Technic.
- **Surprise :** la serre refleurit nef par nef. Les Crosselins sortent des bois, entrent **en file indienne**, et chacun s'installe dans un pot vide. Leur pot les attendait, avec leur nom écrit dessus.
- **Ensuite :** la serre reste une zone saine pour tous. La dose y redescend.
- **Butin :** graines des trois fougères anciennes.

## Petites structures

| Structure | L'idée |
|---|---|
| Station de décontamination | Un sas encore alimenté, avec douche en état de marche : le refuge du biome |
| Rond de sorcière | Un cercle de Chapeaux-sang. À l'intérieur, le compteur se tait et les Crosselins dansent |
| Convoi 88 | Un train de fûts renversé dans la mousse ; un wagon plombé est resté scellé |

## Butin propre au biome
- **Fabrication clé :** Doublure de radiolite, à coudre sur la combinaison existante : elle affiche la dose et protège du gaz et de la vapeur.
- **Trophée :** Pistolet laser. Garanti à la première victoire de chaque joueur, puis 1 chance sur 5. Caractéristiques dans [la passerelle Technic](../commun/passerelle-technic.md).
- **Bouture de fougère blanche :** plante décorative lumineuse, retire 1 de dose par seconde à 3 nœuds.
