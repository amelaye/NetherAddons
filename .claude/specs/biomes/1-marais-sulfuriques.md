# Les marais sulfuriques

| Fiche | |
|---|---|
| Étage | I |
| Ressource | Soufre cristallisé |
| Grand site | L'Alambic Noyé, 82 × 62 × 82, plus les chaînes jusqu'à la voûte |
| Boss | Dame Vitriol, celle qui goûte (320 PV, armure 80) |
| Teintes | `#D9B93B` `#8F7A1F` `#A8432F` `#4B4A22` |
| Lumière signature | `#FFC94A` ambre |

## Biome
**En une phrase :** un marais jaune qui respire, et dont le sol peut vous lancer en l'air.

| Élément | Contenu |
|---|---|
| Ambiance | Brouillard jaune d'or, vue 60 nœuds, clapotis et sifflements |
| Roche, sol | `sulfur_rock`, `sulfur_mud` (ralentit), lits de `vermilion_rock` et de `travertine`, étendues de `pumice`, plaques de `sulfur_crust`, filons de `sulfur_geode` |
| Lumière | `bile_lantern`, champignon-lampion ambré |
| Liquide | `acid_source` : 2 PV/s, lacs de 12 à 30 nœuds, profonds de 1 à 4, berges de travertin et îlots |
| Flore | Roseaux creux qui sifflent, nénuphars de soufre qui portent 3 s, coulent 6 s puis remontent, arbres pétrifiés, champignons-lampions géants, herbe ambrée, barbes de soufre au plafond (on y grimpe) |
| Relief | Terrasses de travertin en escalier : six vasques d'eau minérale (`mineral_water`, tiède, sans danger, rend 1 PV toutes les 4 s), chacune débordant dans la suivante |

**Geysers.** Cycle de 20 à 40 s : la boue bulle 3 s (le signal), puis le jet propulse à environ 12 nœuds. Sans dégâts si on vise bien, 4 PV si on reste dans la vapeur. C'est un danger et un ascenseur. La chute qui suit un envol ne blesse pas (6 s).

**Gaz.** Dans les creux, une nappe provoque des nausées puis 1 PV/s après 5 s. Une flamme la fait exploser (4 PV, aucun bloc détruit) ; à la main, elle crépite 1,5 s avant. La torche à flamme bleue ne l'enflamme pas. L'évent du fond recharge la nappe en 10 minutes et remplit une fiole vide.

**Ressource : soufre cristallisé** (`sulfur_crystal`), en grappes sur les bords des mares et au plafond. Avec Technic, 1 cristal broyé donne 3 `technic:sulfur_dust`.

*Clin d'œil aux cavernes de soufre de Minecraft : roche jaune et rouge, geysers, gaz. Les terrasses, les nénuphars et les créatures sont à nous.*

## Créatures
| Créature | PV | Dégâts | Comportement | Butin |
|---|---|---|---|---|
| **Bavombre**, limace résistante à l'acide | 20 | 0 | Paisible. Absorbe le bloc qu'on lui donne et change (voir dessous) | Mucus antiacide |
| **Crapeyser**, crapaud-geyser | 24 | 4 | Gonfle puis souffle. Bien placé, il vous propulse sur un balcon | Vessie à vapeur |
| **Échassier borgne**, héron de 4 nœuds sur pattes de roseau | 36 | 7 | N'attaque que ce qui bouge vite. Marcher accroupi suffit | Roseau creux |
| **Fielleux**, nuée de gaz qui imite votre silhouette | 12 | 2/s | Suit à distance. Une flamme le fait exploser, un geyser le disperse | Fiole de gaz |

Régimes de la Bavombre : `glowstone` → lanterne qui vous suit ; glace → traînée solide sur l'acide pendant 10 s ; obsidienne → carapace, bouclier mobile ; charbon → éternue des braises sur les ennemis. Cinq minutes par repas. À mains nues, elle donne un mucus toutes les 3 minutes.

Précisions de jeu : le Crapeyser brûle devant lui et propulse derrière ou dessus ; une tape le déclenche. L'Échassier ne voit rien dans son dos et dresse le cou 0,65 s avant de frapper. Le Fielleux garde six blocs de distance et n'enveloppe que celui qui s'arrête quatre secondes.

## Grand site : L'Alambic Noyé
Tirage 50 %, place trouvée dans 70 % des cas : 9 sites mesurés dans 26 régions de marais. Méthode et définitions dans [les règles de structures](../commun/structures.md).

**L'idée :** une cathédrale-distillerie suspendue à l'envers au-dessus d'un lac d'acide. On la descend, et le lac monte.

**Silhouette :** cinq fioles de verre géantes pendues à des chaînes, reliées par des serpentins de cuivre, qui luisent comme de l'ambre dans la brume.

