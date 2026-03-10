-- =============================================================================
-- Test: Outbox events via the existing queue() procedures
-- After running this, check Kafka for:
--   - outbox.event.event_notification  (3 messages)
--   - outbox.event.notification        (3 messages)
-- =============================================================================

-- Test event_notifier_detail.queue → outbox.event.event_notification
SELECT event_notifier_detail."queue"(
    'OUTBOX-TEST-EN-1',
    1::BIGINT,
    'http://rest-proxy:8082/v3/clusters/test/topics/ext.notifications/records',
    '{"event": "PaymentProcessed", "orderId": "order-001"}',
    ARRAY['Accept: */*', 'Content-Type: application/json']::TEXT[]
);

SELECT event_notifier_detail."queue"(
    'OUTBOX-TEST-EN-2',
    1::BIGINT,
    'http://rest-proxy:8082/v3/clusters/test/topics/ext.notifications/records',
    '{"event": "PaymentProcessed", "orderId": "order-002"}',
    ARRAY['Accept: */*', 'Content-Type: application/json']::TEXT[]
);

SELECT event_notifier_detail."queue"(
    'OUTBOX-TEST-EN-3',
    1::BIGINT,
    'http://rest-proxy:8082/v3/clusters/test/topics/ext.notifications/records',
    '{"event": "PaymentProcessed", "orderId": "order-003"}',
    ARRAY['Accept: */*', 'Content-Type: application/json']::TEXT[]
);

DO $$
  BEGIN
    FOR i IN 1..5 LOOP
      PERFORM event_notifier_detail."queue"(
        'MOCKRECORD' || i::text,
        1::bigint, -- 1 is Post
        'http://rest-proxy:8082/v3/clusters/lkc-12dnm3/topics/ext.notifications/records',
        '{"key": {"data": "46ef3aa5-9856-4a2c-b4eb-048dc6c56o92", "type": "STRING"}, "value": {"data": {"Event": {"Time": "2026-01-07T21:47:51.112846Z", "Value": "PaymentProcessed", "Entity": "TransactionState", "Environment": "wtf"}, "Order": {"Items": [{"Sku": "Adyen MoRR itemm", "Quantity": 1, "Description": null, "ConsumerPrice": 14.99}], "Charges": null, "MetaData": "{\"PaymentMethod\": \"visa_applepay\"}", "Discounts": null, "ReturnUrl": "https://mehdi.rch.wtf/", "ExternalId": "30a6fc1e-90ca-4d10-8c0e-017d83d2170a", "TaxQuoteId": null, "ConsumerDuty": null, "ConsumerTaxes": null, "ConsumerTotal": 14.99, "ConsumerCurrency": "USD", "MerchantCurrency": "USD", "ConsumerShippingPrice": null}, "Consumer": {"Country": "US"}, "Merchant": {"Name": "Mehdi Game Pass", "Country": "US", "ExternalId": "87v4e86d-6db8-4fda-b7e1-4f3db8f1be45"}, "Consignee": null, "Transaction": {"State": "PaymentProcessed", "Times": {"Created": "2026-01-07T21:47:51.112846Z", "Processed": "2026-01-07T21:47:51.112846Z", "Authorized": "2026-01-07T21:47:51.112846Z"}, "ExternalId": "a9560e9b-1475-49d5-b701-58a2e0c323b1", "SellAmount": 14.99, "PaymentAuthCode": "JXH83ZT545SCNR69", "PaymentProcCode": "JXH83ZT765SCNR87", "MerchantReference": "8i093960ffa957b54247754b60840c2b"}, "EncryptedConsumer": {"KeyId": 2, "Base64Ciphertext": "eyJDaXR5IjogIkF6dXNhIiwgIk5hbWUiOiAiRHJhdmluIEd1dGllcnJleiIsICJFbWFpbCI6ICJk\ncmF2aW5fal9ndXRpZXJyZXpAbGl2ZS5jb20iLCAiUmVnaW9uIjogOrNBIiwgIkFkZHJlc3MiOiAi\nMzcxIFNvdXRoIEJhcnJhbmNhIEF2ZSBBcHQgRSIsICJDb3VudHJ5IjoVLigTIiwgIklwQWRkcmVz\ncyI6ICI5Ny4xOTAuMTAwLjE2NCIsICJQb3N0YWxDb2RlIjogIjkxYrHkIiwgIkVmZmVjdGl2ZUlw\nQWRkcmVzcyI6ICI5Ny4xOTAuMTAwLjE2NAJ9"}, "EncryptedConsignee": null, "PaymentProcessorAccount": {"ExternalId": "ef22ede2-5d44-41be-9a8c-c3024ee3d6fc", "SkipAccounting": false, "PaymentProcessor": "Adyen", "ProcessorInitiatedOnly": true}}, "type": "JSON"}}',
        ARRAY['Accept: */*', 'Content-Type: application/json']::text[]
      );
    END LOOP;
  END $$;

