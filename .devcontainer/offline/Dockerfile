# オフライン用: ビルド済みツールチェーンイメージに VS Code Server と拡張機能を同梱する
ARG BASE_IMAGE=centos7-cross-toolchain:local
FROM ${BASE_IMAGE}

ARG VSCODE_COMMIT
COPY offline-assets/vscode-server-linux-x64.tar.gz /tmp/vscode-server.tar.gz
COPY offline-assets/vsix/ /tmp/vsix/

RUN set -eux; \
    test -n "${VSCODE_COMMIT}"; \
    d="/root/.vscode-server/bin/${VSCODE_COMMIT}"; \
    mkdir -p "$d"; \
    tar xzf /tmp/vscode-server.tar.gz -C "$d" --strip-components=1; \
    touch "$d/0"; \
    mkdir -p /root/.vscode-server/extensions; \
    for v in /tmp/vsix/*.vsix; do \
      [ -e "$v" ] || continue; \
      n="$(basename "$v" .vsix)"; \
      mkdir -p "/root/.vscode-server/extensions/$n"; \
      unzip -q "$v" 'extension/*' -d "/tmp/x-$n"; \
      cp -a "/tmp/x-$n/extension/." "/root/.vscode-server/extensions/$n/"; \
      rm -rf "/tmp/x-$n"; \
    done; \
    rm -rf /tmp/vscode-server.tar.gz /tmp/vsix

WORKDIR /work
