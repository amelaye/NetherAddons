# Le désert d'obsidienne

| Fiche | |
|---|---|
| Étage | II et III |
| Ressource | Obsidienne pure |
| Grand site | Le Palais Renversé, 107 × 126 × 107 au plus |
| Boss | Le Souffleur, maître-verrier (400 PV, armure 60) |
| Teintes | `#15131A` `#2B2433` `#4A3A5C` `#0A090C` |
| Lumière signature | `#FF7A2E` braise |

## Biome
**En une phrase :** une nuit de sable noir où l'horizon est un miroir.

| Élément | Contenu |
|---|---|
| Ambiance | Noir, violet profond, braise dans la roche. Aucune brume, même en tempête : on voit toujours loin |
| Roche, sol | `black_sand` (tombe), `grey_ash`, `black_sandstone`, `volcanic_glass`, `cooling_basalt` encore rougeoyant, filons de `night_quartz` |
| Lumière | `ember_vein`, veines orangées dans le verre |
| Flore | Massifs de roses et d'épines de verre, qui coupent ; buissons de cendre |
| Relief | Dunes en croissant (peau de sable sur du grès, rien ne s'effondre), bouquets de piliers de 12 à 35, arches, éclairs changés en verre |

**Tempêtes de cendres** (`src/storms.lua`). Une seule pour tout le désert. Toutes les 8 à 15 min, 90 s, annoncées 20 s avant par un grondement. **Jamais de brume** : la cendre file à l'horizontale, le vent hurle, vitesse −30 %, 1 PV toutes les 4 s hors d'un abri. S'abriter : un toit à moins de 4 nœuds et deux murs, ou trois blocs de haut du côté du vent. `/na_tempete` (admin) fait passer à la phase suivante.

**Ce que la tempête révèle :** le corps du Scorpiverre, le Marchand, le feu des phares, le coffre-fort de la caravane, la chambre secrète du palais.

**Ressource : obsidienne pure** (`pure_obsidian`), au cœur des grands piliers. Sert aux miroirs, aux lames et aux cadres décoratifs. Elle n'allume pas de portail, pour ne pas changer les règles du mod `nether`.

## Créatures
| Créature | PV | Dégâts | Comportement | Butin |
|---|---|---|---|---|
| **Scorpiverre**, scorpion transparent | 28 | 6 | Presque invisible : on voit son dard luire. La cendre des tempêtes le révèle | Dard de verre |
| **Derviche de cendre** | 24 | 5 | Intouchable quand il tourne (4,5 s), sans défense quand la tête lui tourne (3 s) | Cendre vive |
| **Ver-foudre**, 9 nœuds de long | 90 | 9 | Suit sous le sable les pas rapides ; le sable tremble 1,3 s, puis il surgit et laisse au plus sept blocs de fulgurite. Marcher accroupi, ou monter sur du verre : il n'entend plus | Fulgurite |
| **Marchand sans visage**, cape vide | – | – | N'apparaît qu'en tempête et s'en va avec elle. Trois échanges ; les mêmes ne reviennent qu'après cinq tempêtes. Le frapper le disperse | – |

## Grand site : Le Palais Renversé
Place trouvée 77 %, tirage 60 %, ~18 sites attendus. Méthode et définitions dans [les règles de structures](../commun/structures.md).

**L'idée :** un palais de verre noir posé sur un miroir, en plein ciel. Le reflet est faux : c'est le vrai palais, bâti dessous, tête en bas. Le tout tient en équilibre sur la pointe de ce reflet, plantée dans les dunes.

**Silhouette :** neuf flèches effilées, leur double exact, et une vague de sable vitrifié qui s'enroule autour en spirale.

```
           ▲
        ▲  █  ▲
     ▲  █  █  █  ▲        palais du dessus : somptueux, désert, toutes ses fenêtres allumées
  ───█──█──█──█──█───     dalle de verre sombre, on voit au travers
  ╲  ▼  █  █  █  ▼        palais du dessous : une seule salle est allumée
   ╲    ▼  █  ▼
    ╲      ▼              la pointe touche le sable
     ╰─────┴── dunes      la vague : le chemin pour monter
```

- **Approche :** le maître des lieux a changé une tempête de sable en verre. On monte dans le creux de la vague, crête au-dessus de la tête, jusqu'au vestibule.
- **Parcours, en haut :** quatre salles autour de la grande : vestibule, musique, bibliothèque, banquet. Sous chaque sol, la même salle à l'envers, **à un meuble près**, tiré à chaque lieu. Toucher le meuble qui diffère efface la rosace du sol, et une chaîne descend.
- **Retournement, en bas :** le mobilier est au plafond, les lustres poussent du sol, la voûte étoilée est devenue le plancher (y tomber ne blesse pas). Tout est éteint. Un brasero par salle rallume ses fenêtres ; le quatrième ouvre la Fournaise.
- **Secret :** se tenir au centre du miroir pendant une tempête. Une chaîne descend de la voûte jusqu'à la chambre aux roses, sous la grande flèche. Son reflet n'a pas de coffre.
- **Après la victoire :** la dalle se fend en étoile à neuf branches, puis une braise prend de flèche en flèche, en haut comme en bas.

*Technique :* un seul palais est dessiné, l'autre est calculé (`reflect`). Rien n'est écrit sur la carte : rosaces, braseros et portes se lisent dans le monde. L'énigme survit à un arrêt du serveur ; la renaissance du boss la referme.

## Boss : Le Souffleur, maître-verrier
Un artisan long et mince au visage-miroir. Il souffle ses ennemis dans le verre. On l'éveille en soufflant deux fois dans sa canne, au milieu de la Fournaise.
1. **Copies (100 à 62 %) :** il se dédouble, et souffle un double de verre de chaque joueur (6 PV, frappe à 4). **Le vrai est le seul qui n'a pas de reflet sous le sol.** Le toucher brise les leurres.
2. **Miroirs (62 à 30 %) :** son rayon se dessine 2,6 s avant de partir. Quatre miroirs à tourner d'un clic : bien réglés, le rayon fait le tour du carré et lui revient dans le dos (−9 %, assommé 4 s). Ses miroirs se dérèglent alors.
3. **Inversion (30 à 0 %) :** la lumière vire au violet, il marche au plafond, hors d'atteinte. Ici, les lustres tombent **vers le haut** : l'attirer au-dessus de l'un d'eux et couper la chaîne (−10 %, à terre 7 s). Un lustre repousse en 12 s.

**Mesuré avec un vrai client :** verre soufflé, balayage, double, rayon et pluie sont annoncés de 1 à 2,7 s ; aucune attaque ne tue depuis la pleine santé.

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
| Phare noir | Son feu prend tout seul quand la tempête se lève, et son rayon tourne. Un toit, une table, un coffre |
| Caravane vitrifiée | Deux chariots et leurs bêtes, changés en verre en pleine marche. Le coffre-fort ne s'ouvre que pendant une tempête |
| Jardin de fulgurites | Labyrinthe de tubes de verre autour d'un arbre d'éclairs. Les allées sont en sable, et le Ver y chasse : on y marche, on n'y court pas |

## Butin propre au biome
- **Fabrication clé :** Cape de cendre. Résiste aux tempêtes ; au-delà de la moitié de sa vue, une créature vous perd. Se porte avec `3d_armor`, ou sur soi sans lui.
- **Lame d'obsidienne pure :** 10 dégâts, très cassante.
- **Trophée :** Canne du verrier. Crée un double de verre qui attire les ennemis 6 s.