-- Test notifier_detail.queue → outbox.event.notification
SELECT notifier_detail."queue"(
    'OUTBOX-TEST-N-1',
    1::BIGINT,
    'http://rest-proxy:8082/v3/clusters/test/topics/ext.notifications/records',
    '{"event": "OrderShipped", "orderId": "order-101"}',
    ARRAY['Accept: */*', 'Content-Type: application/json']::TEXT[]
);

SELECT notifier_detail."queue"(
    'OUTBOX-TEST-N-2',
    1::BIGINT,
    'http://rest-proxy:8082/v3/clusters/test/topics/ext.notifications/records',
    '{"event": "OrderShipped", "orderId": "order-102"}',
    ARRAY['Accept: */*', 'Content-Type: application/json']::TEXT[]
);

SELECT notifier_detail."queue"(
    'OUTBOX-TEST-N-3',
    1::BIGINT,
    'http://rest-proxy:8082/v3/clusters/test/topics/ext.notifications/records',
    '{"event": "OrderShipped", "orderId": "order-103"}',
    ARRAY['Accept: */*', 'Content-Type: application/json']::TEXT[]
);

DO $$
  BEGIN
    FOR i IN 1..5 LOOP
      PERFORM notifier_detail."queue"(
        'MOCKRECORD' || i::text,
        1::bigint, -- 1 is Post
        'http://rest-proxy:8082/v3/clusters/lkc-12dnm3/topics/ext.notifications/records',
        '{"key": {"data": "46ef3aa5-9856-4a2c-b4eb-048dc6c56o92", "type": "STRING"}, "value": {"data": {"Event": {"Time": "2026-01-07T21:47:51.112846Z", "Value": "PaymentProcessed", "Entity": "TransactionState", "Environment": "wtf"}, "Order": {"Items": [{"Sku": "Adyen MoRR itemm", "Quantity": 1, "Description": null, "ConsumerPrice": 14.99}], "Charges": null, "MetaData": "{\"PaymentMethod\": \"visa_applepay\"}", "Discounts": null, "ReturnUrl": "https://mehdi.rch.wtf/", "ExternalId": "30a6fc1e-90ca-4d10-8c0e-017d83d2170a", "TaxQuoteId": null, "ConsumerDuty": null, "ConsumerTaxes": null, "ConsumerTotal": 14.99, "ConsumerCurrency": "USD", "MerchantCurrency": "USD", "ConsumerShippingPrice": null}, "Consumer": {"Country": "US"}, "Merchant": {"Name": "Mehdi Game Pass", "Country": "US", "ExternalId": "87v4e86d-6db8-4fda-b7e1-4f3db8f1be45"}, "Consignee": null, "Transaction": {"State": "PaymentProcessed", "Times": {"Created": "2026-01-07T21:47:51.112846Z", "Processed": "2026-01-07T21:47:51.112846Z", "Authorized": "2026-01-07T21:47:51.112846Z"}, "ExternalId": "a9560e9b-1475-49d5-b701-58a2e0c323b1", "SellAmount": 14.99, "PaymentAuthCode": "JXH83ZT545SCNR69", "PaymentProcCode": "JXH83ZT765SCNR87", "MerchantReference": "8i093960ffa957b54247754b60840c2b"}, "EncryptedConsumer": {"KeyId": 2, "Base64Ciphertext": "eyJDaXR5IjogIkF6dXNhIiwgIk5hbWUiOiAiRHJhdmluIEd1dGllcnJleiIsICJFbWFpbCI6ICJk\ncmF2aW5fal9ndXRpZXJyZXpAbGl2ZS5jb20iLCAiUmVnaW9uIjogOrNBIiwgIkFkZHJlc3MiOiAi\nMzcxIFNvdXRoIEJhcnJhbmNhIEF2ZSBBcHQgRSIsICJDb3VudHJ5IjoVLigTIiwgIklwQWRkcmVz\ncyI6ICI5Ny4xOTAuMTAwLjE2NCIsICJQb3N0YWxDb2RlIjogIjkxYrHkIiwgIkVmZmVjdGl2ZUlw\nQWRkcmVzcyI6ICI5Ny4xOTAuMTAwLjE2NAJ9"}, "EncryptedConsignee": null, "PaymentProcessorAccount": {"ExternalId": "ef22ede2-5d44-41be-9a8c-c3024ee3d6fc", "SkipAccounting": false, "PaymentProcessor": "Adyen", "ProcessorInitiatedOnly": true}}, "type": "JSON"}}',
        ARRAY['Accept: */*', 'Content-Type: application/json']::text[]
      );
    END LOOP;
  END $$;

