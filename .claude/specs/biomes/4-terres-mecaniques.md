# Les terres mécaniques

| Fiche | |
|---|---|
| Étage | II et III |
| Ressource | Alliage et composants anciens |
| Grand site | L'Horloge Zéro, au plus 109 × 67 × 109 |
| Boss | Contremaître Zéro (560 PV, armure 60) |
| Teintes | `#9A5B34` `#5E7F6E` `#4A4540` `#C89B4B` |
| Lumière signature | `#FFC24A` lampe à filament |

## Biome
**En une phrase :** l'usine a perdu ses maîtres il y a mille ans, et personne ne lui a dit d'arrêter.

| Élément | Contenu |
|---|---|
| Ambiance | Terrain sombre, laiton et vert-de-gris clairs, aucune brume, battement de machine au loin |
| Roche, sol | `slag_rock`, `cog_gravel`, `oil_gravel`, plaques `rusted_plate` et `verdigris_plate`, `pipe_bundle`, `scrap_block`, plafonds en `iron_grate` |
| Lumière | `amber_lamp`, `furnace_eye`, ampoules sauvages au bout des câbles |
| Flore | Câbles-lianes que l'on grimpe, champignons de cuivre, mousse d'huile |
| Relief (`works.lua`) | Tuyaux praticables, roues dentées plantées comme des falaises, trains d'engrenages, ressorts dont les spires font un escalier, chaudières ensevelies, grues à lanterne, tas de ferraille |

**Tuyaux vivants.** Chaque tuyau est tourné vers le lieu le plus proche de sa région, et le souffle qu'on y sent va dans ce sens : en suivre un mène toujours quelque part. Au sol, des bouches de vapeur soufflent par cycles de 6 s, annoncées 1 s avant, et soulèvent de 5 blocs sans blesser.

**Où trouver l'alliage :** filons (`alloy_vein`) dans les tas de ferraille.

**Ressources : alliage ancien** (`ancient_alloy`) et **composants anciens** (`ancient_component`). Avec Technic, ils donnent des raccourcis de fabrication vers `technic:machine_casing` et `technic:copper_coil`. Sans Technic, ils servent aux recettes du mod. Valeurs dans [butin et progression](../commun/butin-et-progression.md).

## Créatures
| Créature | PV | Dégâts | Comportement | Butin |
|---|---|---|---|---|
| **Riveteur**, tourelle à trois pattes | 45 | 3 (tir) | Six tirs, puis il purge sa vapeur 3 s, dos ouvert : un coup dans le dos compte triple | Rivets, alliage |
| **Rouillard**, rat de limaille | 10 | 1 | Ignore les mains nues. Use l'outil de métal tenu de 1 % par morsure. Un lingot au sol, et il s'en va digérer 60 s | Limaille |
| **Numéro 7**, ouvrier en boucle | 50 | 6 | Répète un geste sans fin, neutre. Réparé avec 2 composants, il vous aide 10 min | Composant |
| **Magnétare**, aimant errant | 30 | 3 | Attire les objets au sol, et les joueurs en armure de métal. Le frapper inverse sa polarité | Noyau aimanté |

## Grand site : L'Horloge Zéro
Présente dans 41 % des régions (mesuré sur 120), ~17 sites attendus. Méthode et définitions dans [les règles de structures](../commun/structures.md).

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

