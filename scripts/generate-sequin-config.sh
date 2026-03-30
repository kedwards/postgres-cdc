#!/usr/bin/env bash
# Generates sequin/config.yml from sequin/config.yml.tpl
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

TPL="$PROJECT_DIR/sequin/config.yml.tpl"
OUT="$PROJECT_DIR/sequin/config.yml"

# ── 1. Generate .env from .env.sample ──────────────────────────
ENV_SAMPLE="$PROJECT_DIR/.env.sample"
ENV_FILE="$PROJECT_DIR/.env"

if command -v op &>/dev/null; then
  echo "→ Generating .env via 1Password CLI …"
  op inject -i "$ENV_SAMPLE" -o "$ENV_FILE"
else
  if [[ ! -f "$ENV_FILE" ]]; then
    echo "⚠  1Password CLI (op) not found. Copying .env.sample → .env (edit manually)."
    cp "$ENV_SAMPLE" "$ENV_FILE"
  else
    echo "→ .env already exists; skipping (no op CLI available)."
  fi
fi

# ── 2. Source .env ─────────────────────────────────────────────
set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a

# ── 3. Generate sequin/config.yml ─────────────────────────────
echo "→ Generating sequin/config.yml …"
envsubst < "$TPL" > "$OUT"
echo "✓ Done."
