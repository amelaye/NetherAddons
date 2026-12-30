#!/bin/sh
# Test d'intégration : le mod dans de VRAIS serveurs Luanti, mondes jetables de même graine.
#   sans_technic : nether et mobs seuls, zones explorées dans un sens
#   avec_technic : tous les mods de .deps/, zones explorées dans l'autre sens. Les terrains doivent être identiques.
#   joueur_* : un vrai client connecté sans fenêtre, par parties (joueur.sh) ; « quatre » en connecte quatre. NA_SANS_JOUEUR=1 pour s'en passer.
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
PARTS="marais creatures lieux"; BOSS="alambic combat victoire quatre titans tombes nef colosse apaise desert palais verrier horloge zero dimanche mecanique ateliers manege"; [ "${NA_SANS_JOUEUR:-0}" = 1 ] && PARTS= && BOSS=

scenario() { # <nom> <technic true|false> <port> <ordre 1|-1> <mods...>
	name=$1; tech=$2; port=$3; order=$4; shift 4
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
na_itest_order = $order
EOF
	LUANTI_USER_PATH="$dir/user" MINETEST_USER_PATH="$dir/user" "$BIN" --server --world "$world" \
		--config "$dir/luanti.conf" --logfile "$log" > "$dir/server.out" 2>&1 &
	pid=$!
	i=0; while kill -0 $pid 2>/dev/null && [ $i -lt 480 ]; do i=$((i + 1)); sleep 0.5; done
	kill -0 $pid 2>/dev/null && { echo "  délai dépassé, arrêt"; kill -TERM $pid; sleep 5; kill -9 $pid 2>/dev/null; }
	wait $pid 2>/dev/null
}

report() { # <nom>
	log="$WORK/$1/server.log"; bad=0
	echo "== $1"
	grep -a "\[itest\]" "$log" | sed 's/^.*\[itest\] /  /'
	grep -aq "\[itest\] FIN : 0 échec" "$log" || bad=1
	if grep -a "ERROR\[" "$log" | grep -v "\[itest\]" | head -10 | sed 's/^/  journal : /' | grep .; then bad=1; fi
	if grep -a "WARNING.*netheraddons" "$log" | sed 's/^/  journal : /' | grep .; then bad=1; fi
	case $1 in joueur_*) fails=$((fails + bad)); return ;; esac
	set -- $(grep -a "\[itest\] CARTE" "$log" | sed 's/^.*CARTE //')
	pure=$(luajit "$ROOT/tests/integration/carte_pure.lua" "$ROOT" "${1:-0}" | shasum | cut -d' ' -f1)
	if [ "$pure" = "${2:-absent}" ]; then echo "  OK carte identique dans le moteur et avec luajit"
	else echo "  ÉCHEC carte différente : moteur ${2:-absent}, luajit $pure"; bad=1; fi
	fails=$((fails + bad))
}

# En parallèle par défaut ; NA_SERIE=1 : l'un après l'autre (machine chargée, ou mesure de temps fiable)
if [ "${NA_SERIE:-0}" = 1 ]; then
	scenario sans_technic false 30991 1 "$M/nether" "$M/mobs"
	scenario avec_technic true 30992 -1 "$M"/*
	for part in $PARTS $BOSS; do sh "$ROOT/tests/integration/joueur.sh" "$part" 30994; done
else
	port=30994
	for part in $PARTS; do sh "$ROOT/tests/integration/joueur.sh" "$part" $port & port=$((port + 1)); done
	scenario sans_technic false 30991 1 "$M/nether" "$M/mobs" &
	scenario avec_technic true 30992 -1 "$M"/* &
	wait
	# le combat ensuite, deux par deux : plus de serveurs à la fois fausseraient les délais
	for pair in "alambic combat" "victoire quatre" "titans tombes" "nef colosse" "apaise desert" "palais verrier" "horloge zero" "dimanche mecanique" "ateliers manege"; do
		[ -n "$BOSS" ] || break
		for part in $pair; do sh "$ROOT/tests/integration/joueur.sh" "$part" $port & port=$((port + 1)); done
		wait
	done
fi
report sans_technic
report avec_technic
for part in $PARTS $BOSS; do report "joueur_$part"; done
echo "== mêmes terrains dans les deux sens d'exploration, avec et sans les autres mods"
luajit "$ROOT/tests/integration/compare.lua" "$WORK/sans_technic/user/worlds/itest" "$WORK/avec_technic/user/worlds/itest" \
	|| fails=$((fails + 1))
[ $fails -eq 0 ] && echo "INTÉGRATION : OK" || echo "INTÉGRATION : ÉCHEC (journaux dans $WORK)"
exit $fails
