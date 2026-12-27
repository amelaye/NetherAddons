# Fonctions communes à tools/server.sh et tests/integration/run.sh (à charger avec « . »)
# make_world <dossier utilisateur> <monde> <mods...> : monde minetest_game, mods par liens symboliques
make_world() {
	userdir=$1; world=$2; shift 2
	mkdir -p "$userdir/games" "$world/worldmods"
	[ -e "$userdir/games/minetest" ] || ln -s "$ROOT/.deps/games/minetest" "$userdir/games/minetest"
	for link in "$world"/worldmods/*; do [ -L "$link" ] && rm "$link"; done
	ln -s "$ROOT" "$world/worldmods/netheraddons"
	for m in "$@"; do ln -s "$m" "$world/worldmods/$(basename "$m")"; done
	[ -f "$world/world.mt" ] || cat > "$world/world.mt" <<EOF
gameid = minetest
backend = sqlite3
player_backend = sqlite3
auth_backend = sqlite3
mod_storage_backend = sqlite3
EOF
}
