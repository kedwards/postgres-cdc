{
  "name": "postgres-notifier-outbox",
  "config": {
    "connector.class": "io.debezium.connector.postgresql.PostgresConnector",

    "database.hostname": "${POSTGRES_HOST}",
    "database.port": "${POSTGRES_PORT}",
    "database.user": "${POSTGRES_USER}",
    "database.password": "${POSTGRES_PASSWORD}",
    "database.dbname": "${POSTGRES_DB}",

    "plugin.name": "pgoutput",
    "publication.name": "${KC_POSTGRES_PUBLICATION_NAME}",
    "slot.name": "${KC_POSTGRES_SLOT_NAME}",
    "publication.autocreate.mode": "disabled",

    "schema.include.list": "notifier,event_notifier",
    "table.include.list": "notifier.Notifications,event_notifier.Notifications",
    "topic.prefix": "${KC_TOPIC_PREFIX}",

    "tombstones.on.delete": "false",

    "key.converter": "org.apache.kafka.connect.json.JsonConverter",
    "key.converter.schemas.enable": "false",
    "value.converter": "org.apache.kafka.connect.json.JsonConverter",
    "value.converter.schemas.enable": "false",

    "transforms": "filterMethod,outbox,extractPayload,extractValue,extractData",

    "transforms.filterMethod.type": "io.debezium.transforms.Filter",
    "transforms.filterMethod.language": "jsr223.groovy",
    "transforms.filterMethod.condition": "value.op == 'c' && value.after?.Method == 'HttpPost'",

    "transforms.outbox.type": "io.debezium.transforms.outbox.EventRouter",
    "transforms.outbox.table.field.event.id": "NotificationId",
    "transforms.outbox.table.field.event.key": "ReferenceId",
    "transforms.outbox.table.field.event.payload": "Content",
    "transforms.outbox.route.by.field": "EndPoint",
    "transforms.outbox.route.topic.replacement": "${routedByValue}",
    "transforms.outbox.table.expand.json.payload": "true",
    "transforms.outbox.table.fields.additional.placement": "State:header:state,EndPoint:header:endPoint,Headers:header:headers,Method:envelope:method",

    "transforms.extractPayload.type": "org.apache.kafka.connect.transforms.ExtractField$Value",
    "transforms.extractPayload.field": "payload",

    "transforms.extractValue.type": "org.apache.kafka.connect.transforms.ExtractField$Value",
    "transforms.extractValue.field": "value",

    "transforms.extractData.type": "org.apache.kafka.connect.transforms.ExtractField$Value",
    "transforms.extractData.field": "data",

    "topic.creation.default.cleanup.policy": "compact",
    "topic.creation.default.partitions": "1",
    "topic.creation.default.replication.factor": "${KC_REPLICATION_FACTOR}",
    "topic.creation.default.retention.ms": "-1",
    "topic.creation.default.segment.ms": "600000",

    "errors.tolerance": "all",
    "errors.deadletterqueue.topic.name": "notifications.dlq",
    "errors.deadletterqueue.topic.replication.factor": "${KC_REPLICATION_FACTOR}",
    "errors.deadletterqueue.context.headers.enable": "true",
    "errors.log.enable": "true",
    "errors.log.include.messages": "true"
  }
}
