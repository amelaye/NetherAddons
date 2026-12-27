# Les terres mécaniques

| Fiche | |
|---|---|
| Étage | II et III |
| Ressource | Alliage et composants anciens |
| Grand site | L'Horloge Zéro, au plus 96 × 56 × 96 |
| Boss | Contremaître Zéro (560 PV, armure 60) |
| Teintes | `#9A5B34` `#5E7F6E` `#4A4540` `#C89B4B` |
| Lumière signature | `#FFC24A` lampe à filament |

## Biome
**En une phrase :** l'usine a perdu ses maîtres il y a mille ans, et personne ne lui a dit d'arrêter.

| Élément | Contenu |
|---|---|
| Ambiance | Orange rouille et vert-de-gris, vue 80 nœuds, battement de machine au loin |
| Roche, sol | `slag_rock`, `cog_gravel`, `oil_gravel`, plaques `rusted_plate` et `verdigris_plate`, `pipe_bundle`, `scrap_block`, plafonds en `iron_grate` |
| Lumière | `amber_lamp` qui grésille, `furnace_eye` |
| Flore | Câbles-lianes, champignons de cuivre, mousse d'huile |
| Relief | Tuyaux géants praticables (5 à 9 de diamètre), roues dentées plantées comme des falaises, machines ensevelies |

**Tuyaux vivants.** Un réseau de tuyaux relie les sites ; en suivre un mène toujours quelque part. Certains crachent de la vapeur par cycles de 6 s.

**Ressources : alliage ancien** (`ancient_alloy`) et **composants anciens** (`ancient_component`). Avec Technic, ils donnent des raccourcis de fabrication vers `technic:machine_casing` et `technic:copper_coil`. Sans Technic, ils servent aux recettes du mod. Valeurs dans [butin et progression](../commun/butin-et-progression.md).

## Créatures
| Créature | PV | Dégâts | Comportement | Butin |
|---|---|---|---|---|
| **Riveteur**, tourelle à trois pattes | 45 | 4 (tir) | Six tirs, puis il purge sa vapeur 3 s, dos ouvert | Rivets, alliage |
| **Rouillard**, rat de limaille | 10 | 1 | Attiré par le métal. Use l'outil tenu en main de 1 % par morsure | Limaille |
| **Numéro 7**, ouvrier en boucle | 50 | 6 | Répète un geste sans fin, neutre. Réparé avec 2 composants, il vous aide 10 min | Composant |
| **Magnétare**, aimant errant | 30 | 3 | Attire les objets au sol, et les joueurs en armure de métal. Le frapper inverse sa polarité | Noyau aimanté |

## Grand site : L'Horloge Zéro
Place trouvée 80 %, tirage 50 %, ~17 sites attendus. Méthode et définitions dans [les règles de structures](../commun/structures.md).

**L'idée :** une usine construite autour d'un planétaire mécanique géant. Toutes les 90 secondes, elle change d'heure et ses couloirs se réorganisent.

**Silhouette :** un cadran de 40 nœuds encastré dans la paroi, à demi mangé de rouille, dont l'aiguille bouge encore.

```
      ┌────────── cadran ──────────┐
      │ XII   hall des pointeuses  │
      │   ╲    ┌──────────┐        │
  ════╪═ IX ───┤ planétaire├── III ═╪════ tuyau d'arrivée
      │        │  (boss)   │       │
      │  fonderie └──┬───┘ archives│
      └──── VI ──────┴─────────────┘
           quai des wagonnets
```

- **Approche :** par un tuyau géant ; le tic-tac grandit, puis on débouche derrière le cadran, à contre-jour.
- **Parcours :** quatre ailes, dont deux seulement sont reliées au centre à chaque heure. Une cloche prévient 10 s avant. Relancer trois générateurs fige l'horloge sur midi.
- **Sécurité :** le changement ne remplace que des portes de service. Il attend si quelqu'un se tient dans l'une d'elles, et une échelle de secours permet toujours de sortir.
- **Retournement :** à midi, le sol du planétaire s'ouvre en iris et les planètes de laiton s'allument une à une.
- **Secret :** la pointeuse accepte une carte. Celle du matricule 0000 ouvre le bureau du directeur, resté exactement comme au dernier jour.
- **Après la victoire :** les automates du site s'arrêtent et saluent ; l'horloge donne enfin l'heure du serveur.

## Boss : Contremaître Zéro
Un automate de 6 nœuds, casquette et sifflet. Il ne vous combat pas : il vous **embauche**.
1. **La consigne :** il siffle un ordre affiché à l'écran (« Sur les plaques bleues ! », « Ne sautez plus ! »). Obéir évite l'attaque.
2. **La cadence :** les ordres accélèrent, des presses tombent en rythme, deux Riveteurs arrivent.
3. **La grève :** à 30 %, les Numéros 7 du site s'arrêtent. Ceux que vous avez réparés se rangent de votre côté.

**À apprendre :** à partir de 30 %, il faut *désobéir* pour ouvrir sa carapace.

## Merveille : Le Manège Rouillé
**L'idée :** au milieu des machines, une fête foraine. Les ouvriers avaient bien droit à un dimanche.

- **Au loin :** une guirlande dont une ampoule sur dix fonctionne, et trois notes d'orgue de barbarie, toujours les mêmes.
- **On découvre :** un carrousel de 32 nœuds dont les montures sont les bêtes du biome, un stand de tir, une baraque à pommes de laiton, un train fantôme sans fantôme.
- **Le geste :** trois composants anciens remettent le moteur en marche.
- **Surprise :** on peut **monter sur le manège**. À chaque tour, une rangée d'ampoules se rallume ; au septième, toute la fête brille. Les Numéros 7 des environs arrivent, posent leurs outils, et regardent.
- **Butin :** un jeton de manège, et une monture décorative à emporter chez soi.

## Petites structures

| Structure | L'idée |
|---|---|
| Gare sans rails | Wagon suspendu qui avance de quelques nœuds par jour |
| Serre automatique | Un robot y arrose des plantes de fer depuis mille ans |
| Hôpital d'automates | Établis où réparer un compagnon |

## Butin propre au biome
- **Fabrication clé :** Cisailles à ressort. Coupent la fibre sans alerte.
- **Trophée :** Sifflet de Zéro. Fige les créatures proches 3 s, recharge 60 s.
