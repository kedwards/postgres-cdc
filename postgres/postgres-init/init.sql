-- Create database if it doesn't exist
SELECT 'CREATE DATABASE engine_rch'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'engine_rch')\gexec

-- Connect to the database
\c engine_rch

-- Schema -------------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS notifier
  AUTHORIZATION CURRENT_USER;

CREATE SCHEMA IF NOT EXISTS notifier_detail
  AUTHORIZATION CURRENT_USER;

CREATE SCHEMA IF NOT EXISTS ip
  AUTHORIZATION CURRENT_USER;

CREATE SCHEMA IF NOT EXISTS spix
  AUTHORIZATION CURRENT_USER;

-- Enum types ----------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_type t JOIN pg_namespace n ON t.typnamespace = n.oid
    WHERE t.typname = 'State' AND n.nspname = 'notifier'
  ) THEN
    CREATE TYPE notifier."State" AS ENUM ('Pending', 'Succeeded', 'Failed', 'Abandoned');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_type t JOIN pg_namespace n ON t.typnamespace = n.oid
    WHERE t.typname = 'Method' AND n.nspname = 'notifier'
  ) THEN
    CREATE TYPE notifier."Method" AS ENUM ('Email', 'HttpPost', 'HttpGet');
  END IF;
END $$;

-- Sequences -----------------------------------------------------------------
CREATE SEQUENCE IF NOT EXISTS notifier."Attempts_AttemptId_seq";
CREATE SEQUENCE IF NOT EXISTS notifier."Notifications_NotificationId_seq";

-- Trigger function: ip."setLastUpdatedOnToNow" --------------------------------
CREATE OR REPLACE FUNCTION ip."setLastUpdatedOnToNow"()
  RETURNS trigger
  LANGUAGE plpgsql
AS $function$
BEGIN
    NEW."LastUpdatedOn" := now();
    RETURN NEW;
END;
$function$;

-- Helper: spix.return (1 cursor) ----------------------------------------------
CREATE OR REPLACE FUNCTION spix.return(status integer, r1 refcursor)
  RETURNS integer
  LANGUAGE plpgsql
AS $function$
begin
  open r1 for select 1 as "SPIX ignore";
  return status;
end;
$function$;

-- Helper: spix.return (2 cursors) ----------------------------------------------
CREATE OR REPLACE FUNCTION spix.return(status integer, r1 refcursor, r2 refcursor)
  RETURNS integer
  LANGUAGE plpgsql
AS $function$
begin
  open r1 for select 1 as "SPIX ignore";
  open r2 for select 1 as "SPIX ignore";
  return status;
end;
$function$;

-- Table: notifier.Attempts

-- DROP TABLE IF EXISTS notifier."Attempts";

CREATE TABLE IF NOT EXISTS notifier."Attempts"
(
    "AttemptId" bigint NOT NULL DEFAULT nextval('notifier."Attempts_AttemptId_seq"'::regclass),
    "NotificationId" bigint NOT NULL,
    "StartTime" timestamp with time zone,
    "EndTime" timestamp with time zone,
    "State" notifier."State" NOT NULL,
    "Meta" text COLLATE pg_catalog."default",
    "InstanceId" text COLLATE pg_catalog."default",
    "LastUpdatedOn" timestamp with time zone NOT NULL DEFAULT '2023-04-20 22:16:09.663087+00'::timestamp with time zone,
    CONSTRAINT "Attempts_pkey" PRIMARY KEY ("AttemptId")
)

TABLESPACE pg_default;

ALTER TABLE IF EXISTS notifier."Attempts"
    OWNER to CURRENT_USER;

-- Index: Attempts_IX_LastUpdatedOn

-- DROP INDEX IF EXISTS notifier."Attempts_IX_LastUpdatedOn";

CREATE INDEX IF NOT EXISTS "Attempts_IX_LastUpdatedOn"
    ON notifier."Attempts" USING btree
    ("LastUpdatedOn" ASC NULLS LAST)
    WITH (fillfactor=100, deduplicate_items=True)
    TABLESPACE pg_default;
-- Index: Attempts_IX_NotificationId

-- DROP INDEX IF EXISTS notifier."Attempts_IX_NotificationId";

CREATE INDEX IF NOT EXISTS "Attempts_IX_NotificationId"
    ON notifier."Attempts" USING btree
    ("NotificationId" ASC NULLS LAST)
    WITH (fillfactor=100, deduplicate_items=True)
    TABLESPACE pg_default;
-- Index: State_IX_Attempts

-- DROP INDEX IF EXISTS notifier."State_IX_Attempts";

