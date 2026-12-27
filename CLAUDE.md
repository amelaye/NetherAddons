# NetherAddons

Mod Luanti pour le serveur *Amelaye in Minerland* (AIM), pacifique et semi-roleplay : six biomes, leurs structures, leurs créatures et leurs boss dans le Nether du mod `nether`, avec une passerelle vers Technic. Production : Luanti 5.15.1.

## Règle numéro un
**Aucun code du mod (Lua, `mod.conf`, schématiques, textures) avant le go explicite de l'utilisatrice ou de l'utilisateur.** Tant que `.claude/specs/README.md` indique « Go : non donné » (ligne « Go pour programmer »), on ne touche qu'aux specs, skills et agents.

## Où lire quoi
- `.claude/specs/README.md` : sommaire, statut, décisions à prendre
- `.claude/specs/biomes/N-*.md` : tout ce qui est propre à un biome. Pour un chantier, ce fichier et le `commun/` concerné suffisent.
- `.claude/specs/commun/serveur-aim.md` : versions, mods installés et usages du serveur. À lire avant de supposer quoi que ce soit.
- `.claude/specs/commun/` : règles partagées, architecture, plan
- Si le code et la spec divergent, corriger l'un des deux et le dire.

| Besoin | Skill |
|---|---|
| Terrain, ambiance, ressource | `nether-biome` |
| Site, salle, énigme, coffre | `nether-structure` |
| Créature, boss | `nether-creature` |
| Énergie, uranium, déchets, laser | `nether-technic` |
| Test, lenteur, bug | `nether-verif` |

## Agents
- `batisseur-structures` : un agent par grand site, en parallèle, chacun dans son dossier `src/structures/<site>/`.
- `relecteur-mapgen` : relecture seule, après tout changement de génération et avant de clore un lot.

Le socle commun (`src/regions.lua`, `src/mapgen.lua`, moteur de boss) se fait dans la session principale, avant tout travail parallèle.

## Sécurité
- Ne jamais modifier un mod tiers, `../Awards`, `../chester`, un monde ou une sauvegarde. Les deux dépôts voisins se lisent, rien de plus.
- Aucune action sur le serveur de production sans autorisation écrite. L'administratrice installe elle-même.
- Pas de commande destructive hors des dossiers générés par ce projet.

## Invariants
- Mod et préfixe : `netheraddons`. Identifiants en anglais, textes traduits via `core.get_translator`, français fourni.
- Dépendances dures : `default`, `stairs`, `nether`, `mobs`. Optionnelles : `technic`, `climate_api`, `3d_armor`.
- Ne jamais écrire une altitude du Nether en dur : lire `nether.DEPTH_CEILING` et `nether.DEPTH_FLOOR`.
- Le manteau (océan de lave), les géodes et les portails du mod `nether` restent intacts.
- Une même graine donne toujours le même monde, quel que soit l'ordre d'exploration.
- Aucun boss n'attaque sans avoir été réveillé volontairement.
- `core.*`, LuaJIT, tabulations, 120 colonnes, une seule globale `netheraddons`.
- Aucun bloc de terrain dans le groupe `radioactive` de Technic.
- On s'inspire des principes d'autres mods, jamais de leurs plans, noms, textures ou modèles. Les images de `.claude/specs/references/` ne sont pas livrées avec le mod.
