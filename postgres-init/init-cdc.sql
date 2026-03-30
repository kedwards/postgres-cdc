-- =============================================================================
-- CDC Initialisation
-- Idempotently creates the publication, replication slot, and sets replica
-- identity required for Debezium / Sequin CDC.
-- Safe to run multiple times.
-- =============================================================================

-- Publication ----------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication WHERE pubname = 'notifications_publication'
  ) THEN
    CREATE PUBLICATION notifications_publication
      FOR TABLE
        event_notifier."Attempts",
        event_notifier."Notifications",
        notifier."Attempts",
        notifier."Config",
        notifier."Notifications";
    RAISE NOTICE 'Created publication notifications_publication';
  ELSE
    RAISE NOTICE 'Publication notifications_publication already exists, skipping';
  END IF;
END $$;

-- Replication slots ---------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_replication_slots WHERE slot_name = 'notifications_slot'
  ) THEN
    PERFORM pg_create_logical_replication_slot('notifications_slot', 'pgoutput');
    RAISE NOTICE 'Created replication slot notifications_slot';
  ELSE
    RAISE NOTICE 'Replication slot notifications_slot already exists, skipping';
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_replication_slots WHERE slot_name = 'notifications_outbox_slot'
  ) THEN
    PERFORM pg_create_logical_replication_slot('notifications_outbox_slot', 'pgoutput');
    RAISE NOTICE 'Created replication slot notifications_outbox_slot';
  ELSE
    RAISE NOTICE 'Replication slot notifications_outbox_slot already exists, skipping';
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_replication_slots WHERE slot_name = 'notifications_post_slot'
  ) THEN
    PERFORM pg_create_logical_replication_slot('notifications_post_slot', 'pgoutput');
    RAISE NOTICE 'Created replication slot notifications_post_slot';
  ELSE
    RAISE NOTICE 'Replication slot notifications_post_slot already exists, skipping';
  END IF;
END $$;

-- Outbox publication (native outbox pattern) --------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication WHERE pubname = 'outbox_publication'
  ) THEN
    CREATE PUBLICATION outbox_publication FOR TABLE outbox.events;
    RAISE NOTICE 'Created publication outbox_publication';
  ELSE
    RAISE NOTICE 'Publication outbox_publication already exists, skipping';
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_replication_slots WHERE slot_name = 'notifications_native_outbox_slot'
  ) THEN
    PERFORM pg_create_logical_replication_slot('notifications_native_outbox_slot', 'pgoutput');
    RAISE NOTICE 'Created replication slot notifications_native_outbox_slot';
  ELSE
    RAISE NOTICE 'Replication slot notifications_native_outbox_slot already exists, skipping';
  END IF;
END $$;

-- Replica identity -----------------------------------------------------------
ALTER TABLE notifier."Notifications" REPLICA IDENTITY FULL;
ALTER TABLE event_notifier."Notifications" REPLICA IDENTITY FULL;