CREATE INDEX IF NOT EXISTS "State_IX_Attempts"
    ON notifier."Attempts" USING btree
    ("State" ASC NULLS LAST)
    WITH (fillfactor=100, deduplicate_items=True)
    TABLESPACE pg_default;

-- Trigger: Attempts_TR_LastUpdatedOn

-- DROP TRIGGER IF EXISTS "Attempts_TR_LastUpdatedOn" ON notifier."Attempts";

CREATE OR REPLACE TRIGGER "Attempts_TR_LastUpdatedOn"
    BEFORE INSERT OR UPDATE 
    ON notifier."Attempts"
    FOR EACH ROW
    EXECUTE FUNCTION ip."setLastUpdatedOnToNow"();

-- Table: notifier.Config

-- DROP TABLE IF EXISTS notifier."Config";

CREATE TABLE IF NOT EXISTS notifier."Config"
(
    "HoldTime" interval NOT NULL,
    "MaxAttempts" bigint NOT NULL,
    "RetryAfter" interval NOT NULL,
    "ConfigId" integer NOT NULL DEFAULT 1,
    CONSTRAINT "Config_pkey" PRIMARY KEY ("ConfigId")
)

TABLESPACE pg_default;

-- Table: notifier.Notifications

-- DROP TABLE IF EXISTS notifier."Notifications";

CREATE TABLE IF NOT EXISTS notifier."Notifications"
(
    "NotificationId" bigint NOT NULL DEFAULT nextval('notifier."Notifications_NotificationId_seq"'::regclass),
    "ReferenceId" text COLLATE pg_catalog."default",
    "CreatedOn" timestamp with time zone NOT NULL,
    "State" notifier."State" NOT NULL,
    "Method" notifier."Method" NOT NULL,
    "EndPoint" text COLLATE pg_catalog."default" NOT NULL,
    "Content" text COLLATE pg_catalog."default",
    "Headers" text[] COLLATE pg_catalog."default",
    "LastUpdatedOn" timestamp with time zone NOT NULL DEFAULT '2023-04-20 22:16:09.663087+00'::timestamp with time zone,
    CONSTRAINT "Notifications_pkey" PRIMARY KEY ("NotificationId")
)

TABLESPACE pg_default;

-- Index: Notifications_IX_LastUpdatedOn

-- DROP INDEX IF EXISTS notifier."Notifications_IX_LastUpdatedOn";

CREATE INDEX IF NOT EXISTS "Notifications_IX_LastUpdatedOn"
    ON notifier."Notifications" USING btree
    ("LastUpdatedOn" ASC NULLS LAST)
    WITH (fillfactor=100, deduplicate_items=True)
    TABLESPACE pg_default;
-- Index: Notifications_IX_ReferenceId

-- DROP INDEX IF EXISTS notifier."Notifications_IX_ReferenceId";

CREATE INDEX IF NOT EXISTS "Notifications_IX_ReferenceId"
    ON notifier."Notifications" USING btree
    ("ReferenceId" COLLATE pg_catalog."default" ASC NULLS LAST)
    WITH (fillfactor=100, deduplicate_items=True)
    TABLESPACE pg_default;

-- Trigger: Notifications_TR_LastUpdatedOn

-- DROP TRIGGER IF EXISTS "Notifications_TR_LastUpdatedOn" ON notifier."Notifications";

CREATE OR REPLACE TRIGGER "Notifications_TR_LastUpdatedOn"
    BEFORE INSERT OR UPDATE 
    ON notifier."Notifications"
    FOR EACH ROW
    EXECUTE FUNCTION ip."setLastUpdatedOnToNow"();

-- Foreign key: Attempts → Notifications (deferred until both tables exist)
ALTER TABLE notifier."Attempts"
  ADD CONSTRAINT "Attempts_FK_Notifications"
  FOREIGN KEY ("NotificationId")
  REFERENCES notifier."Notifications" ("NotificationId")
  MATCH SIMPLE ON UPDATE NO ACTION ON DELETE NO ACTION;

-- FUNCTION: notifier.callback(bigint, boolean)

-- DROP FUNCTION IF EXISTS notifier.callback(bigint, boolean);

CREATE OR REPLACE FUNCTION notifier.callback(
	_id bigint,
	_succeeded boolean)
    RETURNS void
    LANGUAGE 'plpgsql'
    COST 100
    VOLATILE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
declare
  _notification notifier."Notifications"%rowtype;
