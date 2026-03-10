# CDC PoC — WARP Context

This file preserves project context for the Warp AI agent across sessions.

## Architecture Overview

```
PostgreSQL (engine_rch)
     │  WAL (logical replication)
     ├───────────────────────────────────────┐
     │                                       │
  Sequin                              Debezium / Kafka Connect
     ├── Local Kafka sink (active)          ├── notifier-local.json (local)
     ├── Confluent Cloud sink (disabled)    ├── notifier.json (hosted RDS)
     ├── Webhook sink (disabled)            ├── notifier-jdbc.json (JDBC)
     └── Webhook+transform sink (disabled)  └── outbox.json (outbox pattern)
```

Both pipelines share: publication `notifications_publication`, slot `notifications_slot`.

## Key Design Decisions

### Database Initialisation (db-init service)
- `postgres-init/db-init.sh` auto-detects whether the database is blank or existing
- Checks for `notifier` schema existence:
  - **Found** → runs `init-cdc.sql` (CDC objects only)
  - **Not found** → runs `init.sql` (full schema creation + CDC)
- Schemas created by init.sql: `notifier`, `notifier_detail`, `ip`, `spix`
- Tables: `Notifications`, `Attempts`, `Config` (in `notifier` schema)
- Enum types: `notifier."State"` (Pending, Succeeded, Failed, Abandoned), `notifier."Method"` (Email, HttpPost, HttpGet)

### Sequin Config via Templates (sequin-init service)
- `sequin/config.yml.tpl` contains `${VAR}` placeholders for secrets
- `sequin-init` (alpine:3.21 + gettext) runs `envsubst` to generate `config.yml`
- Generated config is shared via the `sequin_config` named volume
- Sequin reads from `/config/config.yml` (volume mount, read-only)
- Template is tracked in git; generated files are gitignored
- Elixir `#{}` interpolation in the transform function is safe — `envsubst` only processes `${}`

### Credentials
- All secrets live in `.env` (gitignored), injected via docker-compose env vars
- `.env.sample` has realistic fake values as a reference
- Sequin credentials: `SEQUIN_ADMIN_USER`, `SEQUIN_ADMIN_PASSWORD`
- Confluent Cloud: `CONFLUENT_KAFKA_USERNAME`, `CONFLUENT_KAFKA_PASSWORD`, `CONFLUENT_KAFKA_TOPIC`
- Sequin internals: `REDIS_SECRET_KEY_BASE`, `REDIS_VAULT_KEY`
- Notification transform: `NOTIFICATION_SIGNATURE`

## Docker Services

| Service | Image | Purpose |
|---|---|---|
| postgres | `${POSTGRES_IMAGE}` | Source database with WAL enabled |
| pgadmin | dpage/pgadmin4 | DB admin UI; `sql/` mounted at `/home/sql/` |
| db-init | postgres:16 | One-shot: auto-detects and initialises DB |
| sequin-init | alpine:3.21 | One-shot: generates Sequin config from template |
| sequin | sequin/sequin | CDC engine (WAL → Kafka/webhooks) |
| zookeeper | cp-zookeeper:7.7.7 | Kafka dependency |
| kafka | cp-kafka:7.7.7 | Local Kafka broker (host: 9092, internal: 29092) |
| connect | debezium/connect:2.7.3 | Kafka Connect with Debezium |
| kafka-ui | provectuslabs/kafka-ui | Kafka topic browser |
| redis | redis:7 | Sequin state store |
| prometheus | prom/prometheus | Metrics collection |
| grafana | grafana/grafana | Dashboards |

## Kafka Connect Helper Functions

Source the helpers before working with connectors:
```bash
source scripts/kafka_helpers.sh
```

For the hosted environment:
```bash
export KAFKA_CONNECT_URL=https://api.dev.ext.withreach.com/connectors; source scripts/kafka_helpers.sh
```

Available commands: `kc-list`, `kc-status <name>`, `kc-config <name>`, `kc-create <json>`, `kc-update <name> <json>`, `kc-delete <name>`, `kc-pause <name>`, `kc-resume <name>`, `kc-restart <name>`

Authentication for hosted endpoint is handled by `scripts/get_kafka_auth.sh` (FrontEgg token via browser cookie extraction or manual paste).

## Project Structure

```
cdc/
├── docker-compose.yml
├── .env.sample / .env (gitignored) / .gitignore
├── README.md / WARP.md
│
├── connectors/                    # Kafka Connect connector configs
│   ├── notifier-local.json        #   local Postgres + Kafka
│   ├── notifier.json              #   hosted RDS environment
│   ├── notifier-jdbc.json         #   JDBC source connector
│   └── outbox.json                #   outbox pattern (template)
│
├── grafana/                       # Grafana dashboards & provisioning
├── monitoring/                    # Prometheus config
│
├── pgadmin/                       # pgAdmin server config
│   ├── servers.json
│   └── pgpass.sample
│
├── postgres-init/                 # DB init scripts
│   ├── db-init.sh                 #   wrapper: auto-detects blank vs existing
│   ├── init.sql                   #   full schema + CDC (blank DB)
│   └── init-cdc.sql               #   CDC only (existing DB)
│
├── scripts/                       # Shell helpers
│   ├── kafka_helpers.sh            #   kc-* connector management commands
│   └── get_kafka_auth.sh           #   FrontEgg auth for hosted endpoint
│
├── sequin/                        # Sequin CDC config
│   └── config.yml.tpl             #   template (envsubst → config.yml)
│
└── sql/                           # Ad-hoc SQL (mounted in pgAdmin at /home/sql)
    ├── engine-notifier.sql        #   test data via queue() functions
    └── init-outbox.sql            #   outbox schema + emit function
```

## Known Issues / Notes

- Kafka topics must be pre-created for the REST proxy path; the local Kafka broker has `auto.create.topics.enable=true` by default
- The Confluent Cloud sink requires `CONFLUENT_KAFKA_TOPIC` to be set in `.env` — Sequin rejects empty topic fields even on disabled sinks
- Connector JSON files (`notifier.json`, `notifier-jdbc.json`) contain a dev RDS hostname; these are reference configs for the hosted environment
- The `sequin/config-func.yml` file may exist locally as a leftover; it is gitignored

---

**Updated**: 2026-03-10