-- Verify the outbox table is empty (rows are deleted immediately after insert)
SELECT count(*) AS remaining_outbox_rows FROM outbox.events;

SELECT * FROM notifier."Notifications"
ORDER BY "NotificationId" ASC;

CREATE PUBLICATION notifications_publication
  FOR TABLE
    event_notifier."Attempts", event_notifier."Config", event_notifier."Notifications",
    notifier."Attempts", notifier."Config", notifier."Notifications";

SELECT pg_create_logical_replication_slot('notifications_slot', 'pgoutput');

ALTER TABLE "notifier"."Notifications" REPLICA IDENTITY FULL;

DO $$
  BEGIN
    FOR i IN 1..5 LOOP
      PERFORM notifier_detail."queue"(
        'MOCKRECORD' || i::text,
        1::bigint, -- 1 is Post
        'http://rest-proxy:8082/v3/clusters/lkc-12dnm3/topics/ext.notifications/records',
        '{"key": {"data": "46ef3aa5-9856-4a2c-b4eb-048dc6c56o92", "type": "STRING"}, "value": {"data": {"Event": {"Time": "2026-01-07T21:47:51.112846Z", "Value": "PaymentProcessed", "Entity": "TransactionState", "Environment": "wtf"}, "Order": {"Items": [{"Sku": "Adyen MoRR itemm", "Quantity": 1, "Description": null, "ConsumerPrice": 14.99}], "Charges": null, "MetaData": "{\"PaymentMethod\": \"visa_applepay\"}", "Discounts": null, "ReturnUrl": "https://mehdi.rch.wtf/", "ExternalId": "30a6fc1e-90ca-4d10-8c0e-017d83d2170a", "TaxQuoteId": null, "ConsumerDuty": null, "ConsumerTaxes": null, "ConsumerTotal": 14.99, "ConsumerCurrency": "USD", "MerchantCurrency": "USD", "ConsumerShippingPrice": null}, "Consumer": {"Country": "US"}, "Merchant": {"Name": "Mehdi Game Pass", "Country": "US", "ExternalId": "87v4e86d-6db8-4fda-b7e1-4f3db8f1be45"}, "Consignee": null, "Transaction": {"State": "PaymentProcessed", "Times": {"Created": "2026-01-07T21:47:51.112846Z", "Processed": "2026-01-07T21:47:51.112846Z", "Authorized": "2026-01-07T21:47:51.112846Z"}, "ExternalId": "a9560e9b-1475-49d5-b701-58a2e0c323b1", "SellAmount": 14.99, "PaymentAuthCode": "JXH83ZT545SCNR69", "PaymentProcCode": "JXH83ZT765SCNR87", "MerchantReference": "8i093960ffa957b54247754b60840c2b"}, "EncryptedConsumer": {"KeyId": 2, "Base64Ciphertext": "eyJDaXR5IjogIkF6dXNhIiwgIk5hbWUiOiAiRHJhdmluIEd1dGllcnJleiIsICJFbWFpbCI6ICJk\ncmF2aW5fal9ndXRpZXJyZXpAbGl2ZS5jb20iLCAiUmVnaW9uIjogOrNBIiwgIkFkZHJlc3MiOiAi\nMzcxIFNvdXRoIEJhcnJhbmNhIEF2ZSBBcHQgRSIsICJDb3VudHJ5IjoVLigTIiwgIklwQWRkcmVz\ncyI6ICI5Ny4xOTAuMTAwLjE2NCIsICJQb3N0YWxDb2RlIjogIjkxYrHkIiwgIkVmZmVjdGl2ZUlw\nQWRkcmVzcyI6ICI5Ny4xOTAuMTAwLjE2NAJ9"}, "EncryptedConsignee": null, "PaymentProcessorAccount": {"ExternalId": "ef22ede2-5d44-41be-9a8c-c3024ee3d6fc", "SkipAccounting": false, "PaymentProcessor": "Adyen", "ProcessorInitiatedOnly": true}}, "type": "JSON"}}',
        ARRAY['Accept: */*', 'Content-Type: application/json']::text[]
      );
    END LOOP;
  END $$;

