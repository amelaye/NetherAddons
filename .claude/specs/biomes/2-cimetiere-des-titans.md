# Le cimetière des Titans

| Fiche | |
|---|---|
| Étage | I et II |
| Ressource | Os pétrifié |
| Grand site | La Nef des Côtes, 116 × 52 × 116 |
| Boss | L'Inachevé (480 PV, armure 70) |
| Teintes | `#E8DFC8` `#B5A888` `#6F6A62` `#2F3440` |
| Lumière signature | `#7FC4FF` bleu moelle |

## Biome
**En une phrase :** on prend ça pour une colline, puis on voit les dents.

| Élément | Contenu |
|---|---|
| Ambiance | Pas de brouillard : roche et poussière sombres, os ivoire qui ressortent, moelle d'un bleu franc sur le noir du Nether. Vent dans les os, silence |
| Roche, sol | `bone_dust` (sol), `funeral_moss`, `ossuary_rock`, `fossil_marl`, `grave_slate` bleutée, veines de `petrified_bone` |
| Lumière | `marrow_glow`, moelle bleutée visible dans les os brisés |
| Flore | Lichen d'os, fleurs-osselets, herbe funéraire sur la mousse |
| Relief | Côtes en arches de 15 à 35 nœuds, vertèbres en gradins, mains à demi enfouies |

**Crânes pénétrables**, en trois tailles (9, 17 et 29 nœuds). On entre par l'orbite, la mâchoire ou une fracture. Un sur trois est habité (nid de Croque-moelles).

**Os sonores.** Certaines côtes frappées donnent une note. Cinq côtes jouées dans l'ordre gravé sur une stèle ouvrent une cache.

**Ressource : os pétrifié** (`petrified_bone`), dans les grands os. Sert aux outils solides, aux blocs sculptés et à l'engrais.

## Créatures
| Créature | PV | Dégâts | Comportement | Butin |
|---|---|---|---|---|
| **Porte-crâne**, bernard-l'ermite logé dans un crâne | 40 | 5 | Neutre. Invulnérable de face, il faut le contourner | Carapace-crâne |
| **Croque-moelle**, chien-scarabée | 18 | 4 | En meute de 3 à 5. Fuit la lumière vive | Mandibule |
| **Carillonneur**, colonne de vertèbres flottante | 16 | 0 | Sonne et réveille tout à 24 nœuds. À neutraliser d'abord, ou à éviter | Vertèbre sonore |
| **Fossoyeur doux**, grande silhouette à la pelle | 60 | 8 | Enterre ce qui traîne depuis 12 s, jamais en zone protégée. Ne se bat que si on pille devant lui ; déterrer son tas rend tout | Pelle d'os (rare) |

## Grand site : La Nef des Côtes
Place trouvée 77 %, tirage 40 %, ~17 sites attendus. Méthode et définitions dans [les règles de structures](../commun/structures.md).

**L'idée :** une cathédrale bâtie *dans* un titan agenouillé. Ses côtes sont les arcs, sa colonne est la voûte.

**Silhouette :** un géant penché, front contre terre, une main ouverte tenant une lanterne bleue grande comme une maison.

```
            ___vertèbres-gradins___
        ___/ ∩  ∩  ∩  ∩  ∩  ∩  ∩   \___
   ____/     │  │  │  │  │  │  │       \
  / ◉   \____│__│__│__│__│__│__│__      \___
 │ crâne  gorge   nef   cloche  chœur    bassin
  \_/\/\_/‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾
     ✋ lanterne        cryptes sous la nef
```

- **Approche :** la lanterne se voit d'abord. En s'approchant, on comprend que le rocher d'à côté est une phalange.
- **Construit :** quinze cellules de crypte reliées au hasard, toujours toutes accessibles ; les battants sont dans les trois plus éloignées de l'escalier. La grille du bassin s'ouvre quand le titan a respiré.
- **Parcours :** entrée par l'orbite, descente de la gorge, puis la nef : 60 nœuds de long, vitraux d'ambre tendus entre les côtes. Dessous, des cryptes assemblées au hasard. On y trouve trois battants d'os.
- **Retournement :** à la place du cœur pend une cloche. Avec les trois battants, elle sonne, et la cage thoracique **s'écarte d'un nœud, puis se referme**. Le titan a respiré. Les battants retombent au sol : gardez-les pour le boss.
- **Secret :** la main se gravit de doigt en doigt ; la lanterne abrite l'atelier du dernier sculpteur.
- **Après la victoire :** les orbites s'illuminent en bleu et un chœur de vent répond à la cloche.

## Boss : L'Inachevé
Le buste d'un titan que quelqu'un a tenté de finir avec les os des autres. Il ne tient debout que parce qu'il se reconstruit.
1. **Deux bras :** il balaie et frappe le sol. Chaque bras a ses propres PV (80).
2. **Il se répare** en arrachant les piliers d'os de l'arène. Les briser avant lui l'en empêche, mais prive aussi le joueur d'abris.
3. **À 20 % :** il cesse d'attaquer et tend la main. Le frapper finit le combat. Poser les trois battants dans sa paume aussi, et le butin change. Pendant trois secondes, aucun coup ne porte : on ne le tue pas par élan.

**Réglages :** les bras flottent, 80 PV chacun, hors barre de vie. Tant qu'il en a un, sa poitrine encaisse deux fois moins. Réparation à partir de 65 % ; cinq coups brisent un pilier, et un pilier arrête le bras. S'il tire sur le vide, il reste sonné 4 s. On l'éveille en frappant deux fois son ciseau.

**Mesuré avec un vrai client :** écrasement annoncé 1,4 s, − 7 PV ; balayage annoncé 1,1 s, − 6 PV.

## Merveille : Le Berceau
**L'idée :** au fond d'une vallée d'os, un berceau de 40 nœuds. Les titans avaient des enfants.

- **Au loin :** un mobile d'astres en os pend du plafond. Il tourne encore.
- **On découvre :** un petit squelette endormi sous une couverture de mousse funéraire, un hochet grand comme un puits, et des dessins gravés à hauteur de titan. On y voit de minuscules bonshommes : nous.
- **Le geste :** quatre étoiles du mobile sont tombées dans la vallée. Les raccrocher relance la berceuse.
- **Surprise :** tant que la berceuse joue, aucune créature du cimetière n'attaque à 80 nœuds. Un Fossoyeur doux vient s'asseoir près du berceau.
- **Butin :** une boîte à musique. Et rien à piller : le mod n'y met aucun coffre.

## Petites structures

| Structure | L'idée |
|---|---|
| Orchestre des côtes | Cinq côtes à frapper dans l'ordre des lumières de la stèle ; la scène s'ouvre |
| Chalet du crâne | Une maison chaleureuse dans un crâne, feu allumé, personne |
| Partie interrompue | Deux squelettes de géants devant cinq osselets grands comme des chariots. En tourner un entraîne le suivant ; moelle vers le haut partout, le perdant lâche l'enjeu |

## Butin propre au biome
- **Fabrication clé :** Pioche d'os pétrifié. Rapide sur le verre volcanique du désert.
- **Trophée (vaincu) :** Poing inachevé. Coup chargé qui repousse tout à 5 nœuds.
- **Trophée (apaisé) :** Main tendue. Fait surgir 8 s un pont d'os de 12 nœuds.
