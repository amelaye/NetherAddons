# Nether Addons — commandes de développement
.PHONY: apercu sons textures textures-check help check lint test itest deps carte server-start server-stop server-restart server-logs

help:            ## liste des commandes
	@grep -E '^[a-z-]+:.*##' Makefile | sed 's/:.*## /	/'
check: lint textures-check test ## sans moteur : analyse et tests simulés
lint:            ## luacheck
	@luacheck --no-color -q init.lua src tests/*.lua tests/integration tools
textures:        ## refait textures/, models/ et une planche dans .run/
	@mkdir -p .run && python3 -I tools/make_textures.py --sheet
	@python3 -I tools/make_models.py
textures-check:  ## textures et modèles à jour
	@python3 -I tools/make_textures.py --check
	@python3 -I tools/make_models.py --check
sons:            ## refabrique sounds/ (installe numpy et soundfile dans .run/venv)
	@[ -x .run/venv/bin/python ] || { python3 -m venv .run/venv && .run/venv/bin/pip -q install numpy soundfile; }
	@.run/venv/bin/python -I tools/make_sounds.py
test:            ## tests simulés ; un seul fichier : luajit tests/run.lua regions
	@ls tests/test_*.lua | sed 's/.*test_//;s/\.lua//' | xargs -P 4 -n 1 luajit tests/run.lua
itest:           ## vrais serveurs Luanti, mondes jetables ; et un vrai joueur, sans fenêtre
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
