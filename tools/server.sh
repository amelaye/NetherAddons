#!/bin/sh
# Serveur d'essai local (127.0.0.1:30011). Tout vit dans .run/ ; aucun autre monde n'est touché.
#   tools/server.sh start | stop | restart | status | logs [-f] | reset
#   NA_SURVIE=1 tools/server.sh restart : avec dégâts et sans mode créatif, pour juger créatures et dangers
# Se connecter : Luanti > Rejoindre, adresse 127.0.0.1, port 30011, nom « dev » (admin).
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
RUN="$ROOT/.run"; USERDIR="$RUN/user"; WORLD="$USERDIR/worlds/essai"; LOG="$RUN/server.log"; PIDF="$RUN/server.pid"
PORT=${NA_PORT:-30011}
. "$ROOT/tools/world.sh"
running() { [ -f "$PIDF" ] && kill -0 "$(cat "$PIDF")" 2>/dev/null; }
start() {
	running && { echo "déjà démarré (pid $(cat "$PIDF"))"; return 0; }
	BIN=$("$ROOT/tools/luanti_bin.sh") || exit 1
	[ -d "$ROOT/.deps/games/minetest" ] || { echo "dépendances absentes : make deps"; exit 1; }
	make_world "$USERDIR" "$WORLD" "$ROOT"/.deps/mods/*
	cat > "$RUN/luanti.conf" <<EOF
# Généré par tools/server.sh : ESSAIS seulement, ne pas copier en production
port = $PORT
bind_address = 127.0.0.1
server_announce = false
server_name = Nether Addons (essai)
name = dev
mg_name = v7
fixed_map_seed = ${NA_SEED:-20261227}
nether_depth_ymin = -10000
creative_mode = $([ "${NA_SURVIE:-0}" = 1 ] && echo false || echo true)
enable_damage = $([ "${NA_SURVIE:-0}" = 1 ] && echo true || echo false)
default_privs = interact, shout, fly, fast, noclip, give, teleport, settime
EOF
	: > "$LOG"
	LUANTI_USER_PATH="$USERDIR" MINETEST_USER_PATH="$USERDIR" nohup "$BIN" --server --world "$WORLD" \
		--config "$RUN/luanti.conf" --logfile "$LOG" > "$RUN/server.out" 2>&1 &
	echo $! > "$PIDF"
	i=0
	until grep -aq "listening on" "$LOG"; do
		running || { echo "arrêt au démarrage :"; grep -a "ERROR" "$LOG" | tail -20; rm -f "$PIDF"; exit 1; }
		i=$((i + 1)); [ $i -gt 120 ] && { echo "pas prêt après 60 s (voir $LOG)"; exit 1; }
		sleep 0.5
	done
	echo "serveur prêt : 127.0.0.1:$PORT, nom « dev »"
	grep -a "\[netheraddons\]" "$LOG" | sed 's/^/  /'
}
stop() {
	running || { echo "serveur non démarré"; rm -f "$PIDF"; return 0; }
	kill -TERM "$(cat "$PIDF")"
	i=0; while running && [ $i -lt 60 ]; do i=$((i + 1)); sleep 0.25; done
	running && echo "toujours en marche (pid $(cat "$PIDF"))" || { rm -f "$PIDF"; echo "serveur arrêté"; }
}
case "${1:-}" in
	start) start ;;
	stop) stop ;;
	restart) stop; start ;;
	status) running && echo "en marche (pid $(cat "$PIDF"), port $PORT)" || echo "arrêté" ;;
	logs) if [ "${2:-}" = "-f" ]; then tail -f "$LOG"; else tail -n 50 "$LOG"; fi ;;
	reset) stop; if [ -d "$WORLD" ]; then rm -r "$WORLD" && echo "monde d'essai effacé"; fi ;;
	*) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
