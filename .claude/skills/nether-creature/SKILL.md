---
name: nether-creature
description: Inventer, équilibrer ou coder une créature, un mob, un marchand ou un boss du mod NetherAddons avec mobs_redo. À utiliser dès qu'on parle de monstre, bestiaire, combat, phases de boss, attaque, spawn, PV, dégâts, drops, barre de vie ou comportement d'un être vivant du Nether.
---

# Créatures et boss de NetherAddons

Lire `.claude/specs/commun/creatures.md` et la fiche du biome dans `.claude/specs/biomes/`. Pas de code tant que le go n'est pas donné dans `.claude/specs/README.md`.

## Inventer
Carte blanche a été donnée pour créer des créatures originales : éviter les zombies, squelettes et araignées génériques.
- **Une question par créature.** « Que se passe-t-il si je cours ? », « Et si je lui donne un bloc ? » Si la seule réponse est de frapper, repenser.
- **Née de son biome.** Elle ne devrait avoir aucun sens ailleurs.
- **Lisible.** Le joueur attentif devine la règle avant de mourir.
- **Pas toutes hostiles.** Au moins une créature paisible ou neutre par biome.
- Un nom français court et parlant, et une façon non violente de s'en sortir quand c'est possible.

## Repères d'équilibrage
Joueur : 20 PV. Épée en diamant : 8 dégâts / 0,7 s, soit 11,4 PV/s. Temps minimal = PV ÷ (11,4 × armure ÷ 100). Dans `mobs_redo`, une armure de 100 est normale et plus bas est plus résistant. `mob_difficulty` multiplie PV et dégâts : lire ce réglage avant d'ajuster.

## Points d'appui de mobs_redo
`mobs:register_mob`, `mobs:spawn`, `mobs:add_mob`, `mobs:register_arrow`. Crochets : `do_custom` (chaque pas), `custom_attack`, `do_punch` (renvoyer `false` annule les dégâts), `on_die`, `on_spawn`, `after_activate`. Vérifier la signature dans l'`api.txt` de la version installée.

- Faire apparaître sur les blocs propres au biome, avec `min_height` et `max_height` tirés de `nether.DEPTH_*`.
- Les pas du joueur ne sont pas audibles par `on_sound`, qui ne voit que les sons joués par le serveur. Pour une créature sensible au mouvement, lire la vitesse et la touche accroupi.
- Rendre le coûteux rare : recherche de blocs ou de joueurs au plus une fois par seconde.

- Gravité : un joueur tombe à 2 × 9,81, une créature à 10. Pour l'envoyer en l'air, `geysers.toss(joueur, blocs)`.
- `mobs_redo` tourne une créature neuve au hasard, en douceur : fixer aussi `target_yaw` et `delay`.
- Modèle et peau : une recette dans `tools/make_models.py`, puis `NA_ONLY=creatures sh tools/apercu.sh`.

## Boss
- Moteur commun prêt : `src/bosses/engine.lua`, modèle à suivre `lady_vitriol.lua`. Tester avec `tests/integration/joueur.sh combat 30994`.
- L'état du combat vit dans l'**autel**. Avec `remove_far_mobs`, un `monster` non apprivoisé n'est pas sauvegardé et peut disparaître : ce n'est pas une victoire. Seul `on_die` en est une.
- Phases décrites en table et jouées par le moteur commun, pas de code spécial par boss s'il est évitable.
- Attaque forte annoncée par un son **et** un signe visuel, au moins 0,8 s avant. Jamais de mort en un coup depuis la pleine santé.
- PV : +50 % par joueur supplémentaire, plafond à quatre.
- Pas de `mobs:boom`, qui détruit des blocs.
- Retirer HUD, sons et effets à la mort, à la sortie et à la déconnexion.

## Avant de dire que c'est fini
Tester à un et à quatre joueurs, puis en coupant la zone et en redémarrant le serveur en plein combat.