begin

  if (_succeeded)
  then
    return;
  end if;

  -- Find the notification row.
  select
    *
  into
    _notification
  from
    notifier."Notifications"
  where
    "NotificationId" = _id;

  if (not found)
  then
    raise warning 'Failure callback called with non-existent notification %',
      _id;
    return;
  end if;

  raise notice 'Notification failure:  id=%, reference=%, endpoint=%',
    _id, _notification."ReferenceId", _notification."EndPoint";

end;
$BODY$;

-- FUNCTION: notifier.get(text)

-- DROP FUNCTION IF EXISTS notifier.get(text);

CREATE OR REPLACE FUNCTION notifier.get(
	_instanceid text)
    RETURNS integer
    LANGUAGE 'plpgsql'
    COST 100
    VOLATILE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
declare
  _r1 refcursor := 'SPIX 1';
  _r2 refcursor := 'SPIX 2';
  _row notifier."Notifications"%rowtype;
  _attemptId bigint;
  _id bigint;

begin

  -- First, make sure we have a clean state of attempts.  Mark any that don't
  -- have responses from their instances as abandoned.
  begin
    -- Clean stuff up.
    for _id in
    update notifier."Attempts"
    set
      "State" = 'Abandoned'
    where
      "State" = 'Pending'
      and "EndTime" is not null
      and "EndTime" <= current_timestamp
    returning
      "NotificationId"
    loop
      perform notifier_detail."resolveAttempts"(_id);
    end loop;

    -- Select the next attempt (i.e. the oldest one that is still pending).
    select
      "AttemptId",
      "NotificationId"
    into
      _attemptId,
      _id
    from
      notifier."Attempts"
    where
      "State" = 'Pending'
      and "InstanceId" is null
      and "StartTime" <= current_timestamp
    order by
      "StartTime"
    limit 1
    for update -- prevent another instance from grabbing the same one
    skip locked; -- skip anything any other instance may be trying to get  

    if (not found)
    then
      return spix.return(2 /* NothingPending */, _r1, _r2);
    end if;

    select
      *
    into
      _row
    from
      notifier."Notifications"
    where
      "NotificationId" = _id;

    -- Update the one that we're returning as started by this instance.  Also
    -- set the end time as when we should release the attempt if there is no
    -- response.
    update notifier."Attempts"
    set
      "StartTime" = current_timestamp,
      "EndTime"
      = current_timestamp + (select "HoldTime" from notifier."Config"),
      "InstanceId" = _instanceId
    where
      "AttemptId" = _attemptId;
  end;

  -- Return the info
  open _r1 for
  select
    _id as "Id",
    _attemptId as "AttemptId",
    notifier_detail."methodToSpix"(_row."Method") as "Method",
    _row."Content" as "Content",
    _row."EndPoint" as "EndPoint",
    _row."CreatedOn" as "CreatedOn";

  open _r2 for
  select
    unnest(_row."Headers") as "Header";

  return 0;

end;
$BODY$;

-- FUNCTION: notifier.getInfo(bigint)

-- DROP FUNCTION IF EXISTS notifier."getInfo"(bigint);

CREATE OR REPLACE FUNCTION notifier."getInfo"(
	_id bigint)
    RETURNS integer
    LANGUAGE 'plpgsql'
    COST 100
    VOLATILE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
declare
  _r1 refcursor := 'SPIX 1';
  _row notifier."Notifications"%rowtype;
  _attempt notifier."Attempts"%rowtype;
  _count bigint;
  _i bigint;

begin

  -- Make sure we are in a clean state.
  begin
    -- Clean stuff up.
    for _i in
    update notifier."Attempts"
    set
      "State" = 'Abandoned'
    where
      "State" = 'Pending'
      and "EndTime" is not null
      and "EndTime" <= current_timestamp
    returning
      "NotificationId"
    loop
      perform notifier_detail."resolveAttempts"(_i);
    end loop;
  end;

  -- Get the notification info
  select
    *
  into
    _row
  from
    notifier."Notifications"
  where
    "NotificationId" = _id;

  if (not found)
  then
    return spix.return(2 /* NotFound */, _r1);
  end if;

  -- Get the number of attempts made, but not ones that are pending.
  select
    count(*)
  into
    _count
  from
    notifier."Attempts"
  where
    "NotificationId" = _row."NotificationId"
    and "State" != 'Pending';

  -- Get the information about the last attempt.. even if pending.  We use
  -- this to get the end time and meta data.
  select
    *
  into
    _attempt
  from
    notifier."Attempts"
  where
    "NotificationId" = _id
  order by
    "StartTime" desc
  limit 1;

  -- Return the info
  open _r1 for
  select
    notifier_detail."stateToSpix"(_row."State") as "State",
    _count as "Attempts",
    _attempt."EndTime" as "EndTime",
    _attempt."Meta" as "Meta";

  return 0;

