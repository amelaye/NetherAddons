---
name: nether-verif
description: Vérifier et tester le mod NetherAddons (luacheck, tests luajit, serveur jetable, déterminisme, coutures de chunks, portails, performances). À utiliser après toute modification du mod, avant d'annoncer qu'un lot est terminé, ou quand quelque chose est cassé, lent ou bizarre dans le Nether.
---

# Vérifier NetherAddons

La liste de référence est dans `.claude/specs/commun/plan-et-recette.md`. Les budgets sont dans `.claude/specs/commun/architecture.md`.

## Sécurité
Travailler sur un monde jetable ou une copie. Ne jamais lancer de test, `/deleteblocks` ou régénération sur le monde du serveur sans accord explicite : les constructions seraient perdues.

## Du plus rapide au plus lent
1. `make lint`. Ne jamais donner `tests/` entier à luacheck : les mondes jetables contiennent un lien vers le projet, il tourne sans fin.
2. Tests `luajit` des fonctions pures : régions, tirages, placement.
3. Démarrage d'un serveur sur un monde neuf avec les réglages de profondeur du serveur, puis lecture des logs. Zéro erreur, zéro avertissement venant du mod.
4. Génération d'une zone par étage, avec mesure du temps par chunk, avec et sans le mod.
5. Contrôle en jeu : allure, lumière, coutures, portails, combat.

## Moteur et sources de référence
- Production : Luanti 5.15.1. Un comportement vu seulement dans `/Applications/luanti.app` (plus récent) n'est pas une preuve.
- Le dépôt voisin `../chester` a déjà ce moteur dans `.deps/`, un serveur headless et un harnais de tests : s'en inspirer, sans rien y écrire.
- Sources des mods du serveur : `../Awards/.audit_src/`, en lecture seule. S'y référer avant de supposer une API.
- Deux niveaux jamais confondus : test simulé (logique) et test dans un vrai serveur. Seul le second permet d'écrire « testé dans le moteur ».

## Pannes fréquentes

| Symptôme | Cause probable |
|---|---|
| Biome absent | Zone déjà générée, ou passe exécutée avant celle de `nether` |
| Tranche de structure manquante | Hasard dépendant du chunk, ou plan avec `prob` |
| Blocs minés qui reviennent | Écriture hors de `minp..maxp` |
| Minerais classiques en double | `generate_ores` rappelé |
| Lampes sans lumière | `calc_lighting` oublié après `set_data` |
| Portail introuvable ou mal posé | Terrain sans `is_ground_content = true`, ou relief non pris en compte |
| Boss disparu | Zone déchargée ou `mob_active_limit` atteint ; l'autel doit revenir en veille |

## Rendre compte
Dire ce qui a été lancé, le résultat, et ce qui n'a pas pu être vérifié. L'allure d'une structure se juge en jeu ou sur capture, pas à la lecture du code.
