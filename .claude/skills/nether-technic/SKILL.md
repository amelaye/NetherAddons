---
name: nether-technic
description: Concevoir ou coder la passerelle entre NetherAddons et Technic, ainsi que la radiation des Abysses irradiés. À utiliser dès qu'on parle d'uranium, radiolite, réacteur, EU, machine, générateur, déchets, fût, vitrification, décontamination, dose, compteur Geiger, combinaison antiradiation ou pistolet laser.
---

# Passerelle Technic et radiation

Lire `.claude/specs/commun/passerelle-technic.md` et la partie « dose » de `.claude/specs/biomes/6-abysses-irradies.md`. Pas de code tant que le go n'est pas donné dans `.claude/specs/README.md`.

## Deux systèmes à ne pas mélanger
- **La radiation de Technic** blesse autour des blocs du groupe `radioactive`. Elle passe par un ABM : chaque seconde, pour chaque bloc, avec un calcul de blindage. Acceptable pour quelques blocs, ruineux pour un biome. Aucun bloc de terrain, de boue ou de flore n'entre donc dans ce groupe.
- **Notre dose** se calcule par joueur, une fois par seconde : biome de sa position, liquide, puis quelques sources proches. Le coût dépend du nombre de joueurs, pas de blocs.

## Se brancher sans casser
- Tout vit dans `src/technic/`, chargé seulement si Technic est présent. Le biome doit rester jouable sans.
- Ajouter des recettes par les fonctions `technic.register_*_recipe`. Ne pas redéfinir ses machines, objets ou recettes.
- Vérifier que chaque objet cité existe dans la version installée avant de l'utiliser.
- Nos blindages déclarent `radiation_resistance`, que Technic lit déjà.

## Équilibre
- Pour chaque nouvelle recette, chercher le cycle : si la sortie peut revenir à l'entrée avec un gain d'EU ou d'uranium, c'est un bug.
- Repères : générateur HV à combustible 1 200 EU, réacteur 100 000 EU pendant 7 jours pour 6 combustibles.
- Les déchets ne doivent jamais permettre de nuire à la base d'un autre joueur.

## Pistolet laser
Il blesse et ne mine pas ; les lasers de Technic minent et ne blessent pas. Garder cette séparation. Il respecte le PvP et ne traverse pas les murs.
