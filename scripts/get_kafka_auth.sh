#!/usr/bin/env bash
# Refresh FrontEgg access token for kafka-connect auth.
#
# Usage:
#   source get_kafka_auth.sh        # exports KAFKA_AUTH_TOKEN
#   ./get_kafka_auth.sh             # prints the token
#
# First run: log in at https://toolbox.dev.ext.withreach.com/tax/injector
# then in DevTools > Network, find the POST to .../oauth/authorize/silent
# and copy the two cookie values from the Set-Cookie response headers:
#   fe_refresh_...  (refresh token, expires in ~7 days)
#   fe_device_...   (device token, expires in ~10 years)
#
set -euo pipefail

COOKIE_JAR="$HOME/.frontegg_cookies"
SILENT_AUTH_URL="https://app-98699okbe50l.us.frontegg.com/frontegg/oauth/authorize/silent"
ORIGIN="https://toolbox.dev.ext.withreach.com"
DOMAIN=app-98699okbe50l.us.frontegg.com

# ---------------------------------------------------------------------------
# Auto-extract fe_device / fe_refresh cookies from the local browser store.
# Tries Firefox (plaintext SQLite) then Chrome/Chromium (AES-encrypted SQLite).
# Returns 0 and writes $COOKIE_JAR on success; returns 1 if not found.
# ---------------------------------------------------------------------------
_try_browser_cookies() {
  local domain_pat="%${DOMAIN}%"

  # --- Firefox ---------------------------------------------------------------
  local ff_db
  ff_db=$(find ~/.mozilla/firefox -name "cookies.sqlite" 2>/dev/null | head -1)
  if [[ -n "$ff_db" ]]; then
    # Copy to a temp file so we can read it even while Firefox is running
    local tmp_db; tmp_db=$(mktemp --suffix=.sqlite)
    cp "$ff_db" "$tmp_db"
    local result
    result=$(python3 - "$tmp_db" "$domain_pat" <<'PYEOF'
import sys, sqlite3
db, pat = sys.argv[1], sys.argv[2]
con = sqlite3.connect(db)
cur = con.execute(
    "SELECT name, value FROM moz_cookies "
    "WHERE host LIKE ? AND (name LIKE 'fe_device_%' OR name LIKE 'fe_refresh_%')",
    (pat,)
)
for name, value in cur:
    print(f"{name}={value}")
con.close()
PYEOF
    )
    rm -f "$tmp_db"
    if [[ -n "$result" ]]; then
      _write_jar_from_pairs "$result" && return 0
    fi
  fi

  # --- Chrome / Chromium -----------------------------------------------------
  local chrome_db
  chrome_db=$(find ~/.config/google-chrome ~/.config/chromium -name "Cookies" 2>/dev/null | head -1)
  if [[ -n "$chrome_db" ]]; then
    local tmp_db; tmp_db=$(mktemp --suffix=.sqlite)
    cp "$chrome_db" "$tmp_db"
    local result
    result=$(python3 - "$tmp_db" "$domain_pat" <<'PYEOF'
import sys, sqlite3, hashlib
try:
    from Crypto.Cipher import AES
except ImportError:
    from Cryptodome.Cipher import AES

def decrypt(enc):
    # Linux Chrome default: PBKDF2("peanuts", "saltysalt", 1, 16), IV=16 spaces
    if isinstance(enc, str):
        enc = enc.encode('utf-8')
    if enc[:3] in (b'v10', b'v11'):
        key = hashlib.pbkdf2_hmac('sha1', b'peanuts', b'saltysalt', 1, dklen=16)
        cipher = AES.new(key, AES.MODE_CBC, IV=b' ' * 16)
        dec = cipher.decrypt(enc[3:])
        pad = dec[-1]
        return dec[:-pad].decode('utf-8', errors='replace')
    return enc.decode('utf-8', errors='replace')

db, pat = sys.argv[1], sys.argv[2]
con = sqlite3.connect(db)
cur = con.execute(
    "SELECT name, encrypted_value FROM cookies "
    "WHERE host_key LIKE ? AND (name LIKE 'fe_device_%' OR name LIKE 'fe_refresh_%')",
    (pat,)
)
for name, enc_val in cur:
    print(f"{name}={decrypt(enc_val)}")
con.close()
PYEOF
    )
    rm -f "$tmp_db"
    if [[ -n "$result" ]]; then
      _write_jar_from_pairs "$result" && return 0
    fi
  fi

  return 1
}

