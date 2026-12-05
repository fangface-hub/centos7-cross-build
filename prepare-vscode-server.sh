#!/usr/bin/env bash
# オンライン環境で実行し、offline-assets/ に VS Code Server と VSIX を保存する。
# 使い方: ./prepare-vscode-server.sh [COMMIT_ID] [拡張ID...]
set -euo pipefail
cd "$(dirname "$0")"

commit="${1:-$(code --version | sed -n 2p)}"
[ $# -gt 0 ] && shift
exts=("$@")
[ ${#exts[@]} -eq 0 ] && exts=(ms-vscode.cpptools ms-vscode.makefile-tools)

mkdir -p offline-assets/vsix
curl -fL --retry 3 -o offline-assets/vscode-server-linux-x64.tar.gz \
  "https://update.code.visualstudio.com/commit:${commit}/server-linux-x64/stable"

for e in "${exts[@]}"; do
  pub="${e%%.*}"; name="${e#*.}"
  curl -fL --retry 3 -o "offline-assets/vsix/${e}.vsix" \
    "https://marketplace.visualstudio.com/_apis/public/gallery/publishers/${pub}/vsextensions/${name}/latest/vspackage"
done
echo "VSCODE_COMMIT=${commit}"
