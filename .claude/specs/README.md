# NetherAddons : spécifications

**Go pour programmer : donné le 27 décembre 2026 pour les lots 0 à 2** (socle, régions, marais complet), **puis le 30 décembre 2026 pour les lots 3** (l'Alambic Noyé, moteur de boss, Dame Vitriol) **, 4** (les Titans : biome, Nef des Côtes, L'Inachevé) **et 5** (le Désert d'obsidienne : biome, Palais Renversé, Le Souffleur) **et 6** (les Terres mécaniques : biome, Horloge Zéro, Contremaître Zéro), avec une pause après chacun. Les lots suivants attendent un nouveau go.

Avancement : [plan et recette](commun/plan-et-recette.md).

Six biomes pour le Nether d'*Amelaye in Minerland* (AIM), chacun avec un grand site et son boss, une merveille sans combat, trois petites structures et quatre créatures. Le Nether classique reste en place et reçoit quatre lieux rares.

## Les biomes
Un fichier par biome, avec tout ce qui lui est propre : terrain, créatures, site, boss, butin, couleurs.

| # | Biome | Étage | Grand site | Boss | Merveille |
|---|---|---|---|---|---|
| 0 | [Nether classique](biomes/0-nether-classique.md) | Tous | – | – | Temple des Chats, Terminus, Cour du Roi Parti, Arbre Renversé |
| 1 | [Marais sulfuriques](biomes/1-marais-sulfuriques.md) | I | L'Alambic Noyé | Dame Vitriol | L'Orgue des Geysers |
| 2 | [Cimetière des Titans](biomes/2-cimetiere-des-titans.md) | I, II | La Nef des Côtes | L'Inachevé | Le Berceau |
| 3 | [Désert d'obsidienne](biomes/3-desert-obsidienne.md) | II, III | Le Palais Renversé | Le Souffleur | Le Sablier |
| 4 | [Terres mécaniques](biomes/4-terres-mecaniques.md) | II, III | L'Horloge Zéro | Contremaître Zéro | Le Manège Rouillé |
| 5 | [Entrailles du Nether](biomes/5-entrailles.md) | III | Le Castel-Cœur | Le Cœur-Roi | La Goutte |
| 6 | [Abysses irradiés](biomes/6-abysses-irradies.md) | II, III | Le Crâne du Réacteur | Criticalis | La Serre Blanche |

## Les règles communes
- [Le serveur AIM](commun/serveur-aim.md)
- [Monde et génération](commun/monde-et-generation.md)
- [Structures](commun/structures.md)
- [Créatures et boss](commun/creatures.md)
- [Butin et progression](commun/butin-et-progression.md)
- [Passerelle Technic](commun/passerelle-technic.md)
- [Architecture](commun/architecture.md)
- [Textures, modèles et sons](commun/assets.md)
- [Plan et recette](commun/plan-et-recette.md)

Une valeur n'est écrite qu'à un endroit autant que possible. En cas de désaccord, la fiche du biome fait foi pour ce qui lui est propre, le commun pour le reste.

## Décidé
- Le Nether va de -5000 à -10000.
- Le Nether déjà exploré est conservé : tout apparaît dans les zones neuves.
- Modèles 3D simples d'abord, remplacés ensuite.
- Le Roi Parti hante encore le serveur : une présence, jamais un ennemi.

## Peut se décider en cours de route

| # | Question | En attendant |
|---|---|---|
| 1 | Texte de la lettre « à la Princesse » | Scellée |
| 2 | Renaissance des boss | 7 jours |
| 3 | Le réacteur de Technic produit-il aussi des déchets ? | Non |
