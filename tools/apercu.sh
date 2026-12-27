#!/bin/sh
# Dessine une vraie caverne de chaque biome dans .run/apercu/ (monde jetable). Usage : tools/apercu.sh [graine]
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/world.sh"
BIN=$("$ROOT/tools/luanti_bin.sh")
OUT="$ROOT/.run/apercu"; WORK="$ROOT/tests/_tmp/apercu"; W="$WORK/user/worlds/apercu"
[ -d "$WORK" ] && rm -r "$WORK"
mkdir -p "$OUT"
make_world "$WORK/user" "$W" "$ROOT/tools/netheraddons_apercu" "$ROOT/.deps/mods/nether" "$ROOT/.deps/mods/mobs"
cat > "$WORK/luanti.conf" <<EOF
port = 30993
bind_address = 127.0.0.1
server_announce = false
mg_name = v7
fixed_map_seed = ${1:-20261227}
nether_depth_ymin = -10000
na_apercu_only = ${NA_ONLY:-}
EOF
LUANTI_USER_PATH="$WORK/user" MINETEST_USER_PATH="$WORK/user" "$BIN" --server --world "$W" \
	--config "$WORK/luanti.conf" --logfile "$WORK/server.log" > "$WORK/server.out" 2>&1 || true
grep -a "\[apercu\]\|ERROR\[" "$WORK/server.log" | sed 's/^.*\[apercu\] /  /'
python3 -I "$ROOT/tools/images.py" raw "$ROOT/textures" "$WORK/textures.raw"
[ -n "${NA_ONLY:-}" ] && exit 0 # mesure de temps seulement
for f in "$W"/apercu_*; do
	b=${f##*/apercu_}
	(luajit "$ROOT/tools/apercu.lua" "$f" "$WORK/textures.raw" "$WORK/$b.ppm" \
		&& python3 -I "$ROOT/tools/images.py" png "$WORK/$b.ppm" "$OUT/$b.png") &
done
wait
cd "$WORK" && python3 -I "$ROOT/tools/planche.py" "$OUT/planche.png" sulfur.ppm titans.ppm obsidian.ppm mechanical.ppm \
	entrails.ppm abyss.ppm abyss2.ppm
echo "$OUT/planche.png"
