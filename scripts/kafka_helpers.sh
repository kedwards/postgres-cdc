#!/usr/bin/env bash
# Source this file to get helper functions for kafka-connect.
#   source kafka_helpers.sh
#
# Override the target endpoint before sourcing:
#   KAFKA_CONNECT_URL=https://api.dev.ext.withreach.com/connectors source kafka_helpers.sh
#
# Defaults to local Kafka Connect. Auth is added automatically for remote endpoints.

# Default to local; always normalise to include /connectors
_kc_default_url="http://localhost:8083/connectors"
KAFKA_CONNECT_URL="${KAFKA_CONNECT_URL:-$_kc_default_url}"

# Append /connectors if pointing at a bare local host:port with no path
[[ "$KAFKA_CONNECT_URL" =~ ^https?://[^/]+(:[0-9]+)?$ ]] && KAFKA_CONNECT_URL="${KAFKA_CONNECT_URL}/connectors"

KAFKA_AUTH_SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/get_kafka_auth.sh"

_kc_token() {
  "$KAFKA_AUTH_SCRIPT"
}

# Returns 0 (true) when the target is not localhost/loopback
_kc_is_remote() {
  [[ "$KAFKA_CONNECT_URL" != *localhost* && "$KAFKA_CONNECT_URL" != *127.0.0.1* ]]
}

_kc_curl() {
  if _kc_is_remote; then
    curl -s "$@" -H "Authorization: Bearer $(_kc_token)"
  else
    curl -s "$@"
  fi
}

# List all connectors
kc-list() {
  _kc_curl "$KAFKA_CONNECT_URL" | jq .
}

# Show connector status
#   kc-status <connector-name>
kc-status() {
  local name="${1:?Usage: kc-status <connector-name>}"
  _kc_curl "$KAFKA_CONNECT_URL/$name/status" | jq .
}

# Get connector config
#   kc-config <connector-name>
kc-config() {
  local name="${1:?Usage: kc-config <connector-name>}"
  _kc_curl "$KAFKA_CONNECT_URL/$name/config" | jq .
}

# Delete a connector
#   kc-delete <connector-name>
kc-delete() {
  local name="${1:?Usage: kc-delete <connector-name>}"
  _kc_curl -X DELETE "$KAFKA_CONNECT_URL/$name" | jq .
}

# Pause a connector
#   kc-pause <connector-name>
kc-pause() {
  local name="${1:?Usage: kc-pause <connector-name>}"
  _kc_curl -X PUT "$KAFKA_CONNECT_URL/$name/pause"
  echo "Paused $name"
}

# Resume a connector
#   kc-resume <connector-name>
kc-resume() {
  local name="${1:?Usage: kc-resume <connector-name>}"
  _kc_curl -X PUT "$KAFKA_CONNECT_URL/$name/resume"
  echo "Resumed $name"
}

# Restart a connector
#   kc-restart <connector-name>
kc-restart() {
  local name="${1:?Usage: kc-restart <connector-name>}"
  _kc_curl -X POST "$KAFKA_CONNECT_URL/$name/restart" | jq .
}

# Create/register a connector from a JSON file
#   kc-create <path-to-json>
#   kc-create connectors/notifier.json
kc-create() {
  local file="${1:?Usage: kc-create <path-to-json>}"
  if [ ! -f "$file" ]; then
    echo "File not found: $file" >&2
    return 1
  fi
  _kc_curl -X POST "$KAFKA_CONNECT_URL" \
    -H "Content-Type: application/json" \
    -d @"$file" | jq .
}

# Update a connector config from a JSON file
#   kc-update <connector-name> <path-to-json>
kc-update() {
  local name="${1:?Usage: kc-update <connector-name> <path-to-json>}"
  local file="${2:?Usage: kc-update <connector-name> <path-to-json>}"
  if [ ! -f "$file" ]; then
    echo "File not found: $file" >&2
    return 1
  fi
  _kc_curl -X PUT "$KAFKA_CONNECT_URL/$name/config" \
    -H "Content-Type: application/json" \
    -d "$(jq '.config' "$file")" | jq .
}

echo "Kafka Connect helpers loaded. Commands: kc-list, kc-status, kc-config, kc-delete, kc-pause, kc-resume, kc-restart, kc-create, kc-update"
