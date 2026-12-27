# Passerelle Technic

**Principe :** Technic s'occupe de l'électricité et de l'enrichissement, NetherAddons apporte le minerai, la radiolite, **et tout ce que Technic n'a pas : les déchets, la décontamination et une arme**. On n'écrase aucune machine ni recette de Technic. Sans Technic, le biome reste entièrement jouable.

## Ce que Technic fait déjà (vérifié dans ses sources)

| Existant | Conséquence pour nous |
|---|---|
| Uranium en surface, entre -80 et -300, dans la pierre | Les Abysses deviennent un second gisement, plus riche et plus dangereux |
| Enrichissement en centrifugeuse jusqu'à 3,5 %, puis 5 lingots → 1 `technic:uranium_fuel` | On livre `technic:uranium_lump`, la suite de la chaîne est la sienne |
| Réacteur : 6 combustibles, 100 000 EU, 7 jours | Notre générateur doit rester loin derrière |
| Le réacteur ne produit aucun déchet | Place libre pour notre filière |
| Dégâts de radiation autour des blocs du groupe `radioactive` | Système séparé du nôtre. Aucun de nos blocs de terrain n'entre dans ce groupe : Technic calcule chaque seconde pour chaque bloc, un biome entier mettrait le serveur à genoux |
| Résistance lue dans `radiation_resistance` d'un bloc | Nos blindages fonctionnent aussi contre ses réacteurs |
| Protection lue dans le groupe d'armure `radiation`, que `3d_armor` crée quand Technic est là | Notre dose lit le même groupe : la combinaison `hazmat_suit` du serveur protège des deux |
| Lasers Mk1 à Mk3 : ils minent, sans blesser | Le pistolet laser fait l'inverse, pas de concurrence |

## La filière

```
 Abysses ─ uranium ──► broyeur, centrifugeuses, réacteur (Technic)
    │                        └─ uranium appauvri ──► briques blindées
    ├── radiolite ──► générateur à radiolite ──► EU
    │                        └─ fût de déchets ──► vitrificateur ──► verre stable
    └── cristal instable ──► cellules, purificateur, pistolet laser
```

### Production

| Machine | Réseau | Rôle | Valeurs de départ |
|---|---|---|---|
| Générateur à radiolite | MV | Énergie intermédiaire | 800 EU, 1 cristal toutes les 200 s |
| Broyeur (Technic) | – | 1 radiolite → 2 poudres | Recette ajoutée |
| Compresseur (Technic) | – | 4 poudres → 1 cellule de radiolite | Recette ajoutée |

Repères dans Technic : le générateur HV à combustible donne 1 200 EU, le réacteur 100 000.

### Déchets
- Le générateur remplit **1 fût pour 8 cristaux**. Plein et sans fût vide, il s'arrête : pas de gestion, pas d'énergie.
- Un fût posé fait monter la dose à 4 nœuds. Hors des Abysses, **cette dose ne dépasse jamais 49**, donc sans dégât : un fût ne peut pas servir à nuire à un voisin.
- Après 3 jours réels sans blindage, il fuit : son rayon passe à 8 nœuds. Aucun bloc n'est modifié. Entouré de plomb ou de briques blindées, il ne rayonne plus.

### Traitement

| Machine | Réseau | Recette ou effet | Coût de départ |
|---|---|---|---|
| Vitrificateur | MV | 1 fût + 4 sables → 4 verres stables, lumineux et inertes, et le fût vide | 600 EU pendant 40 s |
| Presse à blindage (compresseur Technic) | – | 4 `technic:uranium0_ingot` → 2 briques blindées | Recette ajoutée |

Le verre stable est aussi un beau bloc décoratif, décliné en trois teintes : bien traiter ses déchets se voit dans la base.

### Décontamination

| Machine | Réseau | Effet |
|---|---|---|
| Douche | LV, 200 EU en marche | -10 de dose par seconde |
| Purificateur de zone | HV, 2 000 EU et 1 cristal instable par jour | Assainit un rayon de 12 nœuds : la dose n'y monte plus. Pour s'installer dans les Abysses |

Le purificateur respecte les zones protégées et ne remplace pas les blocs : la zone est saine tant qu'il tourne.

## Le pistolet laser

| Caractéristique | Valeur de départ |
|---|---|
| Dégâts | 9 par tir, portée 30 nœuds, touche instantanément |
| Cadence | Un tir toutes les 0,8 s |
| Surchauffe | 6 tirs d'affilée, puis 3 s de repos |
| Avec Technic | 200 000 EU, 2 000 par tir, soit 100 tirs ; se recharge dans une batterie |
| Sans Technic | Cellule de radiolite : 20 tirs |

- Soutenu, il inflige environ 7 PV/s, contre 11 à l'épée en diamant : on gagne la distance, pas la puissance.
- Il ne casse aucun bloc, ne traverse pas les murs et respecte le réglage PvP.
- Trois modules à fabriquer, un seul à la fois : **Prisme** (trois rayons courts), **Focale** (tir chargé), **Fluo** (la cible luit 10 s, visible à travers le brouillard).

## Branchement technique
- Dossier `src/technic/`, chargé seulement si `core.get_modpath("technic")` répond.
- Points d'entrée : `technic.register_machine`, `register_power_tool`, `register_grinder_recipe`, `register_compressor_recipe`, `register_separating_recipe`, `set_RE_wear`, `refill_RE_charge`.
- Vérifier au démarrage que chaque objet Technic cité existe ; sinon, sauter la recette et l'écrire dans les logs.

## À vérifier sur le serveur
- Le niveau de protection réel de `hazmat_suit` : ses sources n'ont pas été auditées.
- `rangedweapons` est installé : aligner la puissance du pistolet laser sur ses armes.
- L'économie de l'uranium : combien de réacteurs tournent, à quel rythme ?

## En option, désactivé par défaut
`netheraddons_reactor_waste` : faire produire aussi des fûts au réacteur de Technic. C'est cohérent, mais il faudrait envelopper sa machine et cela changerait les règles des bases existantes.
