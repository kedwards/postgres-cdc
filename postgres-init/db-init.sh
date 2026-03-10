#!/bin/bash
set -e

echo "Checking database state..."

if psql -h postgres -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tAc \
   "SELECT 1 FROM information_schema.schemata WHERE schema_name = 'notifier'" | grep -q 1; then
  echo "Schema 'notifier' exists — running CDC-only init..."
  psql -h postgres -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /init-cdc.sql
else
  echo "Blank database detected — running full init..."
  psql -h postgres -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /init.sql
fi

echo "Database initialisation complete."
