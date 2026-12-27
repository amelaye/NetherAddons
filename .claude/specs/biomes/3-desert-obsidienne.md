# Le désert d'obsidienne

| Fiche | |
|---|---|
| Étage | II et III |
| Ressource | Obsidienne pure |
| Grand site | Le Palais Renversé, au plus 80 × 80 × 80 |
| Boss | Le Souffleur, maître-verrier (400 PV, armure 60) |
| Teintes | `#15131A` `#2B2433` `#4A3A5C` `#0A090C` |
| Lumière signature | `#FF7A2E` braise |

## Biome
**En une phrase :** une nuit de sable noir où l'horizon est un miroir.

| Élément | Contenu |
|---|---|
| Ambiance | Noir, violet profond et braise à l'horizon, vue 140 nœuds ; 15 en tempête |
| Roche, sol | `black_sand` (tombe), `grey_ash`, `black_sandstone`, `volcanic_glass`, `cooling_basalt` encore rougeoyant, filons de `night_quartz` |
| Lumière | `ember_vein`, veines orangées dans le verre |
| Flore | Roses de verre coupantes, buissons de cendre qui roulent |
| Relief | Dunes de 4 à 14 nœuds, piliers de verre de 10 à 40, arches |

**Tempêtes de cendres.** Toutes les 8 à 15 min, 90 s, annoncées 20 s avant par un grondement et des cendres qui montent. Hors d'un abri : vue réduite, vitesse -30 %, 1 PV toutes les 4 s. S'abriter : un toit à moins de 4 nœuds et deux murs, ou l'ombre d'un pilier. **La tempête révèle aussi des choses** : portes, caravane, créatures invisibles.

**Ressource : obsidienne pure** (`pure_obsidian`), au cœur des grands piliers. Sert aux miroirs, aux lames et aux cadres décoratifs. Elle n'allume pas de portail, pour ne pas changer les règles du mod `nether`.

## Créatures
| Créature | PV | Dégâts | Comportement | Butin |
|---|---|---|---|---|
| **Scorpiverre**, scorpion transparent | 28 | 6 | Presque invisible : on voit son dard luire. La cendre des tempêtes le révèle | Dard de verre |
| **Derviche de cendre** | 24 | 5 | Intouchable quand il tourne, fragile quand il s'arrête | Cendre vive |
| **Ver-foudre**, 9 nœuds de long | 90 | 9 | Suit les pas rapides sous le sable, laisse du verre en surgissant. Les piliers sont sûrs | Fulgurite |
| **Marchand sans visage**, cape vide | – | – | N'apparaît qu'en tempête. Échange contre des objets, jamais deux fois les mêmes | – |

## Grand site : Le Palais Renversé
Place trouvée 71 %, tirage 60 %, ~18 sites attendus. Méthode et définitions dans [les règles de structures](../commun/structures.md).

**L'idée :** un palais de verre noir posé sur un sol miroir. Le reflet est faux : c'est le vrai palais, bâti dessous, tête en bas.

**Silhouette :** neuf flèches effilées et leur double parfait sous la surface, comme une couronne au bord d'un lac.

```
           ▲
        ▲  █  ▲
     ▲  █  █  █  ▲        palais du dessus : beau, vide, silencieux
  ───█──█──█──█──█───     dalle de verre sombre, on voit au travers
     ▼  █  █  █  ▼        palais du dessous : une fenêtre est allumée
        ▼  █  ▼
           ▼              la Fournaise (boss)
```

- **Approche :** traversée des dunes. Le palais disparaît pendant les tempêtes, mais ses fenêtres restent visibles.
- **Parcours :** en haut, des salles somptueuses et désertes. Un détail diffère entre une salle et son reflet : c'est là qu'est le passage. Quatre différences parmi douze possibles, tirées à chaque site.
- **Retournement :** en passant dessous, le mobilier est au plafond, les lustres poussent du sol, et la cour d'en haut est devenue votre ciel.
- **Secret :** se tenir au centre du miroir pendant une tempête ouvre la chambre aux roses de verre.
- **Après la victoire :** la dalle se fend en étoile, et une braise monte de flèche en flèche jusqu'en haut.

*Technique :* le palais du dessous est le miroir calculé du premier, avec escaliers et dalles retournés. Un seul plan à dessiner. Le « reflet » est une vraie construction vue à travers du verre, sans effet graphique spécial.

## Boss : Le Souffleur, maître-verrier
Un artisan long et mince au visage-miroir. Il souffle ses ennemis dans le verre.
1. **Copies :** il souffle un double de verre de chaque joueur. Ils sont fragiles, mais frappent fort.
2. **Miroirs :** il renvoie les projectiles. Bien orientés, ses propres miroirs lui renvoient les siens.
3. **Inversion :** la lumière bascule, l'arène se renverse, il marche au plafond. L'attirer sous un lustre et couper la chaîne.

**À apprendre :** son vrai corps est le seul qui n'a pas de reflet au sol.

## Merveille : Le Sablier
**L'idée :** un sablier de verre haut comme un immeuble, planté dans les dunes. Il y a une ville à l'intérieur.

```
     ╔═════════╗
      ╲ ▒▒▒▒▒ ╱      le sable d'en haut cache les toits
       ╲ ▒▒▒ ╱
        ╲ ▒ ╱        le goulet, seul passage
        ╱ · ╲
       ╱ ⌂ ⌂ ╲       la ville basse, libre un jour sur deux
      ╱⌂ ⌂ ⌂ ⌂╲
     ╚═════════╝
```

- **Le principe :** il se retourne chaque jour réel, à minuit. Un jour, la ville basse est dégagée et la haute ensevelie ; le lendemain, l'inverse. **Il faut revenir pour tout voir.**
- **On découvre :** deux moitiés d'une même ville. Dans chacune, les habitants ont laissé des mots à ceux de l'autre, qu'ils n'ont jamais rencontrés.
- **Surprise :** rapporter une lettre d'une moitié dans l'autre ouvre une porte. Quand les cinq lettres sont arrivées, une fenêtre s'allume de chaque côté.
- **Butin :** un sablier de poche, qui indique la prochaine tempête de cendres.

*Technique :* deux états calculés, échangés par tranches quand personne n'est à l'intérieur. S'il y a quelqu'un, le retournement attend.

## Petites structures

| Structure | L'idée |
|---|---|
| Phare noir | Son feu s'allume pendant les tempêtes et sert d'abri |
| Caravane vitrifiée | Convoi figé par la foudre, encore chargé |
| Jardin de fulgurites | Tubes de verre en labyrinthe ; le Ver y chasse |

## Butin propre au biome
- **Fabrication clé :** Cape de cendre. Résiste aux tempêtes, réduit la portée de détection.
- **Trophée :** Canne du verrier. Crée un double de verre qui attire les ennemis 6 s.
