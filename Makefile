# Nether Addons — commandes de développement
.PHONY: apercu textures textures-check help check lint test itest deps carte server-start server-stop server-restart server-logs

help:            ## liste des commandes
	@grep -E '^[a-z-]+:.*##' Makefile | sed 's/:.*## /	/'
check: lint textures-check test ## sans moteur : analyse et tests simulés
lint:            ## luacheck
	@luacheck --no-color -q init.lua src tests/*.lua tests/integration tools
textures:        ## redessine textures/ et une planche dans .run/
	@mkdir -p .run && python3 -I tools/make_textures.py --sheet
textures-check:  ## textures à jour
	@python3 -I tools/make_textures.py --check
test:            ## tests simulés ; un seul fichier : luajit tests/run.lua regions
	@luajit tests/run.lua
itest:           ## vrai serveur Luanti, monde jetable, sans puis avec Technic
	@./tests/integration/run.sh
deps:            ## copie moteur, jeu et mods dans .deps/
	@./tools/fetch_deps.sh
apercu:          ## dessine une vraie caverne de chaque biome dans .run/apercu/
	@./tools/apercu.sh $(SEED)
carte:           ## dessine la carte des biomes : make carte SEED=1234
	@luajit tools/carte.lua "$(or $(SEED),20261227)" .run
server-start:    ## serveur d'essai sur 127.0.0.1:30011 (nom « dev »)
	@./tools/server.sh start
server-stop:     ## arrête le serveur d'essai
	@./tools/server.sh stop
server-restart:  ## recharge le code du mod
	@./tools/server.sh restart
server-logs:     ## dernières lignes du journal
	@./tools/server.sh logs
