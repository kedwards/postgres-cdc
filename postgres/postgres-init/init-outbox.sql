-- =============================================================================
-- Outbox Pattern Setup
-- Creates the outbox schema, events table, emit helper, and wires the
-- existing queue() procedures to emit outbox events.
-- =============================================================================

-- 1. Schema & table -----------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS outbox;

CREATE TABLE IF NOT EXISTS outbox.events (
    id              UUID            NOT NULL DEFAULT gen_random_uuid(),
    aggregatetype   VARCHAR(255)    NOT NULL,
    aggregateid     VARCHAR(255)    NOT NULL,
    type            VARCHAR(255)    NOT NULL,
    payload         JSONB,
    created_at      TIMESTAMPTZ     NOT NULL DEFAULT now(),
    PRIMARY KEY (id)
);

-- 2. Helper: emit + immediate delete (WAL still captures the INSERT) ----------
CREATE OR REPLACE FUNCTION outbox.emit(
    _aggregatetype  VARCHAR,
    _aggregateid    VARCHAR,
    _type           VARCHAR,
    _payload        JSONB
) RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $func$
DECLARE
    _id UUID;
BEGIN
    INSERT INTO outbox.events (aggregatetype, aggregateid, type, payload)
    VALUES (_aggregatetype, _aggregateid, _type, _payload)
    RETURNING id INTO _id;

    -- Delete immediately; Debezium reads from the WAL, not the table.
    DELETE FROM outbox.events WHERE id = _id;

    RETURN _id;
END;
$func$;

-- 3. Update event_notifier_detail.queue() if schema exists --------------------
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.schemata
    WHERE schema_name = 'event_notifier_detail'
  ) THEN
    EXECUTE $func$
      CREATE OR REPLACE FUNCTION event_notifier_detail.queue(
          _refid      TEXT,
          _method     BIGINT,
          _endpoint   TEXT,
          _content    TEXT,
          _headers    TEXT[]
      ) RETURNS INTEGER
      LANGUAGE plpgsql
      SECURITY DEFINER
      AS $inner$
      DECLARE
          _id BIGINT;
      BEGIN
          INSERT INTO event_notifier."Notifications"
              ("ReferenceId", "CreatedOn", "State", "Method", "EndPoint", "Content", "Headers")
          VALUES
              (_refId, current_timestamp, 'Pending',
               notifier_detail."spixToMethod"(_method),
               _endPoint, _content, _headers)
          RETURNING "NotificationId" INTO _id;

          INSERT INTO event_notifier."Attempts"
              ("NotificationId", "State", "StartTime")
          VALUES
              (_id, 'Pending', current_timestamp);

          IF notifier_detail."spixToMethod"(_method)::TEXT = 'HttpPost' THEN
              PERFORM outbox.emit(
                  _endPoint,
                  _refId,
                  'NotificationQueued',
                  (_content::jsonb->'value'->'data')
              );
          ELSE
              PERFORM outbox.emit(
                  'notifications.get',
                  _refId,
                  'NotificationQueued',
                  jsonb_build_object(
                      'Method',      notifier_detail."spixToMethod"(_method)::TEXT,
                      'EndPoint',    _endPoint,
                      'Content',     _content,
                      'Headers',     to_jsonb(_headers),
                      'ReferenceId', _refId
                  )
              );
          END IF;

          RETURN _id;
      END;
      $inner$
    $func$;
    RAISE NOTICE 'Patched event_notifier_detail.queue()';
  ELSE
    RAISE NOTICE 'Schema event_notifier_detail not found, skipping patch';
  END IF;
END $$;

-- 4. Update notifier_detail.queue() to also emit an outbox event --------------
CREATE OR REPLACE FUNCTION notifier_detail.queue(
    _refid      TEXT,
    _method     BIGINT,
    _endpoint   TEXT,
    _content    TEXT,
    _headers    TEXT[]
) RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $function$
DECLARE
    _id BIGINT;
BEGIN
    -- Original insert into Notifications
    INSERT INTO notifier."Notifications"
        ("ReferenceId", "CreatedOn", "State", "Method", "EndPoint", "Content", "Headers")
    VALUES
        (_refId, current_timestamp, 'Pending',
         notifier_detail."spixToMethod"(_method),
         _endPoint, _content, _headers)
    RETURNING "NotificationId" INTO _id;

    -- Original insert into Attempts
    INSERT INTO notifier."Attempts"
        ("NotificationId", "State", "StartTime")
    VALUES
        (_id, 'Pending', current_timestamp);

    -- Emit outbox event: route by endpoint (HttpPost) or fixed topic (HttpGet)
    -- For HttpPost: extract inner data payload to match production message format
    -- For HttpGet: emit PascalCase fields that the HTTP sink connector expects
    IF notifier_detail."spixToMethod"(_method)::TEXT = 'HttpPost' THEN
        PERFORM outbox.emit(
            _endPoint,
            _refId,
            'NotificationQueued',
            (_content::jsonb->'value'->'data')
        );
    ELSE
        PERFORM outbox.emit(
            'notifications.get',
            _refId,
            'NotificationQueued',
            jsonb_build_object(
                'Method',      notifier_detail."spixToMethod"(_method)::TEXT,
                'EndPoint',    _endPoint,
                'Content',     _content,
                'Headers',     to_jsonb(_headers),
                'ReferenceId', _refId
            )
        );
    END IF;

    RETURN _id;
END;
$function$;
