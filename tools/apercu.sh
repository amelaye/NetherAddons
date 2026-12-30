#!/bin/sh
# Dessine de vrais lieux du Nether dans .run/apercu/ (monde jetable). Usage : tools/apercu.sh [graine]
# NA_ONLY=sulfur,terraces : seulement ces vues ; NA_LISSAGE=2 : bords lissés, quatre fois plus long.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/world.sh"
BIN=$("$ROOT/tools/luanti_bin.sh")
OUT="$ROOT/.run/apercu"; WORK="$ROOT/tests/_tmp/apercu${NA_WORK:-}"; W="$WORK/user/worlds/apercu"
[ -d "$WORK" ] && rm -r "$WORK"
mkdir -p "$OUT"
make_world "$WORK/user" "$W" "$ROOT/tools/netheraddons_apercu" "$ROOT/.deps/mods/nether" "$ROOT/.deps/mods/mobs"
cat > "$WORK/luanti.conf" <<EOF
port = ${NA_PORT:-30993}
bind_address = 127.0.0.1
server_announce = false
mg_name = v7
fixed_map_seed = ${1:-20261227}
nether_depth_ymin = -10000
na_apercu_only = ${NA_ONLY:-}
EOF
G="$ROOT/.deps/games/minetest/mods"
python3 -I "$ROOT/tools/images.py" raw "$WORK/textures.raw" "$G/default/textures" "$G/vessels/textures" "$G/beds/textures" \
	"$G/wool/textures" "$ROOT/.deps/mods/nether/textures" "$ROOT/textures" &
LUANTI_USER_PATH="$WORK/user" MINETEST_USER_PATH="$WORK/user" "$BIN" --server --world "$W" \
	--config "$WORK/luanti.conf" --logfile "$WORK/server.log" > "$WORK/server.out" 2>&1 || true
grep -a "\[apercu\]\|ERROR\[" "$WORK/server.log" | sed 's/^.*\[apercu\] /  /' || true
wait
for f in "$W"/apercu_*; do echo "${f##*/apercu_}"; done | xargs -P 4 -I{} sh -c \
	'luajit "$1/tools/apercu.lua" "$2/apercu_{}" "$3/textures.raw" "$1/models" "$3/{}.ppm" \
	&& python3 -I "$1/tools/images.py" png "$3/{}.ppm" "$4/{}.png"' sh "$ROOT" "$W" "$WORK" "$OUT"
[ -n "${NA_ONLY:-}" ] && [ -z "${NA_PLANCHE:-}" ] && exit 0
cd "$WORK"; set --
ALL="sulfur sulfur2 terraces creatures creatures2 boss baths baths2 caravan caravan2 maw maw2 alembic alembic2 alembiccombat alembicspire alembicnave alembicherbs alembicdorm alembicgarden titans titans2 titans3 titans4 titans5 orchestra orchestra2 chalet chalet2 knucklebones knucklebones2 nave nave2 navehead navelantern navecombat navecrypt palace palaceunder palacecourt palacewave palace2 palacebanquet palacebelow palacefurnace black_lighthouse black_lighthouse2 glass_caravan glass_caravan2 fulgurite_garden fulgurite_garden2 dune pillars pillars2 arch bolt souffleur desert obsidian cogwheel cogtrain spring boiler crane pipe scrapheap clockzero clockzero2 clockzerodial clockzeroback clockzerosky clockzerofoundry clockzeroarchives clockzeroclocks clockzerooffice clockzeroquay clockzeroring clockzeronoon railless railless2 greenhouse greenhouse2 hospital hospital2 carousel carousellit carousel2 carouselride zero ateliers mechanical entrails abyss abyss2"
for b in $([ -n "${NA_ONLY:-}" ] && echo "$NA_ONLY" | tr , " " || echo "$ALL"); do
	[ -f "$b.ppm" ] && set -- "$@" "$b.ppm"
done
P="$OUT/planche${NA_PLANCHE:-}.png"
python3 -I "$ROOT/tools/planche.py" "$P" "$@"
echo "$P"
