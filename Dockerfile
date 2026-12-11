FROM node:24-trixie-slim

ARG ORCA_VERSION=latest
ARG CODEX_VERSION=latest
ARG CLAUDE_VERSION=latest
ARG PI_VERSION=latest

RUN set -eu; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        bubblewrap ca-certificates curl dbus-x11 fonts-liberation git jq \
        openssh-client procps ripgrep tini xauth xvfb; \
    release_url=https://api.github.com/repos/stablyai/orca/releases; \
    case "$ORCA_VERSION" in \
        latest) release_url="$release_url/latest" ;; \
        *) release_url="$release_url/tags/v${ORCA_VERSION#v}" ;; \
    esac; \
    curl -fsSL --retry 4 "$release_url" -o /tmp/orca-release.json; \
    version="$(jq -er '.tag_name | ltrimstr("v")' /tmp/orca-release.json)"; \
    package="orca-ide_${version}_$(dpkg --print-architecture).deb"; \
    url="$(jq -er --arg name "$package" '.assets[] | select(.name == $name) | .browser_download_url' /tmp/orca-release.json)"; \
    digest="$(jq -er --arg name "$package" '.assets[] | select(.name == $name) | .digest | select(test("^sha256:[0-9a-f]{64}$")) | ltrimstr("sha256:")' /tmp/orca-release.json)"; \
    curl -fsSL --retry 4 "$url" -o /tmp/orca-ide.deb; \
    printf '%s  %s\n' "$digest" /tmp/orca-ide.deb | sha256sum --check; \
    chmod 0644 /tmp/orca-ide.deb; \
    apt-get install -y --no-install-recommends /tmp/orca-ide.deb; \
    rm -rf /var/lib/apt/lists/* /tmp/orca-ide.deb /tmp/orca-release.json

RUN npm install -g --no-audit --no-fund --allow-scripts=@anthropic-ai/claude-code \
        "@openai/codex@$CODEX_VERSION" "@anthropic-ai/claude-code@$CLAUDE_VERSION" \
    && npm install -g --no-audit --no-fund --ignore-scripts \
        "@earendil-works/pi-coding-agent@$PI_VERSION" \
    && npm cache clean --force

COPY scripts/start-orca.sh /usr/local/bin/start-orca

ENV HOME=/home/node \
    PATH=/usr/local/bin:/usr/bin:/bin:/home/node/.local/bin \
    DISABLE_AUTOUPDATER=1

USER 1000:1000
WORKDIR /home/node
EXPOSE 6768
ENTRYPOINT ["/usr/bin/tini", "--", "/bin/sh", "/usr/local/bin/start-orca"]
