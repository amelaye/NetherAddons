#!/bin/sh
# Test d'intégration : le mod dans un VRAI serveur Luanti, monde jetable, sans puis avec Technic.
# Tout se passe dans tests/_tmp/itest/. Code de sortie : 0 si tout est bon.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/tools/world.sh"
BIN=$("$ROOT/tools/luanti_bin.sh") || exit 1
[ -d "$ROOT/.deps/games/minetest" ] || { echo "dépendances absentes : make deps"; exit 1; }
WORK="$ROOT/tests/_tmp/itest"; M="$ROOT/.deps/mods"
[ -d "$WORK" ] && rm -r "$WORK"
echo "moteur : $("$BIN" --version 2>/dev/null | head -1)"
fails=0

scenario() { # <nom> <technic true|false> <port> <mods...>
	name=$1; tech=$2; port=$3; shift 3
	dir="$WORK/$name"; world="$dir/user/worlds/itest"; log="$dir/server.log"
	make_world "$dir/user" "$world" "$ROOT/tests/integration/netheraddons_itest" "$@"
	cat > "$dir/luanti.conf" <<EOF
port = $port
bind_address = 127.0.0.1
server_announce = false
mg_name = v7
fixed_map_seed = 9876543210987654321
nether_depth_ymin = -10000
na_itest_technic = $tech
EOF
	LUANTI_USER_PATH="$dir/user" MINETEST_USER_PATH="$dir/user" "$BIN" --server --world "$world" \
		--config "$dir/luanti.conf" --logfile "$log" > "$dir/server.out" 2>&1 &
	pid=$!
	i=0; while kill -0 $pid 2>/dev/null && [ $i -lt 240 ]; do i=$((i + 1)); sleep 0.5; done
	kill -0 $pid 2>/dev/null && { echo "  délai dépassé, arrêt"; kill -TERM $pid; }
	wait $pid 2>/dev/null
}

report() { # <nom>
	log="$WORK/$1/server.log"; bad=0
	echo "== $1"
	grep -a "\[itest\]" "$log" | sed 's/^.*\[itest\] /  /'
	grep -aq "\[itest\] FIN : 0 échec" "$log" || bad=1
	if grep -a "ERROR\[" "$log" | grep -v "\[itest\]" | head -10 | sed 's/^/  journal : /' | grep .; then bad=1; fi
	if grep -a "WARNING.*netheraddons" "$log" | sed 's/^/  journal : /' | grep .; then bad=1; fi
	set -- $(grep -a "\[itest\] CARTE" "$log" | sed 's/^.*CARTE //')
	pure=$(luajit "$ROOT/tests/integration/carte_pure.lua" "$ROOT" "${1:-0}" | shasum | cut -d' ' -f1)
	if [ "$pure" = "${2:-absent}" ]; then echo "  OK carte identique dans le moteur et avec luajit"
	else echo "  ÉCHEC carte différente : moteur ${2:-absent}, luajit $pure"; bad=1; fi
	fails=$((fails + bad))
}

scenario sans_technic false 30991 "$M/nether" "$M/mobs" &
scenario avec_technic true 30992 "$M"/* &
wait
report sans_technic
report avec_technic
[ $fails -eq 0 ] && echo "INTÉGRATION : OK" || echo "INTÉGRATION : ÉCHEC (journaux dans $WORK)"
exit $fails
