{
  "name": "postgres-notifier-post",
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

    "transforms": "unwrap,filterMethod,renameTopics",

    "transforms.unwrap.type": "io.debezium.transforms.ExtractNewRecordState",
    "transforms.unwrap.drop.tombstones": "false",
    "transforms.unwrap.delete.handling.mode": "none",
    "transforms.unwrap.add.fields": "op",

    "transforms.filterMethod.type": "io.debezium.transforms.Filter",
    "transforms.filterMethod.language": "jsr223.groovy",
    "transforms.filterMethod.condition": "value?.__op == 'c' && value?.Method == 'HttpPost'",

    "transforms.renameTopics.type": "org.apache.kafka.connect.transforms.RegexRouter",
    "transforms.renameTopics.regex": ".*",
    "transforms.renameTopics.replacement": "notifications.post",

    "topic.creation.default.cleanup.policy": "compact",
    "topic.creation.default.partitions": "1",
    "topic.creation.default.replication.factor": "${KC_REPLICATION_FACTOR}",
    "topic.creation.default.retention.ms": "-1",
    "topic.creation.default.segment.ms": "600000",

    "errors.tolerance": "all",
    "errors.deadletterqueue.topic.name": "notifications.post.dlq",
    "errors.deadletterqueue.topic.replication.factor": "${KC_REPLICATION_FACTOR}",
    "errors.deadletterqueue.context.headers.enable": "true",
    "errors.log.enable": "true",
    "errors.log.include.messages": "true"
  }
}