- **Approche :** une allée de lampes face au cadran d'opale. On entre par le chiffre VI ; une échelle mène à la galerie, derrière le verre, à contre-jour des aiguilles.
- **Parcours :** quatre pavillons (VI quai, III archives, XII pointeuses, IX fonderie) autour de la coupole, reliés par un anneau de verre. Aux heures paires, VI et XII touchent le centre ; aux impaires, III et IX ; l'anneau relie toujours les autres. Une cloche prévient 10 s avant.
- **Énigme :** un ressort-moteur dans III, XII et IX. Remonté, il tourne 200 s. Les trois ensemble figent l'horloge sur midi.
- **Sécurité :** une porte attend si quelqu'un s'y tient. Aucune heure n'isole un pavillon : pas besoin d'échelle de secours.
- **Retournement :** douze coups. Les planètes s'allument une à une, le ciel d'émail aussi, le sol s'ouvre en iris, et Zéro monte de la fosse, endormi.
- **Secret :** les tiroirs des archives sont rangés par matricule ; le premier contient la carte 0000. À la pointeuse, elle fait glisser une armoire vers le bureau du directeur. Sur le bureau, un ordre d'arrêt signé, jamais remis.
- **Après la victoire :** les automates du site s'arrêtent et saluent ; l'horloge donne enfin l'heure du serveur.

## Boss : Contremaître Zéro
Un automate de 6 nœuds, casquette et sifflet. Il ne vous combat pas : il vous **embauche**.
1. **La consigne :** il siffle un ordre affiché à l'écran (« Sur les plaques bleues ! », « Ne sautez plus ! »). Obéir évite l'attaque.
2. **La cadence :** les ordres accélèrent, des presses tombent en rythme, deux Riveteurs arrivent.
3. **La grève :** à 30 %, les Numéros 7 du site s'arrêtent. Ceux que vous avez réparés se rangent de votre côté.

**À apprendre :** à partir de 30 %, il faut *désobéir* pour ouvrir sa carapace, sept secondes.

**Les ordres :** plaques bleues, plaques rouges, rendez-vous à une heure du cadran, plus un geste, ne sautez plus, pas de course, baissez la tête. On a de 3,6 à 6,2 s, un quart de moins en deuxième phase. Désobéir coûte 5 ou 6 PV, plus rien pendant la grève. Il tape aussi du pied (sauter suffit).

**La fin sans combat :** six ordres suivis d'affilée sans le frapper, et il écoute douze secondes. Lui tendre alors l'ordre d'arrêt : il lit, ôte sa casquette et s'en va. Pendant la grève, il le lit aussi.

On le réveille en pointant deux fois à sa pointeuse, dans la salle, et seulement à midi.

## Merveille : Le Manège Rouillé
*Codé au lot 6. Douze montures : les bêtes de tout le Nether. On monte par le guichet, on descend en sautant.*

**L'idée :** au milieu des machines, une fête foraine. Les ouvriers avaient bien droit à un dimanche.

- **Au loin :** une guirlande dont une ampoule sur dix fonctionne, et trois notes d'orgue de barbarie, toujours les mêmes.
- **On découvre :** un carrousel de 32 nœuds dont les montures sont les bêtes du biome, un stand de tir, une baraque à pommes de laiton, un train fantôme sans fantôme.
- **Le geste :** trois composants anciens remettent le moteur en marche.
- **Surprise :** on peut **monter sur le manège**. À chaque tour, une rangée d'ampoules se rallume ; au septième, toute la fête brille. Les Numéros 7 des environs arrivent, posent leurs outils, et regardent.
- **Butin :** un jeton de manège, et une monture décorative à emporter chez soi.

## Petites structures

| Structure | L'idée |
|---|---|
| Gare sans rails | Wagon suspendu qui avance de deux nœuds par jour, avec qui est à bord, et finit par arriver |
| Serre automatique | Un automate y arrose des fleurs de fer depuis mille ans. Une seule est vraie ; contre quelque chose de vivant, il en donne une bouture |
| Hôpital d'automates | Une clé de remontoir plantée dans le toit. Trois Numéros 7 à relever, un établi qui rend cinq minutes au vôtre |

## Butin propre au biome
- **Fabrication clé :** Cisailles à ressort. Coupent la fibre sans alerte.
- **Trophées :** Sifflet de Zéro (vaincu) ou Montre du dimanche (parti en paix) : voir [butin et progression](../commun/butin-et-progression.md).