```
  ═══╤═══════╤═══════╤═══   voûte de travertin
     │chaîne │       │
   ╔═╧═╗  ┌──┴──┐  ╔═╧═╗    1. Clocher des vapeurs (entrée)
   ║ ◌ ╟~~┤ nef ├~~╢ ◌ ║    2. Nef des serpentins
   ╚═╤═╝  └──┬──┘  ╚═╤═╝    3. Herbier corrosif, dortoir des distillateurs
     ╰~~~╮   │   ╭~~~╯
        ╭┴───┴───┴╮
        │  ◉ ◉ ◉  │         4. La Grande Fiole (boss)
        ╰────┬────╯
  ≈≈≈≈≈≈≈≈≈≈≈▼≈≈≈≈≈≈≈≈≈≈≈   lac d'acide
```

- **Approche :** le lac est une cuvette de travertin posée sur le sol, aux flancs en gradins. Au bord, un piton de trois corniches, un geyser sur chacune, mène au Clocher ; une chaîne permet aussi d'y grimper. Près du site, la brume s'écarte (vue 130 nœuds).
- **Parcours :** Clocher, Nef, Herbier, Dortoir, Grande Fiole. Trois vannes (rouge, jaune, verte) : chacune fait fondre le sirop figé d'un serpentin, qui devient un toboggan. Trois variantes par salle.
- **Retournement :** la troisième vanne éclaircit le verre fumé de la Grande Fiole. On voit enfin la chose qui dormait au fond.
- **Réveil :** tremper deux fois les lèvres dans la coupe de dégustation. Rien d'autre ne la réveille.
- **Sortie :** une écoutille s'ouvre toujours de l'intérieur, sur un quai et une passerelle.
- **Secret :** derrière une chute d'acide, une cuve d'eau claire et un jardin intact.
- **Après la victoire :** le lac devient turquoise et sans danger, les fioles s'allument en blanc.

## Boss : Dame Vitriol, celle qui goûte
Une immense limace nacrée portant sur le dos un alambic de verre. La couleur du liquide annonce son attaque.
1. **100 à 60 % :** vert, elle crache des flaques ; jaune, elle souffle un gaz ; rouge, elle charge.
2. **60 à 25 % :** l'acide monte de 4 nœuds. On se bat sur les tuyaux, en tournant les vannes pour le faire redescendre.
3. **25 à 0 % :** l'alambic se brise, elle se divise en trois. Les trois doivent tomber en moins de 15 s, sinon elles fusionnent avec 10 % de PV en plus.

**À apprendre :** lui offrir un bloc comme à une Bavombre. Elle l'avale, et son attaque suivante change : lumière, aveuglée 4 s ; glace, ses flaques gèlent ; obsidienne, sa charge l'assomme 5 s contre la paroi ; charbon, son souffle lui explose au nez.

**Mesuré avec un vrai client :** attaques annoncées 1 à 1,4 s à l'avance. En restant immobile, le crachat coûte une douzaine de PV, le souffle et la charge 6 chacun.

## Merveille : L'Orgue des Geysers
**L'idée :** un orgue de cathédrale dont chaque tuyau est planté sur un geyser. Le marais en joue tout seul, très mal, depuis des siècles.

```
      ║ ║   ║
    ║ ║ ║ ║ ║ ║
  ║ ║ ║ ║ ║ ║ ║ ║     tuyaux de cuivre et de soufre, 8 à 40 nœuds
  ╨─╨─╨─╨─╨─╨─╨─╨
    ▁▂▃ clavier ▃▂▁   touches à sauter, une par geyser
  ≈≈≈≈ vasques ≈≈≈≈
```

- **Au loin :** de grandes notes graves dans le brouillard, sans ordre. On les prend pour une créature.
- **Le jeu :** chaque dalle du clavier déclenche son geyser. On joue donc avec les pieds, à plusieurs si on veut des accords.
- **Surprise :** la partition est gravée dans la mosaïque des Bains de l'Oubli. La jouer fait souffler tous les tuyaux ensemble, et la brume du marais **se lève pendant cinq minutes** pour tous les joueurs proches.
- **Butin :** un petit orgue de table, qui joue vraiment.

## Petites structures

| Structure | L'idée |
|---|---|
| Bains de l'Oubli | Thermes à quatre bassins de couleur, une vanne chacun. Deux couleurs, et elles seules, dissolvent le calcaire du fond : mosaïque et niche. L'indice est sur le linteau |
| Roulotte sur échasses | Cabane d'un herboriste au-dessus de l'acide, avec carnet et graines |
| Gueule de travertin | Tête de pierre bouche ouverte. Le vent joue cinq notes dans huit stalactites ; les rejouer fait céder la dalle du gosier |

## Butin propre au biome
- **Fabrication clé :** Bottes cirées au mucus. Protègent de l'acide 60 s, la réserve se refait au sec. L'ichor viendra avec les Entrailles.
- **Trophée :** Fiole de Vitriol. Lance une flaque qui propulse, ou qui englue si l'on est accroupi. Recharge 8 s.
