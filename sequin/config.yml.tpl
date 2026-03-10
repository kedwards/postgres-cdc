# yamllint disable rule:line-length
---
account:
  name: "local"

users:
  - account: "local"
    email: ${SEQUIN_ADMIN_USER}
    password: ${SEQUIN_ADMIN_PASSWORD}

databases:
  - name: engine
    hostname: postgres
    port: 5432
    username: ${POSTGRES_USER}
    password: ${POSTGRES_PASSWORD}
    database: ${POSTGRES_DB}
    slot:
      name: notifications_slot
    publication:
      name: notifications_publication

functions:
  - code: |
      def transform(_action, record, _changes, _metadata) do
        # 1. Decode the incoming Content
        {:ok, content} = JSON.decode(record["Content"])
        data = content["value"]["data"]

        # 2. Extract values for the JSON string
        order_id = data["Order"]["ExternalId"]
        # Use "Cancelled" or map it from data["Transaction"]["State"]
        state = data["Transaction"]["State"]
        total = data["Transaction"]["SellAmount"]
        ref_id = record["ReferenceId"]

        # 3. Manually build the JSON 'request' string
        # We use ~s() to handle double quotes easily
        request_json = ~s({"OrderId":"#{order_id}","UnderReview":false,"OrderState":"#{state}","Reason":null,"ReferenceId":"#{ref_id}","MerchantTotal":#{total},"Refunds":[],"ThreeDS":null})

        # 4. URL-encode the parameters using the URI module (which is allowed)
        # This will turn { into %7B, etc.
        signature = "${NOTIFICATION_SIGNATURE}"

        # URI.encode_query takes a map and returns: request=...&signature=...
        URI.encode_query(%{
          "request" => request_json,
          "signature" => signature
        })
      end
    name: notification-transform
    type: transform
    description:
http_endpoints:
  - name: webhook-site-e9bf8c96
    headers: {}
    url: https://webhook.site/e9bf8c96-cff2-4d67-8147-491fceba4619
    encrypted_headers: {}
  - name: webhook-site-521ced2c
    headers: {}
    url: https://webhook.site/521ced2c-067b-47f8-8e82-b2334413ab89
    encrypted_headers: {}
sinks:
  - name: engine-confluent-sink
    status: disabled
    filter: none
    tables: []
    source:
      include_schemas:
      exclude_schemas:
      exclude_tables:
      include_tables:
        - notifier.Notifications
    transform: none
    destination:
      type: kafka
      hosts: pkc-2396y.us-east-1.aws.confluent.cloud:9092
      password: ${CONFLUENT_KAFKA_PASSWORD}
      tls: true
      username: ${CONFLUENT_KAFKA_USERNAME}
      topic: ${CONFLUENT_KAFKA_TOPIC}
      compression: none
      sasl_mechanism: plain
    actions:
      - insert
      - update
      - delete
    batch_size: 200
    database: engine
    annotations: {}
    timestamp_format: iso8601
    enrichment: none
    message_grouping: true
    max_retry_count:
    load_shedding_policy: pause_on_full
    routing: none
    active_backfills: []
  - name: engine-kafka-sink
    status: active
    filter: none
    tables: []
    source:
      include_schemas:
      exclude_schemas:
      exclude_tables:
      include_tables:
        - notifier.Notifications
    transform: none
    destination:
      type: kafka
      hosts: kafka:29092
      tls: false
      topic: ${CONFLUENT_KAFKA_TOPIC}
      compression: none
    actions:
      - insert
      - update
      - delete
    batch_size: 200
    database: engine
    annotations: {}
    timestamp_format: iso8601
    enrichment: none
    message_grouping: true
    max_retry_count:
    load_shedding_policy: pause_on_full
    routing: none
    active_backfills: []
  - name: engine-webhook-sink
    status: disabled
    filter: none
    tables: []
    source:
      include_schemas:
      exclude_schemas:
      exclude_tables:
      include_tables:
        - notifier.Notifications
    transform: none
    destination:
      type: webhook
      batch: true
      http_endpoint_path:
      http_endpoint: webhook-site-e9bf8c96
    actions:
      - insert
      - update
      - delete
    batch_size: 1
    database: engine
    annotations: {}
    timestamp_format: iso8601
    enrichment: none
    message_grouping: true
    max_retry_count:
    load_shedding_policy: pause_on_full
    routing: none
    active_backfills: []
  - name: engine-webhook-transform-sink
    status: disabled
    filter: none
    tables: []
    source:
      include_schemas:
      exclude_schemas:
      exclude_tables:
      include_tables:
        - notifier.Notifications
    transform: notification-transform
    destination:
      type: webhook
      batch: true
      http_endpoint_path:
      http_endpoint: webhook-site-521ced2c
    actions:
      - insert
      - update
      - delete
    batch_size: 1
    database: engine
    annotations: {}
    timestamp_format: iso8601
    enrichment: none
    message_grouping: true
    max_retry_count:
    load_shedding_policy: pause_on_full
    routing: none
    active_backfills: []