end;
$BODY$;

-- FUNCTION: notifier.queue(text, bigint, text, text, text[])

-- DROP FUNCTION IF EXISTS notifier.queue(text, bigint, text, text, text[]);

CREATE OR REPLACE FUNCTION notifier.queue(
	_refid text,
	_method bigint,
	_endpoint text,
	_content text,
	_headers text[])
    RETURNS integer
    LANGUAGE 'plpgsql'
    COST 100
    VOLATILE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
declare
  _r1 refcursor := 'SPIX 1';
  _id bigint;

begin

  _id := notifier_detail."queue"(_refId, _method, _endPoint,
                                 _content, _headers);
  
  open _r1 for
  select
    _id as "Id";

  return 0;

end;
$BODY$;

-- FUNCTION: notifier.resendNotification(text)

-- DROP FUNCTION IF EXISTS notifier."resendNotification"(text);

CREATE OR REPLACE FUNCTION notifier."resendNotification"(
	_reference text)
    RETURNS void
    LANGUAGE 'plpgsql'
    COST 100
    VOLATILE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
declare
  _notificationId bigint;
begin

  select max("NotificationId")
  into _notificationId
  from notifier."Notifications"
  where "ReferenceId" = _reference;
  
  if (not found)
  then
    raise exception 'Could not find notification with reference=%', _reference;
  end if;
  
  update notifier."Notifications" 
  set "State" = 'Pending' 
  where "NotificationId" = _notificationId;
  
  insert into notifier."Attempts" 
  ( "NotificationId", "StartTime", "State" ) 
  values (_notificationId, now(), 'Pending');

  raise info 'OK; NotificationId=%', _notificationId;
end;
$BODY$;

-- FUNCTION: notifier.update(bigint, bigint, text)

-- DROP FUNCTION IF EXISTS notifier.update(bigint, bigint, text);

CREATE OR REPLACE FUNCTION notifier.update(
	_attemptid bigint,
	_stateraw bigint,
	_meta text)
    RETURNS integer
    LANGUAGE 'plpgsql'
    COST 100
    VOLATILE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
declare
  _id bigint;
  _state notifier."State";
  _count bigint;
  _maxAttempts bigint;
  _retryAfter interval;

begin

  _state := notifier_detail."spixToState"(_stateRaw);
  if (_state != 'Succeeded' and _state != 'Failed')
  then
    raise exception 'Invalid input state=%', _state;
  end if;

  -- Update the attempt.
  update notifier."Attempts"
  set
    "EndTime" = current_timestamp,
    "State" = _state,
    "Meta" = _meta
  where
    "AttemptId" = _attemptId
  returning
    "NotificationId"
  into
    _id;

  if (not found)
  then
    return 2; -- NotFound
  end if;

  if (_state = 'Succeeded')
  then
    update notifier."Notifications"
    set
      "State" = 'Succeeded'
    where
      "NotificationId" = _id;
    perform notifier."callback"(_id, true);
  else
    perform notifier_detail."resolveAttempts"(_id);
  end if;

  -- Done
  return 0;
  
end;
$BODY$;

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
        notifier."Attempts",
        notifier."Config",
        notifier."Notifications";
    RAISE NOTICE 'Created publication notifications_publication';
  ELSE
    RAISE NOTICE 'Publication notifications_publication already exists, skipping';
  END IF;
END $$;

-- Replication slot -----------------------------------------------------------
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

-- Replica identity -----------------------------------------------------------
ALTER TABLE notifier."Notifications" REPLICA IDENTITY FULL;

-- FUNCTION: notifier_detail.methodToSpix(notifier."Method")

-- DROP FUNCTION IF EXISTS notifier_detail."methodToSpix"(notifier."Method");

CREATE OR REPLACE FUNCTION notifier_detail."methodToSpix"(
	_state notifier."Method")
    RETURNS bigint
    LANGUAGE 'plpgsql'
    COST 100
    IMMUTABLE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
begin
  -- Switch on the given _state, and return the appropriate SPIX int.
  case _state    
    when 'Email'       then return 0;
    when 'HttpPost'    then return 1;
    when 'HttpGet'     then return 2;
    else raise exception invalid_parameter_value;
  end case;

end;
$BODY$;

-- FUNCTION: notifier_detail.queue(text, bigint, text, text, text[])

-- DROP FUNCTION IF EXISTS notifier_detail.queue(text, bigint, text, text, text[]);

CREATE OR REPLACE FUNCTION notifier_detail.queue(
	_refid text,
	_method bigint,
	_endpoint text,
	_content text,
	_headers text[])
    RETURNS integer
    LANGUAGE 'plpgsql'
    COST 100
    VOLATILE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
