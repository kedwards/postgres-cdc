{
  "name": "postgres-notifier-outbox-native",
  "config": {
    "connector.class": "io.debezium.connector.postgresql.PostgresConnector",

    "database.hostname": "${POSTGRES_HOST}",
    "database.port": "${POSTGRES_PORT}",
    "database.user": "${POSTGRES_USER}",
    "database.password": "${POSTGRES_PASSWORD}",
    "database.dbname": "${POSTGRES_DB}",

    "plugin.name": "pgoutput",
    "publication.name": "${KC_OUTBOX_PUBLICATION_NAME}",
    "slot.name": "${KC_OUTBOX_SLOT_NAME}",
    "publication.autocreate.mode": "disabled",

    "schema.include.list": "outbox",
    "table.include.list": "outbox.events",
    "topic.prefix": "${KC_TOPIC_PREFIX}",

    "tombstones.on.delete": "false",

    "key.converter": "org.apache.kafka.connect.json.JsonConverter",
    "key.converter.schemas.enable": "false",
    "value.converter": "org.apache.kafka.connect.json.JsonConverter",
    "value.converter.schemas.enable": "false",

    "transforms": "outbox",

    "transforms.outbox.type": "io.debezium.transforms.outbox.EventRouter",
    "transforms.outbox.table.field.event.id": "id",
    "transforms.outbox.table.field.event.key": "aggregateid",
    "transforms.outbox.table.field.event.type": "type",
    "transforms.outbox.table.field.event.payload": "payload",
    "transforms.outbox.route.by.field": "aggregatetype",
    "transforms.outbox.route.topic.replacement": "${routedByValue}",
    "transforms.outbox.table.expand.json.payload": "true",
    "transforms.outbox.table.fields.additional.placement": "aggregatetype:header:aggregateType,type:header:eventType",

    "topic.creation.default.cleanup.policy": "compact",
    "topic.creation.default.partitions": "1",
    "topic.creation.default.replication.factor": "${KC_REPLICATION_FACTOR}",
    "topic.creation.default.retention.ms": "-1",
    "topic.creation.default.segment.ms": "600000",

    "errors.tolerance": "all",
    "errors.deadletterqueue.topic.name": "notifications.native.dlq",
    "errors.deadletterqueue.topic.replication.factor": "${KC_REPLICATION_FACTOR}",
    "errors.deadletterqueue.context.headers.enable": "true",
    "errors.log.enable": "true",
    "errors.log.include.messages": "true"
  }
}
