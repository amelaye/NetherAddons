#!/bin/sh
# Affiche le moteur à utiliser : $LUANTI_BIN, sinon .deps/luanti (5.15.1, version de production), sinon l'application.
cd "$(dirname "$0")/.." || exit 1
for c in "${LUANTI_BIN:-}" "$(pwd)/.deps/luanti/luanti.app/Contents/MacOS/luanti" /Applications/luanti.app/Contents/MacOS/luanti; do
	[ -n "$c" ] && [ -x "$c" ] && { echo "$c"; exit 0; }
done
echo "Aucun moteur Luanti : lancer make deps" >&2; exit 1
