# Textures, modèles et sons

## Direction artistique
- **Style Minecraft par défaut.** 16 × 16 pixels par bloc, quatre à six teintes proches, des paquets de quelques pixels. Pas de contour, pas de relief éclairé, pas de dégradé, pas de détail fin.
- Taches réparties uniformément : une grosse zone claire ou sombre dessine un quadrillage quand le bloc se répète.
- Liquides : teintes très proches, animation lente.
- La même règle vaut pour les objets, les créatures et les structures à venir.
- Le terrain est fabriqué par `tools/make_textures.py` (`make textures`).
- Quatre teintes par biome plus une couleur de lumière, données dans la fiche de chaque biome.
- **Deux verts à ne pas confondre :** le marais est or et ambre, les Abysses sont noires et vert fluorescent.
- Halo lumineux (`bloom` de `set_lighting`) dans les Abysses, si le client le permet. Tout doit rester beau sans lui.

## Volume estimé

| Type | Nombre | Remarque |
|---|---|---|
| Textures de blocs | 110 à 145 | Dalles et escaliers réutilisent les pleins |
| Textures d'objets | ~60 | |
| Modèles de créatures | 26 | Les 24 du bestiaire, le voyageur du Castel-Cœur et la silhouette du Roi Parti |
| Modèles de boss | 7 | Six boss et le Chevalier Sternum |
| Grandes pièces animées | 12 | Cœur, planètes, cloche, aiguille, lanterne, manège et montures, mobile, locomotive, lueurs |
| Sons | ~85 | |
| Plans de salles | 130 à 160 | Six grands sites, dix merveilles et 18 petites structures |

**C'est le plus gros poste du projet, devant le code.** Il faut choisir qui produit les modèles (voir [README](../README.md)).

## Règles
- Modèles en `.b3d` ou `.gltf`, animations au minimum : repos, marche, attaque, mort. Pour un boss, une animation d'annonce par attaque forte.
- **Décision :** première version avec des modèles simples en blocs articulés, remplacés ensuite sans changer le code.
- Petits lieux : plans écrits en Lua (`src/structures/`), vérifiés avec `make apercu`. Pour les salles des grands sites, un export `.mts` depuis un monde créatif reste possible.
- Chaque fichier a sa source et sa licence dans `LICENSES.md`. Licences libres uniquement. Rien de Mojang, YUNG's ou When Dungeons Arise.
- Créatures : `tools/make_models.py` fabrique modèles, animations et peaux ; `tools/make_sounds.py` (`make sons`) synthétise les sons.
- Sons mono pour ce qui a une position, `.ogg`, sans pics agressifs.
- Les images de `.claude/specs/references/` servent d'intention : ne pas les recopier ni les livrer avec le mod, leur licence est inconnue.