# Write $COOKIE_JAR from newline-separated "name=value" pairs.
_write_jar_from_pairs() {
  local pairs="$1"
  local device_key="" device_val="" refresh_key="" refresh_val=""
  while IFS='=' read -r name value; do
    case "$name" in
      fe_device_*)  device_key="$name";  device_val="$value"  ;;
      fe_refresh_*) refresh_key="$name"; refresh_val="$value" ;;
    esac
  done <<< "$pairs"
  [[ -z "$device_key" || -z "$refresh_key" ]] && return 1
  cat > "$COOKIE_JAR" <<EOF
# Netscape HTTP Cookie File
.${DOMAIN}	TRUE	/	TRUE	0	${refresh_key}	${refresh_val}
.${DOMAIN}	TRUE	/	TRUE	0	${device_key}	${device_val}
EOF
  chmod 600 "$COOKIE_JAR"
  echo "Cookies loaded from browser and saved to $COOKIE_JAR"
  return 0
}

# Parse a Set-Cookie header line (with or without "Set-Cookie: " prefix)
# into NAME and VALUE globals.
_parse_set_cookie_line() {
  local line="$1"
  # Strip optional "Set-Cookie: " prefix (case-insensitive)
  line="${line#[Ss]et-[Cc]ookie: }"
  # Grab only the first name=value pair (before the first ";")
  local pair="${line%%;*}"
  PARSED_NAME="${pair%%=*}"
  PARSED_VALUE="${pair#*=}"
}

setup_cookies() {
  echo "No cookies found. Set up from browser DevTools."
  echo ""
  echo "1. Log in at https://toolbox.dev.ext.withreach.com/tax/injector"
  echo "2. In DevTools > Network, find the POST to .../oauth/authorize/silent"
  echo "3. In the Response Headers, locate the two Set-Cookie lines:"
  echo "     fe_device_...=<uuid>; Domain=..."
  echo "     fe_refresh_...=<uuid>; Domain=..."
  echo "   Copy each full line (including the key=value and everything after)."
  echo ""

  local device_key="" device_val="" refresh_key="" refresh_val=""

  echo "Paste both Set-Cookie lines below (one per line), then press Enter on a blank line:"
  while IFS= read -r line; do
    [[ -z "$line" ]] && break
    _parse_set_cookie_line "$line"
    case "$PARSED_NAME" in
      fe_device_*)  device_key="$PARSED_NAME";  device_val="$PARSED_VALUE"  ;;
      fe_refresh_*) refresh_key="$PARSED_NAME"; refresh_val="$PARSED_VALUE" ;;
      *) echo "Warning: unrecognised cookie '$PARSED_NAME', skipping." >&2 ;;
    esac
  done

  if [[ -z "$device_key" || -z "$refresh_key" ]]; then
    echo "Error: could not find both fe_device and fe_refresh cookies in the input." >&2
    exit 1
  fi

  # Write Netscape cookie jar format
  cat > "$COOKIE_JAR" <<EOF
# Netscape HTTP Cookie File
.${DOMAIN}	TRUE	/	TRUE	0	${refresh_key}	${refresh_val}
.${DOMAIN}	TRUE	/	TRUE	0	${device_key}	${device_val}
EOF
  chmod 600 "$COOKIE_JAR"
  echo "Cookies saved to $COOKIE_JAR"
}

if [ ! -f "$COOKIE_JAR" ]; then
  echo "No cookie jar found — trying to extract from local browser..."
  if ! _try_browser_cookies; then
    echo "Could not find cookies in browser store. Falling back to manual entry."
    setup_cookies
  fi
fi

# Silent auth — sends cookies, gets new access token + updated cookies
RESPONSE=$(curl -s -X POST "$SILENT_AUTH_URL" \
  -b "$COOKIE_JAR" \
  -c "$COOKIE_JAR" \
  -H 'Content-Type: application/json' \
  -H 'Origin: https://toolbox.dev.ext.withreach.com' \
  -H 'Referer: https://toolbox.dev.ext.withreach.com/')

ACCESS_TOKEN=$(echo "$RESPONSE" | jq -r '.accessToken // .access_token // empty')

if [ -z "$ACCESS_TOKEN" ]; then
  echo "Token refresh failed. Response:" >&2
  echo "$RESPONSE" | jq . 2>/dev/null || echo "$RESPONSE" >&2
  echo "" >&2
  echo "Delete $COOKIE_JAR and re-run to set up cookies again." >&2
  exit 1
fi

# If sourced, export; if executed, print
if [[ "${BASH_SOURCE[0]}" != "${0}" ]]; then
  export KAFKA_AUTH_TOKEN="$ACCESS_TOKEN"
  echo "Exported KAFKA_AUTH_TOKEN"
else
  echo "$ACCESS_TOKEN"
fi
