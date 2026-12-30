#!/bin/sh
# Un vrai serveur et un vrai client sans fenêtre (video_driver = null), dans tests/_tmp/itest/joueur_<partie>.
# Usage : joueur.sh <marais|creatures|lieux> <port>. Lancé trois fois, en parallèle, par run.sh.
# Le résultat est lu dans server.log ; ce script ne fait que les démarrer et les arrêter.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/tools/world.sh"
BIN=$("$ROOT/tools/luanti_bin.sh") || exit 1
PART=${1:-marais}; D="$ROOT/tests/_tmp/itest/joueur_$PART${NA_WORK:-}"; W="$D/user/worlds/itest"; PORT=${2:-30994}
[ -d "$D" ] && rm -r "$D"
make_world "$D/user" "$W" "$ROOT/tests/integration/netheraddons_joueur" "$ROOT/.deps/mods/nether" "$ROOT/.deps/mods/mobs"
mkdir -p "$D/client"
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
LUANTI_USER_PATH="$D/user" MINETEST_USER_PATH="$D/user" "$BIN" --server --world "$W" --config "$D/luanti.conf" \
	--logfile "$D/server.log" > "$D/server.out" 2>&1 &
server=$!
i=0; until grep -aq "listening on" "$D/server.log" 2>/dev/null || [ $i -gt 80 ]; do i=$((i + 1)); sleep 0.25; done
LUANTI_USER_PATH="$D/client" MINETEST_USER_PATH="$D/client" "$BIN" --go --address 127.0.0.1 --port "$PORT" --name essai \
	--password x --config "$D/client.conf" --logfile "$D/client.log" > "$D/client.out" 2>&1 &
client=$!
i=0; while kill -0 $server 2>/dev/null && [ $i -lt 640 ]; do i=$((i + 1)); sleep 0.25; done
kill -0 $server 2>/dev/null && { echo "  délai dépassé, arrêt"; kill -TERM $server; sleep 5; kill -9 $server 2>/dev/null; }
kill -TERM $client 2>/dev/null
wait 2>/dev/null
exit 0
