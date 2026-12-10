#!/usr/bin/env bash
# ArtexLab: ARTEX in der VM bauen und starten (läuft als Benutzer lab in der VM, solange die Setup-Karte Internet hat).
set -euo pipefail
REPO=${ARTEX_REPO:-https://github.com/Neogenes1s/ARTEX.git}
DIR=$HOME/ARTEX
[ -d "$DIR/.git" ] || git clone --depth 1 "$REPO" "$DIR"
cd "$DIR"
if [ ! -f .env ]; then
  cp .env.example .env
  set_env() { sed -i "s|^$1=.*|$1=$2|" .env; }
  set_env POSTGRES_PASSWORD "$(openssl rand -hex 24)"
  set_env ARTEX_RUNNER_TOKEN "$(openssl rand -hex 32)"
  set_env ARTEX_BIND_ADDR 10.66.0.10
  # Lokales Modell auf dem Windows-Host (LM Studio, OpenAI-kompatibel), nur dieser Port ist offen
  set_env ARTEX_LLM_PROVIDER openai
  set_env ARTEX_LLM_MODEL qwen/qwen3.8-27b
  set_env ARTEX_LLM_BASE_URL http://10.66.0.1:1234/v1
  set_env ARTEX_LLM_PRIVATE_ENDPOINTS 10.66.0.1:1234
  set_env OPENAI_API_KEY lm-studio
  chmod 600 .env
fi
docker compose build artex artex-runner
docker compose --profile build-only build artex-worker artex-egress-proxy
docker compose up -d
docker compose ps
