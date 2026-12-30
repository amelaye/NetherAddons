#!/bin/sh
# Un vrai serveur et un vrai client sans fenêtre (video_driver = null), dans tests/_tmp/itest/joueur_<partie>.
# Usage : joueur.sh <partie> <port>. Parties : voir run.sh. « quatre » connecte quatre clients, coupe le serveur en plein
# combat, puis le relance sur le même monde (partie « reprise »).
# Le résultat est lu dans server.log ; ce script ne fait que les démarrer et les arrêter.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/tools/world.sh"
BIN=$("$ROOT/tools/luanti_bin.sh") || exit 1
PART=${1:-marais}; D="$ROOT/tests/_tmp/itest/joueur_$PART${NA_WORK:-}"; W="$D/user/worlds/itest"; PORT=${2:-30994}
[ -d "$D" ] && rm -r "$D"
make_world "$D/user" "$W" "$ROOT/tests/integration/netheraddons_joueur" "$ROOT/.deps/mods/nether" "$ROOT/.deps/mods/mobs"
cat > "$D/luanti.conf" <<EOF
port = $PORT
bind_address = 127.0.0.1
server_announce = false
mg_name = v7
fixed_map_seed = 9876543210987654321
nether_depth_ymin = -10000
enable_damage = true
mobs_spawn = false
time_speed = 0
na_joueur = $PART
EOF
cat > "$D/client.conf" <<EOF
video_driver = null
enable_sound = false
enable_post_processing = false
enable_dynamic_shadows = false
antialiasing = none
screen_w = 320
screen_h = 200
viewing_range = 40
fps_max = 30
fps_max_unfocused = 30
EOF
serve() { # <partie> <journal> <nombre de clients>
	sed "s/^na_joueur = .*/na_joueur = $1/" "$D/luanti.conf" > "$D/$1.conf"
	LUANTI_USER_PATH="$D/user" MINETEST_USER_PATH="$D/user" "$BIN" --server --world "$W" --config "$D/$1.conf" \
		--logfile "$D/$2" > "$D/server.out" 2>&1 &
	server=$!
	i=0; until grep -aq "listening on" "$D/$2" 2>/dev/null || [ $i -gt 80 ]; do i=$((i + 1)); sleep 0.25; done
	clients=; k=0
	while [ $k -lt "$3" ]; do
		k=$((k + 1)); mkdir -p "$D/client$k"
		LUANTI_USER_PATH="$D/client$k" MINETEST_USER_PATH="$D/client$k" "$BIN" --go --address 127.0.0.1 --port "$PORT" \
			--name "essai$k" --password x --config "$D/client.conf" --logfile "$D/client$k.log" > "$D/client.out" 2>&1 &
		clients="$clients $!"
	done
	i=0; while kill -0 $server 2>/dev/null && [ $i -lt 640 ]; do i=$((i + 1)); sleep 0.25; done
	kill -0 $server 2>/dev/null && { echo "  délai dépassé, arrêt"; kill -TERM $server; sleep 5; kill -9 $server 2>/dev/null; }
	kill -TERM $clients 2>/dev/null
	wait 2>/dev/null
}
if [ "$PART" = quatre ]; then
	serve quatre quatre.log 4
	serve reprise reprise.log 1
	cat "$D/quatre.log" "$D/reprise.log" > "$D/server.log"
else
	serve "$PART" server.log 1
fi
exit 0
