-- Les biomes : identifiants, noms, poids par défaut. Aucune logique ici.
local S = core.get_translator("netheraddons")

local M = {}

-- Ordre stable : il participe au tirage des régions. Ajouter à la fin, ne jamais réordonner.
M.order = { "classic", "sulfur", "titans", "obsidian", "mechanical", "entrails", "abyss" }

M.title = {
	classic = S("Nether classique"),
	sulfur = S("Marais sulfuriques"),
	titans = S("Cimetière des Titans"),
	obsidian = S("Désert d'obsidienne"),
	mechanical = S("Terres mécaniques"),
	entrails = S("Entrailles du Nether"),
	abyss = S("Abysses irradiés"),
}

-- Poids par étage, du plus haut au plus profond (specs : commun/monde-et-generation.md)
M.default_weights = {
	{ classic = 40, sulfur = 35, titans = 25 },
	{ classic = 25, titans = 20, obsidian = 25, mechanical = 15, abyss = 15 },
	{ classic = 20, obsidian = 10, mechanical = 20, entrails = 25, abyss = 25 },
}

return M