declare
  _id bigint;

begin

  -- Simply insert a row
  insert into notifier."Notifications"
    ("ReferenceId",
     "CreatedOn",
     "State",
     "Method",
     "EndPoint",
     "Content",
     "Headers")
  values
    (_refId,
     current_timestamp,
     'Pending',
     notifier_detail."spixToMethod"(_method),
     _endPoint,
     _content,
     _headers)
  returning
    "NotificationId"
  into
    _id;

  -- Add a pending attempt
  insert into notifier."Attempts"
    ("NotificationId",
     "State",
     "StartTime")
  values
    (_id,
     'Pending',
     current_timestamp);
  
  return _id;

end;
$BODY$;

-- FUNCTION: notifier_detail.resolveAttempts(bigint)

-- DROP FUNCTION IF EXISTS notifier_detail."resolveAttempts"(bigint);

CREATE OR REPLACE FUNCTION notifier_detail."resolveAttempts"(
	_id bigint)
    RETURNS void
    LANGUAGE 'plpgsql'
    COST 100
    VOLATILE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
declare
  _count bigint;
  _maxAttempts bigint;
  _retryAfter interval;

begin
  
  -- Only count failed attempts.  Abandoned attempts don't count here.
  select
    count(*)
  into
    _count
  from
    notifier."Attempts"
  where
    "NotificationId" = _id
    and "State" = 'Failed';

  select
    "MaxAttempts",
    "RetryAfter"
  into
    _maxAttempts,
    _retryAfter
  from
    notifier."Config";

  -- If we haven't exceeded the max number of attempts, schedule another
  -- one.
  if (_count >= _maxAttempts)
  then
    -- All attempts failed, so the notification is failed.
    update notifier."Notifications"
    set
      "State" = 'Failed'
    where
      "NotificationId" = _id;
    perform notifier."callback"(_id, false);
  else
    -- We can schedule another attempt.
    insert into notifier."Attempts"
      ("NotificationId",
       "State",
       "StartTime"
       )
    values
      (_id,
       'Pending',
       -- We want the next attempt to be scheduled for RetryAfter after the
       -- end of the last attempt.
       coalesce((select max("EndTime")
                 from notifier."Attempts" where "NotificationId" = _id),
                  current_timestamp) + _retryAfter);
  end if;

end;
$BODY$;

-- FUNCTION: notifier_detail.spixToMethod(bigint)

-- DROP FUNCTION IF EXISTS notifier_detail."spixToMethod"(bigint);

CREATE OR REPLACE FUNCTION notifier_detail."spixToMethod"(
	_spixint bigint)
    RETURNS notifier."Method"
    LANGUAGE 'plpgsql'
    COST 100
    IMMUTABLE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
begin

  -- Null is easy
  if (_spixInt is null)
  then
    return null;
  end if;

  case _spixInt
    when 0 then return 'Email';
    when 1 then return 'HttpPost';
    when 2 then return 'HttpGet';      
    else raise exception invalid_parameter_value;
  end case;

end;
$BODY$;

-- FUNCTION: notifier_detail.spixToState(bigint)

-- DROP FUNCTION IF EXISTS notifier_detail."spixToState"(bigint);

CREATE OR REPLACE FUNCTION notifier_detail."spixToState"(
	_spixint bigint)
    RETURNS notifier."State"
    LANGUAGE 'plpgsql'
    COST 100
    IMMUTABLE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
begin

  -- Null is easy
  if (_spixInt is null)
  then
    return null;
  end if;

  case _spixInt
    when 0 then return 'Pending';
    when 1 then return 'Succeeded';
    when 2 then return 'Failed'; 
    when 3 then return 'Abandoned';           
    else raise exception invalid_parameter_value;
  end case;

end;
$BODY$;

-- FUNCTION: notifier_detail.stateToSpix(notifier."State")

-- DROP FUNCTION IF EXISTS notifier_detail."stateToSpix"(notifier."State");

CREATE OR REPLACE FUNCTION notifier_detail."stateToSpix"(
	_state notifier."State")
    RETURNS bigint
    LANGUAGE 'plpgsql'
    COST 100
    IMMUTABLE SECURITY DEFINER PARALLEL UNSAFE
AS $BODY$
begin
  -- Switch on the given _state, and return the appropriate SPIX int.
  case _state    
    when 'Pending'       then return 0;
    when 'Succeeded'     then return 1;
    when 'Failed'        then return 2;
    when 'Abandoned'     then return 3;
    else raise exception invalid_parameter_value;
  end case;

end;
$BODY$;
