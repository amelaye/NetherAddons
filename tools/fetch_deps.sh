#!/bin/sh
# Prépare .deps/ : COPIES du moteur 5.15.1, de minetest_game et des mods du serveur utiles aux essais.
# Sources, lues seulement : ../chester/.deps et ../Awards/.audit_src. Ce qui est déjà présent est conservé.
set -eu
cd "$(dirname "$0")/.."
CHESTER=${CHESTER_DIR:-../chester}/.deps
AUDIT=${AUDIT_DIR:-../Awards/.audit_src}
mkdir -p .deps/games .deps/mods
get() { # <source> <destination>
	[ -e "$2" ] && { echo "présent  $2"; return; }
	[ -d "$1" ] || { echo "ABSENT   $1"; return; }
	if command -v ditto >/dev/null 2>&1; then ditto "$1" "$2"; else cp -R "$1" "$2"; fi
	echo "copié    $2"
}
get "$CHESTER/luanti" .deps/luanti
get "$CHESTER/games/minetest" .deps/games/minetest
for m in nether mobs xnether livingnether 3d_armor technic pipeworks basic_materials xcompat fakelib; do get "$AUDIT/$m" ".deps/mods/$m"; done
echo "moteur   $(./tools/luanti_bin.sh)"
