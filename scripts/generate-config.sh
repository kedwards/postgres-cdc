#!/usr/bin/env bash
# Usage:
#   generate-config.sh                              # generate all
#   generate-config.sh source-postgres-hybrid       # generate one (basename without .tpl)
#   generate-config.sh sink-http sink-kafka-notif   # generate several (prefix match)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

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

# ── 3. Discover all *.tpl files under connectors/ ──────────────
mapfile -t ALL_TPLS < <(find "$PROJECT_DIR/debezium" -name "*.tpl" | sort)

_generate() {
  local tpl="$1"
  local out="${tpl%.tpl}"
  echo "→ Generating ${out#"$PROJECT_DIR"/} …"
  envsubst < "$tpl" > "$out"
}

_names() {
  for tpl in "${ALL_TPLS[@]}"; do
    basename "${tpl%.tpl}"
  done
}
 pd
if [[ $# -eq 0 ]]; then
  for tpl in "${ALL_TPLS[@]}"; do
    _generate "$tpl"
  done
else
  for arg in "$@"; do
    matched=()
    for tpl in "${ALL_TPLS[@]}"; do
      name="$(basename "${tpl%.tpl}")"
      [[ "$name" == "$arg"* ]] && matched+=("$tpl")
    done
    if [[ ${#matched[@]} -eq 0 ]]; then
      echo "✗ No template matching '$arg'. Available:" >&2
      _names | sed 's/^/    /' >&2
      exit 1
    fi
    for tpl in "${matched[@]}"; do
      _generate "$tpl"
    done
  done
fi

echo "✓ Done."
