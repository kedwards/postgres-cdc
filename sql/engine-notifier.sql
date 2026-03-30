DO $$
  BEGIN
    FOR i IN 1..10 LOOP
      PERFORM notifier_detail."queue"(
        'MOCKRECORD' || i::text,
        1::bigint, -- 1 is Post
        'topics/topics.records.source/records',
        '{"key": {"data": "0d3b5ca3-f92e-481e-becf-60490907d58d", "type": "STRING"}, "value": {"data": {"type": "WEBHOOK", "source": "webNotify", "payload": "request=%7B%22OrderId%22%3A%22c9dec1ed-bc87-4199-a871-c29263e4245c%22%2C%22UnderReview%22%3Afalse%2C%22OrderState%22%3A%22Cancelled%22%2C%22Reason%22%3Anull%2C%22ReferenceId%22%3A%22ff859842-f1a4-468f-a34f-effa030da88f%22%2C%22MerchantTotal%22%3A10.00%2C%22Refunds%22%3A%5B%5D%2C%22ThreeDS%22%3Anull%7D&signature=3YqL9yl9NBVX9Cc72xlXXb00pFTN86LGzc63%2F4APDfw%3D", "timestamp": "2026-03-05T07:45:22.237301+00:00", "maxRetries": "10", "destination": {"url": "https://webhook.site/postmannotify", "contentType": "application/x-www-form-urlencoded", "customHeaders": null, "timeoutMillis": 10000}, "correlationId": "c9dec1ed-bc87-4199-a871-c29263e4245c", "onFailedTopic": "ext.notifications.failed.mehdi"}, "type": "JSON"}}',
        ARRAY['Accept: */*', 'Content-Type: application/json']::text[]
      );
    END LOOP;
  END $$;

  -- curl -s -X POST https://webhook.site/token | jq -r '"REST: https://webhook.site/" + .uuid, "Web:  https://webhook.site/#!/view/" + .uuid'

  DO $$
    BEGIN
      FOR i IN 1..2 LOOP
        PERFORM notifier_detail."queue"(
          'MOCKRECORD' || i::text,
          2::bigint, -- 2 is Get
          -- http://rch-cf-internal-alb.rch:8716/checkout/notify
    		  -- ?txnId=7972bc71-65bd-4247-bff7-7446880c0bb6&event=Authorized
          'https://webhook.site/5d751cf9-c0e9-47ea-8e73-26eee6edcd37?txnId=7972bc71-65bd-4247-bff7-7446880c0bb6&event=Authorized',
          '',
          ARRAY['Accept: */*', 'Content-Type: application/json']::text[]
        );
      END LOOP;
    END $$;

-- Verify the outbox table is empty (rows are deleted immediately after insert)
SELECT count(*) AS remaining_outbox_rows FROM outbox.events;

SELECT * FROM notifier."Notifications"
ORDER BY "NotificationId" ASC;
