# CDC PoC

Change Data Capture for PostgreSQL database, demonstrating two CDC pipelines:

- **Debezium / Kafka Connect** — captures WAL changes and publishes to Kafka topics
- **Sequin** — captures WAL changes and publishes to Kafka or webhooks

Both pipelines share the same PostgreSQL logical replication publication and slot, which are created automatically on first start.

## Prerequisites

- Docker + Docker Compose
- AWS ECR login (if using images from AWS ECR):
  ```bash
  aws ecr get-login-password --region us-east-1 | \
    docker login --username AWS --password-stdin 003756058538.dkr.ecr.us-east-1.amazonaws.com
  ```

  or using SSO

  ```bash
  assume ps
  ```

- `python3` (stdlib only — no extra packages needed unless using Chrome cookie extraction)
- `jq`

## First-time setup

**1. Create your `.env` file:**
```bash
cp .env.sample .env
```
Edit `.env` and fill in all values. See `.env.sample` for the full list of required variables.

**2. Create your `pgpass` file** (used by pgAdmin for passwordless login):
```bash
cp pgadmin/pgpass.sample pgadmin/pgpass
# Edit pgadmin/pgpass and replace the placeholders with your actual credentials
```
The file must not be world-readable (Docker will mount it as-is).

## Starting the stack

```bash
docker compose up -d
```

### Database initialisation

The `db-init` service runs once after Postgres is healthy. It auto-detects the database state:

- **Existing database** (with `notifier` schema): runs `init-cdc.sql` — creates only the CDC objects (publication, replication slot, replica identity)
- **Blank database**: runs `init.sql` — creates all schemas (`notifier`, `notifier_detail`, `ip`, `spix`), tables, functions, triggers, and CDC objects

This is handled by `postgres-init/db-init.sh`.

To reset the CDC objects and re-run init:
```bash
psql -h localhost -U $POSTGRES_USER -d $POSTGRES_DB -c \
  "SELECT pg_drop_replication_slot('notifications_slot');"
psql -h localhost -U $POSTGRES_USER -d $POSTGRES_DB -c \
  "DROP PUBLICATION notifications_publication;"
docker compose restart db-init
```

### Sequin configuration

The `sequin-init` service generates Sequin's config from `sequin/config.yml.tpl` using `envsubst` to inject credentials from `.env`. The generated file is shared with the `sequin` container via a named volume — templates are tracked in git, generated files are not.

To update Sequin config, edit `sequin/config.yml.tpl` then recreate:
```bash
docker compose up -d --force-recreate sequin-init sequin
```

## Service URLs

| Service | URL | Notes |
|---|---|---|
| pgAdmin | http://localhost:8080 | Pre-configured with local Postgres connection |
| Sequin UI | http://localhost:7376 | Credentials set via `SEQUIN_ADMIN_USER` / `SEQUIN_ADMIN_PASSWORD` in `.env` |
| Kafka UI | http://localhost:8081 | Browse topics and messages |
| Kafka Connect | http://localhost:8083 | Debezium REST API |
| Prometheus | http://localhost:9090 | Sequin metrics |
| Grafana | http://localhost:3000 | Sequin dashboard |
| Postgres | localhost:5432 | Credentials from `.env` |
| Kafka | localhost:9092 | Host-accessible bootstrap |

## pgAdmin

The `sql/` folder is mounted inside the pgAdmin container at `/home/sql/`, so user scripts placed there are accessible from pgAdmin's query tool via **File → Open**.

## Kafka Connect helpers

Source `scripts/kafka_helpers.sh` to get shell functions for managing connectors.

**Local (no auth):**
```bash
source scripts/kafka_helpers.sh
```

**Hosted / dev environment (auto-fetches Bearer token):**
```bash
export KAFKA_CONNECT_URL=https://api.dev.ext.withreach.com/connectors; source scripts/kafka_helpers.sh
```

### Available commands

```bash
kc-list                                     # list all connectors
kc-status <name>                            # connector status
kc-config <name>                            # connector config
kc-create connectors/notifier-local.json    # register from JSON file
kc-update <name> connectors/notifier.json   # update config from JSON file
kc-delete <name>                            # delete connector
kc-pause  <name>                            # pause
kc-resume <name>                            # resume
kc-restart <name>                           # restart
```

### Connector files

| File | Description |
|---|---|
| `connectors/notifier-local.json` | Debezium connector targeting local Postgres + Kafka |
| `connectors/notifier.json` | Debezium connector for hosted/RDS environment |
| `connectors/notifier-jdbc.json` | JDBC sink connector |
| `connectors/outbox.json` | Debezium outbox connector (template) |

## Authentication (hosted Kafka Connect) via FrontEgg

`scripts/get_kafka_auth.sh` obtains a FrontEgg Bearer token for the hosted Kafka Connect endpoint.

On first run it **automatically extracts cookies from your local Firefox or Chrome browser** — no manual copy/paste needed as long as you are logged in at https://toolbox.dev.ext.withreach.com.

If browser extraction fails, it falls back to prompting you to paste the two `Set-Cookie` lines directly from DevTools.

The cookie jar is stored at `~/.frontegg_cookies`. Delete it to force re-authentication:
```bash
rm ~/.frontegg_cookies
```

## Sequin sinks

Defined in `sequin/config.yml.tpl`:

- **`engine-kafka-sink`** (active): streams `notifier.Notifications` changes to a Kafka topic
- **`engine-confluent-sink`** (disabled): streams the same table to Confluent Cloud
- **`engine-webhook-sink`** (disabled): streams to a webhook endpoint for debugging
- **`engine-webhook-transform-sink`** (disabled): streams with an Elixir transform applied

All sink credentials (Confluent Cloud, notification signature) are injected from `.env` and never committed.

## Generating test data

```bash
psql -h localhost -U $POSTGRES_USER -d $POSTGRES_DB -f sql/engine-notifier.sql
```

This inserts test records via `notifier_detail.queue()` and `event_notifier_detail.queue()`, which write to the `Notifications` tables and trigger CDC.

## Project structure

```
cdc/
├── docker-compose.yml
├── .env.sample / .env (gitignored) / .gitignore
├── README.md / WARP.md
│
├── connectors/                    # Kafka Connect connector configs
│   ├── notifier-local.json
│   ├── notifier.json
│   ├── notifier-jdbc.json
│   └── outbox.json
│
├── grafana/                       # Grafana dashboards & provisioning
│   ├── dashboard.json
│   ├── grafana_datasource.yml
│   └── grafana_dashboard.yml
│
├── monitoring/                    # Prometheus config
│   └── prometheus.yml
│
├── pgadmin/                       # pgAdmin server config
│   ├── servers.json
│   └── pgpass.sample
│
├── postgres-init/                 # DB init scripts
│   ├── db-init.sh                 #   auto-detects blank vs existing DB
│   ├── init.sql                   #   full schema + CDC (blank DB)
│   └── init-cdc.sql               #   CDC only (existing DB)
│
├── scripts/                       # Shell helpers
│   ├── kafka_helpers.sh
│   └── get_kafka_auth.sh
│
├── sequin/                        # Sequin CDC config
│   └── config.yml.tpl             #   template (envsubst → config.yml)
│
└── sql/                           # Ad-hoc / utility SQL (mounted in pgAdmin at /home/sql)
    ├── engine-notifier.sql
    └── init-outbox.sql
```
