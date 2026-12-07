#!/usr/bin/env bash
# Exporta a versao web e publica no ramo gh-pages (GitHub Pages).
# Uso (Git Bash, na pasta do projeto): bash tools/publicar_web.sh "mensagem"
set -euo pipefail
GD="${GODOT:-/f/DHIONE/0001 - CLAUDE/_stack/apps/Godot/Godot_v4.7.2-stable_win64_console.exe}"
MSG="${1:-Atualiza versao web}"
rm -rf build/web && mkdir -p build/web
"$GD" --headless --path . --export-release "Web" build/web/index.html >/dev/null 2>&1 || true
test -f build/web/index.pck || { echo "Exportacao falhou"; exit 1; }
touch build/web/.nojekyll
IDX="$(pwd)/.git/pages-index"
rm -f "$IDX"
GIT_INDEX_FILE="$IDX" git --work-tree=build/web add -A -f .
TREE=$(GIT_INDEX_FILE="$IDX" git write-tree)
rm -f "$IDX"
PARENT=$(git rev-parse -q --verify gh-pages || true)
if [ -n "$PARENT" ]; then
  COMMIT=$(echo "$MSG" | git commit-tree "$TREE" -p "$PARENT")
else
  COMMIT=$(echo "$MSG" | git commit-tree "$TREE")
fi
git update-ref refs/heads/gh-pages "$COMMIT"
git push -q origin gh-pages
echo "Publicado: https://firstking1995.github.io/wildhaven/"
