--
-- PostgreSQL database dump
--

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS unaccent WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS pg_trgm WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS fuzzystrmatch WITH SCHEMA public;

--
-- Name: api; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA api;

--
-- Name: auth; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA auth;

--
-- Name: music; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA music;

--
-- Name: cisac_society_code; Type: DOMAIN; Schema: music; Owner: -
--

CREATE DOMAIN music.cisac_society_code AS text
	CONSTRAINT cisac_code_format CHECK ((VALUE ~ '^[0-9]{3}$'::text));

--
-- Name: copyright_status; Type: TYPE; Schema: music; Owner: -
--

CREATE TYPE music.copyright_status AS (
	number text,
	registered_on date,
	source text,
	source_title text,
	conflict text,
	claimant text
);

--
-- Name: TYPE copyright_status; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TYPE music.copyright_status IS 'A record''s copyright registration as it applies: number and registered_on; source is own (its Copyright tab), document (an attached Copyright Registration document) or release (a release the recording is on); source_title names that document or release; conflict lists attached registration numbers that differ from the record''s own; claimant names who the registration is in, from the same source as the number.';

--
-- Name: email_address; Type: DOMAIN; Schema: music; Owner: -
--

CREATE DOMAIN music.email_address AS text
	CONSTRAINT email_format CHECK ((VALUE ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'::text));

--
-- Name: ipi_valid(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.ipi_valid(p text) RETURNS boolean
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    AS $_$
  SELECT p ~ '^[0-9]{9,11}$'
     AND (SELECT CASE WHEN s = 0 THEN 0 ELSE (101 - s) % 100 END
            FROM (SELECT sum(substr(lpad(p, 11, '0'), i, 1)::int * (11 - i)) % 101 AS s
                    FROM generate_series(1, 9) i) x)
         = right(lpad(p, 11, '0'), 2)::int
$_$;

--
-- Name: FUNCTION ipi_valid(p text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.ipi_valid(p text) IS 'True for an IPI name number whose last two digits are its check: padded to 11 digits, the first nine weighted 10 down to 2, summed modulo 101, the check is (101 - sum) mod 100, or 00 when the sum is 0. Shorter numbers are ones with leading zeros dropped.';

--
-- Name: ipi_name_number; Type: DOMAIN; Schema: music; Owner: -
--

CREATE DOMAIN music.ipi_name_number AS text
	CONSTRAINT ipi_check_digit CHECK (music.ipi_valid(VALUE))
	CONSTRAINT ipi_format CHECK ((VALUE ~ '^[0-9]{9,11}$'::text));

--
-- Name: isni_valid(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.isni_valid(p text) RETURNS boolean
    LANGUAGE plpgsql IMMUTABLE PARALLEL SAFE
    AS $_$
DECLARE
  t integer := 0;
  r integer;
BEGIN
  IF p !~ '^[0-9]{15}[0-9X]$' THEN
    RETURN false;
  END IF;
  FOR i IN 1..15 LOOP
    t := (t + substr(p, i, 1)::int) * 2;
  END LOOP;
  r := (12 - t % 11) % 11;
  RETURN right(p, 1) = CASE WHEN r = 10 THEN 'X' ELSE r::text END;
END;
$_$;

--
-- Name: FUNCTION isni_valid(p text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.isni_valid(p text) IS 'True for an ISNI whose last character is its ISO 27729 check character (MOD 11-2, as ORCID): X stands for 10.';

--
-- Name: isni_number; Type: DOMAIN; Schema: music; Owner: -
--

CREATE DOMAIN music.isni_number AS text
	CONSTRAINT isni_check_digit CHECK (music.isni_valid(VALUE))
	CONSTRAINT isni_format CHECK ((VALUE ~ '^[0-9]{15}[0-9X]$'::text));

--
-- Name: iso_3166_alpha2; Type: DOMAIN; Schema: music; Owner: -
--

CREATE DOMAIN music.iso_3166_alpha2 AS text
	CONSTRAINT alpha2_format CHECK ((VALUE ~ '^[A-Z]{2}$'::text));

--
-- Name: iso_4217_code; Type: DOMAIN; Schema: music; Owner: -
--

CREATE DOMAIN music.iso_4217_code AS text
	CONSTRAINT iso_4217_format CHECK ((VALUE ~ '^[A-Z]{3}$'::text));

--
-- Name: DOMAIN iso_4217_code; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON DOMAIN music.iso_4217_code IS 'ISO 4217 currency code, such as USD, EUR or GBP.';

--
-- Name: iso_639_code; Type: DOMAIN; Schema: music; Owner: -
--

CREATE DOMAIN music.iso_639_code AS text
	CONSTRAINT iso_639_format CHECK ((VALUE ~ '^[a-z]{2,3}$'::text));

--
-- Name: isrc; Type: DOMAIN; Schema: music; Owner: -
--

CREATE DOMAIN music.isrc AS text
	CONSTRAINT isrc_format CHECK ((VALUE ~ '^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$'::text));

--
-- Name: iswc_valid(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.iswc_valid(p text) RETURNS boolean
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    AS $_$
  SELECT p ~ '^T[0-9]{10}$'
     AND (10 - (1 + (SELECT sum(i * substr(p, 1 + i, 1)::int)
                       FROM generate_series(1, 9) i)) % 10) % 10
         = right(p, 1)::int
$_$;

--
-- Name: FUNCTION iswc_valid(p text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.iswc_valid(p text) IS 'True for T plus nine digits and a correct check digit (ISO 15707: 1 plus each digit times its position, check digit makes the sum a multiple of 10).';

--
-- Name: iswc; Type: DOMAIN; Schema: music; Owner: -
--

CREATE DOMAIN music.iswc AS text
	CONSTRAINT iswc_check_digit CHECK (music.iswc_valid(VALUE))
	CONSTRAINT iswc_format CHECK ((VALUE ~ '^T[0-9]{10}$'::text));

--
-- Name: web_url; Type: DOMAIN; Schema: music; Owner: -
--

CREATE DOMAIN music.web_url AS text
	CONSTRAINT url_format CHECK ((VALUE ~ '^https?://[^[:space:]]+$'::text));

--
-- Name: accept_invite(text, text); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.accept_invite(token text, pass text) RETURNS json
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'public'
    AS $$
DECLARE
  _invite music.user_invite;
  _user uuid;
BEGIN
  SELECT * INTO _invite
    FROM music.user_invite i
   WHERE i.token_hash = sha256(convert_to(accept_invite.token, 'UTF8'))
     AND i.accepted_at IS NULL
     AND i.expires_at > now()
     FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'This invite link is no longer valid. Ask for a new one.'
      USING ERRCODE = 'invalid_password';
  END IF;

  IF length(coalesce(accept_invite.pass, '')) < 10 THEN
    RAISE EXCEPTION 'Choose a password of at least 10 characters.'
      USING ERRCODE = 'check_violation';
  END IF;

  IF EXISTS (SELECT 1 FROM music.user_account u WHERE lower(u.email) = lower(_invite.email)) THEN
    RAISE EXCEPTION '% already has a login. Sign in with it, or ask the site admin.', _invite.email
      USING ERRCODE = 'unique_violation';
  END IF;

  INSERT INTO music.user_account (account_id, email, password_hash, role_id)
  VALUES (_invite.account_id, _invite.email,
          crypt(accept_invite.pass, gen_salt('bf', 10)), _invite.role_id)
  RETURNING id INTO _user;

  UPDATE music.user_invite SET accepted_at = now() WHERE id = _invite.id;

  RETURN auth.session(_user);
END;
$$;

--
-- Name: FUNCTION accept_invite(token text, pass text); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.accept_invite(token text, pass text) IS 'Turns a valid invite link into a user with the invited role, sets their password and signs them in. Owner rights because the person is not signed in yet.';

--
-- Name: account_invite_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.account_invite_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _token text := encode(public.gen_random_bytes(32), 'hex');
  _id uuid;
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.user_invite WHERE id = OLD.id;
    RETURN OLD;
  END IF;

  IF TG_OP = 'INSERT' THEN
    NEW.email := lower(btrim(NEW.email));
    IF EXISTS (SELECT 1 FROM music.user_account u WHERE lower(u.email) = NEW.email) THEN
      RAISE EXCEPTION '% is already a user of this account.', NEW.email
        USING ERRCODE = 'unique_violation';
    END IF;
    IF EXISTS (SELECT 1 FROM music.user_invite i
                WHERE lower(i.email) = NEW.email AND i.accepted_at IS NULL) THEN
      RAISE EXCEPTION 'An invite to % is already open. Resend it instead.', NEW.email
        USING ERRCODE = 'unique_violation';
    END IF;
    INSERT INTO music.user_invite (email, role_id, token_hash)
    VALUES (NEW.email, NEW.role_id, sha256(convert_to(_token, 'UTF8')))
    RETURNING id INTO _id;
  ELSE
    IF NOT coalesce(NEW.resend, false) THEN
      RAISE EXCEPTION 'An invite can only be resent or cancelled.';
    END IF;
    IF OLD.accepted_at IS NOT NULL THEN
      RAISE EXCEPTION 'This invite was already accepted.';
    END IF;
    UPDATE music.user_invite
       SET token_hash = sha256(convert_to(_token, 'UTF8')),
           sent_at = now(),
           expires_at = now() + interval '7 days'
     WHERE id = OLD.id;
    _id := OLD.id;
  END IF;

  PERFORM music.send_invite(_id, _token);

  SELECT v.id, v.email, v.role_id, v.created_at, v.sent_at, v.expires_at, v.accepted_at, v.status, false
    INTO NEW.id, NEW.email, NEW.role_id, NEW.created_at, NEW.sent_at, NEW.expires_at, NEW.accepted_at, NEW.status, NEW.resend
    FROM api.account_invite v WHERE v.id = _id;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION account_invite_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.account_invite_write() IS 'Runs as the signed-in user, so row security and the users.manage permission apply. Each send makes a new link code; an older link stops working.';

--
-- Name: account_mail_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.account_mail_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.account_mail WHERE account_id = OLD.id;
    RETURN OLD;
  END IF;
  IF TG_OP = 'INSERT' THEN
    INSERT INTO music.account_mail (account_id, from_name, from_address, smtp_host, smtp_port, smtp_security, smtp_username)
    VALUES (music.current_account(), nullif(btrim(NEW.from_name), ''), NEW.from_address, btrim(NEW.smtp_host),
            coalesce(NEW.smtp_port, 587), coalesce(NEW.smtp_security, 'starttls'), btrim(NEW.smtp_username));
    NEW.id := music.current_account();
    NEW.password_set := false;
    RETURN NEW;
  END IF;
  UPDATE music.account_mail
     SET from_name = nullif(btrim(NEW.from_name), ''),
         from_address = NEW.from_address,
         smtp_host = btrim(NEW.smtp_host),
         smtp_port = coalesce(NEW.smtp_port, 587),
         smtp_security = coalesce(NEW.smtp_security, 'starttls'),
         smtp_username = btrim(NEW.smtp_username)
   WHERE account_id = OLD.id;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION account_mail_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.account_mail_write() IS 'Saves the signed-in account''s sending service. Runs as the signed-in user, so row security and the settings.edit trigger apply.';

--
-- Name: account_role_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.account_role_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _id integer;
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM music.delete_account_role(OLD.id);
    RETURN OLD;
  END IF;

  IF TG_OP = 'INSERT' THEN
    INSERT INTO music.account_role (name, description)
    VALUES (btrim(NEW.name), btrim(NEW.description))
    RETURNING id INTO _id;
  ELSE
    UPDATE music.account_role
       SET name = btrim(NEW.name), description = btrim(NEW.description)
     WHERE id = OLD.id;
    _id := OLD.id;
  END IF;

  IF NEW.permission_ids IS NOT NULL THEN
    DELETE FROM music.account_role_permission rp
     WHERE rp.role_id = _id AND rp.permission_id <> ALL (NEW.permission_ids);
    INSERT INTO music.account_role_permission (role_id, permission_id)
    SELECT _id, p FROM unnest(NEW.permission_ids) p
    ON CONFLICT DO NOTHING;
  END IF;

  SELECT v.id, v.name, v.description, v.permission_ids
    INTO NEW.id, NEW.name, NEW.description, NEW.permission_ids
    FROM api.account_role v WHERE v.id = _id;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION account_role_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.account_role_write() IS 'Runs as the signed-in user; the site admin triggers on the role tables refuse anyone else. permission_ids replaces the role''s permissions when given.';

--
-- Name: account_storage_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.account_storage_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _acct uuid;
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.account_storage WHERE account_id = OLD.account_id;
    RETURN OLD;
  END IF;

  IF TG_OP = 'INSERT' THEN
    _acct := coalesce(NEW.account_id, music.current_account());

    INSERT INTO music.account_storage
      (account_id, kind, endpoint, region, bucket, base_path,
       public_base_url, access_key_id, notes)
    VALUES (_acct,
            coalesce(NEW.kind, 'local'),
            NEW.endpoint, NEW.region, NEW.bucket, NEW.base_path,
            NEW.public_base_url, NEW.access_key_id, NEW.notes);

    NEW.account_id := _acct;
    NEW.key_set := false;
    RETURN NEW;
  END IF;

  UPDATE music.account_storage
     SET kind            = coalesce(NEW.kind, 'local'),
         endpoint        = NEW.endpoint,
         region          = NEW.region,
         bucket          = NEW.bucket,
         base_path       = NEW.base_path,
         public_base_url = NEW.public_base_url,
         access_key_id   = NEW.access_key_id,
         notes           = NEW.notes
   WHERE account_id = OLD.account_id;

  NEW.account_id := OLD.account_id;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION account_storage_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.account_storage_write() IS 'Runs as the signed-in user, so row security limits every write to that account.';

--
-- Name: account_user_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.account_user_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.user_account WHERE id = OLD.id;
    RETURN OLD;
  END IF;

  UPDATE music.user_account SET role_id = NEW.role_id WHERE id = OLD.id;
  SELECT u.role_id INTO NEW.role_id FROM music.user_account u WHERE u.id = OLD.id;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION account_user_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.account_user_write() IS 'Runs as the signed-in user, so row security and the users.manage permission apply.';

--
-- Name: artist_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.artist_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _id integer;
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.artist WHERE id = OLD.id;
    RETURN OLD;
  END IF;

  IF TG_OP = 'INSERT' THEN
    INSERT INTO music.artist (name, sort_name, kind, isni, notes)
    VALUES (btrim(NEW.name),
            nullif(btrim(coalesce(NEW.sort_name, '')), ''),
            coalesce(nullif(NEW.kind, ''), 'person'),
            nullif(btrim(coalesce(NEW.isni_own, '')), ''),
            NEW.notes)
    RETURNING id INTO _id;
  ELSE
    UPDATE music.artist
       SET name      = btrim(NEW.name),
           sort_name = nullif(btrim(coalesce(NEW.sort_name, '')), ''),
           kind      = coalesce(nullif(NEW.kind, ''), 'person'),
           isni      = nullif(btrim(coalesce(NEW.isni_own, '')), ''),
           notes     = NEW.notes
     WHERE id = OLD.id;
    _id := OLD.id;
  END IF;

  DELETE FROM music.artist_member m
   WHERE m.artist_id = _id
     AND m.contact_id NOT IN (
           SELECT (x->>'contact_id')::integer
             FROM jsonb_array_elements(coalesce(NEW.members,'[]')) x
            WHERE x->>'contact_id' IS NOT NULL);

  INSERT INTO music.artist_member (artist_id, contact_id, begin_date,
                                   end_date, notes)
  SELECT _id, (x->>'contact_id')::integer,
         nullif(x->>'begin_date','')::date,
         nullif(x->>'end_date','')::date,
         nullif(x->>'notes','')
    FROM jsonb_array_elements(coalesce(NEW.members,'[]')) x
   WHERE x->>'contact_id' IS NOT NULL
      ON CONFLICT (artist_id, contact_id) DO UPDATE
         SET begin_date = EXCLUDED.begin_date,
             end_date   = EXCLUDED.end_date,
             notes      = EXCLUDED.notes;

  NEW.id := _id;
  SELECT a.name, a.sort_name, a.kind, a.created_at, a.updated_at
    INTO NEW.name, NEW.sort_name, NEW.kind, NEW.created_at, NEW.updated_at
    FROM music.artist a WHERE a.id = _id;

  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION artist_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.artist_write() IS 'Runs as the signed-in user, so row security limits every write to that account.';

--
-- Name: ask_notes(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.ask_notes() RETURNS json
    LANGUAGE sql STABLE
    SET search_path TO 'api', 'pg_temp'
    AS $$
  SELECT coalesce(json_agg(note ORDER BY added_at, id), '[]')
    FROM (SELECT note, added_at, id FROM ask_correction WHERE active ORDER BY added_at DESC, id DESC LIMIT 200) c
$$;

--
-- Name: FUNCTION ask_notes(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.ask_notes() IS 'ask-db (#71): the account''s newest 200 active corrections, oldest first, sent to the model with every question.';

--
-- Name: ask_run(text, jsonb, integer); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.ask_run(query text, settings jsonb DEFAULT '{}'::jsonb, max_rows integer DEFAULT 1000) RETURNS json
    LANGUAGE plpgsql STABLE
    SET search_path TO 'api', 'pg_temp'
    SET "request.headers" TO '{}'
    SET "request.cookies" TO '{}'
    AS $_$
DECLARE
  claims text := current_setting('request.jwt.claims', true);
  who name := current_user;
  stmt text := regexp_replace(btrim(query), '[;[:space:]]+$', '');
  n int := least(greatest(coalesce(max_rows, 1000), 1), 10000);
  placeholder text;
  result_rows json;
BEGIN
  IF current_setting('transaction_read_only') <> 'on' THEN
    RAISE EXCEPTION 'ask_run only runs in a read-only transaction' USING ERRCODE = '25006';
  END IF;
  FOR placeholder IN SELECT DISTINCT m[1] FROM regexp_matches(stmt, '\{\{([a-z0-9_]+)\}\}', 'gi') AS m LOOP
    IF settings IS NULL OR NOT settings ? placeholder THEN
      RAISE EXCEPTION 'No value for {{%}}', placeholder USING ERRCODE = '22023';
    END IF;
    stmt := replace(stmt, '{{' || placeholder || '}}', quote_nullable(settings ->> placeholder));
  END LOOP;
  EXECUTE format(E'SELECT coalesce(json_agg(r), ''[]'') FROM (SELECT row_to_json(q) AS r FROM (%s\n) q LIMIT %s) x',
                 stmt, n + 1) INTO result_rows;
  IF current_setting('request.jwt.claims', true) IS DISTINCT FROM claims OR current_user <> who THEN
    RAISE EXCEPTION 'The query changed who is asking' USING ERRCODE = '42501';
  END IF;
  RETURN json_build_object(
    'columns', coalesce((SELECT json_agg(e.key ORDER BY e.i) FROM json_each(result_rows -> 0) WITH ORDINALITY e(key, value, i)), '[]'),
    'rows', coalesce((SELECT json_agg((SELECT json_agg(e.value ORDER BY e.i)
                                         FROM json_each(r.value) WITH ORDINALITY e(key, value, i)) ORDER BY r.i)
                        FROM json_array_elements(result_rows) WITH ORDINALITY r(value, i) WHERE r.i <= n), '[]'),
    'truncated', json_array_length(result_rows) > n);
END
$_$;

--
-- Name: FUNCTION ask_run(query text, settings jsonb, max_rows integer); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.ask_run(query text, settings jsonb, max_rows integer) IS 'ask-db (#71): runs one query read-only as the caller, so row security keeps it to their account; {{name}} placeholders are filled from settings, quoted. Returns columns, rows and truncated. The request''s headers and cookies read as empty while it runs, so a query can''t read the caller''s token, and it refuses if the query changed the claims or the role.';

--
-- Name: ask_schema(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.ask_schema() RETURNS json
    LANGUAGE sql STABLE
    SET search_path TO 'api', 'pg_temp'
    AS $$
  SELECT coalesce(json_agg(json_build_object(
           'name', c.relname,
           'kind', CASE WHEN c.relkind IN ('v', 'm') THEN 'view' ELSE 'table' END,
           'comment', coalesce(obj_description(c.oid, 'pg_class'), obj_description(t.oid, 'pg_class')),
           'columns', (SELECT json_agg(json_build_object('name', a.attname, 'type', format_type(a.atttypid, a.atttypmod),
                                                        'comment', coalesce(col_description(c.oid, a.attnum),
                                                                            (SELECT col_description(t.oid, ta.attnum) FROM pg_attribute ta
                                                                              WHERE ta.attrelid = t.oid AND ta.attname = a.attname))) ORDER BY a.attnum)
                         FROM pg_attribute a
                        WHERE a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
                          AND has_column_privilege(c.oid, a.attnum, 'SELECT')))
           ORDER BY c.relname), '[]')
    FROM pg_class c
    LEFT JOIN pg_class t ON t.relname = c.relname AND t.relnamespace = 'music'::regnamespace AND t.relkind IN ('r', 'p')
   WHERE c.relnamespace = current_schema()::text::regnamespace
     AND c.relkind IN ('r', 'v', 'm', 'p', 'f')
     AND c.relname NOT IN ('ask_saved', 'ask_correction', 'account_user', 'account_invite', 'account_mail',
                           'account_storage', 'account_setting', 'site_account', 'site_setting', 'user_preference',
                           'pitch_setting', 'account_role', 'permission')
     AND has_table_privilege(c.oid, 'SELECT')
$$;

--
-- Name: FUNCTION ask_schema(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.ask_schema() IS 'ask-db (#71): the api views the caller can read, with their columns and COMMENT ON descriptions (the music table''s where the view has none), for the model that writes the query. Users, invites, mail and storage settings, account and site settings, roles, saved questions and corrections are left out: no question needs them.';

--
-- Name: check_invite(text); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.check_invite(token text) RETURNS json
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
  SELECT CASE
           WHEN i.id IS NULL THEN json_build_object('status', 'invalid')
           WHEN i.accepted_at IS NOT NULL THEN json_build_object('status', 'accepted')
           WHEN i.expires_at <= now() THEN json_build_object('status', 'expired')
           ELSE json_build_object('status', 'open', 'email', i.email,
                                  'account', a.name, 'role', r.name)
         END
    FROM (SELECT 1) one
    LEFT JOIN music.user_invite i
           ON i.token_hash = sha256(convert_to(coalesce(check_invite.token, ''), 'UTF8'))
    LEFT JOIN music.account a ON a.id = i.account_id
    LEFT JOIN music.account_role r ON r.id = i.role_id
$$;

--
-- Name: FUNCTION check_invite(token text); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.check_invite(token text) IS 'What an invite link is worth before anyone types a password: open (with the email, account and role), accepted, expired, or invalid for an unknown or replaced link. Owner rights because the person is not signed in yet.';

--
-- Name: check_session(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.check_session() RETURNS void
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
BEGIN
  IF nullif(current_setting('request.jwt.claims', true), '')::json->>'role' = 'app_user'
     AND NOT EXISTS (SELECT 1 FROM music.user_account u
                      WHERE u.id = music.current_app_user()
                        AND u.account_id = music.current_account()) THEN
    RAISE EXCEPTION 'You no longer have access to this account.'
      USING ERRCODE = 'PT401';
  END IF;
END;
$$;

--
-- Name: FUNCTION check_session(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.check_session() IS 'PostgREST db-pre-request hook. Refuses a sign-in token whose user was removed from the account, so removal takes effect at once instead of when the token expires. Owner rights only to read user_account; calling it directly does nothing.';

--
-- Name: contact_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.contact_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _id integer;
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.contact WHERE id = OLD.id;
    RETURN OLD;
  END IF;

  IF TG_OP = 'INSERT' THEN
    INSERT INTO music.contact (first_name, last_name, credit_name, pro_code,
                               member_ipi, isni, notes)
    VALUES (NEW.first_name, NEW.last_name,
            nullif(btrim(coalesce(NEW.credit_name,'')), ''),
            NEW.pro_code, lpad(NEW.member_ipi, 11, '0'), NEW.isni, NEW.notes)
    RETURNING id INTO _id;
  ELSE
    UPDATE music.contact
       SET first_name = NEW.first_name, last_name = NEW.last_name,
           credit_name = nullif(btrim(coalesce(NEW.credit_name,'')), ''),
           pro_code = NEW.pro_code, member_ipi = lpad(NEW.member_ipi, 11, '0'),
           isni = NEW.isni, notes = NEW.notes
     WHERE id = OLD.id;
    _id := OLD.id;
  END IF;

  DELETE FROM music.contact_email e
   WHERE e.contact_id = _id
     AND e.id NOT IN (SELECT (x->>'id')::integer
                        FROM jsonb_array_elements(coalesce(NEW.emails,'[]')) x
                       WHERE x->>'id' IS NOT NULL);
  UPDATE music.contact_email e
     SET email = x->>'email',
         is_primary = coalesce((x->>'is_primary')::boolean, false),
         note = nullif(x->>'note','')
    FROM jsonb_array_elements(coalesce(NEW.emails,'[]')) x
   WHERE e.id = (x->>'id')::integer AND e.contact_id = _id;
  INSERT INTO music.contact_email (contact_id, email, is_primary, note)
  SELECT _id, x->>'email',
         coalesce((x->>'is_primary')::boolean, false),
         nullif(x->>'note','')
    FROM jsonb_array_elements(coalesce(NEW.emails,'[]')) x
   WHERE x->>'id' IS NULL AND nullif(btrim(x->>'email'),'') IS NOT NULL;

  DELETE FROM music.contact_phone p
   WHERE p.contact_id = _id
     AND p.id NOT IN (SELECT (x->>'id')::integer
                        FROM jsonb_array_elements(coalesce(NEW.phones,'[]')) x
                       WHERE x->>'id' IS NOT NULL);
  UPDATE music.contact_phone p
     SET country_code = coalesce((x->>'country_code')::smallint, 1),
         number = x->>'number',
         extension = nullif(x->>'extension',''),
         is_primary = coalesce((x->>'is_primary')::boolean, false),
         note = nullif(x->>'note','')
    FROM jsonb_array_elements(coalesce(NEW.phones,'[]')) x
   WHERE p.id = (x->>'id')::integer AND p.contact_id = _id;
  INSERT INTO music.contact_phone (contact_id, country_code, number,
                                   extension, is_primary, note)
  SELECT _id, coalesce((x->>'country_code')::smallint, 1),
         x->>'number', nullif(x->>'extension',''),
         coalesce((x->>'is_primary')::boolean, false),
         nullif(x->>'note','')
    FROM jsonb_array_elements(coalesce(NEW.phones,'[]')) x
   WHERE x->>'id' IS NULL AND nullif(btrim(x->>'number'),'') IS NOT NULL;

  DELETE FROM music.contact_organization o
   WHERE o.contact_id = _id
     AND o.organization_id NOT IN (
           SELECT (x->>'organization_id')::integer
             FROM jsonb_array_elements(coalesce(NEW.organizations,'[]')) x
            WHERE x->>'organization_id' IS NOT NULL);
  INSERT INTO music.contact_organization (contact_id, organization_id,
                                          title, is_primary)
  SELECT _id, (x->>'organization_id')::integer,
         nullif(x->>'title',''),
         coalesce((x->>'is_primary')::boolean, false)
    FROM jsonb_array_elements(coalesce(NEW.organizations,'[]')) x
   WHERE x->>'organization_id' IS NOT NULL
      ON CONFLICT (contact_id, organization_id) DO UPDATE
         SET title = EXCLUDED.title, is_primary = EXCLUDED.is_primary;

  PERFORM music.sync_documents('contact_document', 'contact_id', _id,
                               NEW.documents);

  SELECT c.id, c.first_name, c.last_name, c.display_name, c.sort_name,
         c.credit_name, c.pro_code, c.member_ipi, c.isni, c.notes,
         c.created_at, c.updated_at
    INTO NEW.id, NEW.first_name, NEW.last_name, NEW.display_name, NEW.sort_name,
         NEW.credit_name, NEW.pro_code, NEW.member_ipi, NEW.isni, NEW.notes,
         NEW.created_at, NEW.updated_at
    FROM music.contact c WHERE c.id = _id;

  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION contact_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.contact_write() IS 'Runs as the signed-in user, so row security limits every write to that account.';

--
-- Name: document_orphan_delete(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.document_orphan_delete() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  DELETE FROM music.document WHERE id = OLD.id;
  RETURN OLD;
END;
$$;

--
-- Name: FUNCTION document_orphan_delete(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.document_orphan_delete() IS 'Runs as the signed-in user, so row security limits every write to that account.';

--
-- Name: document_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.document_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _id  integer;
  _dup text;
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.document WHERE id = OLD.id;
    RETURN OLD;
  END IF;

  IF coalesce(NEW.storage_kind, 'url') IN ('local', 's3') THEN
    SELECT title INTO _dup FROM music.document
     WHERE account_id = music.current_account()
       AND storage_uri = NEW.storage_uri
       AND storage_kind IN ('local', 's3')
       AND (TG_OP = 'INSERT' OR id <> OLD.id);
    IF FOUND THEN
      RAISE EXCEPTION 'This file is already the document "%". Open that one and attach it where it applies.', _dup
        USING ERRCODE = 'unique_violation';
    END IF;
  END IF;

  IF TG_OP = 'INSERT' THEN
    INSERT INTO music.document (title, document_type_id, storage_kind,
                                storage_uri, external_ref, mime_type,
                                byte_size, sha256, document_date,
                                signed_on, expires_on, notes, file_name,
                                claimant_contact_id, claimant_organization_id)
    VALUES (NEW.title, NEW.document_type_id,
            coalesce(NEW.storage_kind, 'url'),
            NEW.storage_uri, NEW.external_ref, NEW.mime_type,
            NEW.byte_size, NEW.sha256, NEW.document_date,
            NEW.signed_on, NEW.expires_on, NEW.notes,
            nullif(btrim(NEW.file_name), ''),
            NEW.claimant_contact_id, NEW.claimant_organization_id)
    RETURNING id INTO _id;
  ELSE
    UPDATE music.document
       SET title            = NEW.title,
           document_type_id = NEW.document_type_id,
           storage_kind     = coalesce(NEW.storage_kind, 'url'),
           storage_uri      = NEW.storage_uri,
           external_ref     = NEW.external_ref,
           mime_type        = NEW.mime_type,
           byte_size        = NEW.byte_size,
           sha256           = NEW.sha256,
           document_date    = NEW.document_date,
           signed_on        = NEW.signed_on,
           expires_on       = NEW.expires_on,
           notes            = NEW.notes,
           file_name        = nullif(btrim(NEW.file_name), ''),
           claimant_contact_id      = NEW.claimant_contact_id,
           claimant_organization_id = NEW.claimant_organization_id
     WHERE id = OLD.id;
    _id := OLD.id;
  END IF;

  DELETE FROM music.song_document sd
   WHERE sd.document_id = _id
     AND sd.song_id <> ALL (coalesce(NEW.song_ids, '{}'::integer[]));
  INSERT INTO music.song_document (song_id, document_id)
  SELECT unnest(coalesce(NEW.song_ids, '{}'::integer[])), _id
      ON CONFLICT DO NOTHING;

  DELETE FROM music.recording_document rd
   WHERE rd.document_id = _id
     AND rd.recording_id <> ALL (coalesce(NEW.recording_ids, '{}'::integer[]));
  INSERT INTO music.recording_document (recording_id, document_id)
  SELECT unnest(coalesce(NEW.recording_ids, '{}'::integer[])), _id
      ON CONFLICT DO NOTHING;

  DELETE FROM music.contact_document cd
   WHERE cd.document_id = _id
     AND cd.contact_id <> ALL (coalesce(NEW.contact_ids, '{}'::integer[]));
  INSERT INTO music.contact_document (contact_id, document_id)
  SELECT unnest(coalesce(NEW.contact_ids, '{}'::integer[])), _id
      ON CONFLICT DO NOTHING;

  DELETE FROM music.organization_document od
   WHERE od.document_id = _id
     AND od.organization_id <> ALL (coalesce(NEW.organization_ids, '{}'::integer[]));
  INSERT INTO music.organization_document (organization_id, document_id)
  SELECT unnest(coalesce(NEW.organization_ids, '{}'::integer[])), _id
      ON CONFLICT DO NOTHING;

  NEW.id := _id;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION document_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.document_write() IS 'Runs as the signed-in user, so row security limits every write to that account.';

--
-- Name: find_by_slug(text, text); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.find_by_slug(p_resource text, p_slug text) RETURNS integer
    LANGUAGE plpgsql STABLE
    AS $_$
DECLARE
  _id integer;
BEGIN
  IF p_resource NOT IN ('song', 'recording', 'release', 'contact', 'organization', 'artist', 'document') THEN
    RETURN NULL;
  END IF;
  EXECUTE format('SELECT id FROM music.%I WHERE slug = $1', p_resource) INTO _id USING p_slug;
  IF _id IS NULL THEN
    SELECT a.record_id INTO _id FROM music.slug_alias a
     WHERE a.table_name = p_resource AND a.slug = p_slug;
  END IF;
  RETURN _id;
END;
$_$;

--
-- Name: FUNCTION find_by_slug(p_resource text, p_slug text); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.find_by_slug(p_resource text, p_slug text) IS 'The id of the record at /<resource>/<slug> in the signed-in account: its current address, else one it had before a rename (#60).';

--
-- Name: import_statement(jsonb, jsonb); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.import_statement(statement jsonb, lines jsonb) RETURNS json
    LANGUAGE plpgsql
    AS $_$
DECLARE
  _id integer;
  _at timestamp with time zone;
  _mapping jsonb := statement -> 'mapping';
BEGIN
  IF jsonb_typeof(lines) IS DISTINCT FROM 'array' OR jsonb_array_length(lines) = 0 THEN
    RAISE EXCEPTION 'The file has no rows to import' USING ERRCODE = 'check_violation';
  END IF;

  SELECT s.imported_at INTO _at
    FROM music.statement s
   WHERE s.sha256 = statement ->> 'sha256';
  IF FOUND THEN
    RAISE EXCEPTION 'This file was already imported on %', to_char(_at, 'YYYY-MM-DD')
      USING ERRCODE = 'unique_violation';
  END IF;

  INSERT INTO music.statement (organization_id, statement_date, currency_code,
                               payout_amount, mapping, file_name, storage_kind,
                               storage_uri, sha256, notes, side,
                               recipient_contact_id, recipient_organization_id)
  VALUES ((statement ->> 'organization_id')::integer,
          (statement ->> 'statement_date')::date,
          statement ->> 'currency_code',
          (statement ->> 'payout_amount')::numeric,
          _mapping,
          statement ->> 'file_name',
          statement ->> 'storage_kind',
          statement ->> 'storage_uri',
          statement ->> 'sha256',
          nullif(btrim(statement ->> 'notes'), ''),
          coalesce(nullif(statement ->> 'side', ''), 'publishing'),
          nullif(statement ->> 'recipient_contact_id', '')::integer,
          nullif(statement ->> 'recipient_organization_id', '')::integer)
  RETURNING id INTO _id;

  INSERT INTO music.statement_line (statement_id, row_number, data, amount, work_ref,
                                    isrc, upc, usage_start, usage_end)
  SELECT _id,
         (x ->> 'row_number')::integer,
         x -> 'data',
         coalesce((x ->> 'amount')::numeric, 0),
         nullif(regexp_replace(music.statement_value(x -> 'data', _mapping, 'work_ref'), '^0+$', ''), ''),
         nullif(upper(regexp_replace(coalesce(music.statement_value(x -> 'data', _mapping, 'isrc'), ''), '[^0-9A-Za-z]', '', 'g')), ''),
         nullif(regexp_replace(coalesce(music.statement_value(x -> 'data', _mapping, 'upc'), ''), '[^0-9]', '', 'g'), ''),
         (x ->> 'usage_start')::date,
         (x ->> 'usage_end')::date
    FROM jsonb_array_elements(lines) x;

  PERFORM music.match_statement(_id);

  RETURN (SELECT json_build_object('id', _id,
                                   'lines', count(*),
                                   'matched', count(*) FILTER (WHERE num_nonnulls(song_id, recording_id, release_id) = 1))
            FROM music.statement_line
           WHERE statement_id = _id);
END;
$_$;

--
-- Name: FUNCTION import_statement(statement jsonb, lines jsonb); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.import_statement(statement jsonb, lines jsonb) IS 'Imports one statement file in one transaction: the statement (organization_id, statement_date, side, recipient_contact_id or recipient_organization_id, currency_code, payout_amount, mapping, file_name, storage_kind, storage_uri, sha256, notes) and its lines (row_number, data, amount, usage_start, usage_end; work_ref, isrc and upc are read through the mapping), then matches the lines. Refuses a file already imported. Returns the statement id and how many lines were imported and matched.';

--
-- Name: login(text, text); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.login(email text, pass text) RETURNS json
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'public'
    AS $_$
DECLARE
  _email text := lower(btrim(login.email));
  _ip    inet;
  _user  uuid;
  _hash  text;
BEGIN
  BEGIN
    _ip := nullif(current_setting('request.headers', true)::json ->> 'cf-connecting-ip', '')::inet;
  EXCEPTION WHEN others THEN
    _ip := NULL;
  END;

  DELETE FROM auth.login_failure WHERE failed_at < now() - interval '1 day';

  IF (SELECT count(*) FROM auth.login_failure f
       WHERE f.email = _email AND f.failed_at > now() - interval '15 minutes') >= 10
     OR (_ip IS NOT NULL AND
         (SELECT count(*) FROM auth.login_failure f
           WHERE f.ip = _ip AND f.failed_at > now() - interval '15 minutes') >= 50) THEN
    PERFORM set_config('response.status', '429', true);
    RETURN json_build_object('message', 'Too many failed sign-ins. Try again in 15 minutes.');
  END IF;

  SELECT u.id, u.password_hash INTO _user, _hash
    FROM music.user_account u
   WHERE lower(u.email) = _email;

  _hash := coalesce(_hash, '$2a$10$ekNYGQnjdY2p2jT9zsPrde');

  IF _user IS NULL OR public.crypt(login.pass, _hash) IS DISTINCT FROM _hash THEN
    INSERT INTO auth.login_failure (email, ip) VALUES (_email, _ip);
    PERFORM set_config('response.status', '403', true);
    RETURN json_build_object('message', 'invalid credentials');
  END IF;

  DELETE FROM auth.login_failure WHERE login_failure.email = _email;
  RETURN auth.session(_user);
END;
$_$;

--
-- Name: FUNCTION login(email text, pass text); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.login(email text, pass text) IS 'Signs a user in. After 10 failed sign-ins for an email, or 50 from one client address, in 15 minutes it answers 429 without checking the password. An unknown email costs the same bcrypt work as a wrong password, so timing does not reveal which emails have users. Failures are answered with a status rather than an error so the failure record commits.';

--
-- Name: lyrics_close_query(text); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.lyrics_close_query(q text) RETURNS json
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
  _lyrics text[];
  _words  text[] := '{}';
  _pairs  text[] := '{}';
  _phrase text[] := '{}';
  _parts  text[] := '{}';
  _shown  text[] := '{}';
  _typed  text;
  _max    integer;
  _best   integer;
  _pick   text;
  _show   text;
BEGIN
  -- The account's lyrics: songs' and recordings' own. Row security keeps
  -- them to the signed-in account.
  SELECT array_agg(x) INTO _lyrics FROM (
    SELECT lyrics AS x FROM music.song WHERE lyrics IS NOT NULL
    UNION ALL
    SELECT lyrics FROM music.recording WHERE lyrics IS NOT NULL) l;

  -- Each lyric split once; a word and the next one run together make a pair.
  WITH w AS (
    SELECT l.n, t.word, t.ord
      FROM unnest(_lyrics) WITH ORDINALITY l(x, n),
           unnest(music.lyrics_words(l.x)) WITH ORDINALITY t(word, ord))
  SELECT (SELECT coalesce(array_agg(DISTINCT word), '{}') FROM w),
         (SELECT coalesce(array_agg(DISTINCT a.word || b.word), '{}')
            FROM w a JOIN w b ON b.n = a.n AND b.ord = a.ord + 1),
         (SELECT coalesce(array_agg(DISTINCT a.word || b.word || '|' || a.word || ' <-> ' || b.word), '{}')
            FROM w a JOIN w b ON b.n = a.n AND b.ord = a.ord + 1)
    INTO _words, _pairs, _phrase;

  FOREACH _typed IN ARRAY array_remove(regexp_split_to_array(
                            lower(public.unaccent(coalesce(q, ''))), '[^a-z0-9]+'), '')
  LOOP
    IF EXISTS (SELECT 1 FROM unnest(_words) w WHERE w LIKE _typed || '%') THEN
      _parts := _parts || (_typed || ':*');
      _shown := _shown || _typed;
      CONTINUE;
    END IF;

    _max := CASE WHEN length(_typed) >= 7 THEN 2 WHEN length(_typed) >= 4 THEN 1 ELSE 0 END;
    IF _max = 0 THEN
      RETURN NULL;
    END IF;

    -- The closest words, whole or by their start, and pairs of words run
    -- together, within _max letters of what was typed.
    SELECT min(d) INTO _best FROM (
      SELECT least(public.levenshtein(_typed, w), public.levenshtein(_typed, left(w, length(_typed)))) AS d
        FROM unnest(_words) w
      UNION ALL
      SELECT public.levenshtein(_typed, p) FROM unnest(_pairs) p) c
     WHERE d <= _max;
    IF _best IS NULL THEN
      RETURN NULL;
    END IF;

    SELECT string_agg(c.term, ' | ' ORDER BY c.term), string_agg(c.label, ' or ' ORDER BY c.term)
      INTO _pick, _show
      FROM (SELECT w AS term, w AS label FROM unnest(_words) w
             WHERE least(public.levenshtein(_typed, w), public.levenshtein(_typed, left(w, length(_typed)))) = _best
            UNION
            SELECT '(' || split_part(ph, '|', 2) || ')', replace(split_part(ph, '|', 2), ' <-> ', ' ')
              FROM unnest(_phrase) ph
             WHERE public.levenshtein(_typed, split_part(ph, '|', 1)) = _best
            LIMIT 5) c;

    _parts := _parts || ('(' || _pick || ')');
    _shown := _shown || _show;
  END LOOP;

  IF cardinality(_parts) = 0 THEN
    RETURN NULL;
  END IF;
  RETURN json_build_object('query', array_to_string(_parts, ' & '),
                           'words', array_to_string(_shown, ' '));
END;
$$;

--
-- Name: FUNCTION lyrics_close_query(q text); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.lyrics_close_query(q text) IS 'For Lyrics contain when nothing matches exactly (#48): rewrites the typed words to the closest words in the account''s lyrics. A word of 4 to 6 letters may be 1 letter off, 7 or more 2, at the whole word or its start; two words run together match the pair ("agarralo" for "agarra lo"). Returns the search to run and the words it stands for, or null when any typed word has nothing close.';

--
-- Name: artist_billing(integer, integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.artist_billing(p_recording_id integer, p_release_id integer) RETURNS text
    LANGUAGE sql STABLE
    AS $$
  SELECT nullif(concat_ws(' feat. ',
    string_agg(a.name, ', ' ORDER BY x.sequence, a.name) FILTER (WHERE x.role = 'main'),
    string_agg(a.name, ', ' ORDER BY x.sequence, a.name) FILTER (WHERE x.role = 'featured')), '')
  FROM (SELECT artist_id, role, sequence FROM music.recording_artist WHERE recording_id = p_recording_id
        UNION ALL
        SELECT artist_id, role, sequence FROM music.release_artist WHERE release_id = p_release_id) x
  JOIN music.artist a ON a.id = x.artist_id
$$;

--
-- Name: FUNCTION artist_billing(p_recording_id integer, p_release_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.artist_billing(p_recording_id integer, p_release_id integer) IS 'The artists of a recording or a release as billed: main artists, then feat. and the featured ones, each in sequence order.';

--
-- Name: current_account(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.current_account() RETURNS uuid
    LANGUAGE sql STABLE
    AS $$
  SELECT (nullif(current_setting('request.jwt.claims', true), '')::json->>'account_id')::uuid
$$;

--
-- Name: documents_of(text, text, integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.documents_of(p_table text, p_col text, p_parent integer) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    AS $_$
DECLARE
  out jsonb;
BEGIN
  EXECUTE format($q$
    SELECT coalesce(jsonb_agg(jsonb_build_object(
             'id', d.id,
             'title', d.title,
             'document_type_id', d.document_type_id,
             'storage_kind', d.storage_kind,
             'storage_uri', d.storage_uri,
             'mime_type', d.mime_type,
             'byte_size', d.byte_size,
             'document_date', d.document_date,
             'signed_on', d.signed_on,
             'expires_on', d.expires_on,
             'notes', d.notes,
             'external_ref', d.external_ref,
             'file_name', d.file_name,
             'claimant_contact_id', d.claimant_contact_id,
             'claimant_organization_id', d.claimant_organization_id) ORDER BY d.id), '[]'::jsonb)
      FROM music.%I j
      JOIN music.document d ON d.id = j.document_id
     WHERE j.%I = $1 $q$, p_table, p_col)
  INTO out USING p_parent;

  RETURN out;
END;
$_$;

--
-- Name: recording_copyright(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.recording_copyright(p_recording integer) RETURNS music.copyright_status
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
  _out music.copyright_status;
  _rel record;
BEGIN
  _out := (SELECT music.copyright_pick(r.copyright_number, r.copyright_date,
                                       music.claimant_name(r.claimant_contact_id, r.claimant_organization_id),
                                       ARRAY(SELECT j.document_id FROM music.recording_document j WHERE j.recording_id = r.id))
              FROM music.recording r
             WHERE r.id = p_recording);
  IF _out.number IS NOT NULL THEN
    RETURN _out;
  END IF;

  SELECT rl.title, (x.c).number, (x.c).registered_on, (x.c).claimant INTO _rel
    FROM music.release_track t
    JOIN music.release rl ON rl.id = t.release_id
   CROSS JOIN LATERAL (SELECT music.release_copyright(rl.id) AS c) x
   WHERE t.recording_id = p_recording
     AND (x.c).number IS NOT NULL
   ORDER BY (x.c).registered_on NULLS LAST, rl.id
   LIMIT 1;
  IF FOUND THEN
    RETURN ROW(_rel.number, _rel.registered_on, 'release', _rel.title, NULL, _rel.claimant)::music.copyright_status;
  END IF;
  RETURN NULL;
END;
$$;

--
-- Name: FUNCTION recording_copyright(p_recording integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.recording_copyright(p_recording integer) IS 'The sound recording''s registration as it applies: its own or an attached document''s (see copyright_pick), else the earliest registration of a release it is on, so one album registration covers each of its tracks.';

--
-- Name: recording_language(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.recording_language(p_recording integer) RETURNS music.iso_639_code
    LANGUAGE sql STABLE
    AS $$
  SELECT coalesce(r.language_code,
           (SELECT s.language_code FROM music.recording_song rs
              JOIN music.song s ON s.id = rs.song_id
             WHERE rs.recording_id = r.id AND s.language_code IS NOT NULL
             ORDER BY rs.song_id LIMIT 1))
    FROM music.recording r
   WHERE r.id = p_recording;
$$;

--
-- Name: FUNCTION recording_language(p_recording integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.recording_language(p_recording integer) IS 'The language a recording is sung in: its own language, or when blank the language of its first linked song that has one.';

--
-- Name: recording_one_stop_reason(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.recording_one_stop_reason(p_recording integer) RETURNS text
    LANGUAGE sql STABLE
    AS $$
  SELECT coalesce(
    (SELECT 'No composition linked'
      WHERE NOT EXISTS (SELECT 1 FROM music.recording_song rs
                         WHERE rs.recording_id = p_recording)),
    (SELECT 'No master owners entered'
      WHERE NOT EXISTS (SELECT 1 FROM music.recording_owner o
                         WHERE o.recording_id = p_recording)),
    (SELECT format('Master controlled %s%%, not 100',
                   trim_scale(coalesce(sum(o.share) FILTER (WHERE o.controlled), 0)))
       FROM music.recording_owner o
      WHERE o.recording_id = p_recording
     HAVING count(*) > 0
        AND coalesce(sum(o.share) FILTER (WHERE o.controlled), 0) <> 100),
    (SELECT format('Signed exclusively to %s', coalesce(org.name, c.display_name))
       FROM music.recording_representation d
       LEFT JOIN music.organization org ON org.id = d.organization_id
       LEFT JOIN music.contact c ON c.id = d.contact_id
      WHERE d.recording_id = p_recording AND d.is_exclusive
        AND current_date BETWEEN coalesce(d.signed_on, '-infinity')
                             AND coalesce(d.ends_on, 'infinity')
      LIMIT 1),
    (SELECT format('Publishing on %s controlled %s%%, not 100', s.title,
                   trim_scale(music.song_controlled_share(s.id)))
       FROM music.recording_song rs
       JOIN music.song s ON s.id = rs.song_id
      WHERE rs.recording_id = p_recording
        AND music.song_controlled_share(s.id) <> 100
      ORDER BY s.title LIMIT 1)
  )
$$;

--
-- Name: FUNCTION recording_one_stop_reason(p_recording integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.recording_one_stop_reason(p_recording integer) IS 'Why a recording is not one stop, or NULL when it is. One stop means the
controlled master shares total 100, no exclusive deal is active with anyone
else, and every composition it records has 100 percent controlled publishing.';

--
-- Name: recording_pitch_comment_auto(integer, integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.recording_pitch_comment_auto(p_recording integer, p_limit integer DEFAULT 255) RETURNS text
    LANGUAGE plpgsql STABLE
    AS $_$
DECLARE
  rec        record;
  who_name   text;
  who_id     integer;
  email      text;
  phone      text;
  has_stems  boolean;
  has_alts   boolean;
  has_multi  boolean;
  avail      text[];
  head       text;
  seg_text   text[];
  seg_line   integer[];
  n          integer;
  line2      text;
  line3      text;
  result     text;
BEGIN
  SELECT r.*, vt.name AS vocal_name,
         (SELECT l.name FROM music.language l
           WHERE l.code = music.recording_language(r.id)) AS language_name
    INTO rec
    FROM music.recording r
    LEFT JOIN music.vocal_type vt ON vt.id = r.vocal_type_id
   WHERE r.id = p_recording;
  IF NOT FOUND THEN RETURN NULL; END IF;

  SELECT pc.name, pc.contact_id INTO who_name, who_id
    FROM music.recording_pitch_contact(p_recording) pc;

  IF who_id IS NOT NULL THEN
    SELECT e.email INTO email FROM music.contact_email e
     WHERE e.contact_id = who_id AND e.retired_at IS NULL
     ORDER BY e.is_primary DESC, e.id LIMIT 1;
    SELECT '+' || p.country_code || ' ' || p.number INTO phone FROM music.contact_phone p
     WHERE p.contact_id = who_id
     ORDER BY p.is_primary DESC, p.id LIMIT 1;
  END IF;

  SELECT bool_or(t.name = 'Stem'), bool_or(t.name NOT IN ('Stem', 'Multitrack', 'Full Mix')),
         bool_or(t.name = 'Multitrack')
    INTO has_stems, has_alts, has_multi
    FROM music.audio_file f JOIN music.audio_file_type t ON t.id = f.file_type_id
   WHERE f.recording_id = p_recording;

  avail := array_remove(ARRAY[
    CASE WHEN has_stems THEN 'Stems' END,
    CASE WHEN rec.multitracks_available OR has_multi THEN 'Multitracks' END,
    CASE WHEN has_alts THEN 'Alts' END], NULL);

  head := concat_ws(' ',
    CASE WHEN music.recording_one_stop_reason(p_recording) IS NULL THEN 'ONE-STOP' END,
    who_name,
    CASE WHEN email IS NOT NULL OR phone IS NOT NULL THEN '- ' || concat_ws(' ', email, phone) END,
    CASE cardinality(avail)
      WHEN 0 THEN NULL
      WHEN 1 THEN avail[1] || ' Available'
      ELSE array_to_string(avail[1:cardinality(avail) - 1], ', ')
           || ' & ' || avail[cardinality(avail)] || ' Available' END);

  seg_text := ARRAY[
    CASE WHEN rec.is_instrumental THEN 'Instrumental'
         WHEN rec.vocal_name IS NOT NULL OR rec.language_name IS NOT NULL
         THEN concat_ws(' ', rec.vocal_name, rec.language_name, 'Vocal') END,
    (SELECT string_agg(m.name, ', ' ORDER BY m.name)
       FROM music.recording_mood rm JOIN music.mood m ON m.id = rm.mood_id
      WHERE rm.recording_id = p_recording),
    CASE WHEN nullif(btrim(rec.tempo), '') IS NULL THEN NULL
         WHEN rec.tempo ILIKE '%tempo%' THEN btrim(rec.tempo)
         ELSE btrim(rec.tempo) || ' tempo' END,
    (SELECT string_agg(t.name, ', ' ORDER BY t.name)
       FROM music.recording_theme rt JOIN music.theme t ON t.id = rt.theme_id
      WHERE rt.recording_id = p_recording),
    (SELECT string_agg(g.name, ', ' ORDER BY g.name)
       FROM music.recording_genre rg JOIN music.genre g ON g.id = rg.genre_id
      WHERE rg.recording_id = p_recording),
    nullif(regexp_replace(btrim(coalesce(rec.keywords, '')), '[\s.,;:]+$', ''), ''),
    CASE WHEN nullif(btrim(rec.sounds_like), '') IS NOT NULL THEN 'RIYL ' || btrim(rec.sounds_like) END
  ];
  seg_line := ARRAY[2, 2, 2, 2, 3, 3, 3];

  FOR n IN REVERSE 7..0 LOOP
    SELECT string_agg(seg_text[i], '. ' ORDER BY i) INTO line2
      FROM generate_series(1, n) i WHERE seg_line[i] = 2 AND seg_text[i] IS NOT NULL;
    line3 := concat_ws(' ',
      nullif(concat_ws(', ',
        CASE WHEN n >= 5 THEN seg_text[5] END,
        CASE WHEN n >= 6 THEN seg_text[6] END), ''),
      CASE WHEN n >= 7 THEN seg_text[7] END);
    result := concat_ws(E'\n', nullif(head, ''), line2 || '.', nullif(line3, ''));
    IF length(result) <= p_limit THEN
      RETURN nullif(result, '');
    END IF;
  END LOOP;

  RETURN regexp_replace(regexp_replace(left(head, p_limit), '\s+\S*$', ''), '[\s&,;:-]+$', '');
END;
$_$;

--
-- Name: FUNCTION recording_pitch_comment_auto(p_recording integer, p_limit integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.recording_pitch_comment_auto(p_recording integer, p_limit integer) IS 'The comment written into a pitched file, built from the catalog: one stop, the contact (see music.recording_pitch_contact) and whether stems, multitracks and alternates are available; then vocals and language, moods, tempo and themes; then genres, keywords and sounds like. Description is left out. Segments are dropped from the end until it fits the limit; the contact line never is.';

--
-- Name: recording_pitch_contact(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.recording_pitch_contact(p_recording integer) RETURNS TABLE(name text, contact_id integer)
    LANGUAGE sql STABLE
    AS $$
  SELECT x.name, x.contact_id FROM (
    SELECT c.display_name AS name, c.id AS contact_id, 1 AS rank
      FROM music.recording r JOIN music.contact c ON c.id = r.pitch_contact_id
     WHERE r.id = p_recording
    UNION ALL
    SELECT coalesce(o.name, c.display_name), d.contact_id, 2
      FROM music.recording_representation d
      LEFT JOIN music.organization o ON o.id = d.organization_id
      LEFT JOIN music.contact c ON c.id = d.contact_id
     WHERE d.recording_id = p_recording AND d.is_exclusive
       AND current_date BETWEEN coalesce(d.signed_on, '-infinity') AND coalesce(d.ends_on, 'infinity')
    UNION ALL
    SELECT c.display_name, c.id, 3
      FROM music.recording r
      JOIN music.pitch_setting ps ON ps.account_id = r.account_id
      JOIN music.contact c ON c.id = ps.default_contact_id
     WHERE r.id = p_recording
  ) x
  WHERE x.name IS NOT NULL
  ORDER BY x.rank LIMIT 1
$$;

--
-- Name: FUNCTION recording_pitch_contact(p_recording integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.recording_pitch_contact(p_recording integer) IS 'Who a recording''s pitch comment names: its own pitch contact, else an active
exclusive agent, else the account''s default contact. No row means nobody,
which the recording list flags.';

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: asset_status; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.asset_status (
    id integer NOT NULL,
    name text NOT NULL,
    CONSTRAINT asset_status_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: audio_file; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.audio_file (
    id integer NOT NULL,
    recording_id integer NOT NULL,
    title text,
    storage_kind text DEFAULT 'local'::text NOT NULL,
    storage_uri text NOT NULL,
    format text,
    is_lossless boolean,
    sample_rate integer,
    bit_depth smallint,
    bit_rate_kbps integer,
    channels smallint,
    duration_ms integer,
    byte_size bigint,
    sha256 text,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    file_type_id integer NOT NULL,
    file_name text,
    CONSTRAINT audio_channels CHECK (((channels IS NULL) OR ((channels >= 1) AND (channels <= 32)))),
    CONSTRAINT audio_file_name_trimmed CHECK (((file_name IS NULL) OR ((file_name = btrim(file_name)) AND (file_name <> ''::text)))),
    CONSTRAINT audio_kind CHECK ((storage_kind = ANY (ARRAY['local'::text, 's3'::text, 'url'::text])))
);

ALTER TABLE ONLY music.audio_file FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN audio_file.file_name; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.audio_file.file_name IS 'The name the file had on the computer it was uploaded from. It is kept on the row, not with the stored object, because storage names objects by their hash and the same file can be uploaded under several names. Empty for files uploaded before names were kept; api.name_files fills those in.';

--
-- Name: audio_file_type; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.audio_file_type (
    id integer NOT NULL,
    name text NOT NULL,
    CONSTRAINT audio_file_type_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: contact; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.contact (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    first_name text,
    last_name text,
    display_name text GENERATED ALWAYS AS (btrim(((COALESCE(first_name, ''::text) || ' '::text) || COALESCE(last_name, ''::text)))) STORED,
    sort_name text GENERATED ALWAYS AS (btrim(((COALESCE(last_name, ''::text) || ', '::text) || COALESCE(first_name, ''::text)), ', '::text)) STORED,
    pro_code text,
    member_ipi music.ipi_name_number,
    isni music.isni_number,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    credit_name text,
    slug text NOT NULL,
    CONSTRAINT contact_has_name CHECK ((COALESCE(first_name, last_name) IS NOT NULL))
);

ALTER TABLE ONLY music.contact FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN contact.credit_name; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.contact.credit_name IS 'Name this person performs and is credited under, when it differs from
their legal name. Blank means credit them by their own name. A single
credit can still override it through recording_credit.credited_as.';

--
-- Name: COLUMN contact.slug; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.contact.slug IS 'The contact''s web address after /contact/, from its name (#60). Set by music.set_slug.';

--
-- Name: language; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.language (
    code music.iso_639_code NOT NULL,
    name text NOT NULL,
    iso_name text,
    CONSTRAINT language_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: organization; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.organization (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    name text NOT NULL,
    pro_code text,
    member_ipi music.ipi_name_number,
    isni music.isni_number,
    country music.iso_3166_alpha2,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    slug text NOT NULL,
    CONSTRAINT organization_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

ALTER TABLE ONLY music.organization FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN organization.slug; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.organization.slug IS 'The organization''s web address after /organization/, from its name (#60). Set by music.set_slug.';

--
-- Name: recording; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    title text NOT NULL,
    version_label text,
    isrc music.isrc,
    duration_ms integer,
    bpm numeric(6,2),
    tempo text,
    key_signature text,
    is_instrumental boolean DEFAULT false NOT NULL,
    recorded_country music.iso_3166_alpha2,
    p_line_year smallint,
    description text,
    keywords text,
    sounds_like text,
    notes text,
    status_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    is_cover boolean DEFAULT false NOT NULL,
    copyright_number text,
    copyright_date date,
    commissioned_country music.iso_3166_alpha2,
    easy_clear boolean DEFAULT false NOT NULL,
    vocal_type_id integer,
    pitch_comment text,
    pitch_contact_id integer,
    parental_warning text,
    language_code music.iso_639_code,
    multitracks_available boolean DEFAULT false NOT NULL,
    claimant_contact_id integer,
    claimant_organization_id integer,
    lyrics text,
    slug text NOT NULL,
    CONSTRAINT recording_bpm CHECK (((bpm IS NULL) OR ((bpm >= (20)::numeric) AND (bpm <= (400)::numeric)))),
    CONSTRAINT recording_claimant_one CHECK ((num_nonnulls(claimant_contact_id, claimant_organization_id) <= 1)),
    CONSTRAINT recording_duration CHECK (((duration_ms IS NULL) OR (duration_ms > 0))),
    CONSTRAINT recording_parental_warning CHECK ((parental_warning = ANY (ARRAY['Explicit'::text, 'NotExplicit'::text, 'ExplicitContentEdited'::text]))),
    CONSTRAINT recording_pyear CHECK (((p_line_year IS NULL) OR ((p_line_year >= 1900) AND (p_line_year <= 2200)))),
    CONSTRAINT recording_trimmed CHECK (((title = btrim(title)) AND (title <> ''::text)))
);

ALTER TABLE ONLY music.recording FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN recording.recorded_country; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.recorded_country IS 'Where the recording was principally made. Collecting societies such as PPL
ask for it, alongside the country of commissioning, to decide whether a
recording qualifies for performance income in their territory.';

--
-- Name: COLUMN recording.copyright_number; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.copyright_number IS 'Registration number for the sound recording, such as a US Copyright Office
SR number. Separate from the composition''s registration.';

--
-- Name: COLUMN recording.commissioned_country; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.commissioned_country IS 'Where the original owner of the recording was principally based when it was
made: usually the label''s country, or the artist''s own when self-released,
wherever the tracks were cut. Required by PPL and used by other societies to
decide which recordings qualify for performance income.';

--
-- Name: COLUMN recording.easy_clear; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.easy_clear IS 'Set by hand: this recording can be cleared quickly for sync. Separate from
one stop, which is computed from the controlled shares and signed deals.';

--
-- Name: COLUMN recording.vocal_type_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.vocal_type_id IS 'Who sings lead: female, male, mixed, or a group. Blank for an instrumental,
which is recorded by is_instrumental.';

--
-- Name: COLUMN recording.pitch_comment; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.pitch_comment IS 'Hand-written pitch comment, used instead of the generated one when set.';

--
-- Name: COLUMN recording.pitch_contact_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.pitch_contact_id IS 'The person named, with email and phone, in this recording''s pitch comment.';

--
-- Name: COLUMN recording.parental_warning; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.parental_warning IS 'DDEX ParentalWarningType: Explicit, NotExplicit, or ExplicitContentEdited.';

--
-- Name: COLUMN recording.language_code; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.language_code IS 'Language of the vocal on this recording. Blank means the language of its first linked song (see music.recording_language).';

--
-- Name: COLUMN recording.multitracks_available; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.multitracks_available IS 'Set by hand: the multitrack session can be supplied. Multitracks are not uploaded as audio files; the pitch comment says Multitracks Available when this is set.';

--
-- Name: COLUMN recording.claimant_contact_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.claimant_contact_id IS 'Person named as claimant on the sound recording''s own registration.';

--
-- Name: COLUMN recording.claimant_organization_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.claimant_organization_id IS 'Company named as claimant on the sound recording''s own registration, when a company rather than a person holds it.';

--
-- Name: COLUMN recording.lyrics; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.lyrics IS 'The lyrics as recorded, entered when they differ from the song''s or are needed for delivery; blank means the song''s lyrics (#48).';

--
-- Name: COLUMN recording.slug; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording.slug IS 'The recording''s web address after /recording/, from its name (#60). Set by music.set_slug.';

--
-- Name: recording_artist; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_artist (
    recording_id integer NOT NULL,
    artist_id integer NOT NULL,
    role text DEFAULT 'main'::text NOT NULL,
    sequence smallint DEFAULT 1 NOT NULL,
    CONSTRAINT recording_artist_role CHECK ((role = ANY (ARRAY['main'::text, 'featured'::text])))
);

ALTER TABLE ONLY music.recording_artist FORCE ROW LEVEL SECURITY;

--
-- Name: recording_credit; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_credit (
    id integer NOT NULL,
    recording_id integer NOT NULL,
    contact_id integer,
    organization_id integer,
    share numeric(7,4),
    notes text,
    credited_as text,
    featured_share numeric(7,4),
    performed_country music.iso_3166_alpha2,
    CONSTRAINT recording_credit_featured_share CHECK (((featured_share IS NULL) OR ((featured_share >= (0)::numeric) AND (featured_share <= (100)::numeric)))),
    CONSTRAINT recording_credit_party CHECK ((num_nonnulls(contact_id, organization_id) = 1)),
    CONSTRAINT recording_credit_share CHECK (((share IS NULL) OR ((share >= (0)::numeric) AND (share <= (100)::numeric))))
);

ALTER TABLE ONLY music.recording_credit FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN recording_credit.share; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording_credit.share IS 'Points in lieu of pay: a percent of the master''s income agreed with this
contributor. Unrelated to featured_share.';

--
-- Name: COLUMN recording_credit.credited_as; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording_credit.credited_as IS 'Name shown in credits when it differs from the contact, e.g. a session
player crediting under a pseudonym for contractual reasons. Blank means
credit the contact by their own name.';

--
-- Name: COLUMN recording_credit.featured_share; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording_credit.featured_share IS 'This performer''s percent of the featured-artist royalty on this recording,
as registered with SoundExchange (its "Effective %"). Blank for hired
players, which is what makes them non-featured. Set per recording because
lineups and splits change from one project to the next.';

--
-- Name: COLUMN recording_credit.performed_country; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording_credit.performed_country IS 'Where this performer played, when not the country of recording (recording.recorded_country), as for basics cut in one country and overdubs in another. Blank means the country of recording; api.recording credits carry the effective value as performed_in, never stored.';

--
-- Name: recording_credit_instrument; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_credit_instrument (
    credit_id integer NOT NULL,
    instrument_id integer NOT NULL
);

ALTER TABLE ONLY music.recording_credit_instrument FORCE ROW LEVEL SECURITY;

--
-- Name: recording_credit_role; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_credit_role (
    credit_id integer NOT NULL,
    role_id integer NOT NULL
);

ALTER TABLE ONLY music.recording_credit_role FORCE ROW LEVEL SECURITY;

--
-- Name: recording_genre; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_genre (
    recording_id integer NOT NULL,
    genre_id integer NOT NULL
);

ALTER TABLE ONLY music.recording_genre FORCE ROW LEVEL SECURITY;

--
-- Name: recording_isrc; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_isrc (
    recording_id integer NOT NULL,
    isrc music.isrc NOT NULL,
    account_id uuid NOT NULL
);

ALTER TABLE ONLY music.recording_isrc FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE recording_isrc; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.recording_isrc IS 'Other ISRCs of a recording, such as the one a reissue was given by a later distributor while the original still earns. Statement lines match them as they match the recording''s own ISRC. Within an account, an ISRC belongs to one recording, as its own or as another.';

--
-- Name: COLUMN recording_isrc.account_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording_isrc.account_id IS 'The recording''s account, filled in on save, so an ISRC is unique within the account.';

--
-- Name: recording_mood; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_mood (
    recording_id integer NOT NULL,
    mood_id integer NOT NULL
);

ALTER TABLE ONLY music.recording_mood FORCE ROW LEVEL SECURITY;

--
-- Name: recording_owner; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_owner (
    id integer NOT NULL,
    recording_id integer NOT NULL,
    contact_id integer,
    organization_id integer,
    share numeric(7,4),
    controlled boolean DEFAULT false NOT NULL,
    CONSTRAINT recording_owner_party CHECK ((num_nonnulls(contact_id, organization_id) = 1)),
    CONSTRAINT recording_owner_share CHECK (((share IS NULL) OR ((share >= (0)::numeric) AND (share <= (100)::numeric))))
);

ALTER TABLE ONLY music.recording_owner FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN recording_owner.controlled; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording_owner.controlled IS 'True when you can license this share of the master, whether by owning it or
by agreement, such as a collaboration agreement that lets any owner grant
non-exclusive licenses on behalf of all.';

--
-- Name: recording_representation; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_representation (
    id integer NOT NULL,
    recording_id integer NOT NULL,
    contact_id integer,
    organization_id integer,
    is_exclusive boolean DEFAULT false NOT NULL,
    signed_on date,
    ends_on date,
    agent_share numeric(7,4),
    document_id integer,
    notes text,
    CONSTRAINT recording_representation_party CHECK ((num_nonnulls(contact_id, organization_id) = 1)),
    CONSTRAINT recording_representation_share CHECK (((agent_share IS NULL) OR ((agent_share >= (0)::numeric) AND (agent_share <= (100)::numeric)))),
    CONSTRAINT recording_representation_term CHECK (((ends_on IS NULL) OR (signed_on IS NULL) OR (ends_on >= signed_on)))
);

ALTER TABLE ONLY music.recording_representation FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE recording_representation; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.recording_representation IS 'A publisher or sync agent holding rights to license the master. Any number
of non-exclusive deals may run at once; an exclusive deal excludes every
other deal on the same recording for overlapping dates.';

--
-- Name: COLUMN recording_representation.ends_on; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording_representation.ends_on IS 'Blank for a term with no end.';

--
-- Name: COLUMN recording_representation.agent_share; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.recording_representation.agent_share IS 'Percent of the master-side sync fee the agent keeps.';

--
-- Name: recording_song; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_song (
    recording_id integer NOT NULL,
    song_id integer NOT NULL
);

ALTER TABLE ONLY music.recording_song FORCE ROW LEVEL SECURITY;

--
-- Name: recording_theme; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_theme (
    recording_id integer NOT NULL,
    theme_id integer NOT NULL
);

ALTER TABLE ONLY music.recording_theme FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE recording_theme; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.recording_theme IS 'The themes of a recording, any number.';

--
-- Name: recording_website; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_website (
    recording_id integer NOT NULL,
    website_id integer NOT NULL
);

ALTER TABLE ONLY music.recording_website FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE recording_website; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.recording_website IS 'The websites a recording is on, any number (#90).';

--
-- Name: song; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.song (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    title text NOT NULL,
    iswc music.iswc,
    lyrics text,
    notes text,
    public_domain_p boolean DEFAULT false NOT NULL,
    derived_from_id integer,
    derivation_type text,
    copyright_date date,
    copyright_number text,
    language_code music.iso_639_code,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    based_on text,
    easy_clear boolean DEFAULT false NOT NULL,
    claimant_contact_id integer,
    claimant_organization_id integer,
    slug text NOT NULL,
    CONSTRAINT song_claimant_one CHECK ((num_nonnulls(claimant_contact_id, claimant_organization_id) <= 1)),
    CONSTRAINT song_derivation CHECK (((derivation_type IS NULL) OR (derivation_type = ANY (ARRAY['arrangement'::text, 'translation'::text, 'adaptation'::text, 'sample'::text])))),
    CONSTRAINT song_derivation_pair CHECK ((((derived_from_id IS NULL) = (derivation_type IS NULL)) OR (derived_from_id IS NULL))),
    CONSTRAINT song_no_self CHECK (((derived_from_id IS NULL) OR (derived_from_id <> id))),
    CONSTRAINT song_title_trimmed CHECK (((title = btrim(title)) AND (title <> ''::text)))
);

ALTER TABLE ONLY music.song FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN song.public_domain_p; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.song.public_domain_p IS 'The source tune is in the public domain. With no shares claimed the song is free to use; with shares it is an arrangement, and one stop follows the arrangers'' shares (#11).';

--
-- Name: COLUMN song.based_on; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.song.based_on IS 'Source work not in this catalog: a public domain tune, or something whose
composition row does not exist here. Free text. Use derived_from_id instead
when the source is a real row.';

--
-- Name: COLUMN song.easy_clear; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.song.easy_clear IS 'Set by hand: this work can be cleared quickly for sync. Separate from one
stop, which is computed from the controlled shares.';

--
-- Name: COLUMN song.claimant_contact_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.song.claimant_contact_id IS 'Person named as claimant on the composition''s own registration.';

--
-- Name: COLUMN song.claimant_organization_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.song.claimant_organization_id IS 'Company named as claimant on the composition''s own registration, when a company rather than a person holds it.';

--
-- Name: COLUMN song.slug; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.song.slug IS 'The song''s web address after /song/, from its name (#60). Set by music.set_slug.';

--
-- Name: theme; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.theme (
    id integer NOT NULL,
    name text NOT NULL,
    CONSTRAINT theme_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: TABLE theme; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.theme IS 'What a recording is about or the scene it fits, such as Patriotic, Christmas or Road Trip, as music supervisors search for it. How it feels is a mood. A shared list: every user reads it, only the site admin changes it.';

--
-- Name: website; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.website (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    name text NOT NULL,
    url music.web_url NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT website_name_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

ALTER TABLE ONLY music.website FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE website; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.website IS 'The account''s own websites, such as a label''s or an artist''s site, each a name and its address. A recording is put on any number of them (music.recording_website), so a site can be built from the catalog. Deleting a website takes it off its recordings.';

--
-- Name: recording; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.recording WITH (security_invoker='true') AS
 SELECT id,
    title,
    version_label,
    isrc,
    duration_ms,
    bpm,
    tempo,
    key_signature,
    is_instrumental,
    is_cover,
    easy_clear,
    vocal_type_id,
    parental_warning,
    pitch_contact_id,
    pitch_comment,
    music.recording_pitch_comment_auto(id) AS pitch_comment_auto,
    ( SELECT pc.name
           FROM music.recording_pitch_contact(r.id) pc(name, contact_id)) AS pitch_contact_used,
    (EXISTS ( SELECT 1
           FROM music.recording_pitch_contact(r.id) recording_pitch_contact(name, contact_id))) AS has_pitch_contact,
    recorded_country,
    commissioned_country,
    p_line_year,
    copyright_number,
    copyright_date,
    description,
    keywords,
    sounds_like,
    notes,
    status_id,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('artist_id', ra.artist_id, 'role', ra.role, 'sequence', ra.sequence) ORDER BY ra.role, ra.sequence, ra.artist_id) AS jsonb_agg
           FROM music.recording_artist ra
          WHERE (ra.recording_id = r.id)), '[]'::jsonb) AS artists,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', o.id, 'contact_id', o.contact_id, 'organization_id', o.organization_id, 'share', o.share, 'controlled', o.controlled) ORDER BY o.id) AS jsonb_agg
           FROM music.recording_owner o
          WHERE (o.recording_id = r.id)), '[]'::jsonb) AS owners,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', d.id, 'contact_id', d.contact_id, 'organization_id', d.organization_id, 'is_exclusive', d.is_exclusive, 'signed_on', d.signed_on, 'ends_on', d.ends_on, 'agent_share', d.agent_share, 'document_id', d.document_id, 'notes', d.notes) ORDER BY d.signed_on, d.id) AS jsonb_agg
           FROM music.recording_representation d
          WHERE (d.recording_id = r.id)), '[]'::jsonb) AS representations,
    COALESCE(( SELECT sum(o.share) AS sum
           FROM music.recording_owner o
          WHERE (o.recording_id = r.id)), (0)::numeric) AS owner_total,
    ( SELECT NULLIF(btrim((('℗ '::text || COALESCE(((r.p_line_year)::text || ' '::text), ''::text)) || string_agg(COALESCE(ct.display_name, org.name), ', '::text ORDER BY o.share DESC NULLS LAST, o.id))), '℗'::text) AS "nullif"
           FROM ((music.recording_owner o
             LEFT JOIN music.contact ct ON ((ct.id = o.contact_id)))
             LEFT JOIN music.organization org ON ((org.id = o.organization_id)))
          WHERE (o.recording_id = r.id)) AS p_line,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('song_id', rs.song_id) ORDER BY rs.song_id) AS jsonb_agg
           FROM music.recording_song rs
          WHERE (rs.recording_id = r.id)), '[]'::jsonb) AS songs,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', c.id, 'contact_id', c.contact_id, 'organization_id', c.organization_id, 'credited_as', c.credited_as, 'role_ids', COALESCE(( SELECT array_agg(cr.role_id ORDER BY cr.role_id) AS array_agg
                   FROM music.recording_credit_role cr
                  WHERE (cr.credit_id = c.id)), '{}'::integer[]), 'instrument_ids', COALESCE(( SELECT array_agg(ci.instrument_id ORDER BY ci.instrument_id) AS array_agg
                   FROM music.recording_credit_instrument ci
                  WHERE (ci.credit_id = c.id)), '{}'::integer[]), 'share', c.share, 'featured_share', c.featured_share, 'notes', c.notes, 'performed_country', c.performed_country, 'performed_in', COALESCE(c.performed_country, r.recorded_country)) ORDER BY c.id) AS jsonb_agg
           FROM music.recording_credit c
          WHERE (c.recording_id = r.id)), '[]'::jsonb) AS credits,
    ( SELECT sum(c.featured_share) AS sum
           FROM music.recording_credit c
          WHERE (c.recording_id = r.id)) AS featured_total,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', f.id, 'title', f.title, 'file_type_id', f.file_type_id, 'storage_kind', f.storage_kind, 'storage_uri', f.storage_uri, 'format', f.format, 'is_lossless', f.is_lossless, 'sample_rate', f.sample_rate, 'bit_depth', f.bit_depth, 'bit_rate_kbps', f.bit_rate_kbps, 'channels', f.channels, 'duration_ms', f.duration_ms, 'notes', f.notes, 'file_name', f.file_name, 'byte_size', f.byte_size) ORDER BY f.id) AS jsonb_agg
           FROM music.audio_file f
          WHERE ((f.recording_id = r.id) AND (NOT (f.file_type_id IN ( SELECT t.id
                   FROM music.audio_file_type t
                  WHERE (t.name = ANY (ARRAY['Stem'::text, 'Multitrack'::text]))))))), '[]'::jsonb) AS audio_files,
    COALESCE(( SELECT array_agg(g.genre_id ORDER BY g.genre_id) AS array_agg
           FROM music.recording_genre g
          WHERE (g.recording_id = r.id)), '{}'::integer[]) AS genre_ids,
    COALESCE(( SELECT array_agg(m.mood_id ORDER BY m.mood_id) AS array_agg
           FROM music.recording_mood m
          WHERE (m.recording_id = r.id)), '{}'::integer[]) AS mood_ids,
    music.documents_of('recording_document'::text, 'recording_id'::text, id) AS documents,
        CASE
            WHEN (duration_ms IS NULL) THEN NULL::text
            ELSE to_char((((duration_ms / 1000))::double precision * '00:00:01'::interval), 'MI:SS'::text)
        END AS duration_display,
    (music.recording_one_stop_reason(id) IS NULL) AS one_stop,
    music.recording_one_stop_reason(id) AS one_stop_reason,
    created_at,
    updated_at,
    language_code,
    music.recording_language(id) AS language_used,
    multitracks_available,
    music.artist_billing(id, NULL::integer) AS artist_names,
    ( SELECT string_agg(s.title, ', '::text ORDER BY s.title) AS string_agg
           FROM (music.recording_song rs
             JOIN music.song s ON ((s.id = rs.song_id)))
          WHERE (rs.recording_id = r.id)) AS song_titles,
    ( SELECT st.name
           FROM music.asset_status st
          WHERE (st.id = r.status_id)) AS status_name,
    ( SELECT l.name
           FROM music.language l
          WHERE ((l.code)::text = (music.recording_language(r.id))::text)) AS language_name,
    COALESCE(( SELECT array_agg((ri.isrc)::text ORDER BY (ri.isrc)::text) AS array_agg
           FROM music.recording_isrc ri
          WHERE (ri.recording_id = r.id)), '{}'::text[]) AS other_isrcs,
    music.recording_copyright(id) AS copyright_status,
    COALESCE(( SELECT array_agg(rt.theme_id ORDER BY rt.theme_id) AS array_agg
           FROM music.recording_theme rt
          WHERE (rt.recording_id = r.id)), '{}'::integer[]) AS theme_ids,
    ( SELECT string_agg(t.name, ', '::text ORDER BY t.name) AS string_agg
           FROM (music.recording_theme rt
             JOIN music.theme t ON ((t.id = rt.theme_id)))
          WHERE (rt.recording_id = r.id)) AS theme_names,
    claimant_contact_id,
    claimant_organization_id,
    lyrics,
    slug,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', f.id, 'title', f.title, 'file_type_id', f.file_type_id, 'storage_kind', f.storage_kind, 'storage_uri', f.storage_uri, 'format', f.format, 'is_lossless', f.is_lossless, 'sample_rate', f.sample_rate, 'bit_depth', f.bit_depth, 'bit_rate_kbps', f.bit_rate_kbps, 'channels', f.channels, 'duration_ms', f.duration_ms, 'notes', f.notes, 'file_name', f.file_name, 'byte_size', f.byte_size) ORDER BY COALESCE(f.title, f.file_name), f.id) AS jsonb_agg
           FROM music.audio_file f
          WHERE ((f.recording_id = r.id) AND (f.file_type_id IN ( SELECT t.id
                   FROM music.audio_file_type t
                  WHERE (t.name = 'Stem'::text))))), '[]'::jsonb) AS stem_files,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', f.id, 'title', f.title, 'file_type_id', f.file_type_id, 'storage_kind', f.storage_kind, 'storage_uri', f.storage_uri, 'format', f.format, 'is_lossless', f.is_lossless, 'sample_rate', f.sample_rate, 'bit_depth', f.bit_depth, 'bit_rate_kbps', f.bit_rate_kbps, 'channels', f.channels, 'duration_ms', f.duration_ms, 'notes', f.notes, 'file_name', f.file_name, 'byte_size', f.byte_size) ORDER BY COALESCE(f.title, f.file_name), f.id) AS jsonb_agg
           FROM music.audio_file f
          WHERE ((f.recording_id = r.id) AND (f.file_type_id IN ( SELECT t.id
                   FROM music.audio_file_type t
                  WHERE (t.name = 'Multitrack'::text))))), '[]'::jsonb) AS multitrack_files,
    COALESCE(( SELECT array_agg(rw.website_id ORDER BY rw.website_id) AS array_agg
           FROM music.recording_website rw
          WHERE (rw.recording_id = r.id)), '{}'::integer[]) AS website_ids,
    ( SELECT string_agg(w.name, ', '::text ORDER BY w.name) AS string_agg
           FROM (music.recording_website rw
             JOIN music.website w ON ((w.id = rw.website_id)))
          WHERE (rw.recording_id = r.id)) AS website_names
   FROM music.recording r;

--
-- Name: COLUMN recording.audio_files; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.recording.audio_files IS 'The recording''s mixes, alternates and cuts: every audio file except stems and multitracks, which have lists of their own (#43).';

--
-- Name: COLUMN recording.artist_names; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.recording.artist_names IS 'Artists as billed (music.artist_billing), for the list and its sort.';

--
-- Name: COLUMN recording.song_titles; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.recording.song_titles IS 'Titles of the compositions recorded, for the list and its sort.';

--
-- Name: COLUMN recording.status_name; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.recording.status_name IS 'The status by name, so the list sorts by name.';

--
-- Name: COLUMN recording.language_name; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.recording.language_name IS 'The language used (language_used) by name, so the list sorts by name.';

--
-- Name: COLUMN recording.copyright_status; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.recording.copyright_status IS 'The registration that applies, its own, an attached document''s or a release''s (music.recording_copyright).';

--
-- Name: COLUMN recording.stem_files; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.recording.stem_files IS 'The recording''s stems, one file each, by name (#43). Saved with audio_files and multitrack_files.';

--
-- Name: COLUMN recording.multitrack_files; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.recording.multitrack_files IS 'The tracks of the recording''s multitrack session, one file each, by name (#43). Any one stored makes the pitch comment say Multitracks Available.';

--
-- Name: COLUMN recording.website_ids; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.recording.website_ids IS 'The websites the recording is on (#90). Saved through api.recording_write.';

--
-- Name: COLUMN recording.website_names; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.recording.website_names IS 'The recording''s websites by name, for the list.';

--
-- Name: lyrics_search(api.recording); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.lyrics_search(api.recording) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.recording_lyrics_doc($1.id) $_$;

--
-- Name: FUNCTION lyrics_search(api.recording); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.lyrics_search(api.recording) IS 'The recording''s own lyrics, else its songs'', for the Lyrics contain filter (#48).';

--
-- Name: song_copyright(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.song_copyright(p_song integer) RETURNS music.copyright_status
    LANGUAGE sql STABLE
    AS $$
  SELECT music.copyright_pick(s.copyright_number, s.copyright_date,
                              music.claimant_name(s.claimant_contact_id, s.claimant_organization_id),
                              ARRAY(SELECT j.document_id FROM music.song_document j WHERE j.song_id = s.id))
    FROM music.song s
   WHERE s.id = p_song
$$;

--
-- Name: FUNCTION song_copyright(p_song integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.song_copyright(p_song integer) IS 'The composition''s registration as it applies (see copyright_pick).';

--
-- Name: song_one_stop_reason(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.song_one_stop_reason(p_song integer) RETURNS text
    LANGUAGE sql STABLE
    AS $$
  SELECT CASE
    WHEN s.public_domain_p AND NOT music.song_has_shares(s.id) THEN NULL
    WHEN NOT EXISTS (SELECT 1 FROM music.song_publisher p WHERE p.song_id = s.id)
     AND NOT EXISTS (SELECT 1 FROM music.song_writer w WHERE w.song_id = s.id)
      THEN 'No writers or publishers entered'
    WHEN music.song_controlled_share(s.id) <> 100
      THEN format('Publishing controlled %s%%, not 100', trim_scale(music.song_controlled_share(s.id)))
  END
  FROM music.song s WHERE s.id = p_song
$$;

--
-- Name: FUNCTION song_one_stop_reason(p_song integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.song_one_stop_reason(p_song integer) IS 'Why a composition is not one stop, or NULL when it is: the publishing you
control totals 100, counting controlled publisher shares, or controlled
writer shares when there is no publisher. A public domain work is one stop.';

--
-- Name: song_publisher; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.song_publisher (
    id integer NOT NULL,
    song_id integer NOT NULL,
    organization_id integer,
    role_id integer NOT NULL,
    share numeric(7,4) DEFAULT 0 NOT NULL,
    controlled boolean DEFAULT false NOT NULL,
    for_writer_id integer,
    notes text,
    contact_id integer,
    CONSTRAINT song_publisher_party CHECK ((num_nonnulls(contact_id, organization_id) = 1)),
    CONSTRAINT song_publisher_share CHECK (((share >= (0)::numeric) AND (share <= (100)::numeric)))
);

ALTER TABLE ONLY music.song_publisher FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN song_publisher.for_writer_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.song_publisher.for_writer_id IS 'The writer on this song whose share the publisher administers. Blank means every writer on the song; a publisher for only some writers has a row per writer.';

--
-- Name: COLUMN song_publisher.contact_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.song_publisher.contact_id IS 'A person who holds their own publishing, in place of a company. Exactly one of contact_id and organization_id is set.';

--
-- Name: song_registration; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.song_registration (
    id integer NOT NULL,
    song_id integer NOT NULL,
    pro_code text NOT NULL,
    work_number text,
    registered_on date,
    notes text
);

ALTER TABLE ONLY music.song_registration FORCE ROW LEVEL SECURITY;

--
-- Name: song_title; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.song_title (
    id integer NOT NULL,
    song_id integer NOT NULL,
    title text NOT NULL,
    title_type text DEFAULT 'alternate'::text NOT NULL,
    language_code music.iso_639_code,
    CONSTRAINT song_title_alt_trimmed CHECK (((title = btrim(title)) AND (title <> ''::text))),
    CONSTRAINT song_title_type CHECK ((title_type = ANY (ARRAY['alternate'::text, 'translated'::text, 'working'::text, 'formal'::text, 'part'::text])))
);

ALTER TABLE ONLY music.song_title FORCE ROW LEVEL SECURITY;

--
-- Name: song_writer; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.song_writer (
    id integer NOT NULL,
    song_id integer NOT NULL,
    contact_id integer NOT NULL,
    role_id integer NOT NULL,
    share numeric(7,4) DEFAULT 0 NOT NULL,
    controlled boolean DEFAULT false NOT NULL,
    notes text,
    pro_code text,
    CONSTRAINT song_writer_share CHECK (((share >= (0)::numeric) AND (share <= (100)::numeric)))
);

ALTER TABLE ONLY music.song_writer FORCE ROW LEVEL SECURITY;

--
-- Name: song; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.song WITH (security_invoker='true') AS
 SELECT id,
    title,
    iswc,
    lyrics,
    notes,
    public_domain_p,
    easy_clear,
    derived_from_id,
    derivation_type,
    based_on,
    copyright_date,
    copyright_number,
    language_code,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', t.id, 'title', t.title, 'title_type', t.title_type, 'language_code', t.language_code) ORDER BY t.id) AS jsonb_agg
           FROM music.song_title t
          WHERE (t.song_id = s.id)), '[]'::jsonb) AS titles,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', r.id, 'pro_code', r.pro_code, 'work_number', r.work_number, 'registered_on', r.registered_on, 'notes', r.notes) ORDER BY r.id) AS jsonb_agg
           FROM music.song_registration r
          WHERE (r.song_id = s.id)), '[]'::jsonb) AS registrations,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', w.id, 'contact_id', w.contact_id, 'role_id', w.role_id, 'pro_code', w.pro_code, 'share', w.share, 'controlled', w.controlled, 'notes', w.notes) ORDER BY w.id) AS jsonb_agg
           FROM music.song_writer w
          WHERE (w.song_id = s.id)), '[]'::jsonb) AS writers,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', p.id, 'contact_id', p.contact_id, 'organization_id', p.organization_id, 'role_id', p.role_id, 'share', p.share, 'controlled', p.controlled, 'for_writer_id', p.for_writer_id, 'notes', p.notes) ORDER BY p.id) AS jsonb_agg
           FROM music.song_publisher p
          WHERE (p.song_id = s.id)), '[]'::jsonb) AS publishers,
    music.documents_of('song_document'::text, 'song_id'::text, id) AS documents,
    COALESCE(( SELECT sum(w.share) AS sum
           FROM music.song_writer w
          WHERE (w.song_id = s.id)), (0)::numeric) AS writer_total,
    COALESCE(( SELECT sum(p.share) AS sum
           FROM music.song_publisher p
          WHERE (p.song_id = s.id)), (0)::numeric) AS publisher_total,
    (music.song_one_stop_reason(id) IS NULL) AS one_stop,
    music.song_one_stop_reason(id) AS one_stop_reason,
    created_at,
    updated_at,
    ( SELECT string_agg(c.display_name, ', '::text ORDER BY w.share DESC NULLS LAST, w.id) AS string_agg
           FROM (music.song_writer w
             JOIN music.contact c ON ((c.id = w.contact_id)))
          WHERE (w.song_id = s.id)) AS writer_names,
    ( SELECT string_agg(COALESCE(o.name, c.display_name), ', '::text ORDER BY p.share DESC NULLS LAST, p.id) AS string_agg
           FROM ((music.song_publisher p
             LEFT JOIN music.organization o ON ((o.id = p.organization_id)))
             LEFT JOIN music.contact c ON ((c.id = p.contact_id)))
          WHERE (p.song_id = s.id)) AS publisher_names,
    ( SELECT l.name
           FROM music.language l
          WHERE ((l.code)::text = (s.language_code)::text)) AS language_name,
    music.song_copyright(id) AS copyright_status,
    claimant_contact_id,
    claimant_organization_id,
    slug
   FROM music.song s;

--
-- Name: COLUMN song.writer_names; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.song.writer_names IS 'Writers by share, for the list and its sort.';

--
-- Name: COLUMN song.publisher_names; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.song.publisher_names IS 'Publishers by share, for the list and its sort.';

--
-- Name: COLUMN song.language_name; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.song.language_name IS 'The language by name, so the list sorts by name.';

--
-- Name: COLUMN song.copyright_status; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.song.copyright_status IS 'The registration that applies (music.song_copyright).';

--
-- Name: lyrics_search(api.song); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.lyrics_search(api.song) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc(music.lyrics_text($1.lyrics)) $_$;

--
-- Name: FUNCTION lyrics_search(api.song); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.lyrics_search(api.song) IS 'The song''s lyrics for the Lyrics contain filter (#48), kept out of the main search so common words don''t match every song.';

--
-- Name: mail_recipients(text, integer); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.mail_recipients(p_record_type text, p_record_id integer) RETURNS TABLE(name text, email text, why text, is_primary boolean)
    LANGUAGE sql STABLE
    SET search_path TO 'music', 'pg_temp'
    AS $$
  SELECT DISTINCT ON (lower(e.email))
         party_name(e.contact_id, e.organization_id), e.email::text,
         coalesce(p.why, party_name(e.contact_id, e.organization_id)), e.is_primary
    FROM mail_parties(p_record_type, p_record_id) p
    JOIN contact_email e
      ON (e.contact_id = p.contact_id OR e.organization_id = p.organization_id)
   WHERE e.retired_at IS NULL
   ORDER BY lower(e.email), p.why NULLS LAST
$$;

--
-- Name: FUNCTION mail_recipients(p_record_type text, p_record_id integer); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.mail_recipients(p_record_type text, p_record_id integer) IS 'Email addresses to suggest when sending from a record (#70): its people and companies, with their part in it. Retired addresses are left out.';

--
-- Name: match_statement(integer); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.match_statement(statement_id integer) RETURNS integer
    LANGUAGE sql
    AS $$ SELECT music.match_statement(statement_id) $$;

--
-- Name: FUNCTION match_statement(statement_id integer); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.match_statement(statement_id integer) IS 'Matches a statement''s unmatched lines again, for instance after ISWCs or alternate titles were added to songs. Returns how many lines it matched.';

--
-- Name: me(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.me() RETURNS json
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
  SELECT json_build_object(
    'role', r.name,
    'site_admin', u.is_site_admin,
    'permissions', coalesce((
      SELECT json_agg(p.code ORDER BY p.code)
        FROM music.account_role_permission rp
        JOIN music.permission p ON p.id = rp.permission_id
       WHERE rp.role_id = u.role_id), '[]'::json),
    'country', coalesce(up.country_code::text, 'US'),
    'languages', coalesce(to_json(nullif(up.language_codes, '{}')), '["en"]'::json),
    'parental_warning', up.parental_warning,
    'websites', (SELECT coalesce(json_agg(w.id ORDER BY array_position(up.website_ids, w.id)), '[]'::json)
                   FROM music.website w
                  WHERE w.account_id = u.account_id AND w.id = ANY (up.website_ids)),
    'currency', a.currency_code::text)
    FROM music.user_account u
    JOIN music.account_role r ON r.id = u.role_id
    JOIN music.account a ON a.id = u.account_id
    LEFT JOIN music.user_preference up ON up.user_id = u.id
   WHERE u.id = music.current_app_user()
     AND u.account_id = music.current_account()
$$;

--
-- Name: FUNCTION me(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.me() IS 'The signed-in user''s role, permission codes and site admin flag, so the app can hide what the role cannot do; their default country (United States unless set in music.user_preference), the languages listed first in language pickers (English unless set), the explicit content and the websites a new recording starts on (none unless set); and the account currency.';

--
-- Name: name_files(jsonb); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.name_files(files jsonb) RETURNS jsonb
    LANGUAGE sql
    AS $_$
  WITH f AS (
    SELECT DISTINCT ON (lower(x->>'sha256'))
           lower(x->>'sha256') AS sha,
           btrim(x->>'file_name') AS name
      FROM jsonb_array_elements(coalesce(files, '[]'::jsonb)) x
     WHERE x->>'sha256' ~* '^[0-9a-f]{64}$'
       AND nullif(btrim(x->>'file_name'), '') IS NOT NULL
  ), a AS (
    UPDATE music.audio_file a
       SET file_name = f.name
      FROM f
     WHERE a.file_name IS NULL
       AND a.storage_kind IN ('local', 's3')
       AND substring(a.storage_uri FROM '([0-9a-f]{64})(\.[^/]*)?$') = f.sha
    RETURNING f.sha
  ), d AS (
    UPDATE music.document d
       SET file_name = f.name
      FROM f
     WHERE d.file_name IS NULL
       AND d.storage_kind IN ('local', 's3')
       AND substring(d.storage_uri FROM '([0-9a-f]{64})(\.[^/]*)?$') = f.sha
    RETURNING f.sha
  )
  SELECT jsonb_build_object(
           'audio', (SELECT count(*) FROM a),
           'documents', (SELECT count(*) FROM d),
           'matched', coalesce((SELECT jsonb_agg(DISTINCT s.sha)
                                  FROM (SELECT sha FROM a UNION SELECT sha FROM d) s),
                               '[]'::jsonb));
$_$;

--
-- Name: FUNCTION name_files(files jsonb); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.name_files(files jsonb) IS 'Names stored files that have no file name yet from the originals: files is an array of {sha256, file_name}, hashed in the browser. A file matches the audio files and documents whose stored object has that hash; rows that already have a name are left alone. Returns how many audio files and documents were named, and which hashes matched.';

--
-- Name: organization_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.organization_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _id integer;
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.organization WHERE id = OLD.id;
    RETURN OLD;
  END IF;

  IF TG_OP = 'INSERT' THEN
    INSERT INTO music.organization (name, pro_code, member_ipi, isni,
                                    country, notes)
    VALUES (btrim(NEW.name), NEW.pro_code, lpad(NEW.member_ipi, 11, '0'), NEW.isni,
            NEW.country, NEW.notes)
    RETURNING id INTO _id;
  ELSE
    UPDATE music.organization
       SET name = btrim(NEW.name), pro_code = NEW.pro_code,
           member_ipi = lpad(NEW.member_ipi, 11, '0'), isni = NEW.isni,
           country = NEW.country, notes = NEW.notes
     WHERE id = OLD.id;
    _id := OLD.id;
  END IF;

  PERFORM music.sync_documents('organization_document', 'organization_id',
                               _id, NEW.documents);

  NEW.id := _id;
  SELECT o.name, o.created_at, o.updated_at
    INTO NEW.name, NEW.created_at, NEW.updated_at
    FROM music.organization o WHERE o.id = _id;

  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION organization_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.organization_write() IS 'Runs as the signed-in user, so row security limits every write to that account.';

--
-- Name: pre_request(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.pre_request() RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF current_setting('request.path', true) = '/rpc/ask_run' THEN
    SET LOCAL statement_timeout = '15s';
  END IF;
  PERFORM api.check_session();
END
$$;

--
-- Name: FUNCTION pre_request(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.pre_request() IS 'PostgREST db-pre-request: a 15-second limit for api.ask_run (#71), which can''t limit the statement it runs in, then api.check_session.';

--
-- Name: recording_suggestions(integer); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.recording_suggestions(line_id integer) RETURNS TABLE(recording_id integer, title text, artist text, isrc text, score real)
    LANGUAGE sql STABLE
    AS $$
  WITH line AS (
    SELECT music.title_key(music.statement_value(l.data, s.mapping, 'title')) AS k,
           music.match_key(music.statement_value(l.data, s.mapping, 'artist')) AS a
      FROM music.statement_line l
      JOIN music.statement s ON s.id = l.statement_id
     WHERE l.id = line_id
  ), scored AS (
    SELECT r.id, public.similarity(music.title_key(r.title), line.k) AS sim,
           music.artist_billing(r.id, NULL) AS billing
      FROM music.recording r, line
     WHERE line.k IS NOT NULL
  )
  SELECT r.id, r.title, sc.billing, r.isrc::text,
         (sc.sim + CASE WHEN line.a IS NOT NULL AND music.match_key(sc.billing) = line.a THEN 0.3 ELSE 0 END)::real
    FROM scored sc
    JOIN music.recording r ON r.id = sc.id
   CROSS JOIN line
   WHERE sc.sim >= 0.3
   ORDER BY 5 DESC, r.title
   LIMIT 5
$$;

--
-- Name: FUNCTION recording_suggestions(line_id integer); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.recording_suggestions(line_id integer) IS 'Up to five recordings a master statement line may be, for matching by hand: titles that look like the line''s (trigram similarity of title_key, at least 0.3), scored higher when the recording''s artist is the line''s. Never matches anything itself.';

--
-- Name: recording_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.recording_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _id    integer;
  _cid   integer;
  _title text;
  _audio jsonb := coalesce(NEW.audio_files, '[]') || coalesce(NEW.stem_files, '[]')
                  || coalesce(NEW.multitrack_files, '[]');
  x      jsonb;
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.recording WHERE id = OLD.id;
    RETURN OLD;
  END IF;

  _title := nullif(btrim(coalesce(NEW.title, '')), '');

  IF _title IS NULL THEN
    SELECT s.title INTO _title
      FROM jsonb_array_elements(coalesce(NEW.songs, '[]')) y
      JOIN music.song s ON s.id = (y->>'song_id')::integer
     WHERE y->>'song_id' IS NOT NULL
     LIMIT 1;
  END IF;

  IF _title IS NULL THEN
    RAISE EXCEPTION 'a recording needs a title, or a song to take one from'
      USING HINT = 'enter a title on the Details tab, or link a composition on the Songs tab';
  END IF;

  IF TG_OP = 'INSERT' THEN
    INSERT INTO music.recording (title, version_label, isrc, duration_ms, bpm,
                                 tempo, key_signature, is_instrumental, is_cover, easy_clear,
                                 vocal_type_id, parental_warning, pitch_contact_id, pitch_comment,
                                 recorded_country, commissioned_country, p_line_year,
                                 copyright_number, copyright_date,
                                 claimant_contact_id, claimant_organization_id,
                                 description, keywords, sounds_like, notes,
                                 status_id, language_code, multitracks_available, lyrics)
    VALUES (_title, NEW.version_label, NEW.isrc, NEW.duration_ms, NEW.bpm,
            NEW.tempo, NEW.key_signature,
            coalesce(NEW.is_instrumental, false),
            coalesce(NEW.is_cover, false),
            coalesce(NEW.easy_clear, false),
            NEW.vocal_type_id,
            nullif(NEW.parental_warning, ''),
            NEW.pitch_contact_id,
            nullif(btrim(coalesce(NEW.pitch_comment, '')), ''),
            NEW.recorded_country, NEW.commissioned_country, NEW.p_line_year,
            nullif(btrim(coalesce(NEW.copyright_number, '')), ''),
            NEW.copyright_date,
            NEW.claimant_contact_id, NEW.claimant_organization_id,
            NEW.description, NEW.keywords, NEW.sounds_like, NEW.notes,
            NEW.status_id, NEW.language_code,
            coalesce(NEW.multitracks_available, false),
            CASE WHEN music.lyrics_text(NEW.lyrics) IS NOT NULL THEN NEW.lyrics END)
    RETURNING id INTO _id;
  ELSE
    UPDATE music.recording
       SET title = _title, version_label = NEW.version_label,
           isrc = NEW.isrc, duration_ms = NEW.duration_ms, bpm = NEW.bpm,
           tempo = NEW.tempo, key_signature = NEW.key_signature,
           is_instrumental = coalesce(NEW.is_instrumental, false),
           is_cover = coalesce(NEW.is_cover, false),
           easy_clear = coalesce(NEW.easy_clear, false),
           vocal_type_id = NEW.vocal_type_id,
           parental_warning = nullif(NEW.parental_warning, ''),
           pitch_contact_id = NEW.pitch_contact_id,
           pitch_comment = nullif(btrim(coalesce(NEW.pitch_comment, '')), ''),
           recorded_country = NEW.recorded_country,
           commissioned_country = NEW.commissioned_country,
           p_line_year = NEW.p_line_year,
           copyright_number = nullif(btrim(coalesce(NEW.copyright_number, '')), ''),
           copyright_date = NEW.copyright_date,
           claimant_contact_id = NEW.claimant_contact_id,
           claimant_organization_id = NEW.claimant_organization_id,
           description = NEW.description, keywords = NEW.keywords,
           sounds_like = NEW.sounds_like, notes = NEW.notes,
           status_id = NEW.status_id,
           language_code = NEW.language_code,
           multitracks_available = coalesce(NEW.multitracks_available, false),
           lyrics = CASE WHEN music.lyrics_text(NEW.lyrics) IS NOT NULL THEN NEW.lyrics END
     WHERE id = OLD.id;
    _id := OLD.id;
  END IF;

  DELETE FROM music.recording_artist ra
   WHERE ra.recording_id = _id
     AND ra.artist_id NOT IN (
           SELECT (y->>'artist_id')::integer
             FROM jsonb_array_elements(coalesce(NEW.artists,'[]')) y
            WHERE y->>'artist_id' IS NOT NULL);
  INSERT INTO music.recording_artist (recording_id, artist_id, role, sequence)
  SELECT _id, (y->>'artist_id')::integer,
         coalesce(nullif(y->>'role',''), 'main'),
         coalesce(nullif(y->>'sequence','')::smallint, 1)
    FROM jsonb_array_elements(coalesce(NEW.artists,'[]')) y
   WHERE y->>'artist_id' IS NOT NULL
      ON CONFLICT (recording_id, artist_id) DO UPDATE
         SET role = EXCLUDED.role, sequence = EXCLUDED.sequence;

  DELETE FROM music.recording_owner o
   WHERE o.recording_id = _id
     AND o.id NOT IN (SELECT (y->>'id')::integer
                        FROM jsonb_array_elements(coalesce(NEW.owners,'[]')) y
                       WHERE y->>'id' IS NOT NULL);
  UPDATE music.recording_owner o
     SET contact_id      = nullif(y->>'contact_id','')::integer,
         organization_id = nullif(y->>'organization_id','')::integer,
         share           = nullif(y->>'share','')::numeric,
         controlled      = coalesce((y->>'controlled')::boolean, false)
    FROM jsonb_array_elements(coalesce(NEW.owners,'[]')) y
   WHERE o.id = (y->>'id')::integer AND o.recording_id = _id;
  INSERT INTO music.recording_owner (recording_id, contact_id,
                                     organization_id, share, controlled)
  SELECT _id,
         nullif(y->>'contact_id','')::integer,
         nullif(y->>'organization_id','')::integer,
         nullif(y->>'share','')::numeric,
         coalesce((y->>'controlled')::boolean, false)
    FROM jsonb_array_elements(coalesce(NEW.owners,'[]')) y
   WHERE y->>'id' IS NULL
     AND (y->>'contact_id' IS NOT NULL OR y->>'organization_id' IS NOT NULL);

  DELETE FROM music.recording_representation d
   WHERE d.recording_id = _id
     AND d.id NOT IN (SELECT (y->>'id')::integer
                        FROM jsonb_array_elements(coalesce(NEW.representations,'[]')) y
                       WHERE y->>'id' IS NOT NULL);
  UPDATE music.recording_representation d
     SET contact_id      = nullif(y->>'contact_id','')::integer,
         organization_id = nullif(y->>'organization_id','')::integer,
         is_exclusive    = coalesce((y->>'is_exclusive')::boolean, false),
         signed_on       = nullif(y->>'signed_on','')::date,
         ends_on         = nullif(y->>'ends_on','')::date,
         agent_share     = nullif(y->>'agent_share','')::numeric,
         document_id     = nullif(y->>'document_id','')::integer,
         notes           = nullif(y->>'notes','')
    FROM jsonb_array_elements(coalesce(NEW.representations,'[]')) y
   WHERE d.id = (y->>'id')::integer AND d.recording_id = _id;
  INSERT INTO music.recording_representation
    (recording_id, contact_id, organization_id, is_exclusive, signed_on,
     ends_on, agent_share, document_id, notes)
  SELECT _id,
         nullif(y->>'contact_id','')::integer,
         nullif(y->>'organization_id','')::integer,
         coalesce((y->>'is_exclusive')::boolean, false),
         nullif(y->>'signed_on','')::date,
         nullif(y->>'ends_on','')::date,
         nullif(y->>'agent_share','')::numeric,
         nullif(y->>'document_id','')::integer,
         nullif(y->>'notes','')
    FROM jsonb_array_elements(coalesce(NEW.representations,'[]')) y
   WHERE y->>'id' IS NULL
     AND (y->>'contact_id' IS NOT NULL OR y->>'organization_id' IS NOT NULL);

  DELETE FROM music.recording_song rs
   WHERE rs.recording_id = _id
     AND rs.song_id NOT IN (
           SELECT (y->>'song_id')::integer
             FROM jsonb_array_elements(coalesce(NEW.songs,'[]')) y
            WHERE y->>'song_id' IS NOT NULL);
  INSERT INTO music.recording_song (recording_id, song_id)
  SELECT _id, (y->>'song_id')::integer
    FROM jsonb_array_elements(coalesce(NEW.songs,'[]')) y
   WHERE y->>'song_id' IS NOT NULL
      ON CONFLICT (recording_id, song_id) DO NOTHING;

  DELETE FROM music.recording_credit c
   WHERE c.recording_id = _id
     AND c.id NOT IN (SELECT (y->>'id')::integer
                        FROM jsonb_array_elements(coalesce(NEW.credits,'[]')) y
                       WHERE y->>'id' IS NOT NULL);

  FOR x IN SELECT * FROM jsonb_array_elements(coalesce(NEW.credits,'[]'))
  LOOP
    IF x->>'contact_id' IS NULL AND x->>'organization_id' IS NULL THEN
      CONTINUE;
    END IF;

    IF x->>'id' IS NULL THEN
      INSERT INTO music.recording_credit
        (recording_id, contact_id, organization_id, credited_as, share,
         featured_share, notes, performed_country)
      VALUES (_id,
              nullif(x->>'contact_id','')::integer,
              nullif(x->>'organization_id','')::integer,
              nullif(btrim(coalesce(x->>'credited_as','')),''),
              nullif(x->>'share','')::numeric,
              nullif(x->>'featured_share','')::numeric,
              nullif(x->>'notes',''),
              nullif(x->>'performed_country',''))
      RETURNING id INTO _cid;
    ELSE
      _cid := (x->>'id')::integer;
      UPDATE music.recording_credit
         SET contact_id = nullif(x->>'contact_id','')::integer,
             organization_id = nullif(x->>'organization_id','')::integer,
             credited_as = nullif(btrim(coalesce(x->>'credited_as','')),''),
             share = nullif(x->>'share','')::numeric,
             featured_share = nullif(x->>'featured_share','')::numeric,
             notes = nullif(x->>'notes',''),
             performed_country = nullif(x->>'performed_country','')
       WHERE id = _cid AND recording_id = _id;
    END IF;

    DELETE FROM music.recording_credit_role
     WHERE credit_id = _cid
       AND role_id NOT IN (
         SELECT (e)::integer
           FROM jsonb_array_elements_text(coalesce(x->'role_ids','[]')) e);
    INSERT INTO music.recording_credit_role (credit_id, role_id)
    SELECT _cid, (e)::integer
      FROM jsonb_array_elements_text(coalesce(x->'role_ids','[]')) e
        ON CONFLICT DO NOTHING;

    DELETE FROM music.recording_credit_instrument
     WHERE credit_id = _cid
       AND instrument_id NOT IN (
         SELECT (e)::integer
           FROM jsonb_array_elements_text(coalesce(x->'instrument_ids','[]')) e);
    INSERT INTO music.recording_credit_instrument (credit_id, instrument_id)
    SELECT _cid, (e)::integer
      FROM jsonb_array_elements_text(coalesce(x->'instrument_ids','[]')) e
        ON CONFLICT DO NOTHING;
  END LOOP;

  DELETE FROM music.audio_file f
   WHERE f.recording_id = _id
     AND f.id NOT IN (SELECT (y->>'id')::integer
                        FROM jsonb_array_elements(_audio) y
                       WHERE y->>'id' IS NOT NULL);
  UPDATE music.audio_file f
     SET title = nullif(y->>'title',''),
         file_type_id = coalesce(nullif(y->>'file_type_id','')::integer,
                                 music.default_audio_file_type(y->>'format')),
         storage_kind = coalesce(nullif(y->>'storage_kind',''), 'local'),
         storage_uri = y->>'storage_uri',
         format = nullif(y->>'format',''),
         is_lossless = nullif(y->>'is_lossless','')::boolean,
         sample_rate = nullif(y->>'sample_rate','')::integer,
         bit_depth = nullif(y->>'bit_depth','')::smallint,
         bit_rate_kbps = nullif(y->>'bit_rate_kbps','')::integer,
         channels = nullif(y->>'channels','')::smallint,
         duration_ms = nullif(y->>'duration_ms','')::integer,
         notes = nullif(y->>'notes',''),
         byte_size = coalesce(nullif(y->>'byte_size','')::bigint, f.byte_size),
         file_name = CASE WHEN y ? 'file_name'
                          THEN nullif(btrim(y->>'file_name'),'')
                          ELSE f.file_name END
    FROM jsonb_array_elements(_audio) y
   WHERE f.id = (y->>'id')::integer AND f.recording_id = _id;
  INSERT INTO music.audio_file (recording_id, title, file_type_id, storage_kind, storage_uri,
                                format, is_lossless, sample_rate, bit_depth,
                                bit_rate_kbps, channels, duration_ms, notes,
                                file_name, byte_size)
  SELECT _id, nullif(y->>'title',''),
         coalesce(nullif(y->>'file_type_id','')::integer,
                  music.default_audio_file_type(y->>'format')),
         coalesce(nullif(y->>'storage_kind',''), 'local'),
         y->>'storage_uri', nullif(y->>'format',''),
         nullif(y->>'is_lossless','')::boolean,
         nullif(y->>'sample_rate','')::integer,
         nullif(y->>'bit_depth','')::smallint,
         nullif(y->>'bit_rate_kbps','')::integer,
         nullif(y->>'channels','')::smallint,
         nullif(y->>'duration_ms','')::integer,
         nullif(y->>'notes',''),
         nullif(btrim(y->>'file_name'),''),
         nullif(y->>'byte_size','')::bigint
    FROM jsonb_array_elements(_audio) y
   WHERE y->>'id' IS NULL
     AND nullif(btrim(y->>'storage_uri'),'') IS NOT NULL;

  DELETE FROM music.recording_genre g
   WHERE g.recording_id = _id
     AND g.genre_id <> ALL (coalesce(NEW.genre_ids, '{}'::integer[]));
  INSERT INTO music.recording_genre (recording_id, genre_id)
  SELECT _id, unnest(coalesce(NEW.genre_ids, '{}'::integer[]))
      ON CONFLICT DO NOTHING;

  DELETE FROM music.recording_mood m
   WHERE m.recording_id = _id
     AND m.mood_id <> ALL (coalesce(NEW.mood_ids, '{}'::integer[]));
  INSERT INTO music.recording_mood (recording_id, mood_id)
  SELECT _id, unnest(coalesce(NEW.mood_ids, '{}'::integer[]))
      ON CONFLICT DO NOTHING;

  DELETE FROM music.recording_theme t
   WHERE t.recording_id = _id
     AND t.theme_id <> ALL (coalesce(NEW.theme_ids, '{}'::integer[]));
  INSERT INTO music.recording_theme (recording_id, theme_id)
  SELECT _id, unnest(coalesce(NEW.theme_ids, '{}'::integer[]))
      ON CONFLICT DO NOTHING;

  DELETE FROM music.recording_website w
   WHERE w.recording_id = _id
     AND w.website_id <> ALL (coalesce(NEW.website_ids, '{}'::integer[]));
  INSERT INTO music.recording_website (recording_id, website_id)
  SELECT _id, unnest(coalesce(NEW.website_ids, '{}'::integer[]))
      ON CONFLICT DO NOTHING;

  PERFORM music.sync_documents('recording_document', 'recording_id', _id,
                               NEW.documents);

  DELETE FROM music.recording_isrc ri
   WHERE ri.recording_id = _id
     AND ri.isrc::text <> ALL (SELECT upper(regexp_replace(v, '[^0-9A-Za-z]', '', 'g'))
                                 FROM unnest(coalesce(NEW.other_isrcs, '{}'::text[])) v);
  INSERT INTO music.recording_isrc (recording_id, isrc)
  SELECT DISTINCT _id, y.other_isrc
    FROM (SELECT upper(regexp_replace(v, '[^0-9A-Za-z]', '', 'g')) AS other_isrc
            FROM unnest(coalesce(NEW.other_isrcs, '{}'::text[])) v) y
   WHERE y.other_isrc <> ''
     AND y.other_isrc IS DISTINCT FROM (SELECT isrc::text FROM music.recording WHERE id = _id)
      ON CONFLICT (recording_id, isrc) DO NOTHING;

  NEW.id := _id;
  SELECT r.title, r.is_cover, r.created_at, r.updated_at
    INTO NEW.title, NEW.is_cover, NEW.created_at, NEW.updated_at
    FROM music.recording r WHERE r.id = _id;

  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION recording_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.recording_write() IS 'Runs as the signed-in user, so row security limits every write to that account. other_isrcs is replaced by the list sent.';

--
-- Name: release_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.release_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _id   integer;
  _upc  text := nullif(regexp_replace(coalesce(NEW.upc, ''), '[^0-9]', '', 'g'), '');
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.release WHERE id = OLD.id;
    RETURN OLD;
  END IF;

  IF TG_OP = 'INSERT' THEN
    INSERT INTO music.release (title, release_type, upc, catalog_number, label_id,
                               release_date, c_line_year, c_line_contact_id,
                               c_line_organization_id, primary_genre_id, notes,
                               copyright_number, copyright_date,
                               claimant_contact_id, claimant_organization_id)
    VALUES (btrim(NEW.title), coalesce(nullif(NEW.release_type, ''), 'Single'), _upc,
            nullif(btrim(coalesce(NEW.catalog_number, '')), ''), NEW.label_id,
            NEW.release_date, NEW.c_line_year,
            NEW.c_line_contact_id, NEW.c_line_organization_id,
            NEW.primary_genre_id, NEW.notes,
            nullif(btrim(coalesce(NEW.copyright_number, '')), ''), NEW.copyright_date,
            NEW.claimant_contact_id, NEW.claimant_organization_id)
    RETURNING id INTO _id;
  ELSE
    UPDATE music.release
       SET title = btrim(NEW.title),
           release_type = coalesce(nullif(NEW.release_type, ''), 'Single'),
           upc = _upc,
           catalog_number = nullif(btrim(coalesce(NEW.catalog_number, '')), ''),
           label_id = NEW.label_id,
           release_date = NEW.release_date,
           c_line_year = NEW.c_line_year,
           c_line_contact_id = NEW.c_line_contact_id,
           c_line_organization_id = NEW.c_line_organization_id,
           primary_genre_id = NEW.primary_genre_id,
           notes = NEW.notes,
           copyright_number = nullif(btrim(coalesce(NEW.copyright_number, '')), ''),
           copyright_date = NEW.copyright_date,
           claimant_contact_id = NEW.claimant_contact_id,
           claimant_organization_id = NEW.claimant_organization_id,
           updated_at = now()
     WHERE id = OLD.id;
    _id := OLD.id;
  END IF;

  DELETE FROM music.release_artist a
   WHERE a.release_id = _id
     AND a.artist_id NOT IN (SELECT (y->>'artist_id')::integer
                               FROM jsonb_array_elements(coalesce(NEW.artists, '[]')) y
                              WHERE y->>'artist_id' IS NOT NULL);
  INSERT INTO music.release_artist (release_id, artist_id, role, sequence)
  SELECT _id, (y->>'artist_id')::integer,
         coalesce(nullif(y->>'role', ''), 'main'),
         coalesce(nullif(y->>'sequence', '')::smallint, 1)
    FROM jsonb_array_elements(coalesce(NEW.artists, '[]')) y
   WHERE y->>'artist_id' IS NOT NULL
      ON CONFLICT (release_id, artist_id) DO UPDATE
         SET role = EXCLUDED.role, sequence = EXCLUDED.sequence;

  IF EXISTS (SELECT (y->>'recording_id')
               FROM jsonb_array_elements(coalesce(NEW.tracks, '[]')) y
              WHERE y->>'recording_id' IS NOT NULL
              GROUP BY 1 HAVING count(*) > 1) THEN
    RAISE EXCEPTION 'A recording can appear only once on a release.';
  END IF;

  DELETE FROM music.release_track t
   WHERE t.release_id = _id
     AND t.recording_id NOT IN (SELECT (y->>'recording_id')::integer
                                  FROM jsonb_array_elements(coalesce(NEW.tracks, '[]')) y
                                 WHERE y->>'recording_id' IS NOT NULL);
  INSERT INTO music.release_track (release_id, recording_id, disc_number, track_number)
  SELECT _id, s.recording_id, s.disc,
         row_number() OVER (PARTITION BY s.disc ORDER BY s.ord)
    FROM (SELECT (y->>'recording_id')::integer AS recording_id,
                 coalesce(nullif(y->>'disc_number', '')::smallint, 1) AS disc,
                 ord
            FROM jsonb_array_elements(coalesce(NEW.tracks, '[]')) WITH ORDINALITY AS e(y, ord)
           WHERE y->>'recording_id' IS NOT NULL) s
      ON CONFLICT (release_id, recording_id) DO UPDATE
         SET disc_number = EXCLUDED.disc_number, track_number = EXCLUDED.track_number;

  DELETE FROM music.release_distribution d
   WHERE d.release_id = _id
     AND d.id NOT IN (SELECT (y->>'id')::integer
                        FROM jsonb_array_elements(coalesce(NEW.distributions, '[]')) y
                       WHERE y->>'id' IS NOT NULL);
  UPDATE music.release_distribution d
     SET distributor_id = (y->>'distributor_id')::integer,
         distributor_release_id = nullif(btrim(coalesce(y->>'distributor_release_id', '')), ''),
         upc = nullif(regexp_replace(coalesce(y->>'upc', ''), '[^0-9]', '', 'g'), ''),
         submitted_on = nullif(y->>'submitted_on', '')::date,
         live_on = nullif(y->>'live_on', '')::date,
         taken_down_on = nullif(y->>'taken_down_on', '')::date,
         notes = nullif(y->>'notes', '')
    FROM jsonb_array_elements(coalesce(NEW.distributions, '[]')) y
   WHERE d.id = (y->>'id')::integer AND d.release_id = _id;
  INSERT INTO music.release_distribution (release_id, distributor_id, distributor_release_id,
                                          upc, submitted_on, live_on, taken_down_on, notes)
  SELECT _id, (y->>'distributor_id')::integer,
         nullif(btrim(coalesce(y->>'distributor_release_id', '')), ''),
         nullif(regexp_replace(coalesce(y->>'upc', ''), '[^0-9]', '', 'g'), ''),
         nullif(y->>'submitted_on', '')::date,
         nullif(y->>'live_on', '')::date,
         nullif(y->>'taken_down_on', '')::date,
         nullif(y->>'notes', '')
    FROM jsonb_array_elements(coalesce(NEW.distributions, '[]')) y
   WHERE y->>'id' IS NULL AND y->>'distributor_id' IS NOT NULL;

  PERFORM music.sync_documents('release_document', 'release_id', _id, NEW.documents);

  NEW.id := _id;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION release_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.release_write() IS 'Runs as the signed-in user, so row security limits every write to that account.';

--
-- Name: request_invite_link(text); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.request_invite_link(email text) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'public'
    AS $$
DECLARE
  _id uuid;
  _token text;
BEGIN
  FOR _id IN
    SELECT i.id
      FROM music.user_invite i
     WHERE lower(i.email) = lower(btrim(coalesce(request_invite_link.email, '')))
       AND i.accepted_at IS NULL
       AND i.sent_at < now() - interval '2 minutes'
       AND NOT EXISTS (SELECT 1 FROM music.user_account u
                        WHERE lower(u.email) = lower(i.email))
       FOR UPDATE
  LOOP
    _token := encode(gen_random_bytes(32), 'hex');
    UPDATE music.user_invite
       SET token_hash = sha256(convert_to(_token, 'UTF8')),
           sent_at = now(),
           expires_at = now() + interval '7 days'
     WHERE id = _id;
    PERFORM music.send_invite(_id, _token);
  END LOOP;
END;
$$;

--
-- Name: FUNCTION request_invite_link(email text); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.request_invite_link(email text) IS 'Emails a new link for every open invite to this address, for someone whose link expired or was replaced. Says nothing about whether an invite exists, and sends at most one link per invite every 2 minutes. Owner rights because the person is not signed in yet.';

--
-- Name: artist; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.artist (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    name text NOT NULL,
    sort_name text,
    kind text DEFAULT 'person'::text NOT NULL,
    isni music.isni_number,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    slug text NOT NULL,
    CONSTRAINT artist_kind CHECK ((kind = ANY (ARRAY['person'::text, 'group'::text]))),
    CONSTRAINT artist_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

ALTER TABLE ONLY music.artist FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN artist.slug; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.artist.slug IS 'The artist''s web address after /artist/, from its name (#60). Set by music.set_slug.';

--
-- Name: artist_member; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.artist_member (
    artist_id integer NOT NULL,
    contact_id integer NOT NULL,
    begin_date date,
    end_date date,
    notes text,
    CONSTRAINT artist_member_dates CHECK (((end_date IS NULL) OR (begin_date IS NULL) OR (end_date >= begin_date)))
);

ALTER TABLE ONLY music.artist_member FORCE ROW LEVEL SECURITY;

--
-- Name: artist; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.artist WITH (security_invoker='true') AS
 SELECT id,
    name,
    sort_name,
    kind,
    isni AS isni_own,
    COALESCE((isni)::text,
        CASE
            WHEN (kind = 'person'::text) THEN (( SELECT c.isni
               FROM (music.artist_member m
                 JOIN music.contact c ON ((c.id = m.contact_id)))
              WHERE ((m.artist_id = a.id) AND (c.isni IS NOT NULL))
             LIMIT 1))::text
            ELSE NULL::text
        END) AS isni,
    ((isni IS NULL) AND (kind = 'person'::text) AND (EXISTS ( SELECT 1
           FROM (music.artist_member m
             JOIN music.contact c ON ((c.id = m.contact_id)))
          WHERE ((m.artist_id = a.id) AND (c.isni IS NOT NULL))))) AS isni_inherited,
    notes,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('contact_id', m.contact_id, 'begin_date', m.begin_date, 'end_date', m.end_date, 'notes', m.notes) ORDER BY m.begin_date NULLS FIRST, m.contact_id) AS jsonb_agg
           FROM music.artist_member m
          WHERE (m.artist_id = a.id)), '[]'::jsonb) AS members,
    ( SELECT count(*) AS count
           FROM music.artist_member m
          WHERE (m.artist_id = a.id)) AS member_count,
    created_at,
    updated_at,
    COALESCE(NULLIF(btrim(sort_name), ''::text), name) AS sort_key,
    slug
   FROM music.artist a;

--
-- Name: COLUMN artist.sort_key; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.artist.sort_key IS 'What the artist sorts by: sort_name when set, such as Beatles, The, otherwise the name.';

--
-- Name: search(api.artist); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.artist) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.artist); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.artist) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: asset_status; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.asset_status WITH (security_invoker='true') AS
 SELECT id,
    name
   FROM music.asset_status;

--
-- Name: search(api.asset_status); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.asset_status) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.asset_status); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.asset_status) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: audio_file_type; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.audio_file_type WITH (security_invoker='true') AS
 SELECT id,
    name
   FROM music.audio_file_type;

--
-- Name: search(api.audio_file_type); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.audio_file_type) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.audio_file_type); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.audio_file_type) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: contact_email; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.contact_email (
    id integer NOT NULL,
    contact_id integer,
    email music.email_address NOT NULL,
    is_primary boolean DEFAULT false NOT NULL,
    note text,
    retired_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    organization_id integer,
    CONSTRAINT contact_email_owner_chk CHECK ((num_nonnulls(contact_id, organization_id) = 1)),
    CONSTRAINT email_trimmed CHECK (((email)::text = btrim((email)::text)))
);

ALTER TABLE ONLY music.contact_email FORCE ROW LEVEL SECURITY;

--
-- Name: contact_organization; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.contact_organization (
    contact_id integer NOT NULL,
    organization_id integer NOT NULL,
    title text,
    is_primary boolean DEFAULT false NOT NULL,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);

ALTER TABLE ONLY music.contact_organization FORCE ROW LEVEL SECURITY;

--
-- Name: contact_phone; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.contact_phone (
    id integer NOT NULL,
    contact_id integer,
    country_code smallint DEFAULT 1 NOT NULL,
    number text NOT NULL,
    extension text,
    is_primary boolean DEFAULT false NOT NULL,
    note text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    organization_id integer,
    CONSTRAINT contact_phone_owner_chk CHECK ((num_nonnulls(contact_id, organization_id) = 1)),
    CONSTRAINT phone_cc_range CHECK (((country_code >= 1) AND (country_code <= 999))),
    CONSTRAINT phone_trimmed CHECK (((number = btrim(number)) AND (number <> ''::text)))
);

ALTER TABLE ONLY music.contact_phone FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE contact_phone; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.contact_phone IS 'Deliberately denormalized: one row per contact per number, so a shared line
(company switchboard) is stored once per contact rather than once globally.
Tradeoff accepted for data-entry speed. Consequences: updating a shared number
touches N rows; reverse lookup requires matching free-text formats. The
normalized form would be a phone table plus a contact_phone junction.';

--
-- Name: COLUMN contact_phone.country_code; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.contact_phone.country_code IS 'ITU calling code, not an FK to country. Codes are not 1:1 with countries
(1 covers US/CA/Caribbean, 7 covers RU/KZ). Defaults to 1.';

--
-- Name: COLUMN contact_phone.number; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.contact_phone.number IS 'Free text, deliberately unvalidated beyond non-empty. No E.164 canonicalization.';

--
-- Name: contact; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.contact WITH (security_invoker='true') AS
 SELECT id,
    first_name,
    last_name,
    display_name,
    sort_name,
    credit_name,
    pro_code,
    member_ipi,
    isni,
    notes,
    ( SELECT e.email
           FROM music.contact_email e
          WHERE ((e.contact_id = c.id) AND e.is_primary AND (e.retired_at IS NULL))
         LIMIT 1) AS primary_email,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', e.id, 'email', e.email, 'is_primary', e.is_primary, 'note', e.note) ORDER BY e.is_primary DESC, e.id) AS jsonb_agg
           FROM music.contact_email e
          WHERE (e.contact_id = c.id)), '[]'::jsonb) AS emails,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', p.id, 'country_code', p.country_code, 'number', p.number, 'extension', p.extension, 'is_primary', p.is_primary, 'note', p.note) ORDER BY p.is_primary DESC, p.id) AS jsonb_agg
           FROM music.contact_phone p
          WHERE (p.contact_id = c.id)), '[]'::jsonb) AS phones,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('organization_id', o.organization_id, 'title', o.title, 'is_primary', o.is_primary) ORDER BY o.is_primary DESC, o.organization_id) AS jsonb_agg
           FROM music.contact_organization o
          WHERE (o.contact_id = c.id)), '[]'::jsonb) AS organizations,
    music.documents_of('contact_document'::text, 'contact_id'::text, id) AS documents,
    created_at,
    updated_at,
    slug
   FROM music.contact c;

--
-- Name: search(api.contact); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.contact) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.sort_name) $_$;

--
-- Name: FUNCTION search(api.contact); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.contact) IS 'The sort name, for search=fts(fold).term:*.';

--
-- Name: country; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.country (
    code music.iso_3166_alpha2 NOT NULL,
    name text NOT NULL,
    calling_code smallint,
    CONSTRAINT country_calling_code_check CHECK (((calling_code >= 1) AND (calling_code <= 999))),
    CONSTRAINT country_name_len CHECK ((length(name) <= 128)),
    CONSTRAINT country_name_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: COLUMN country.calling_code; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.country.calling_code IS 'ITU calling code, without the plus. Several countries share one (1 across North America and much of the Caribbean, 7 for Russia and Kazakhstan); empty for territories without one. A new phone number starts on the calling code of the user''s default country, or 1 when it has none.';

--
-- Name: country; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.country WITH (security_invoker='true') AS
 SELECT code,
    name,
    calling_code
   FROM music.country;

--
-- Name: search(api.country); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.country) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.country); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.country) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: contact_document; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.contact_document (
    contact_id integer NOT NULL,
    document_id integer NOT NULL,
    notes text
);

ALTER TABLE ONLY music.contact_document FORCE ROW LEVEL SECURITY;

--
-- Name: document; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.document (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    title text NOT NULL,
    document_type_id integer,
    storage_kind text DEFAULT 'local'::text NOT NULL,
    storage_uri text NOT NULL,
    external_ref text,
    mime_type text,
    byte_size bigint,
    sha256 text,
    document_date date,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    signed_on date,
    expires_on date,
    file_name text,
    claimant_contact_id integer,
    claimant_organization_id integer,
    slug text NOT NULL,
    CONSTRAINT document_claimant_one CHECK ((num_nonnulls(claimant_contact_id, claimant_organization_id) <= 1)),
    CONSTRAINT document_dates CHECK (((expires_on IS NULL) OR (signed_on IS NULL) OR (expires_on >= signed_on))),
    CONSTRAINT document_file_name_trimmed CHECK (((file_name IS NULL) OR ((file_name = btrim(file_name)) AND (file_name <> ''::text)))),
    CONSTRAINT document_kind CHECK ((storage_kind = ANY (ARRAY['local'::text, 's3'::text, 'paperless'::text, 'url'::text]))),
    CONSTRAINT document_trimmed CHECK (((title = btrim(title)) AND (title <> ''::text)))
);

ALTER TABLE ONLY music.document FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN document.external_ref; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.document.external_ref IS 'An outside reference for the document. On a Copyright Registration document, the registration number, such as SR 1-234-567, which then applies to every song, recording or release it is attached to.';

--
-- Name: COLUMN document.file_name; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.document.file_name IS 'The name the file had on the computer it was uploaded from. Storage names objects by their hash, so this is the only record of it. Empty for files uploaded before names were kept and for documents held elsewhere; api.name_files fills in stored ones.';

--
-- Name: COLUMN document.claimant_contact_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.document.claimant_contact_id IS 'On a Copyright Registration document, the person named as claimant. It applies wherever the document''s registration number does.';

--
-- Name: COLUMN document.claimant_organization_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.document.claimant_organization_id IS 'On a Copyright Registration document, the company named as claimant, when a company rather than a person holds it.';

--
-- Name: COLUMN document.slug; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.document.slug IS 'The document''s web address after /document/, from its name (#60). Set by music.set_slug.';

--
-- Name: organization_document; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.organization_document (
    organization_id integer NOT NULL,
    document_id integer NOT NULL,
    notes text
);

ALTER TABLE ONLY music.organization_document FORCE ROW LEVEL SECURITY;

--
-- Name: recording_document; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.recording_document (
    recording_id integer NOT NULL,
    document_id integer NOT NULL,
    notes text
);

ALTER TABLE ONLY music.recording_document FORCE ROW LEVEL SECURITY;

--
-- Name: song_document; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.song_document (
    song_id integer NOT NULL,
    document_id integer NOT NULL,
    notes text
);

ALTER TABLE ONLY music.song_document FORCE ROW LEVEL SECURITY;

--
-- Name: document; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.document WITH (security_invoker='true') AS
 SELECT id,
    title,
    document_type_id,
    storage_kind,
    storage_uri,
    external_ref,
    mime_type,
    byte_size,
    sha256,
    document_date,
    signed_on,
    expires_on,
    notes,
    COALESCE(( SELECT array_agg(sd.song_id ORDER BY sd.song_id) AS array_agg
           FROM music.song_document sd
          WHERE (sd.document_id = d.id)), '{}'::integer[]) AS song_ids,
    COALESCE(( SELECT array_agg(rd.recording_id ORDER BY rd.recording_id) AS array_agg
           FROM music.recording_document rd
          WHERE (rd.document_id = d.id)), '{}'::integer[]) AS recording_ids,
    COALESCE(( SELECT array_agg(cd.contact_id ORDER BY cd.contact_id) AS array_agg
           FROM music.contact_document cd
          WHERE (cd.document_id = d.id)), '{}'::integer[]) AS contact_ids,
    COALESCE(( SELECT array_agg(od.organization_id ORDER BY od.organization_id) AS array_agg
           FROM music.organization_document od
          WHERE (od.document_id = d.id)), '{}'::integer[]) AS organization_ids,
    created_at,
    updated_at,
    file_name,
    claimant_contact_id,
    claimant_organization_id,
    slug
   FROM music.document d;

--
-- Name: search(api.document); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.document) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.title, $1.file_name) $_$;

--
-- Name: FUNCTION search(api.document); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.document) IS 'The title, for search=fts(fold).term:*.';

--
-- Name: document_type; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.document_type (
    id integer NOT NULL,
    name text NOT NULL,
    CONSTRAINT document_type_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: document_type; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.document_type WITH (security_invoker='true') AS
 SELECT id,
    name
   FROM music.document_type;

--
-- Name: search(api.document_type); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.document_type) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.document_type); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.document_type) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: genre; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.genre (
    id integer NOT NULL,
    name text NOT NULL,
    parent_id integer,
    schema_class_id integer,
    mo_term text,
    CONSTRAINT genre_no_self CHECK (((parent_id IS NULL) OR (parent_id <> id))),
    CONSTRAINT genre_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: genre; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.genre WITH (security_invoker='true') AS
 SELECT id,
    name,
    parent_id,
    schema_class_id,
    mo_term
   FROM music.genre;

--
-- Name: search(api.genre); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.genre) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.genre); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.genre) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: instrument; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.instrument (
    id integer NOT NULL,
    name text NOT NULL,
    ddex_code text,
    CONSTRAINT instrument_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: COLUMN instrument.ddex_code; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.instrument.ddex_code IS 'DDEX InstrumentType value (allowed value sets version 011). UserDefined when
DDEX has no value, in which case exports carry the instrument''s own name.';

--
-- Name: instrument; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.instrument WITH (security_invoker='true') AS
 SELECT id,
    name
   FROM music.instrument;

--
-- Name: search(api.instrument); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.instrument) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.instrument); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.instrument) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: key_signature; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.key_signature (
    name text NOT NULL,
    tonic text NOT NULL,
    mode text NOT NULL,
    accidentals smallint NOT NULL,
    CONSTRAINT key_sig_mode CHECK ((mode = ANY (ARRAY['major'::text, 'minor'::text]))),
    CONSTRAINT key_sig_range CHECK (((accidentals >= '-7'::integer) AND (accidentals <= 7))),
    CONSTRAINT key_sig_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: key_signature; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.key_signature WITH (security_invoker='true') AS
 SELECT name,
    tonic,
    mode,
    accidentals
   FROM music.key_signature;

--
-- Name: search(api.key_signature); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.key_signature) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.key_signature); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.key_signature) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: language; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.language WITH (security_invoker='true') AS
 SELECT code,
    name,
    iso_name
   FROM music.language;

--
-- Name: search(api.language); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.language) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.language); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.language) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: mood; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.mood (
    id integer NOT NULL,
    name text NOT NULL,
    CONSTRAINT mood_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: mood; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.mood WITH (security_invoker='true') AS
 SELECT id,
    name
   FROM music.mood;

--
-- Name: search(api.mood); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.mood) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.mood); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.mood) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: organization; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.organization WITH (security_invoker='true') AS
 SELECT id,
    name,
    pro_code,
    member_ipi,
    isni,
    country,
    notes,
    music.documents_of('organization_document'::text, 'organization_id'::text, id) AS documents,
    created_at,
    updated_at,
    slug
   FROM music.organization o;

--
-- Name: search(api.organization); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.organization) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.organization); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.organization) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: search(api.recording); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.recording) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.recording_search_doc($1.id) $_$;

--
-- Name: FUNCTION search(api.recording); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.recording) IS 'Title, version, ISRC and other ISRCs, keywords, sounds like, description, themes, artist names, song titles, credit names and credited-as names, and master owner names, for search=fts(fold).term:*.';

--
-- Name: role; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.role (
    id integer NOT NULL,
    name text NOT NULL,
    role_group_id integer NOT NULL,
    description text,
    ddex_code text,
    credit_role boolean DEFAULT false NOT NULL,
    CONSTRAINT role_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: COLUMN role.ddex_code; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.role.ddex_code IS 'DDEX value for the role (allowed value sets version 011). Blank for business
roles, such as attorney or sync agent, that never appear in a DDEX message.';

--
-- Name: COLUMN role.credit_role; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.role.credit_role IS 'Offered in the Roles picker on a recording''s credits: performer and studio
roles, not publishing, ownership, or business relationships.';

--
-- Name: recording_role; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.recording_role WITH (security_invoker='true') AS
 SELECT id,
    name
   FROM music.role
  WHERE credit_role;

--
-- Name: search(api.recording_role); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.recording_role) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.recording_role); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.recording_role) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: gtin_valid(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.gtin_valid(p text) RETURNS boolean
    LANGUAGE sql IMMUTABLE
    AS $_$
  SELECT p ~ '^[0-9]{12,13}$'
     AND (SELECT (10 - sum(substr(p, length(p) - i, 1)::int
                         * CASE WHEN i % 2 = 1 THEN 3 ELSE 1 END) % 10) % 10
            FROM generate_series(1, length(p) - 1) i) = right(p, 1)::int
$_$;

--
-- Name: FUNCTION gtin_valid(p text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.gtin_valid(p text) IS 'True for a 12-digit UPC or 13-digit EAN whose check digit is correct.';

--
-- Name: release_copyright(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.release_copyright(p_release integer) RETURNS music.copyright_status
    LANGUAGE sql STABLE
    AS $$
  SELECT music.copyright_pick(r.copyright_number, r.copyright_date,
                              music.claimant_name(r.claimant_contact_id, r.claimant_organization_id),
                              ARRAY(SELECT j.document_id FROM music.release_document j WHERE j.release_id = r.id))
    FROM music.release r
   WHERE r.id = p_release
$$;

--
-- Name: FUNCTION release_copyright(p_release integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.release_copyright(p_release integer) IS 'The release''s registration as it applies (see copyright_pick).';

--
-- Name: release_status(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.release_status(p_release integer) RETURNS text
    LANGUAGE sql STABLE
    AS $$
  SELECT CASE
    WHEN NOT EXISTS (SELECT 1 FROM music.release_distribution d WHERE d.release_id = p_release)
      THEN 'Draft'
    WHEN EXISTS (SELECT 1 FROM music.release_distribution d
                  WHERE d.release_id = p_release AND d.live_on <= current_date
                    AND (d.taken_down_on IS NULL OR d.taken_down_on > current_date))
      THEN 'Live'
    WHEN EXISTS (SELECT 1 FROM music.release_distribution d
                  WHERE d.release_id = p_release AND d.taken_down_on IS NULL
                    AND (d.live_on IS NULL OR d.live_on > current_date))
      THEN 'Submitted'
    ELSE 'Taken down'
  END
$$;

--
-- Name: FUNCTION release_status(p_release integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.release_status(p_release integer) IS 'Draft with no distributions; Live while any distribution is live; Submitted
when one is awaiting its live date; otherwise Taken down.';

--
-- Name: release; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.release (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    title text NOT NULL,
    release_type text DEFAULT 'Single'::text NOT NULL,
    upc text,
    catalog_number text,
    label_id integer,
    release_date date,
    c_line_year integer,
    primary_genre_id integer,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    c_line_contact_id integer,
    c_line_organization_id integer,
    copyright_number text,
    copyright_date date,
    claimant_contact_id integer,
    claimant_organization_id integer,
    slug text NOT NULL,
    CONSTRAINT release_c_line_one_owner CHECK ((num_nonnulls(c_line_contact_id, c_line_organization_id) <= 1)),
    CONSTRAINT release_c_line_year CHECK (((c_line_year IS NULL) OR ((c_line_year >= 1900) AND (c_line_year <= 2200)))),
    CONSTRAINT release_claimant_one CHECK ((num_nonnulls(claimant_contact_id, claimant_organization_id) <= 1)),
    CONSTRAINT release_title_trimmed CHECK (((title = btrim(title)) AND (title <> ''::text))),
    CONSTRAINT release_type_ddex CHECK ((release_type = ANY (ARRAY['Single'::text, 'EP'::text, 'Album'::text]))),
    CONSTRAINT release_upc_valid CHECK (((upc IS NULL) OR music.gtin_valid(upc)))
);

ALTER TABLE ONLY music.release FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE release; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.release IS 'A product delivered to stores: a single, EP, or album, identified by its UPC.';

--
-- Name: COLUMN release.release_type; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.release.release_type IS 'DDEX ReleaseType: Single, EP, or Album.';

--
-- Name: COLUMN release.upc; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.release.upc IS 'The release''s own UPC or EAN, kept when it moves between distributors.';

--
-- Name: COLUMN release.c_line_contact_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.release.c_line_contact_id IS 'Person named in the C line, the copyright in the artwork and packaging.';

--
-- Name: COLUMN release.c_line_organization_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.release.c_line_organization_id IS 'Company named in the C line, when a company rather than a person owns it.';

--
-- Name: COLUMN release.copyright_number; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.release.copyright_number IS 'Registration number for the release as a whole, such as a US Copyright Office SR number for an album registered as one work, or VA for its artwork. Separate from its recordings'' and songs'' registrations.';

--
-- Name: COLUMN release.copyright_date; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.release.copyright_date IS 'The date of the release''s registration.';

--
-- Name: COLUMN release.claimant_contact_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.release.claimant_contact_id IS 'Person named as claimant on the release''s own registration.';

--
-- Name: COLUMN release.claimant_organization_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.release.claimant_organization_id IS 'Company named as claimant on the release''s own registration, when a company rather than a person holds it.';

--
-- Name: COLUMN release.slug; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.release.slug IS 'The release''s web address after /release/, from its name (#60). Set by music.set_slug.';

--
-- Name: release_artist; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.release_artist (
    release_id integer NOT NULL,
    artist_id integer NOT NULL,
    role text DEFAULT 'main'::text NOT NULL,
    sequence smallint DEFAULT 1 NOT NULL,
    CONSTRAINT release_artist_role CHECK ((role = ANY (ARRAY['main'::text, 'featured'::text])))
);

ALTER TABLE ONLY music.release_artist FORCE ROW LEVEL SECURITY;

--
-- Name: release_distribution; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.release_distribution (
    id integer NOT NULL,
    release_id integer NOT NULL,
    distributor_id integer NOT NULL,
    distributor_release_id text,
    upc text,
    submitted_on date,
    live_on date,
    taken_down_on date,
    notes text,
    CONSTRAINT release_distribution_term CHECK (((taken_down_on IS NULL) OR (live_on IS NULL) OR (taken_down_on >= live_on))),
    CONSTRAINT release_distribution_upc_valid CHECK (((upc IS NULL) OR music.gtin_valid(upc)))
);

ALTER TABLE ONLY music.release_distribution FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN release_distribution.upc; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.release_distribution.upc IS 'A UPC this distributor issued itself, when it differs from the release''s own.';

--
-- Name: release_track; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.release_track (
    id integer NOT NULL,
    release_id integer NOT NULL,
    recording_id integer NOT NULL,
    disc_number smallint DEFAULT 1 NOT NULL,
    track_number smallint NOT NULL,
    CONSTRAINT release_track_numbers CHECK (((disc_number >= 1) AND (track_number >= 1)))
);

ALTER TABLE ONLY music.release_track FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN release_track.track_number; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.release_track.track_number IS 'Position within its disc, assigned from the order of the track list on save.';

--
-- Name: release; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.release WITH (security_invoker='true') AS
 SELECT id,
    title,
    release_type,
    upc,
    catalog_number,
    label_id,
    release_date,
    c_line_year,
    c_line_contact_id,
    c_line_organization_id,
    primary_genre_id,
    notes,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('artist_id', a.artist_id, 'role', a.role, 'sequence', a.sequence) ORDER BY a.role, a.sequence, a.artist_id) AS jsonb_agg
           FROM music.release_artist a
          WHERE (a.release_id = r.id)), '[]'::jsonb) AS artists,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('recording_id', t.recording_id, 'disc_number', t.disc_number, 'track_number', t.track_number) ORDER BY t.disc_number, t.track_number) AS jsonb_agg
           FROM music.release_track t
          WHERE (t.release_id = r.id)), '[]'::jsonb) AS tracks,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('id', d.id, 'distributor_id', d.distributor_id, 'distributor_release_id', d.distributor_release_id, 'upc', d.upc, 'submitted_on', d.submitted_on, 'live_on', d.live_on, 'taken_down_on', d.taken_down_on, 'notes', d.notes) ORDER BY d.live_on, d.id) AS jsonb_agg
           FROM music.release_distribution d
          WHERE (d.release_id = r.id)), '[]'::jsonb) AS distributions,
    music.documents_of('release_document'::text, 'release_id'::text, id) AS documents,
    music.release_status(id) AS status,
    ( SELECT count(*) AS count
           FROM music.release_track t
          WHERE (t.release_id = r.id)) AS track_count,
    ( SELECT
                CASE
                    WHEN (sum(rec.duration_ms) IS NULL) THEN NULL::text
                    ELSE to_char((((sum(rec.duration_ms) / 1000))::double precision * '00:00:01'::interval),
                    CASE
                        WHEN (sum(rec.duration_ms) >= 3600000) THEN 'HH24:MI:SS'::text
                        ELSE 'MI:SS'::text
                    END)
                END AS to_char
           FROM (music.release_track t
             JOIN music.recording rec ON ((rec.id = t.recording_id)))
          WHERE (t.release_id = r.id)) AS duration_display,
    ( SELECT
                CASE
                    WHEN ((r.c_line_year IS NOT NULL) OR (COALESCE(o.name, c.display_name) IS NOT NULL)) THEN btrim((('© '::text || COALESCE(((r.c_line_year)::text || ' '::text), ''::text)) || COALESCE(o.name, c.display_name, ''::text)))
                    ELSE NULL::text
                END AS "case"
           FROM ((( SELECT 1 AS "?column?") x
             LEFT JOIN music.organization o ON ((o.id = r.c_line_organization_id)))
             LEFT JOIN music.contact c ON ((c.id = r.c_line_contact_id)))) AS c_line,
    created_at,
    updated_at,
    music.artist_billing(NULL::integer, id) AS artist_names,
    ( SELECT o.name
           FROM music.organization o
          WHERE (o.id = r.label_id)) AS label_name,
    ( SELECT sum(rec.duration_ms) AS sum
           FROM (music.release_track t
             JOIN music.recording rec ON ((rec.id = t.recording_id)))
          WHERE (t.release_id = r.id)) AS duration_ms,
    ( SELECT g.name
           FROM music.genre g
          WHERE (g.id = r.primary_genre_id)) AS primary_genre_name,
    copyright_number,
    copyright_date,
    music.release_copyright(id) AS copyright_status,
    claimant_contact_id,
    claimant_organization_id,
    slug
   FROM music.release r;

--
-- Name: COLUMN release.artist_names; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.release.artist_names IS 'Artists as billed (music.artist_billing), for the list and its sort.';

--
-- Name: COLUMN release.label_name; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.release.label_name IS 'The label by name, for the list and its sort.';

--
-- Name: COLUMN release.duration_ms; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.release.duration_ms IS 'Total length of the tracks in milliseconds, so Length sorts by time.';

--
-- Name: COLUMN release.primary_genre_name; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.release.primary_genre_name IS 'The primary genre by name, for the list and its sort.';

--
-- Name: COLUMN release.copyright_status; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON COLUMN api.release.copyright_status IS 'The registration that applies (music.release_copyright).';

--
-- Name: search(api.release); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.release) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$
  SELECT music.search_doc(
    $1.title, $1.upc, $1.catalog_number, $1.label_name, $1.artist_names,
    (SELECT string_agg(concat_ws(' ', r.title, r.version_label, r.isrc), ' ') FROM music.release_track t JOIN music.recording r ON r.id = t.recording_id WHERE t.release_id = $1.id))
$_$;

--
-- Name: FUNCTION search(api.release); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.release) IS 'Title, UPC, catalog number, label, artist names, and track titles, versions and ISRCs, for search=fts(fold).term:*.';

--
-- Name: search(api.song); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.song) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.song_search_doc($1.id) $_$;

--
-- Name: FUNCTION search(api.song); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.song) IS 'Title, alt titles, ISWC, writer and publisher names and registration work numbers, for search=fts(fold).term:*.';

--
-- Name: theme; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.theme WITH (security_invoker='true') AS
 SELECT id,
    name
   FROM music.theme;

--
-- Name: search(api.theme); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.theme) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.theme); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.theme) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: current_app_user(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.current_app_user() RETURNS uuid
    LANGUAGE sql STABLE
    AS $$ SELECT (nullif(current_setting('request.jwt.claims', true), '')::json->>'sub')::uuid $$;

--
-- Name: FUNCTION current_app_user(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.current_app_user() IS 'The signed-in user from the request token; null outside an API request.';

--
-- Name: account; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.account (
    id uuid DEFAULT uuidv7() NOT NULL,
    name text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    currency_code music.iso_4217_code DEFAULT 'USD'::text NOT NULL,
    CONSTRAINT account_name_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

ALTER TABLE ONLY music.account FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN account.currency_code; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.account.currency_code IS 'The currency the account reports in. A statement in another currency is converted into it at its payout. Changing it needs money.edit and money.view, and is refused once the account has statements.';

--
-- Name: transaction; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.transaction (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    kind text NOT NULL,
    transaction_date date NOT NULL,
    category_id integer CONSTRAINT transaction_category_id_not_null1 NOT NULL,
    description text NOT NULL,
    contact_id integer,
    organization_id integer,
    currency_code music.iso_4217_code NOT NULL,
    amount numeric NOT NULL,
    account_amount numeric NOT NULL,
    recoupable boolean DEFAULT false NOT NULL,
    recoup_contact_id integer,
    recoup_organization_id integer,
    notes text,
    created_by uuid DEFAULT music.current_app_user(),
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    imported_data jsonb,
    CONSTRAINT transaction_account_amount_sign CHECK ((sign(account_amount) = sign(amount))),
    CONSTRAINT transaction_amount_nonzero CHECK ((amount <> (0)::numeric)),
    CONSTRAINT transaction_description_trimmed CHECK (((description = btrim(description)) AND (description <> ''::text))),
    CONSTRAINT transaction_imported_data_object CHECK (((imported_data IS NULL) OR (jsonb_typeof(imported_data) = 'object'::text))),
    CONSTRAINT transaction_kind CHECK ((kind = ANY (ARRAY['income'::text, 'expense'::text]))),
    CONSTRAINT transaction_one_party CHECK (((contact_id IS NULL) OR (organization_id IS NULL))),
    CONSTRAINT transaction_recoup_expense CHECK (((NOT recoupable) OR (kind = 'expense'::text))),
    CONSTRAINT transaction_recoup_party CHECK (((recoupable = ((recoup_contact_id IS NOT NULL) OR (recoup_organization_id IS NOT NULL))) AND ((recoup_contact_id IS NULL) OR (recoup_organization_id IS NULL))))
);

ALTER TABLE ONLY music.transaction FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE transaction; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.transaction IS 'Income or expense entered by hand: a sync fee, a mastering bill, an advance. Statement income is not entered here; imported statement lines are income already. Project accounting for reporting: no payments or bank deposits are recorded. What it is for is in transaction_split; none means overhead.';

--
-- Name: COLUMN transaction.kind; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.kind IS 'income or expense. The amounts carry the sign of the money within the kind: a refund of an expense is a negative expense.';

--
-- Name: COLUMN transaction.transaction_date; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.transaction_date IS 'The date it is reported by, such as the invoice or receipt date.';

--
-- Name: COLUMN transaction.description; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.description IS 'What it was, as it should read in a list or report.';

--
-- Name: COLUMN transaction.contact_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.contact_id IS 'The person paid, or who paid. At most one of contact_id and organization_id.';

--
-- Name: COLUMN transaction.organization_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.organization_id IS 'The company paid, or that paid. At most one of contact_id and organization_id.';

--
-- Name: COLUMN transaction.currency_code; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.currency_code IS 'The currency of the bill or payment as it was made.';

--
-- Name: COLUMN transaction.amount; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.amount IS 'The amount in currency_code, as on the bill or receipt.';

--
-- Name: COLUMN transaction.account_amount; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.account_amount IS 'The amount in the account currency, which reports use. Set from amount when currency_code is the account currency; otherwise entered, at the rate actually paid.';

--
-- Name: COLUMN transaction.recoupable; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.recoupable IS 'An expense to be recouped from a person''s or company''s royalties, such as a recording cost recouped from an artist. Set exactly when the recoup party is.';

--
-- Name: COLUMN transaction.recoup_contact_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.recoup_contact_id IS 'The person the expense is recouped from. At most one of recoup_contact_id and recoup_organization_id.';

--
-- Name: COLUMN transaction.recoup_organization_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.recoup_organization_id IS 'The company the expense is recouped from.';

--
-- Name: COLUMN transaction.imported_data; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction.imported_data IS 'For an imported transaction, the row it came from, keyed by header with values as text, exactly as in the file; null for one entered by hand. The audit copy, as statement_line.data is: set on insert and never changed by api.transaction_write. Totals read the typed columns, never this.';

--
-- Name: transaction_category; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.transaction_category (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    name text NOT NULL,
    CONSTRAINT transaction_category_name_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

ALTER TABLE ONLY music.transaction_category FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE transaction_category; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.transaction_category IS 'The account''s own list of income and expense categories, such as Mastering, Artwork or Sync fee. Added from the transaction form as needed; a category in use cannot be deleted.';

--
-- Name: transaction_split; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.transaction_split (
    id integer NOT NULL,
    transaction_id integer NOT NULL,
    song_id integer,
    recording_id integer,
    release_id integer,
    weight numeric DEFAULT 1 NOT NULL,
    CONSTRAINT transaction_split_one_target CHECK ((num_nonnulls(song_id, recording_id, release_id) = 1)),
    CONSTRAINT transaction_split_weight CHECK ((weight > (0)::numeric))
);

ALTER TABLE ONLY music.transaction_split FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE transaction_split; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.transaction_split IS 'What a transaction is for: one song, recording or release per row. Each row''s share is its weight over the total weight of the transaction''s rows, computed in api.transaction and never stored. A transaction with no rows is overhead, for the catalog as a whole.';

--
-- Name: COLUMN transaction_split.weight; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.transaction_split.weight IS 'Relative share, above 0, default 1: three rows of weight 1 share a third each.';

--
-- Name: transaction; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.transaction WITH (security_invoker='true') AS
 SELECT t.id,
    t.kind,
    t.transaction_date,
    t.category_id,
    c.name AS category_name,
    t.description,
    t.contact_id,
    t.organization_id,
    COALESCE(pc.display_name, po.name) AS party_name,
    t.currency_code,
    t.amount,
    t.account_amount,
    a.currency_code AS account_currency,
    t.recoupable,
    t.recoup_contact_id,
    t.recoup_organization_id,
    COALESCE(rc.display_name, ro.name) AS recoup_name,
    t.notes,
    COALESCE(s.splits, '[]'::jsonb) AS splits,
    COALESCE(s.applies_to, 'Overhead'::text) AS applies_to,
    music.documents_of('transaction_document'::text, 'transaction_id'::text, t.id) AS documents,
    t.created_by,
    t.created_at,
    t.updated_at,
    t.imported_data
   FROM (((((((music.transaction t
     JOIN music.transaction_category c ON ((c.id = t.category_id)))
     JOIN music.account a ON ((a.id = t.account_id)))
     LEFT JOIN music.contact pc ON ((pc.id = t.contact_id)))
     LEFT JOIN music.organization po ON ((po.id = t.organization_id)))
     LEFT JOIN music.contact rc ON ((rc.id = t.recoup_contact_id)))
     LEFT JOIN music.organization ro ON ((ro.id = t.recoup_organization_id)))
     LEFT JOIN LATERAL ( SELECT jsonb_agg(jsonb_build_object('id', x.id, 'target', x.target, 'song_id', x.song_id, 'recording_id', x.recording_id, 'release_id', x.release_id, 'title', x.title, 'weight', x.weight, 'share', x.share) ORDER BY x.id) AS splits,
            string_agg(x.title, ', '::text ORDER BY x.id) AS applies_to
           FROM ( SELECT sp.id,
                    sp.song_id,
                    sp.recording_id,
                    sp.release_id,
                    sp.weight,
                        CASE
                            WHEN (sp.song_id IS NOT NULL) THEN 'song'::text
                            WHEN (sp.recording_id IS NOT NULL) THEN 'recording'::text
                            ELSE 'release'::text
                        END AS target,
                    COALESCE(so.title, r.title, re.title) AS title,
                    round((sp.weight / sum(sp.weight) OVER ()), 6) AS share
                   FROM (((music.transaction_split sp
                     LEFT JOIN music.song so ON ((so.id = sp.song_id)))
                     LEFT JOIN music.recording r ON ((r.id = sp.recording_id)))
                     LEFT JOIN music.release re ON ((re.id = sp.release_id)))
                  WHERE (sp.transaction_id = t.id)) x) s ON (true));

--
-- Name: VIEW transaction; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.transaction IS 'Income and expenses, entered by hand or imported. splits lists what each is for (target song, recording or release, its id and weight; share is computed); applies_to names them, or reads Overhead when there are none. documents are its receipts. account_amount is computed when currency_code is the account currency. imported_data is the original row of an imported one, kept on insert and ignored on update.';

--
-- Name: search(api.transaction); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.transaction) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.description, $1.category_name, $1.party_name, $1.recoup_name, $1.applies_to, $1.notes) $_$;

--
-- Name: FUNCTION search(api.transaction); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.transaction) IS 'Description, category, party, recoup party, what it is for and notes, for search=fts(fold).term:*.';

--
-- Name: transaction_category; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.transaction_category WITH (security_invoker='true') AS
 SELECT id,
    name,
    ( SELECT count(*) AS count
           FROM music.transaction t
          WHERE (t.category_id = c.id)) AS transaction_count
   FROM music.transaction_category c;

--
-- Name: VIEW transaction_category; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.transaction_category IS 'The account''s income and expense categories. Insert or update name; transaction_count is computed.';

--
-- Name: search(api.transaction_category); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.transaction_category) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.transaction_category); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.transaction_category) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: vocal_type; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.vocal_type (
    id integer NOT NULL,
    name text NOT NULL,
    CONSTRAINT vocal_type_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: vocal_type; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.vocal_type WITH (security_invoker='true') AS
 SELECT id,
    name
   FROM music.vocal_type;

--
-- Name: search(api.vocal_type); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.vocal_type) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name) $_$;

--
-- Name: FUNCTION search(api.vocal_type); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.vocal_type) IS 'The name, for search=fts(fold).term:*.';

--
-- Name: website; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.website WITH (security_invoker='true') AS
 SELECT id,
    name,
    url,
    ( SELECT (count(*))::integer AS count
           FROM music.recording_website rw
          WHERE (rw.website_id = w.id)) AS recording_count,
    created_at,
    updated_at
   FROM music.website w;

--
-- Name: VIEW website; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.website IS 'The account''s websites. Insert or update name and url; recording_count is computed.';

--
-- Name: search(api.website); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.search(api.website) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $_$ SELECT music.search_doc($1.name, $1.url) $_$;

--
-- Name: FUNCTION search(api.website); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.search(api.website) IS 'The name and address, for search=fts(fold).term:*.';

--
-- Name: set_account_mail_password(text); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.set_account_mail_password(password text) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE music.account_mail
     SET smtp_password = nullif(password, '')
   WHERE account_id = music.current_account();
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Save the sending service first, then its password.'
      USING ERRCODE = 'no_data_found';
  END IF;
END;
$$;

--
-- Name: FUNCTION set_account_mail_password(password text); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.set_account_mail_password(password text) IS 'Saves or, with an empty string, clears the sending service''s SMTP password (#70). It is never returned by the API.';

--
-- Name: set_storage_secret(text); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.set_storage_secret(secret text) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE music.account_storage
     SET secret_key = nullif(btrim(secret), '')
   WHERE account_id = music.current_account();

  IF NOT FOUND THEN
    RAISE EXCEPTION 'no storage row for this account';
  END IF;
END;
$$;

--
-- Name: FUNCTION set_storage_secret(secret text); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.set_storage_secret(secret text) IS 'Runs as the signed-in user, so row security limits every write to that account.';

--
-- Name: site_account_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.site_account_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _id uuid;
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM music.delete_account(OLD.id);
    RETURN OLD;
  END IF;

  IF TG_OP = 'INSERT' THEN
    _id := music.create_account(NEW.name, NEW.owner_email);
  ELSIF coalesce(NEW.resend, false) THEN
    PERFORM music.resend_account_invite(OLD.id);
    _id := OLD.id;
  ELSE
    PERFORM music.update_account(OLD.id, NEW.name, NEW.owner_email);
    _id := OLD.id;
  END IF;

  SELECT v.id, v.name, v.created_at, v.user_count, v.owner_email, v.status, v.invite_expires_at, false, v.is_mine
    INTO NEW.id, NEW.name, NEW.created_at, NEW.user_count, NEW.owner_email, NEW.status, NEW.invite_expires_at, NEW.resend, NEW.is_mine
    FROM api.site_account v WHERE v.id = _id;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION site_account_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.site_account_write() IS 'Runs as the signed-in user and hands each write to the site admin functions, which refuse anyone else.';

--
-- Name: site_setting_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.site_setting_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  INSERT INTO music.site_setting (id, allow_local_storage)
  VALUES (1, coalesce(NEW.allow_local_storage, false))
  ON CONFLICT (id) DO UPDATE SET allow_local_storage = EXCLUDED.allow_local_storage;
  NEW.id := 1;
  NEW.allow_local_storage := coalesce(NEW.allow_local_storage, false);
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION site_setting_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.site_setting_write() IS 'Runs as the signed-in user; the site_setting_site_admin trigger refuses anyone but the site admin.';

--
-- Name: song_suggestions(integer); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.song_suggestions(line_id integer) RETURNS TABLE(song_id integer, title text, writers text, score real)
    LANGUAGE sql STABLE
    AS $$
  WITH line AS (
    SELECT music.title_key(music.statement_value(l.data, s.mapping, 'title')) AS k,
           music.match_key(music.statement_value(l.data, s.mapping, 'writers')) AS w
      FROM music.statement_line l
      JOIN music.statement s ON s.id = l.statement_id
     WHERE l.id = line_id
  ), title AS (
    SELECT s.id, music.title_key(s.title) AS k FROM music.song s
    UNION ALL
    SELECT t.song_id, music.title_key(t.title) FROM music.song_title t
  ), scored AS (
    SELECT t.id, max(public.similarity(t.k, line.k)) AS sim
      FROM title t, line
     WHERE t.k IS NOT NULL AND line.k IS NOT NULL
     GROUP BY t.id
  )
  SELECT s.id, s.title, wn.names,
         (sc.sim + CASE WHEN wn.hit THEN 0.3 ELSE 0 END)::real
    FROM scored sc
    JOIN music.song s ON s.id = sc.id
   CROSS JOIN line
   CROSS JOIN LATERAL (
     SELECT string_agg(coalesce(c.last_name, c.first_name), ', '
                       ORDER BY coalesce(c.last_name, c.first_name)) AS names,
            coalesce(bool_or(' ' || line.w || ' ' LIKE
                             '% ' || music.match_key(coalesce(c.last_name, c.first_name)) || ' %'),
                     false) AS hit
       FROM music.song_writer sw
       JOIN music.contact c ON c.id = sw.contact_id
      WHERE sw.song_id = s.id) wn
   WHERE sc.sim >= 0.3
   ORDER BY 4 DESC, s.title
   LIMIT 5
$$;

--
-- Name: FUNCTION song_suggestions(line_id integer); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.song_suggestions(line_id integer) IS 'Up to five songs a statement line may be, for matching by hand: titles and alternate titles that look like the line''s (trigram similarity of title_key, at least 0.3), scored higher when one of the song''s writers is on the line. Never matches anything itself.';

--
-- Name: song_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.song_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _id integer;
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.song WHERE id = OLD.id;
    RETURN OLD;
  END IF;

  IF TG_OP = 'INSERT' THEN
    INSERT INTO music.song (title, iswc, lyrics, notes,
                            public_domain_p, easy_clear,
                            derived_from_id, derivation_type, based_on,
                            copyright_date, copyright_number,
                            language_code,
                            claimant_contact_id, claimant_organization_id)
    VALUES (NEW.title, NEW.iswc, NEW.lyrics, NEW.notes,
            coalesce(NEW.public_domain_p, false),
            coalesce(NEW.easy_clear, false),
            NEW.derived_from_id, NEW.derivation_type,
            nullif(btrim(coalesce(NEW.based_on,'')), ''),
            NEW.copyright_date, NEW.copyright_number,
            NEW.language_code,
            NEW.claimant_contact_id, NEW.claimant_organization_id)
    RETURNING id INTO _id;
  ELSE
    UPDATE music.song
       SET title = NEW.title, iswc = NEW.iswc, lyrics = NEW.lyrics,
           notes = NEW.notes,
           public_domain_p = coalesce(NEW.public_domain_p, false),
           easy_clear = coalesce(NEW.easy_clear, false),
           derived_from_id = NEW.derived_from_id,
           derivation_type = NEW.derivation_type,
           based_on = nullif(btrim(coalesce(NEW.based_on,'')), ''),
           copyright_date = NEW.copyright_date,
           copyright_number = NEW.copyright_number,
           claimant_contact_id = NEW.claimant_contact_id,
           claimant_organization_id = NEW.claimant_organization_id,
           language_code = NEW.language_code
     WHERE id = OLD.id;
    _id := OLD.id;
  END IF;

  DELETE FROM music.song_title t
   WHERE t.song_id = _id
     AND t.id NOT IN (SELECT (x->>'id')::integer
                        FROM jsonb_array_elements(coalesce(NEW.titles,'[]')) x
                       WHERE x->>'id' IS NOT NULL);
  UPDATE music.song_title t
     SET title = x->>'title',
         title_type = coalesce(nullif(x->>'title_type',''), 'alternate'),
         language_code = nullif(x->>'language_code','')
    FROM jsonb_array_elements(coalesce(NEW.titles,'[]')) x
   WHERE t.id = (x->>'id')::integer AND t.song_id = _id;
  INSERT INTO music.song_title (song_id, title, title_type, language_code)
  SELECT _id, x->>'title',
         coalesce(nullif(x->>'title_type',''), 'alternate'),
         nullif(x->>'language_code','')
    FROM jsonb_array_elements(coalesce(NEW.titles,'[]')) x
   WHERE x->>'id' IS NULL AND nullif(btrim(x->>'title'),'') IS NOT NULL;

  DELETE FROM music.song_registration r
   WHERE r.song_id = _id
     AND r.id NOT IN (SELECT (x->>'id')::integer
                        FROM jsonb_array_elements(coalesce(NEW.registrations,'[]')) x
                       WHERE x->>'id' IS NOT NULL);
  UPDATE music.song_registration r
     SET pro_code = x->>'pro_code',
         work_number = nullif(x->>'work_number',''),
         registered_on = nullif(x->>'registered_on','')::date,
         notes = nullif(x->>'notes','')
    FROM jsonb_array_elements(coalesce(NEW.registrations,'[]')) x
   WHERE r.id = (x->>'id')::integer AND r.song_id = _id;
  INSERT INTO music.song_registration (song_id, pro_code, work_number,
                                       registered_on, notes)
  SELECT _id, x->>'pro_code', nullif(x->>'work_number',''),
         nullif(x->>'registered_on','')::date, nullif(x->>'notes','')
    FROM jsonb_array_elements(coalesce(NEW.registrations,'[]')) x
   WHERE x->>'id' IS NULL AND nullif(btrim(x->>'pro_code'),'') IS NOT NULL;

  DELETE FROM music.song_writer w
   WHERE w.song_id = _id
     AND w.id NOT IN (SELECT (x->>'id')::integer
                        FROM jsonb_array_elements(coalesce(NEW.writers,'[]')) x
                       WHERE x->>'id' IS NOT NULL);
  UPDATE music.song_writer w
     SET contact_id = (x->>'contact_id')::integer,
         role_id = (x->>'role_id')::integer,
         pro_code = nullif(x->>'pro_code',''),
         share = coalesce((x->>'share')::numeric, 0),
         controlled = coalesce((x->>'controlled')::boolean, false),
         notes = nullif(x->>'notes','')
    FROM jsonb_array_elements(coalesce(NEW.writers,'[]')) x
   WHERE w.id = (x->>'id')::integer AND w.song_id = _id;
  INSERT INTO music.song_writer (song_id, contact_id, role_id, pro_code,
                                 share, controlled, notes)
  SELECT _id, (x->>'contact_id')::integer, (x->>'role_id')::integer,
         nullif(x->>'pro_code',''),
         coalesce((x->>'share')::numeric, 0),
         coalesce((x->>'controlled')::boolean, false),
         nullif(x->>'notes','')
    FROM jsonb_array_elements(coalesce(NEW.writers,'[]')) x
   WHERE x->>'id' IS NULL AND x->>'contact_id' IS NOT NULL
     AND x->>'role_id' IS NOT NULL;

  DELETE FROM music.song_publisher p
   WHERE p.song_id = _id
     AND p.id NOT IN (SELECT (x->>'id')::integer
                        FROM jsonb_array_elements(coalesce(NEW.publishers,'[]')) x
                       WHERE x->>'id' IS NOT NULL);
  UPDATE music.song_publisher p
     SET contact_id = (x->>'contact_id')::integer,
         organization_id = (x->>'organization_id')::integer,
         role_id = (x->>'role_id')::integer,
         share = coalesce((x->>'share')::numeric, 0),
         controlled = coalesce((x->>'controlled')::boolean, false),
         for_writer_id = nullif(x->>'for_writer_id','')::integer,
         notes = nullif(x->>'notes','')
    FROM jsonb_array_elements(coalesce(NEW.publishers,'[]')) x
   WHERE p.id = (x->>'id')::integer AND p.song_id = _id;
  INSERT INTO music.song_publisher (song_id, contact_id, organization_id, role_id,
                                    share, controlled, for_writer_id, notes)
  SELECT _id, (x->>'contact_id')::integer, (x->>'organization_id')::integer,
         (x->>'role_id')::integer,
         coalesce((x->>'share')::numeric, 0),
         coalesce((x->>'controlled')::boolean, false),
         nullif(x->>'for_writer_id','')::integer,
         nullif(x->>'notes','')
    FROM jsonb_array_elements(coalesce(NEW.publishers,'[]')) x
   WHERE x->>'id' IS NULL
     AND (x->>'contact_id' IS NOT NULL OR x->>'organization_id' IS NOT NULL)
     AND x->>'role_id' IS NOT NULL;

  PERFORM music.sync_documents('song_document', 'song_id', _id, NEW.documents);

  NEW.id := _id;
  SELECT s.title, s.iswc, s.based_on, s.created_at, s.updated_at
    INTO NEW.title, NEW.iswc, NEW.based_on, NEW.created_at, NEW.updated_at
    FROM music.song s WHERE s.id = _id;

  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION song_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.song_write() IS 'Runs as the signed-in user, so row security limits every write to that account.';

--
-- Name: statement_line_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.statement_line_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $_$
DECLARE
  _manual boolean := num_nonnulls(NEW.song_id, NEW.recording_id, NEW.release_id) = 1;
BEGIN
  IF NEW.song_id IS NOT DISTINCT FROM OLD.song_id
     AND NEW.recording_id IS NOT DISTINCT FROM OLD.recording_id
     AND NEW.release_id IS NOT DISTINCT FROM OLD.release_id
     AND NEW.match_method IS NOT DISTINCT FROM OLD.match_method THEN
    RETURN NEW;
  END IF;

  IF NOT _manual AND NEW.match_method = 'not_in_catalog' THEN
    UPDATE music.statement_line l
       SET song_id = NULL, recording_id = NULL, release_id = NULL, match_method = 'not_in_catalog'
      FROM music.statement s
     WHERE s.id = l.statement_id
       AND (l.id = OLD.id
            OR (s.organization_id = OLD.organization_id
                AND s.side = OLD.side
                AND l.match_method IS NULL
                AND CASE WHEN OLD.work_ref IS NOT NULL THEN l.work_ref = OLD.work_ref
                         WHEN OLD.isrc IS NOT NULL THEN l.work_ref IS NULL AND l.isrc = OLD.isrc
                         ELSE l.work_ref IS NULL AND l.isrc IS NULL
                              AND music.title_key(music.statement_value(l.data, s.mapping, 'title'))
                                  = music.title_key(OLD.title)
                    END));
    NEW.match_method := 'not_in_catalog';
    RETURN NEW;
  END IF;

  UPDATE music.statement_line
     SET song_id = NEW.song_id,
         recording_id = NEW.recording_id,
         release_id = NEW.release_id,
         match_method = CASE WHEN _manual THEN 'manual' END
   WHERE id = OLD.id;

  IF _manual AND OLD.work_ref IS NOT NULL THEN
    UPDATE music.statement_line l
       SET song_id = NEW.song_id, recording_id = NEW.recording_id, release_id = NEW.release_id,
           match_method = 'work_ref'
      FROM music.statement s
     WHERE s.id = l.statement_id
       AND s.organization_id = OLD.organization_id
       AND s.side = OLD.side
       AND l.match_method IS NULL
       AND l.work_ref = OLD.work_ref;
  END IF;

  IF NEW.recording_id IS NOT NULL AND OLD.isrc IS NOT NULL THEN
    UPDATE music.statement_line l
       SET recording_id = NEW.recording_id, match_method = 'isrc'
      FROM music.statement s
     WHERE s.id = l.statement_id
       AND s.organization_id = OLD.organization_id
       AND s.side = 'master'
       AND l.match_method IS NULL
       AND l.isrc = OLD.isrc;

    IF OLD.isrc ~ '^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$' AND music.can('catalog.edit') THEN
      BEGIN
        UPDATE music.recording SET isrc = OLD.isrc
         WHERE id = NEW.recording_id AND isrc IS NULL;
        IF NOT FOUND THEN
          INSERT INTO music.recording_isrc (recording_id, isrc)
          SELECT NEW.recording_id, OLD.isrc
           WHERE NOT EXISTS (SELECT 1 FROM music.recording WHERE isrc = OLD.isrc)
          ON CONFLICT DO NOTHING;
        END IF;
      EXCEPTION WHEN unique_violation THEN
        NULL;
      END;
    END IF;
  END IF;

  NEW.match_method := CASE WHEN _manual THEN 'manual' END;
  RETURN NEW;
END;
$_$;

--
-- Name: FUNCTION statement_line_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.statement_line_write() IS 'Matches a statement line by hand (a song on a publishing statement, a recording or release on a master statement), marks it not in catalog (match_method not_in_catalog, nothing matched), or clears it back to unmatched. Matching one line also matches the payer''s unmatched lines with the same work_ref, and for a recording the same ISRC. When the role has catalog.edit, a recording with no ISRC takes the line''s, and one with a different ISRC keeps the line''s among its other ISRCs, unless another recording has it. Marking one not in catalog also marks the payer''s unmatched lines with the same work_ref, else the same ISRC, else the same title.';

--
-- Name: statement_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.statement_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.statement WHERE id = OLD.id;
    RETURN OLD;
  END IF;

  UPDATE music.statement
     SET organization_id = NEW.organization_id,
         statement_date = NEW.statement_date,
         side = NEW.side,
         recipient_contact_id = NEW.recipient_contact_id,
         recipient_organization_id = NEW.recipient_organization_id,
         currency_code = NEW.currency_code,
         payout_amount = NEW.payout_amount,
         notes = nullif(btrim(NEW.notes), '')
   WHERE id = OLD.id;

  IF NEW.side IS DISTINCT FROM OLD.side THEN
    UPDATE music.statement_line
       SET song_id = NULL, recording_id = NULL, release_id = NULL, match_method = NULL
     WHERE statement_id = OLD.id
       AND match_method IS NOT NULL;
    PERFORM music.match_statement(OLD.id);
  END IF;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION statement_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.statement_write() IS 'Edits or deletes a statement through api.statement. Only the payer, recipient, statement date, side, currency, payout and notes change; the file, mapping and lines stay as imported. Changing the side unmatches every line and matches them again. Deleting a statement deletes its lines.';

--
-- Name: transaction_write(); Type: FUNCTION; Schema: api; Owner: -
--

CREATE FUNCTION api.transaction_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _id integer;
BEGIN
  IF TG_OP = 'DELETE' THEN
    DELETE FROM music.transaction WHERE id = OLD.id;
    RETURN OLD;
  END IF;

  IF TG_OP = 'INSERT' THEN
    INSERT INTO music.transaction
      (kind, transaction_date, category_id, description, contact_id, organization_id,
       currency_code, amount, account_amount, recoupable, recoup_contact_id,
       recoup_organization_id, notes, imported_data)
    VALUES (NEW.kind, NEW.transaction_date, NEW.category_id, btrim(NEW.description),
            NEW.contact_id, NEW.organization_id,
            COALESCE(NEW.currency_code,
                     (SELECT currency_code FROM music.account WHERE id = music.current_account())),
            NEW.amount, NEW.account_amount, COALESCE(NEW.recoupable, false),
            NEW.recoup_contact_id, NEW.recoup_organization_id, nullif(btrim(NEW.notes), ''),
            NEW.imported_data)
    RETURNING id INTO _id;
  ELSE
    _id := OLD.id;
    UPDATE music.transaction
       SET kind = NEW.kind,
           transaction_date = NEW.transaction_date,
           category_id = NEW.category_id,
           description = btrim(NEW.description),
           contact_id = NEW.contact_id,
           organization_id = NEW.organization_id,
           currency_code = NEW.currency_code,
           amount = NEW.amount,
           account_amount = NEW.account_amount,
           recoupable = COALESCE(NEW.recoupable, false),
           recoup_contact_id = NEW.recoup_contact_id,
           recoup_organization_id = NEW.recoup_organization_id,
           notes = nullif(btrim(NEW.notes), '')
     WHERE id = _id;
  END IF;

  DELETE FROM music.transaction_split WHERE transaction_id = _id;
  INSERT INTO music.transaction_split (transaction_id, song_id, recording_id, release_id, weight)
  SELECT _id,
         CASE WHEN x.target = 'song' THEN nullif(e->>'song_id', '')::integer END,
         CASE WHEN x.target = 'recording' THEN nullif(e->>'recording_id', '')::integer END,
         CASE WHEN x.target = 'release' THEN nullif(e->>'release_id', '')::integer END,
         COALESCE(nullif(e->>'weight', '')::numeric, 1)
    FROM jsonb_array_elements(COALESCE(NEW.splits, '[]'::jsonb)) e,
         LATERAL (SELECT COALESCE(nullif(e->>'target', ''),
                                  CASE WHEN nullif(e->>'song_id', '') IS NOT NULL THEN 'song'
                                       WHEN nullif(e->>'recording_id', '') IS NOT NULL THEN 'recording'
                                       WHEN nullif(e->>'release_id', '') IS NOT NULL THEN 'release' END) AS target) x;

  PERFORM music.sync_documents('transaction_document', 'transaction_id', _id, NEW.documents);

  NEW.id := _id;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION transaction_write(); Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON FUNCTION api.transaction_write() IS 'Saves a transaction through api.transaction: its own fields, then splits (replaced by the list sent; each row''s target says which of song_id, recording_id or release_id it uses) and documents (as on songs). imported_data is written on insert only, so the original row of an imported transaction never changes. Deleting a transaction deletes its splits and detaches its documents.';

--
-- Name: b64url(bytea); Type: FUNCTION; Schema: auth; Owner: -
--

CREATE FUNCTION auth.b64url(data bytea) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
  SELECT translate(encode(data, 'base64'), E'+/=\n', '-_')
$$;

--
-- Name: session(uuid); Type: FUNCTION; Schema: auth; Owner: -
--

CREATE FUNCTION auth.session(p_user uuid) RETURNS json
    LANGUAGE sql STABLE
    AS $$
  SELECT json_build_object(
    'token', auth.sign(json_build_object(
      'role', 'app_user',
      'account_id', u.account_id,
      'sub', u.id,
      'exp', extract(epoch FROM now() + interval '8 hours')::int)))
    FROM music.user_account u
   WHERE u.id = p_user
$$;

--
-- Name: FUNCTION session(p_user uuid); Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON FUNCTION auth.session(p_user uuid) IS 'The sign-in token for a user. Used by api.login and api.accept_invite.';

--
-- Name: set_password(text, text); Type: FUNCTION; Schema: auth; Owner: -
--

CREATE FUNCTION auth.set_password(p_email text, p_password text) RETURNS void
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'public'
    AS $$
  UPDATE music.user_account
  SET password_hash = crypt(p_password, gen_salt('bf', 10))
  WHERE lower(email) = lower(btrim(p_email))
$$;

--
-- Name: sign(json); Type: FUNCTION; Schema: auth; Owner: -
--

CREATE FUNCTION auth.sign(payload json) RETURNS text
    LANGUAGE sql STABLE
    AS $$
  WITH parts AS (
    SELECT auth.b64url(convert_to('{"alg":"HS256","typ":"JWT"}', 'utf8')) AS h,
           auth.b64url(convert_to(payload::text, 'utf8')) AS p
  )
  SELECT h || '.' || p || '.' ||
         auth.b64url(hmac(h || '.' || p, current_setting('app.jwt_secret'), 'sha256'))
  FROM parts
$$;

--
-- Name: account_currency_fixed(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.account_currency_fixed() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM music.statement WHERE account_id = NEW.id) THEN
    RAISE EXCEPTION 'The account currency cannot change once statements are imported'
      USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM music.transaction WHERE account_id = NEW.id) THEN
    RAISE EXCEPTION 'The account currency cannot change once transactions are entered'
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION account_currency_fixed(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.account_currency_fixed() IS 'Row trigger: refuses a change to the account currency while the account has statements or transactions, since their payouts and account amounts are in it. Runs after the money.view check, so the rows it looks for are visible.';

--
-- Name: can(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.can(p_code text) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
  SELECT EXISTS (
    SELECT 1
      FROM music.user_account u
      JOIN music.account_role_permission rp ON rp.role_id = u.role_id
      JOIN music.permission p ON p.id = rp.permission_id
     WHERE u.id = music.current_app_user()
       AND u.account_id = music.current_account()
       AND p.code = p_code)
$$;

--
-- Name: FUNCTION can(p_code text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.can(p_code text) IS 'True when the signed-in user''s role has the permission. Owner rights only to read the user''s own role; it changes nothing.';

--
-- Name: change_names(jsonb); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.change_names(p_row jsonb) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO 'pg_catalog'
    AS $$
  SELECT coalesce(jsonb_object_agg(e.key || ':' || e.value, n.name), '{}'::jsonb)
    FROM jsonb_each_text(p_row) e
    CROSS JOIN LATERAL (
      SELECT CASE
        WHEN e.key IN ('contact_id', 'claimant_contact_id', 'pitch_contact_id', 'c_line_contact_id')
          THEN (SELECT c.display_name FROM music.contact c WHERE c.id = e.value::integer)
        WHEN e.key IN ('organization_id', 'claimant_organization_id', 'c_line_organization_id',
                       'label_id', 'distributor_id')
          THEN (SELECT o.name FROM music.organization o WHERE o.id = e.value::integer)
        WHEN e.key = 'for_writer_id'
          THEN (SELECT c.display_name FROM music.song_writer w
                  JOIN music.contact c ON c.id = w.contact_id
                 WHERE w.id = e.value::integer)
        WHEN e.key = 'role_id'
          THEN (SELECT r.name FROM music.role r WHERE r.id = e.value::integer)
        WHEN e.key = 'instrument_id'
          THEN (SELECT i.name FROM music.instrument i WHERE i.id = e.value::integer)
        WHEN e.key IN ('genre_id', 'primary_genre_id')
          THEN (SELECT g.name FROM music.genre g WHERE g.id = e.value::integer)
        WHEN e.key = 'mood_id'
          THEN (SELECT m.name FROM music.mood m WHERE m.id = e.value::integer)
        WHEN e.key = 'theme_id'
          THEN (SELECT t.name FROM music.theme t WHERE t.id = e.value::integer)
        WHEN e.key = 'website_id'
          THEN (SELECT w.name FROM music.website w WHERE w.id = e.value::integer)
        WHEN e.key = 'status_id'
          THEN (SELECT s.name FROM music.asset_status s WHERE s.id = e.value::integer)
        WHEN e.key = 'vocal_type_id'
          THEN (SELECT v.name FROM music.vocal_type v WHERE v.id = e.value::integer)
        WHEN e.key = 'file_type_id'
          THEN (SELECT f.name FROM music.audio_file_type f WHERE f.id = e.value::integer)
        WHEN e.key = 'document_id'
          THEN (SELECT d.title FROM music.document d WHERE d.id = e.value::integer)
        WHEN e.key = 'artist_id'
          THEN (SELECT a.name FROM music.artist a WHERE a.id = e.value::integer)
        WHEN e.key IN ('song_id', 'derived_from_id')
          THEN (SELECT s.title FROM music.song s WHERE s.id = e.value::integer)
        WHEN e.key = 'recording_id'
          THEN (SELECT r.title FROM music.recording r WHERE r.id = e.value::integer)
        WHEN e.key = 'release_id'
          THEN (SELECT r.title FROM music.release r WHERE r.id = e.value::integer)
        WHEN e.key = 'pro_code'
          THEN (SELECT p.name FROM music.pro p WHERE p.code = e.value)
        WHEN e.key IN ('recorded_country', 'commissioned_country', 'performed_country', 'country')
          THEN (SELECT c.name FROM music.country c WHERE c.code::text = e.value)
        WHEN e.key = 'language_code'
          THEN (SELECT l.name FROM music.language l WHERE l.code::text = e.value)
      END AS name) n
   WHERE n.name IS NOT NULL;
$$;

--
-- Name: FUNCTION change_names(p_row jsonb); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.change_names(p_row jsonb) IS 'Names for the ids and codes in a row, keyed column:value, for music.change_log.names.';

--
-- Name: change_row_label(text, jsonb, jsonb); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.change_row_label(p_table text, p_row jsonb, p_names jsonb) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO 'pg_catalog'
    AS $$
  SELECT CASE
    WHEN p_table IN ('song', 'recording', 'release', 'contact', 'organization', 'artist') THEN NULL
    WHEN p_table = 'contact_organization'
      THEN p_names->>('organization_id:' || (p_row->>'organization_id'))
    WHEN p_table IN ('song_writer', 'song_publisher', 'recording_credit', 'recording_owner',
                     'recording_representation', 'artist_member')
      THEN coalesce(p_names->>('contact_id:' || (p_row->>'contact_id')),
                    p_names->>('organization_id:' || (p_row->>'organization_id')))
    WHEN p_table = 'song_title' THEN p_row->>'title'
    WHEN p_table = 'song_registration'
      THEN concat_ws(' ', coalesce(p_names->>('pro_code:' || (p_row->>'pro_code')), p_row->>'pro_code'),
                     p_row->>'work_number')
    WHEN p_table = 'recording_isrc' THEN p_row->>'isrc'
    WHEN p_table = 'recording_song' THEN p_names->>('song_id:' || (p_row->>'song_id'))
    WHEN p_table IN ('recording_artist', 'release_artist')
      THEN p_names->>('artist_id:' || (p_row->>'artist_id'))
    WHEN p_table = 'release_track'
      THEN p_names->>('recording_id:' || (p_row->>'recording_id'))
    WHEN p_table = 'release_distribution'
      THEN p_names->>('distributor_id:' || (p_row->>'distributor_id'))
    WHEN p_table = 'recording_genre' THEN p_names->>('genre_id:' || (p_row->>'genre_id'))
    WHEN p_table = 'recording_mood' THEN p_names->>('mood_id:' || (p_row->>'mood_id'))
    WHEN p_table = 'recording_theme' THEN p_names->>('theme_id:' || (p_row->>'theme_id'))
    WHEN p_table = 'recording_website' THEN p_names->>('website_id:' || (p_row->>'website_id'))
    WHEN p_table LIKE '%\_document' THEN p_names->>('document_id:' || (p_row->>'document_id'))
    WHEN p_table = 'audio_file' THEN coalesce(p_row->>'file_name', p_row->>'title')
    WHEN p_table = 'contact_email' THEN p_row->>'email'
    WHEN p_table = 'contact_phone' THEN p_row->>'number'
  END;
$$;

--
-- Name: FUNCTION change_row_label(p_table text, p_row jsonb, p_names jsonb); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.change_row_label(p_table text, p_row jsonb, p_names jsonb) IS 'Which child row a change is about, in words, for music.change_log.row_label.';

--
-- Name: check_local_storage(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.check_local_storage() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW.kind = 'local'
     AND (TG_OP = 'INSERT' OR OLD.kind IS DISTINCT FROM 'local')
     AND music.current_app_user() IS NOT NULL
     AND NOT music.is_site_admin()
     AND NOT music.local_storage_allowed() THEN
    RAISE EXCEPTION 'This installation does not let accounts keep files on its own disk. Choose another backend, such as S3 compatible.'
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION check_local_storage(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.check_local_storage() IS 'Refuses a switch to Local disk unless the site admin makes it or the allow_local_storage site setting is on. Storage already on Local stays editable, and writes outside an API request are not checked.';

--
-- Name: check_representation_exclusive(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.check_representation_exclusive() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  clash record;
BEGIN
  SELECT r.id, r.is_exclusive,
         coalesce(o.name, c.display_name) AS party
    INTO clash
    FROM music.recording_representation r
    LEFT JOIN music.organization o ON o.id = r.organization_id
    LEFT JOIN music.contact c ON c.id = r.contact_id
   WHERE r.recording_id = NEW.recording_id
     AND r.id <> NEW.id
     AND (NEW.is_exclusive OR r.is_exclusive)
     AND daterange(coalesce(r.signed_on, '-infinity'), coalesce(r.ends_on, 'infinity'), '[]')
      && daterange(coalesce(NEW.signed_on, '-infinity'), coalesce(NEW.ends_on, 'infinity'), '[]')
   LIMIT 1;

  IF FOUND THEN
    RAISE EXCEPTION '%',
      CASE WHEN clash.is_exclusive
           THEN format('This recording is signed exclusively to %s for overlapping dates.', clash.party)
           ELSE format('An exclusive deal cannot overlap the existing deal with %s.', clash.party)
      END
      USING HINT = 'Give one deal an end date before the other starts, or make both non-exclusive.';
  END IF;

  RETURN NULL;
END;
$$;

--
-- Name: claimant_name(integer, integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.claimant_name(p_contact_id integer, p_organization_id integer) RETURNS text
    LANGUAGE sql STABLE
    AS $$
  SELECT coalesce((SELECT o.name FROM music.organization o WHERE o.id = p_organization_id),
                  (SELECT c.display_name FROM music.contact c WHERE c.id = p_contact_id))
$$;

--
-- Name: FUNCTION claimant_name(p_contact_id integer, p_organization_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.claimant_name(p_contact_id integer, p_organization_id integer) IS 'The claimant as named on a registration: the company''s name, or the person''s name without a performing name.';

--
-- Name: copyright_key(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.copyright_key(p_number text) RETURNS text
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    AS $$
  SELECT nullif(upper(regexp_replace(coalesce(p_number, ''), '[^A-Za-z0-9]', '', 'g')), '')
$$;

--
-- Name: FUNCTION copyright_key(p_number text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.copyright_key(p_number text) IS 'A registration number reduced to letters and digits, upper case, so SR 1-234-567 and sr1234567 compare equal.';

--
-- Name: copyright_pick(text, date, text, integer[]); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.copyright_pick(p_number text, p_date date, p_claimant text, p_documents integer[]) RETURNS music.copyright_status
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
  _number text := nullif(btrim(coalesce(p_number, '')), '');
  _doc    record;
  _others text;
BEGIN
  IF _number IS NOT NULL THEN
    SELECT string_agg(DISTINCT btrim(d.external_ref), ', ') INTO _others
      FROM music.document d
      JOIN music.document_type t ON t.id = d.document_type_id
     WHERE d.id = ANY (p_documents)
       AND t.name = 'Copyright Registration'
       AND music.copyright_key(d.external_ref) IS NOT NULL
       AND NOT EXISTS (SELECT 1
                         FROM music.document m
                        WHERE m.id = ANY (p_documents)
                          AND m.document_type_id = d.document_type_id
                          AND music.copyright_key(m.external_ref) = music.copyright_key(_number));
    RETURN ROW(_number, p_date, 'own', NULL, _others, p_claimant)::music.copyright_status;
  END IF;

  SELECT d.title, btrim(d.external_ref) AS number, d.document_date,
         music.claimant_name(d.claimant_contact_id, d.claimant_organization_id) AS claimant INTO _doc
    FROM music.document d
    JOIN music.document_type t ON t.id = d.document_type_id
   WHERE d.id = ANY (p_documents)
     AND t.name = 'Copyright Registration'
     AND music.copyright_key(d.external_ref) IS NOT NULL
   ORDER BY d.document_date NULLS LAST, d.id
   LIMIT 1;
  IF FOUND THEN
    RETURN ROW(_doc.number, _doc.document_date, 'document', _doc.title, NULL, _doc.claimant)::music.copyright_status;
  END IF;
  RETURN NULL;
END;
$$;

--
-- Name: FUNCTION copyright_pick(p_number text, p_date date, p_claimant text, p_documents integer[]); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.copyright_pick(p_number text, p_date date, p_claimant text, p_documents integer[]) IS 'The registration that applies to a record: its own number, date and claimant when it has a number, flagging attached Copyright Registration documents whose numbers all differ from it; otherwise the earliest attached Copyright Registration document with a number (its External reference), with its date and claimant. The document type is found by its name, Copyright Registration. Null when neither.';

--
-- Name: create_account(text, text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.create_account(p_name text, p_owner_email text) RETURNS uuid
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'public'
    AS $$
DECLARE
  _name text := btrim(coalesce(p_name, ''));
  _email text := lower(btrim(coalesce(p_owner_email, '')));
  _token text := encode(gen_random_bytes(32), 'hex');
  _account uuid;
  _invite uuid;
BEGIN
  IF NOT music.is_site_admin() THEN
    RAISE EXCEPTION 'Only the site admin can create accounts.'
      USING ERRCODE = 'insufficient_privilege';
  END IF;
  IF _name = '' THEN
    RAISE EXCEPTION 'Enter a name for the account.'
      USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM music.account a WHERE lower(a.name) = lower(_name)) THEN
    RAISE EXCEPTION 'An account named % already exists.', _name
      USING ERRCODE = 'unique_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM music.user_account u WHERE lower(u.email) = _email) THEN
    RAISE EXCEPTION '% already has a login, and a login belongs to one account. Invite a different address.', _email
      USING ERRCODE = 'unique_violation';
  END IF;

  INSERT INTO music.account (name) VALUES (_name) RETURNING id INTO _account;

  INSERT INTO music.user_invite (account_id, email, role_id, token_hash)
  VALUES (_account, _email,
          (SELECT r.id FROM music.account_role r WHERE r.name = 'Owner'),
          sha256(convert_to(_token, 'UTF8')))
  RETURNING id INTO _invite;

  PERFORM music.send_invite(_invite, _token);
  RETURN _account;
END;
$$;

--
-- Name: FUNCTION create_account(p_name text, p_owner_email text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.create_account(p_name text, p_owner_email text) IS 'Site admin only: creates an account and emails its first Owner an invite. Owner rights because the new account is not the signed-in user''s.';

--
-- Name: default_audio_file_type(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.default_audio_file_type(p_format text) RETURNS integer
    LANGUAGE sql STABLE
    AS $$
  SELECT id FROM music.audio_file_type
   WHERE name = CASE WHEN upper(coalesce(p_format, '')) = 'ZIP'
                     THEN 'Stem' ELSE 'Full Mix' END
$$;

--
-- Name: delete_account(uuid); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.delete_account(p_account uuid) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
BEGIN
  IF NOT music.is_site_admin() THEN
    RAISE EXCEPTION 'Only the site admin can delete accounts.'
      USING ERRCODE = 'insufficient_privilege';
  END IF;
  IF p_account = music.current_account() THEN
    RAISE EXCEPTION 'You cannot delete the account you are signed in to.'
      USING ERRCODE = 'check_violation';
  END IF;
  -- The account's rows go in no set order; check the links once all are gone.
  SET CONSTRAINTS ALL DEFERRED;
  DELETE FROM music.account a WHERE a.id = p_account;
END;
$$;

--
-- Name: FUNCTION delete_account(p_account uuid); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.delete_account(p_account uuid) IS 'Site admin only: deletes an account and everything in it, its users included, except the account the site admin is signed in to. Owner rights because the account is not the signed-in user''s.';

--
-- Name: delete_account_role(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.delete_account_role(p_role integer) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
DECLARE
  _name text;
  _users integer;
  _invites integer;
BEGIN
  IF NOT music.is_site_admin() THEN
    RAISE EXCEPTION 'Only the site admin can delete roles.'
      USING ERRCODE = 'insufficient_privilege';
  END IF;

  SELECT r.name INTO _name FROM music.account_role r WHERE r.id = p_role;
  IF NOT FOUND THEN
    RETURN;
  END IF;

  SELECT count(*) INTO _users FROM music.user_account u WHERE u.role_id = p_role;
  SELECT count(*) INTO _invites FROM music.user_invite i
   WHERE i.role_id = p_role AND i.accepted_at IS NULL;
  IF _users + _invites > 0 THEN
    RAISE EXCEPTION 'The % role is held by % user(s) and % open invite(s) across all accounts. Give them another role first.',
      _name, _users, _invites
      USING ERRCODE = 'foreign_key_violation';
  END IF;

  DELETE FROM music.user_invite i WHERE i.role_id = p_role AND i.accepted_at IS NOT NULL;
  DELETE FROM music.account_role r WHERE r.id = p_role;
END;
$$;

--
-- Name: FUNCTION delete_account_role(p_role integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.delete_account_role(p_role integer) IS 'Site admin only: deletes a role nobody holds, in any account, along with the record of invites accepted with it. Owner rights because app_user cannot see other accounts'' users.';

--
-- Name: document_storage_kind(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.document_storage_kind() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.storage_uri IS NOT DISTINCT FROM OLD.storage_uri THEN
    NEW.storage_kind := OLD.storage_kind;
    RETURN NEW;
  END IF;

  IF NEW.storage_uri ~* '^https?://' THEN
    NEW.storage_kind := 'url';
  ELSE
    NEW.storage_kind := coalesce(
      (SELECT s.kind FROM music.account_storage s
        WHERE s.account_id = NEW.account_id),
      NEW.storage_kind);
  END IF;

  RETURN NEW;
END;
$$;

--
-- Name: in_statements(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.in_statements() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM music.account WHERE id = OLD.account_id) THEN
    RETURN OLD;
  END IF;
  IF (TG_TABLE_NAME = 'recording' AND EXISTS (SELECT 1 FROM music.statement_line WHERE recording_id = OLD.id))
     OR (TG_TABLE_NAME = 'release' AND EXISTS (SELECT 1 FROM music.statement_line WHERE release_id = OLD.id)) THEN
    RAISE EXCEPTION '"%" has statement lines, so it cannot be deleted. Match those lines to another % first.', OLD.title, TG_TABLE_NAME
      USING ERRCODE = 'foreign_key_violation';
  END IF;
  RETURN OLD;
END;
$$;

--
-- Name: FUNCTION in_statements(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.in_statements() IS 'Refuses deleting a recording or release a statement line is matched to, with a clear message, unless its whole account is being deleted. The foreign keys refuse it too, including lines the caller''s role cannot see.';

--
-- Name: in_transactions(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.in_transactions() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM music.account WHERE id = OLD.account_id) THEN
    RETURN OLD;
  END IF;
  IF (TG_TABLE_NAME = 'song' AND EXISTS (SELECT 1 FROM music.transaction_split WHERE song_id = OLD.id))
     OR (TG_TABLE_NAME = 'recording' AND EXISTS (SELECT 1 FROM music.transaction_split WHERE recording_id = OLD.id))
     OR (TG_TABLE_NAME = 'release' AND EXISTS (SELECT 1 FROM music.transaction_split WHERE release_id = OLD.id)) THEN
    RAISE EXCEPTION '"%" has transactions, so it cannot be deleted. Take it off its transactions first.', OLD.title
      USING ERRCODE = 'foreign_key_violation';
  END IF;
  RETURN OLD;
END;
$$;

--
-- Name: FUNCTION in_transactions(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.in_transactions() IS 'Refuses deleting a song, recording or release that a transaction is for, with a clear message, unless its whole account is being deleted. The foreign keys refuse it too, including transactions the caller''s role cannot see.';

--
-- Name: is_site_admin(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.is_site_admin() RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
  SELECT EXISTS (
    SELECT 1 FROM music.user_account
     WHERE id = music.current_app_user() AND is_site_admin)
$$;

--
-- Name: FUNCTION is_site_admin(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.is_site_admin() IS 'True when the signed-in user is the site admin. Runs with owner rights because app_user cannot read other accounts'' users.';

--
-- Name: isrc_once(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.isrc_once() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_TABLE_NAME = 'recording' THEN
    IF NEW.isrc IS NULL THEN
      RETURN NEW;
    END IF;
    DELETE FROM music.recording_isrc WHERE recording_id = NEW.id AND isrc = NEW.isrc;
    IF EXISTS (SELECT 1 FROM music.recording_isrc
                WHERE account_id = NEW.account_id AND isrc = NEW.isrc) THEN
      RAISE EXCEPTION 'ISRC % is already another recording''s', NEW.isrc
        USING ERRCODE = 'unique_violation';
    END IF;
  ELSIF EXISTS (SELECT 1 FROM music.recording
                 WHERE account_id = NEW.account_id AND isrc = NEW.isrc) THEN
    RAISE EXCEPTION 'ISRC % is already a recording''s own ISRC', NEW.isrc
      USING ERRCODE = 'unique_violation';
  END IF;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION isrc_once(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.isrc_once() IS 'Keeps an ISRC on one recording of the account, as its own or among its other ISRCs. Making one of a recording''s other ISRCs its own takes it out of the others.';

--
-- Name: keep_an_owner(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.keep_an_owner() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF music.current_app_user() IS NOT NULL
     AND OLD.account_id = music.current_account()
     AND NOT EXISTS (
    SELECT 1
      FROM music.user_account u
      JOIN music.account_role r ON r.id = u.role_id
     WHERE u.account_id = OLD.account_id
       AND r.name = 'Owner') THEN
    RAISE EXCEPTION 'An account needs at least one Owner. Make someone else an Owner first.'
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END;
$$;

--
-- Name: FUNCTION keep_an_owner(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.keep_an_owner() IS 'Refuses a role change or removal through the app that would leave the signed-in user''s account without an Owner. Users leaving with a whole account, deleted by the site admin or outside an API request, are not checked.';

--
-- Name: local_storage_allowed(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.local_storage_allowed() RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT coalesce((SELECT s.allow_local_storage FROM music.site_setting s WHERE s.id = 1), false)
$$;

--
-- Name: FUNCTION local_storage_allowed(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.local_storage_allowed() IS 'The allow_local_storage site setting, false when unset.';

--
-- Name: log_change(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.log_change() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $_$
DECLARE
  _row     jsonb := CASE WHEN TG_OP = 'DELETE' THEN to_jsonb(OLD) ELSE to_jsonb(NEW) END;
  _type    text  := TG_ARGV[0];
  _rid     integer;
  _account uuid;
  _rlabel  text;
  _skip    text[];
  _old     jsonb;
  _new     jsonb;
  _names   jsonb;
  _user    uuid  := music.current_app_user();
  _label   text;
BEGIN
  IF TG_ARGV[1] = 'credit_id' THEN
    SELECT c.recording_id INTO _rid
      FROM music.recording_credit c WHERE c.id = (_row->>'credit_id')::integer;
    IF _rid IS NULL THEN
      SELECT l.record_id INTO _rid
        FROM music.change_log l
       WHERE l.xact = pg_current_xact_id() AND l.table_name = 'recording_credit'
         AND l.op = 'delete' AND l.old_values->>'id' = _row->>'credit_id'
       ORDER BY l.id DESC LIMIT 1;
    END IF;
  ELSIF TG_NARGS > 2 AND _row->>TG_ARGV[1] IS NULL THEN
    _type := TG_ARGV[2];
    _rid := (_row->>TG_ARGV[3])::integer;
  ELSE
    _rid := (_row->>TG_ARGV[1])::integer;
  END IF;

  IF _type = TG_TABLE_NAME THEN
    _account := (_row->>'account_id')::uuid;
    _rlabel := coalesce(_row->>'title', _row->>'name', _row->>'display_name');
  ELSIF _rid IS NOT NULL THEN
    EXECUTE format('SELECT account_id, %s FROM music.%I WHERE id = $1',
                   CASE _type WHEN 'contact' THEN 'display_name'
                              WHEN 'organization' THEN 'name'
                              WHEN 'artist' THEN 'name'
                              ELSE 'title' END,
                   _type)
       INTO _account, _rlabel USING _rid;
    IF _account IS NULL THEN
      SELECT l.account_id, l.record_label INTO _account, _rlabel
        FROM music.change_log l
       WHERE l.xact = pg_current_xact_id()
         AND l.record_type = _type AND l.record_id = _rid
       ORDER BY l.id DESC LIMIT 1;
    END IF;
  END IF;

  IF _account IS NULL OR NOT EXISTS (SELECT 1 FROM music.account a WHERE a.id = _account) THEN
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
  END IF;

  SELECT array['account_id', 'created_at', 'updated_at', 'slug'] || coalesce(array_agg(a.attname::text), '{}')
    INTO _skip
    FROM pg_attribute a
   WHERE a.attrelid = TG_RELID AND a.attgenerated <> '';

  IF TG_OP = 'UPDATE' THEN
    SELECT jsonb_object_agg(o.key, o.value), jsonb_object_agg(o.key, n.value)
      INTO _old, _new
      FROM jsonb_each(to_jsonb(OLD)) o
      JOIN jsonb_each(to_jsonb(NEW)) n USING (key)
     WHERE o.value IS DISTINCT FROM n.value
       AND o.key <> ALL (_skip);
    IF _old IS NULL THEN
      RETURN NEW;
    END IF;
  ELSIF TG_OP = 'INSERT' THEN
    _new := jsonb_strip_nulls(_row) - _skip;
  ELSE
    _old := jsonb_strip_nulls(_row) - _skip;
  END IF;

  _names := music.change_names(_row) || music.change_names(coalesce(_old, '{}'));
  IF TG_TABLE_NAME IN ('recording_credit_role', 'recording_credit_instrument') THEN
    SELECT coalesce(c.display_name, o.name) INTO _label
      FROM music.recording_credit rc
      LEFT JOIN music.contact c ON c.id = rc.contact_id
      LEFT JOIN music.organization o ON o.id = rc.organization_id
     WHERE rc.id = (_row->>'credit_id')::integer;
    IF _label IS NULL THEN
      SELECT l.row_label INTO _label
        FROM music.change_log l
       WHERE l.xact = pg_current_xact_id() AND l.table_name = 'recording_credit'
         AND l.old_values->>'id' = _row->>'credit_id'
       ORDER BY l.id DESC LIMIT 1;
    END IF;
  ELSE
    _label := music.change_row_label(TG_TABLE_NAME, _row, _names);
  END IF;

  INSERT INTO music.change_log
    (account_id, user_id, user_email, record_type, record_id, record_label,
     table_name, row_label, op, old_values, new_values, names)
  VALUES
    (_account, _user, (SELECT u.email::text FROM music.user_account u WHERE u.id = _user),
     _type, _rid, _rlabel, TG_TABLE_NAME, _label, lower(TG_OP), _old, _new, _names);

  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$_$;

--
-- Name: FUNCTION log_change(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.log_change() IS 'Writes music.change_log for the logged tables (#78). Arguments: the record type and the column holding its id; for contact_email and contact_phone a second pair used when the first column is null; credit_id finds the recording through the credit. SECURITY DEFINER because nobody may write the log directly, and it must log changes made by any user and outside the app; it writes only an entry describing the row being changed, in that row''s account. Deletes are logged before the row goes, so a record is logged before the rows its delete cascades to, which find its account and name in the log.';

--
-- Name: lyrics_text(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.lyrics_text(p text) RETURNS text
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    AS $$
  SELECT nullif(btrim(regexp_replace(
           replace(replace(replace(replace(replace(regexp_replace(p, '<[^>]*>', ' ', 'g'),
             '&nbsp;', ' '), '&amp;', '&'), '&lt;', '<'), '&gt;', '>'), '&quot;', '"'),
           '\s+', ' ', 'g')), '')
$$;

--
-- Name: FUNCTION lyrics_text(p text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.lyrics_text(p text) IS 'Lyrics as plain text: the formatting the editor saves (tags and entities) removed, null when nothing is left.';

--
-- Name: lyrics_words(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.lyrics_words(p text) RETURNS text[]
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$
  SELECT array_remove(regexp_split_to_array(
           lower(public.unaccent(coalesce(music.lyrics_text(p), ''))), '[^a-z0-9]+'), '')
$$;

--
-- Name: FUNCTION lyrics_words(p text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.lyrics_words(p text) IS 'The words of lyrics, lowercase and without accents, as the lyrics search splits them.';

--
-- Name: mail_about(text, integer, text[], jsonb); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.mail_about(p_record_type text, p_record_id integer, p_recipients text[], p_attachments jsonb) RETURNS text[]
    LANGUAGE sql STABLE
    SET search_path TO 'music', 'pg_temp'
    AS $$
  SELECT ARRAY(
    SELECT p_record_type || ':' || p_record_id WHERE p_record_id IS NOT NULL
    UNION
    SELECT CASE WHEN e.contact_id IS NOT NULL THEN 'contact:' || e.contact_id
                ELSE 'organization:' || e.organization_id END
      FROM contact_email e WHERE lower(e.email) = ANY (p_recipients)
    UNION
    SELECT 'document:' || (a ->> 'id')
      FROM jsonb_array_elements(p_attachments) a WHERE a ? 'id')
$$;

--
-- Name: FUNCTION mail_about(p_record_type text, p_record_id integer, p_recipients text[], p_attachments jsonb); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.mail_about(p_record_type text, p_record_id integer, p_recipients text[], p_attachments jsonb) IS 'The records a sent email shows on, as type:id: the record it was sent from, each person and company it went to, and each document it attached.';

--
-- Name: mail_parties(text, integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.mail_parties(p_record_type text, p_record_id integer) RETURNS TABLE(contact_id integer, organization_id integer, why text)
    LANGUAGE plpgsql STABLE
    SET search_path TO 'music', 'pg_temp'
    AS $$
BEGIN
  IF p_record_type = 'song' THEN
    RETURN QUERY
      SELECT w.contact_id, NULL::integer, 'Writer' FROM song_writer w WHERE w.song_id = p_record_id
      UNION ALL
      SELECT p.contact_id, p.organization_id, 'Publisher' FROM song_publisher p WHERE p.song_id = p_record_id;
  ELSIF p_record_type = 'recording' THEN
    RETURN QUERY
      SELECT c.contact_id, c.organization_id, 'Credit' FROM recording_credit c WHERE c.recording_id = p_record_id
      UNION ALL
      SELECT o.contact_id, o.organization_id, 'Master owner' FROM recording_owner o WHERE o.recording_id = p_record_id;
  ELSIF p_record_type = 'release' THEN
    RETURN QUERY
      SELECT m.contact_id, NULL::integer, 'Artist'
        FROM release_artist ra JOIN artist_member m ON m.artist_id = ra.artist_id
       WHERE ra.release_id = p_record_id
      UNION ALL
      SELECT o.contact_id, o.organization_id, 'Master owner'
        FROM release_track t JOIN recording_owner o ON o.recording_id = t.recording_id
       WHERE t.release_id = p_record_id;
  ELSIF p_record_type = 'contact' THEN
    RETURN QUERY SELECT p_record_id, NULL::integer, NULL::text;
  ELSIF p_record_type = 'organization' THEN
    RETURN QUERY
      SELECT NULL::integer, p_record_id, NULL::text
      UNION ALL
      SELECT co.contact_id, NULL::integer, coalesce(co.title, 'Contact')
        FROM contact_organization co WHERE co.organization_id = p_record_id;
  ELSIF p_record_type = 'document' THEN
    RETURN QUERY
      SELECT d.claimant_contact_id, d.claimant_organization_id, 'Claimant'
        FROM document d WHERE d.id = p_record_id
         AND coalesce(d.claimant_contact_id, d.claimant_organization_id) IS NOT NULL
      UNION ALL
      SELECT l.contact_id, NULL::integer, NULL::text FROM contact_document l WHERE l.document_id = p_record_id
      UNION ALL
      SELECT NULL::integer, l.organization_id, NULL::text FROM organization_document l WHERE l.document_id = p_record_id
      UNION ALL
      SELECT p.* FROM song_document l, mail_parties('song', l.song_id) p WHERE l.document_id = p_record_id
      UNION ALL
      SELECT p.* FROM recording_document l, mail_parties('recording', l.recording_id) p WHERE l.document_id = p_record_id
      UNION ALL
      SELECT p.* FROM release_document l, mail_parties('release', l.release_id) p WHERE l.document_id = p_record_id;
  END IF;
END;
$$;

--
-- Name: FUNCTION mail_parties(p_record_type text, p_record_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.mail_parties(p_record_type text, p_record_id integer) IS 'The people and companies on a record, with their part in it, for suggesting who to email (#70). A document gives those on the records it is attached to.';

--
-- Name: mailbox_host(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.mailbox_host(p_host text) RETURNS boolean
    LANGUAGE sql IMMUTABLE
    AS $_$
  SELECT lower(btrim(p_host))
         ~ '(^|\.)(gmail|googlemail|office365|outlook|hotmail|live|yahoo|aol|me|icloud|zoho|fastmail|gmx|yandex|protonmail)\.(com|net|ch|eu)$'
$_$;

--
-- Name: FUNCTION mailbox_host(p_host text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.mailbox_host(p_host text) IS 'Whether an outgoing mail server is a mailbox provider''s (Google Workspace, Microsoft 365, iCloud and the like), which caps sending and cannot send in bulk (#70).';

--
-- Name: match_key(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.match_key(p_text text) RETURNS text
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$
  SELECT nullif(btrim(regexp_replace(
           lower(public.unaccent('public.unaccent'::regdictionary, p_text)),
           '[^a-z0-9]+', ' ', 'g')), '')
$$;

--
-- Name: FUNCTION match_key(p_text text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.match_key(p_text text) IS 'Text folded for matching statement lines: lower case, accents removed, every run of other characters a single space. CORAZÓN, Corazon and corazon! give the same key.';

--
-- Name: match_statement(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.match_statement(p_statement integer) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
  _mapping jsonb;
  _payer integer;
  _side text;
  _count integer;
  _total integer := 0;
BEGIN
  SELECT mapping, organization_id, side INTO _mapping, _payer, _side
    FROM music.statement WHERE id = p_statement;
  IF NOT FOUND THEN
    RETURN 0;
  END IF;

  IF _side = 'publishing' THEN
    UPDATE music.statement_line l
       SET song_id = s.id, match_method = 'iswc'
      FROM music.song s
     WHERE l.statement_id = p_statement
       AND l.match_method IS NULL
       AND s.iswc::text = upper(regexp_replace(
             music.statement_value(l.data, _mapping, 'iswc'), '[^0-9A-Za-z]', '', 'g'));
    GET DIAGNOSTICS _count = ROW_COUNT;
    _total := _total + _count;

    UPDATE music.statement_line l
       SET song_id = m.song_id, match_method = 'work_ref'
      FROM (SELECT p.work_ref, min(p.song_id) AS song_id
              FROM music.statement_line p
              JOIN music.statement ps ON ps.id = p.statement_id
             WHERE ps.organization_id = _payer
               AND p.song_id IS NOT NULL
               AND p.work_ref IS NOT NULL
             GROUP BY p.work_ref
            HAVING count(DISTINCT p.song_id) = 1) m
     WHERE l.statement_id = p_statement
       AND l.match_method IS NULL
       AND l.work_ref = m.work_ref;
    GET DIAGNOSTICS _count = ROW_COUNT;
    _total := _total + _count;

    WITH song_key AS MATERIALIZED (
      SELECT s.id AS song_id, music.title_key(s.title) AS k FROM music.song s
      UNION
      SELECT t.song_id, music.title_key(t.title) FROM music.song_title t
    ), line_key AS MATERIALIZED (
      SELECT l.id,
             music.title_key(music.statement_value(l.data, _mapping, 'title')) AS k,
             music.match_key(music.statement_value(l.data, _mapping, 'writers')) AS w
        FROM music.statement_line l
       WHERE l.statement_id = p_statement
         AND l.match_method IS NULL
    ), candidate AS (
      SELECT lk.id, sk.song_id, lk.w,
             EXISTS (SELECT 1
                       FROM music.song_writer sw
                       JOIN music.contact c ON c.id = sw.contact_id
                      WHERE sw.song_id = sk.song_id
                        AND ' ' || lk.w || ' ' LIKE
                            '% ' || music.match_key(coalesce(c.last_name, c.first_name)) || ' %') AS by_writer
        FROM line_key lk
        JOIN song_key sk ON sk.k = lk.k
    ), pick AS (
      SELECT id,
             CASE WHEN count(DISTINCT song_id) = 1 THEN min(song_id)
                  ELSE min(song_id) FILTER (WHERE by_writer) END AS song_id,
             CASE WHEN bool_or(by_writer) THEN 'title_writer' ELSE 'title' END AS how
        FROM candidate
       GROUP BY id
      HAVING count(DISTINCT song_id) = 1
          OR count(DISTINCT song_id) FILTER (WHERE by_writer) = 1
    )
    UPDATE music.statement_line l
       SET song_id = pick.song_id, match_method = pick.how
      FROM pick
     WHERE l.id = pick.id;
    GET DIAGNOSTICS _count = ROW_COUNT;
    _total := _total + _count;
  ELSE
    UPDATE music.statement_line l
       SET recording_id = r.id, match_method = 'isrc'
      FROM (SELECT id, isrc::text AS isrc FROM music.recording WHERE isrc IS NOT NULL
            UNION ALL
            SELECT recording_id, isrc::text FROM music.recording_isrc) r
     WHERE l.statement_id = p_statement
       AND l.match_method IS NULL
       AND l.isrc = r.isrc;
    GET DIAGNOSTICS _count = ROW_COUNT;
    _total := _total + _count;

    UPDATE music.statement_line l
       SET recording_id = m.recording_id, match_method = 'isrc'
      FROM (SELECT p.isrc, min(p.recording_id) AS recording_id
              FROM music.statement_line p
              JOIN music.statement ps ON ps.id = p.statement_id
             WHERE ps.organization_id = _payer
               AND p.recording_id IS NOT NULL
               AND p.isrc IS NOT NULL
             GROUP BY p.isrc
            HAVING count(DISTINCT p.recording_id) = 1) m
     WHERE l.statement_id = p_statement
       AND l.match_method IS NULL
       AND l.isrc = m.isrc;
    GET DIAGNOSTICS _count = ROW_COUNT;
    _total := _total + _count;

    UPDATE music.statement_line l
       SET recording_id = m.recording_id, release_id = m.release_id, match_method = 'work_ref'
      FROM (SELECT p.work_ref, min(p.recording_id) AS recording_id, min(p.release_id) AS release_id
              FROM music.statement_line p
              JOIN music.statement ps ON ps.id = p.statement_id
             WHERE ps.organization_id = _payer
               AND (p.recording_id IS NOT NULL OR p.release_id IS NOT NULL)
               AND p.work_ref IS NOT NULL
             GROUP BY p.work_ref
            HAVING count(DISTINCT coalesce('r' || p.recording_id, 'e' || p.release_id)) = 1) m
     WHERE l.statement_id = p_statement
       AND l.match_method IS NULL
       AND l.work_ref = m.work_ref;
    GET DIAGNOSTICS _count = ROW_COUNT;
    _total := _total + _count;

    UPDATE music.statement_line l
       SET release_id = m.id, match_method = 'upc'
      FROM (SELECT ltrim(upc, '0') AS upc, min(id) AS id
              FROM music.release
             WHERE upc IS NOT NULL
             GROUP BY 1
            HAVING count(*) = 1) m
     WHERE l.statement_id = p_statement
       AND l.match_method IS NULL
       AND l.isrc IS NULL
       AND ltrim(l.upc, '0') = m.upc;
    GET DIAGNOSTICS _count = ROW_COUNT;
    _total := _total + _count;

    UPDATE music.statement_line l
       SET release_id = m.id, match_method = 'title'
      FROM (SELECT music.title_key(title) AS k, min(id) AS id
              FROM music.release
             GROUP BY 1
            HAVING count(*) = 1) m
     WHERE l.statement_id = p_statement
       AND l.match_method IS NULL
       AND l.isrc IS NULL
       AND coalesce(music.statement_value(l.data, _mapping, 'title'), '') = ''
       AND music.title_key(music.statement_value(l.data, _mapping, 'release_title')) = m.k;
    GET DIAGNOSTICS _count = ROW_COUNT;
    _total := _total + _count;

    WITH line_key AS MATERIALIZED (
      SELECT l.id, l.isrc,
             music.title_key(music.statement_value(l.data, _mapping, 'title')) AS k
        FROM music.statement_line l
       WHERE l.statement_id = p_statement
         AND l.match_method IS NULL
    ), pick AS (
      SELECT lk.id, min(r.id) AS recording_id
        FROM line_key lk
        JOIN music.recording r ON music.title_key(r.title) = lk.k
       WHERE lk.isrc IS NULL OR r.isrc IS NULL
       GROUP BY lk.id
      HAVING count(*) = 1
    )
    UPDATE music.statement_line l
       SET recording_id = pick.recording_id, match_method = 'title'
      FROM pick
     WHERE l.id = pick.id;
    GET DIAGNOSTICS _count = ROW_COUNT;
    _total := _total + _count;
  END IF;

  WITH earlier AS MATERIALIZED (
    SELECT DISTINCT p.work_ref, p.isrc,
           CASE WHEN p.work_ref IS NULL AND p.isrc IS NULL
                THEN music.title_key(music.statement_value(p.data, ps.mapping, 'title')) END AS k
      FROM music.statement_line p
      JOIN music.statement ps ON ps.id = p.statement_id
     WHERE ps.organization_id = _payer
       AND ps.side = _side
       AND p.statement_id <> p_statement
       AND p.match_method = 'not_in_catalog'
  )
  UPDATE music.statement_line l
     SET match_method = 'not_in_catalog'
   WHERE l.statement_id = p_statement
     AND l.match_method IS NULL
     AND EXISTS (SELECT 1 FROM earlier n
                  WHERE CASE WHEN l.work_ref IS NOT NULL THEN n.work_ref = l.work_ref
                             WHEN l.isrc IS NOT NULL THEN n.work_ref IS NULL AND n.isrc = l.isrc
                             ELSE n.work_ref IS NULL AND n.isrc IS NULL
                                  AND n.k = music.title_key(music.statement_value(l.data, _mapping, 'title'))
                        END);
  GET DIAGNOSTICS _count = ROW_COUNT;
  _total := _total + _count;

  RETURN _total;
END;
$$;

--
-- Name: FUNCTION match_statement(p_statement integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.match_statement(p_statement integer) IS 'Matches the statement''s unmatched lines. On a publishing statement, to songs: ISWC; then work_ref against earlier matched lines from the same payer; then title or alternate title compared by title_key. A title that fits one song matches it, by title and writer when one of the song''s writers is on the line; a title that fits several matches the one whose writer is on the line, when exactly one is. On a master statement, to recordings and releases: ISRC, the recording''s own or one of its other ISRCs; then ISRC, then work_ref, against earlier matched lines from the same payer; then a line with no ISRC to the release with its barcode, or, when it has no track title either, to the one release with its release title; then title, when exactly one recording has it, never pairing two different ISRCs. Lines still unmatched are marked not in catalog when an earlier line from the same payer and side was: the same work_ref, else the same ISRC, else the same title. Returns how many lines it matched or marked.';

--
-- Name: merge_contact(integer, integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.merge_contact(p_keep integer, p_drop integer) RETURNS void
    LANGUAGE plpgsql
    AS $_$
DECLARE
  d      music.contact%ROWTYPE;
  fk     record;
  ux     record;
  others text;
BEGIN
  IF p_keep = p_drop THEN
    RAISE EXCEPTION 'Cannot merge a person into themselves (%).', p_keep;
  END IF;
  SELECT * INTO d FROM music.contact WHERE id = p_drop;
  IF NOT FOUND THEN RAISE EXCEPTION 'No person with id %.', p_drop; END IF;
  IF NOT EXISTS (SELECT 1 FROM music.contact WHERE id = p_keep) THEN
    RAISE EXCEPTION 'No person with id %.', p_keep;
  END IF;
  FOR fk IN
    SELECT c.conrelid AS rel, c.conrelid::regclass AS tbl, a.attname AS col, a.attnum
      FROM pg_constraint c
      JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = c.conkey[1]
     WHERE c.confrelid = 'music.contact'::regclass AND c.contype = 'f'
       AND array_length(c.conkey, 1) = 1
  LOOP
    FOR ux IN
      SELECT i.indkey FROM pg_index i
       WHERE i.indrelid = fk.rel AND i.indisunique
         AND i.indexprs IS NULL AND i.indpred IS NULL
         AND fk.attnum = ANY (i.indkey)
    LOOP
      SELECT string_agg(format('k.%1$I IS NOT DISTINCT FROM x.%1$I', att.attname), ' AND ')
        INTO others
        FROM unnest(ux.indkey) AS u(attnum)
        JOIN pg_attribute att ON att.attrelid = fk.rel AND att.attnum = u.attnum
       WHERE u.attnum <> fk.attnum;
      EXECUTE format(
        'DELETE FROM %s x WHERE x.%I = $1 AND EXISTS (SELECT 1 FROM %s k WHERE k.%I = $2%s)',
        fk.tbl, fk.col, fk.tbl, fk.col, coalesce(' AND ' || others, ''))
      USING p_drop, p_keep;
    END LOOP;
    EXECUTE format('UPDATE %s SET %I = $1 WHERE %I = $2', fk.tbl, fk.col, fk.col)
      USING p_keep, p_drop;
  END LOOP;
  UPDATE music.contact SET member_ipi = NULL, isni = NULL WHERE id = p_drop;
  UPDATE music.contact k
     SET member_ipi  = coalesce(k.member_ipi, d.member_ipi),
         isni        = coalesce(k.isni, d.isni),
         pro_code    = coalesce(k.pro_code, d.pro_code),
         credit_name = coalesce(k.credit_name, d.credit_name),
         notes       = CASE WHEN nullif(btrim(d.notes), '') IS NULL OR d.notes = k.notes THEN k.notes
                            ELSE concat_ws(E'\n', k.notes, d.notes) END
   WHERE k.id = p_keep;
  DELETE FROM music.contact WHERE id = p_drop;
END;
$_$;

--
-- Name: FUNCTION merge_contact(p_keep integer, p_drop integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.merge_contact(p_keep integer, p_drop integer) IS 'Merges a duplicate person into the one kept: every reference moves to the
kept record, skipping any that would duplicate one it already has; an IPI,
ISNI, society, or performing name only the duplicate had is carried over;
then the duplicate is deleted.';

--
-- Name: merge_document(integer, integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.merge_document(p_keep integer, p_drop integer) RETURNS void
    LANGUAGE plpgsql
    AS $_$
DECLARE
  d      music.document%ROWTYPE;
  fk     record;
  ux     record;
  others text;
BEGIN
  IF p_keep = p_drop THEN
    RAISE EXCEPTION 'Cannot merge a document into itself (%).', p_keep;
  END IF;
  SELECT * INTO d FROM music.document WHERE id = p_drop;
  IF NOT FOUND THEN RAISE EXCEPTION 'No document with id %.', p_drop; END IF;
  IF NOT EXISTS (SELECT 1 FROM music.document WHERE id = p_keep) THEN
    RAISE EXCEPTION 'No document with id %.', p_keep;
  END IF;
  FOR fk IN
    SELECT c.conrelid AS rel, c.conrelid::regclass AS tbl, a.attname AS col, a.attnum
      FROM pg_constraint c
      JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = c.conkey[1]
     WHERE c.confrelid = 'music.document'::regclass AND c.contype = 'f'
       AND array_length(c.conkey, 1) = 1
  LOOP
    FOR ux IN
      SELECT i.indkey FROM pg_index i
       WHERE i.indrelid = fk.rel AND i.indisunique
         AND i.indexprs IS NULL AND i.indpred IS NULL
         AND fk.attnum = ANY (i.indkey)
    LOOP
      SELECT string_agg(format('k.%1$I IS NOT DISTINCT FROM x.%1$I', att.attname), ' AND ')
        INTO others
        FROM unnest(ux.indkey) AS u(attnum)
        JOIN pg_attribute att ON att.attrelid = fk.rel AND att.attnum = u.attnum
       WHERE u.attnum <> fk.attnum;
      EXECUTE format(
        'DELETE FROM %s x WHERE x.%I = $1 AND EXISTS (SELECT 1 FROM %s k WHERE k.%I = $2%s)',
        fk.tbl, fk.col, fk.tbl, fk.col, coalesce(' AND ' || others, ''))
      USING p_drop, p_keep;
    END LOOP;
    EXECUTE format('UPDATE %s SET %I = $1 WHERE %I = $2', fk.tbl, fk.col, fk.col)
      USING p_keep, p_drop;
  END LOOP;
  DELETE FROM music.document WHERE id = p_drop;
  UPDATE music.document k
     SET document_type_id = coalesce(k.document_type_id, d.document_type_id),
         external_ref     = coalesce(k.external_ref, d.external_ref),
         mime_type        = coalesce(k.mime_type, d.mime_type),
         byte_size        = coalesce(k.byte_size, d.byte_size),
         sha256           = coalesce(k.sha256, d.sha256),
         document_date    = coalesce(k.document_date, d.document_date),
         signed_on        = coalesce(k.signed_on, d.signed_on),
         expires_on       = coalesce(k.expires_on, d.expires_on),
         claimant_contact_id      = CASE WHEN num_nonnulls(k.claimant_contact_id, k.claimant_organization_id) = 0
                                         THEN d.claimant_contact_id ELSE k.claimant_contact_id END,
         claimant_organization_id = CASE WHEN num_nonnulls(k.claimant_contact_id, k.claimant_organization_id) = 0
                                         THEN d.claimant_organization_id ELSE k.claimant_organization_id END,
         notes            = CASE WHEN nullif(btrim(d.notes), '') IS NULL OR d.notes = k.notes THEN k.notes
                                 ELSE concat_ws(E'\n', k.notes, d.notes) END
   WHERE k.id = p_keep;
END;
$_$;

--
-- Name: FUNCTION merge_document(p_keep integer, p_drop integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.merge_document(p_keep integer, p_drop integer) IS 'Merges a duplicate document into the one kept: every attachment moves to it, blank fields are filled from the duplicate, and the duplicate is deleted.';

--
-- Name: own_artist(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_artist(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.artist WHERE id = p_id) $$;

--
-- Name: FUNCTION own_artist(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_artist(p_id integer) IS 'True when the artist row is visible to the caller, which row security limits to the signed-in account. False for null.';

--
-- Name: own_contact(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_contact(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.contact WHERE id = p_id) $$;

--
-- Name: FUNCTION own_contact(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_contact(p_id integer) IS 'True when the contact row is visible to the caller, which row security limits to the signed-in account. False for null.';

--
-- Name: own_credit(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_credit(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.recording_credit WHERE id = p_id) $$;

--
-- Name: FUNCTION own_credit(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_credit(p_id integer) IS 'True when the recording_credit row is visible to the caller, which row security limits to the signed-in account. False for null.';

--
-- Name: own_document(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_document(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.document WHERE id = p_id) $$;

--
-- Name: FUNCTION own_document(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_document(p_id integer) IS 'True when the document row is visible to the caller, which row security limits to the signed-in account. False for null.';

--
-- Name: own_organization(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_organization(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.organization WHERE id = p_id) $$;

--
-- Name: FUNCTION own_organization(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_organization(p_id integer) IS 'True when the organization row is visible to the caller, which row security limits to the signed-in account. False for null.';

--
-- Name: own_recording(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_recording(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.recording WHERE id = p_id) $$;

--
-- Name: FUNCTION own_recording(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_recording(p_id integer) IS 'True when the recording row is visible to the caller, which row security limits to the signed-in account. False for null.';

--
-- Name: own_release(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_release(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.release WHERE id = p_id) $$;

--
-- Name: FUNCTION own_release(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_release(p_id integer) IS 'True when the release row is visible to the caller, which row security limits to the signed-in account. False for null.';

--
-- Name: own_song(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_song(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.song WHERE id = p_id) $$;

--
-- Name: FUNCTION own_song(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_song(p_id integer) IS 'True when the song row is visible to the caller, which row security limits to the signed-in account. False for null.';

--
-- Name: own_song_writer(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_song_writer(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.song_writer WHERE id = p_id) $$;

--
-- Name: FUNCTION own_song_writer(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_song_writer(p_id integer) IS 'True when the song_writer row is visible to the caller, which row security limits to the signed-in account. False for null.';

--
-- Name: own_statement(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_statement(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.statement WHERE id = p_id) $$;

--
-- Name: FUNCTION own_statement(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_statement(p_id integer) IS 'True when the statement row is visible to the caller, which row security limits to the signed-in account and a role with money.view. False for null.';

--
-- Name: own_transaction(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_transaction(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.transaction WHERE id = p_id) $$;

--
-- Name: FUNCTION own_transaction(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_transaction(p_id integer) IS 'True when the transaction row is visible to the caller, which row security limits to the signed-in account and a role with money.view. False for null.';

--
-- Name: own_transaction_category(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_transaction_category(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.transaction_category WHERE id = p_id) $$;

--
-- Name: FUNCTION own_transaction_category(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_transaction_category(p_id integer) IS 'True when the category row is visible to the caller, which row security limits to the signed-in account and a role with money.view. False for null.';

--
-- Name: own_website(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.own_website(p_id integer) RETURNS boolean
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$ SELECT EXISTS (SELECT 1 FROM music.website WHERE id = p_id) $$;

--
-- Name: FUNCTION own_website(p_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.own_website(p_id integer) IS 'True when the website row is visible to the caller, which row security limits to the signed-in account. False for null.';

--
-- Name: party_name(integer, integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.party_name(p_contact_id integer, p_organization_id integer) RETURNS text
    LANGUAGE sql STABLE
    AS $$
  SELECT concat_ws(' ',
    (SELECT concat_ws(' ', c.display_name, c.credit_name) FROM music.contact c WHERE c.id = p_contact_id),
    (SELECT o.name FROM music.organization o WHERE o.id = p_organization_id))
$$;

--
-- Name: FUNCTION party_name(p_contact_id integer, p_organization_id integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.party_name(p_contact_id integer, p_organization_id integer) IS 'The names of a person (display and credit name) or company, for search text.';

--
-- Name: personal_mail_domain(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.personal_mail_domain(p_email text) RETURNS boolean
    LANGUAGE sql IMMUTABLE
    AS $_$
  SELECT lower(split_part(p_email, '@', 2))
         ~ '^(gmail|googlemail|hotmail|outlook|live|msn|yahoo|ymail|rocketmail|aol|icloud|me|mac|proton|protonmail|pm|gmx|mail|yandex|zoho|fastmail)\.([a-z]{2,3}|(com?|net)\.[a-z]{2})$'
$_$;

--
-- Name: FUNCTION personal_mail_domain(p_email text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.personal_mail_domain(p_email text) IS 'Whether an address is at a personal mail provider (Gmail, iCloud, Outlook.com, Yahoo and the like, country versions included). The account''s sending service sends only from business addresses (#70).';

--
-- Name: protect_owner_role(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.protect_owner_role() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_TABLE_NAME = 'account_role' THEN
    IF OLD.name = 'Owner' AND (TG_OP = 'DELETE' OR NEW.name IS DISTINCT FROM 'Owner') THEN
      RAISE EXCEPTION 'The Owner role cannot be renamed or deleted. New accounts get their first user with it, and every account keeps one.'
        USING ERRCODE = 'check_violation';
    END IF;
  ELSIF EXISTS (SELECT 1
                  FROM music.account_role r, music.permission p
                 WHERE r.id = OLD.role_id AND r.name = 'Owner'
                   AND p.id = OLD.permission_id AND p.code = 'users.manage') THEN
    RAISE EXCEPTION 'The Owner role always keeps managing users, so every account has someone who can.'
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

--
-- Name: FUNCTION protect_owner_role(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.protect_owner_role() IS 'Keeps the Owner role, which the database finds by name, from being renamed or deleted, and keeps its users.manage permission.';

--
-- Name: recording_isrc_account(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.recording_isrc_account() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.account_id := (SELECT account_id FROM music.recording WHERE id = NEW.recording_id);
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION recording_isrc_account(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.recording_isrc_account() IS 'Gives another ISRC its recording''s account. Runs with the caller''s rights, so a recording of another account gives none and the row is refused.';

--
-- Name: recording_lyrics_doc(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.recording_lyrics_doc(p_recording integer) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $$
  SELECT music.search_doc(coalesce(
    music.lyrics_text(r.lyrics),
    (SELECT string_agg(music.lyrics_text(s.lyrics), ' ')
       FROM music.recording_song rs JOIN music.song s ON s.id = rs.song_id
      WHERE rs.recording_id = r.id)))
  FROM music.recording r WHERE r.id = p_recording
$$;

--
-- Name: FUNCTION recording_lyrics_doc(p_recording integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.recording_lyrics_doc(p_recording integer) IS 'The recording''s own lyrics, else its songs'', for the Lyrics contain filter (#48), read from the tables.';

--
-- Name: recording_search_doc(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.recording_search_doc(p_recording integer) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $$
  SELECT music.search_doc(
    r.title, r.version_label, r.isrc, r.keywords, r.sounds_like, r.description,
    (SELECT string_agg(ri.isrc::text, ' ') FROM music.recording_isrc ri WHERE ri.recording_id = r.id),
    (SELECT string_agg(t.name, ' ') FROM music.recording_theme rt JOIN music.theme t ON t.id = rt.theme_id
      WHERE rt.recording_id = r.id),
    music.artist_billing(r.id, NULL),
    (SELECT string_agg(s.title, ' ') FROM music.recording_song rs JOIN music.song s ON s.id = rs.song_id
      WHERE rs.recording_id = r.id),
    (SELECT string_agg(concat_ws(' ', music.party_name(c.contact_id, c.organization_id), c.credited_as), ' ')
       FROM music.recording_credit c WHERE c.recording_id = r.id),
    (SELECT string_agg(music.party_name(o.contact_id, o.organization_id), ' ')
       FROM music.recording_owner o WHERE o.recording_id = r.id))
  FROM music.recording r WHERE r.id = p_recording
$$;

--
-- Name: FUNCTION recording_search_doc(p_recording integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.recording_search_doc(p_recording integer) IS 'What the recording search box matches: title, version, ISRCs, keywords, sounds like, description, themes, artists, songs, credits and master owners, read from the tables rather than the api.recording view, so a search does not compute every column of every recording.';

--
-- Name: require_permission(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.require_permission() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF music.current_app_user() IS NOT NULL AND NOT music.can(TG_ARGV[0]) THEN
    RAISE EXCEPTION 'Your role does not allow %',
      (SELECT description FROM music.permission WHERE code = TG_ARGV[0])
      USING ERRCODE = 'insufficient_privilege';
  END IF;
  RETURN NULL;
END;
$$;

--
-- Name: FUNCTION require_permission(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.require_permission() IS 'Statement trigger: refuses the write with a clear error unless the signed-in user''s role has the permission named in the trigger argument. Writes outside an API request, such as migrations, are not checked.';

--
-- Name: require_site_admin(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.require_site_admin() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF music.current_app_user() IS NOT NULL AND NOT music.is_site_admin() THEN
    RAISE EXCEPTION 'Only the site admin can change %', coalesce(TG_ARGV[0], 'the shared lists')
      USING ERRCODE = 'insufficient_privilege';
  END IF;
  RETURN NULL;
END;
$$;

--
-- Name: FUNCTION require_site_admin(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.require_site_admin() IS 'Statement trigger on the shared lists: refuses a write unless the signed-in user is the site admin.';

--
-- Name: resend_account_invite(uuid); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.resend_account_invite(p_account uuid) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'public'
    AS $$
DECLARE
  _token text := encode(gen_random_bytes(32), 'hex');
  _invite uuid;
BEGIN
  IF NOT music.is_site_admin() THEN
    RAISE EXCEPTION 'Only the site admin can resend an account''s first invite.'
      USING ERRCODE = 'insufficient_privilege';
  END IF;
  IF EXISTS (SELECT 1 FROM music.user_account u WHERE u.account_id = p_account) THEN
    RAISE EXCEPTION 'This account already has users. Its Owners invite people from the Users page.'
      USING ERRCODE = 'check_violation';
  END IF;

  UPDATE music.user_invite v
     SET token_hash = sha256(convert_to(_token, 'UTF8')),
         sent_at = now(),
         expires_at = now() + interval '7 days'
   WHERE v.id = (SELECT i.id
                   FROM music.user_invite i
                   JOIN music.account_role r ON r.id = i.role_id
                  WHERE i.account_id = p_account AND r.name = 'Owner'
                    AND i.accepted_at IS NULL
                  ORDER BY i.sent_at DESC
                  LIMIT 1)
  RETURNING v.id INTO _invite;

  IF _invite IS NULL THEN
    RAISE EXCEPTION 'This account has no open invite to resend.'
      USING ERRCODE = 'no_data_found';
  END IF;

  PERFORM music.send_invite(_invite, _token);
END;
$$;

--
-- Name: FUNCTION resend_account_invite(p_account uuid); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.resend_account_invite(p_account uuid) IS 'Site admin only: sends a new link for an account''s Owner invite while the account has no users. The older link stops working. Owner rights because the account is not the signed-in user''s.';

--
-- Name: search_doc(text[]); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.search_doc(VARIADIC p text[]) RETURNS tsvector
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    AS $$ SELECT to_tsvector('api.fold', array_to_string(p, ' ')) $$;

--
-- Name: FUNCTION search_doc(VARIADIC p text[]); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.search_doc(VARIADIC p text[]) IS 'The searchable words of a record, folded by api.fold. Every api.search function lists its fields through this; empty fields are skipped.';

--
-- Name: send_invite(uuid, text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.send_invite(p_invite uuid, p_token text) RETURNS void
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
  SELECT pg_notify('mam_invite', json_build_object(
           'email', i.email,
           'token', p_token,
           'account', a.name,
           'role', r.name,
           'invited_by', u.email)::text)
    FROM music.user_invite i
    JOIN music.account a ON a.id = i.account_id
    JOIN music.account_role r ON r.id = i.role_id
    LEFT JOIN music.user_account u ON u.id = i.invited_by
   WHERE i.id = p_invite
$$;

--
-- Name: FUNCTION send_invite(p_invite uuid, p_token text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.send_invite(p_invite uuid, p_token text) IS 'Hands an invite and its link code to mam-upload, which listens on the mam_invite channel and sends the email. The notice is delivered only if the transaction commits. Owner rights only to read the account and inviter names.';

--
-- Name: set_slug(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.set_slug() RETURNS trigger
    LANGUAGE plpgsql
    AS $_$
DECLARE
  _j     jsonb := to_jsonb(NEW);
  _base  text;
  _slug  text;
  _n     integer := 1;
  _taken boolean;
BEGIN
  _base := coalesce(music.slugify(CASE TG_TABLE_NAME
    WHEN 'contact' THEN concat_ws(' ', _j->>'first_name', _j->>'last_name')
    WHEN 'organization' THEN _j->>'name'
    WHEN 'artist' THEN _j->>'name'
    WHEN 'recording' THEN concat_ws(' ', _j->>'title', nullif(_j->>'version_label', 'Release'))
    ELSE _j->>'title'
  END), TG_TABLE_NAME);
  IF _base ~ '^[0-9]+$' THEN
    _base := _base || '-' || TG_TABLE_NAME;
  END IF;

  -- A save that leaves the name alone keeps the address, -2 and all.
  IF TG_OP = 'UPDATE' AND OLD.slug IS NOT NULL
     AND (OLD.slug = _base OR OLD.slug ~ ('^' || _base || '-[0-9]+$')) THEN
    NEW.slug := OLD.slug;
    RETURN NEW;
  END IF;

  _slug := _base;
  LOOP
    EXECUTE format('SELECT EXISTS (SELECT 1 FROM music.%I WHERE account_id = $1 AND slug = $2 AND id IS DISTINCT FROM $3)',
                   TG_TABLE_NAME)
       INTO _taken USING NEW.account_id, _slug, NEW.id;
    EXIT WHEN NOT _taken;
    _n := _n + 1;
    _slug := _base || '-' || _n;
  END LOOP;

  IF TG_OP = 'UPDATE' AND OLD.slug IS NOT NULL AND OLD.slug <> _slug THEN
    INSERT INTO music.slug_alias (table_name, account_id, slug, record_id)
    VALUES (TG_TABLE_NAME, NEW.account_id, OLD.slug, NEW.id)
    ON CONFLICT (account_id, table_name, slug) DO UPDATE SET record_id = EXCLUDED.record_id;
  END IF;
  DELETE FROM music.slug_alias a
   WHERE a.account_id = NEW.account_id AND a.table_name = TG_TABLE_NAME AND a.slug = _slug;

  NEW.slug := _slug;
  RETURN NEW;
END;
$_$;

--
-- Name: FUNCTION set_slug(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.set_slug() IS 'Keeps a record''s web address (slug) in step with its name (#60): unique in the account, with -2, -3 for a name already used; a renamed record''s old address goes to music.slug_alias.';

--
-- Name: set_updated_at(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.set_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

--
-- Name: site_account(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.site_account() RETURNS TABLE(id uuid, name text, created_at timestamp with time zone, user_count integer, owner_email text, status text, invite_expires_at timestamp with time zone)
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
  SELECT a.id, a.name, a.created_at, u.n::integer,
         coalesce(u.owner, i.email),
         CASE WHEN u.n > 0 THEN 'Active'
              WHEN i.id IS NULL THEN 'No invite'
              WHEN i.expires_at <= now() THEN 'Invite expired'
              ELSE 'Invited' END,
         CASE WHEN u.n = 0 THEN i.expires_at END
    FROM music.account a
    CROSS JOIN LATERAL (
      SELECT count(*) AS n,
             (array_agg(x.email::text ORDER BY x.created_at)
                FILTER (WHERE r.name = 'Owner'))[1] AS owner
        FROM music.user_account x
        JOIN music.account_role r ON r.id = x.role_id
       WHERE x.account_id = a.id) u
    LEFT JOIN LATERAL (
      SELECT v.id, v.email::text AS email, v.expires_at
        FROM music.user_invite v
        JOIN music.account_role r ON r.id = v.role_id
       WHERE v.account_id = a.id AND r.name = 'Owner' AND v.accepted_at IS NULL
       ORDER BY v.sent_at DESC
       LIMIT 1) i ON true
   WHERE music.is_site_admin()
$$;

--
-- Name: FUNCTION site_account(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.site_account() IS 'Every account with its user count, first Owner and the state of its Owner invite. Returns rows only to the site admin. Owner rights because app_user cannot read other accounts.';

--
-- Name: slugify(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.slugify(p text) RETURNS text
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $$
  SELECT nullif(btrim(left(regexp_replace(lower(public.unaccent(coalesce(p, ''))), '[^a-z0-9]+', '-', 'g'), 80), '-'), '')
$$;

--
-- Name: FUNCTION slugify(p text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.slugify(p text) IS 'A name as it appears in a web address: lowercase, no accents, dashes between words, at most 80 characters (#60).';

--
-- Name: song_controlled_share(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.song_controlled_share(p_song integer) RETURNS numeric
    LANGUAGE sql STABLE
    AS $$
  SELECT CASE
    WHEN s.public_domain_p AND NOT music.song_has_shares(s.id) THEN 100
    WHEN EXISTS (SELECT 1 FROM music.song_publisher p WHERE p.song_id = s.id)
      THEN coalesce((SELECT sum(p.share) FROM music.song_publisher p
                      WHERE p.song_id = s.id AND p.controlled), 0)
    ELSE coalesce((SELECT sum(w.share) FROM music.song_writer w
                    WHERE w.song_id = s.id AND w.controlled), 0)
  END
  FROM music.song s WHERE s.id = p_song
$$;

--
-- Name: FUNCTION song_controlled_share(p_song integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.song_controlled_share(p_song integer) IS 'Percent of a composition''s publishing you can license: controlled publisher
shares, or controlled writer shares when the song has no publisher. A public
domain work counts as 100.';

--
-- Name: song_has_shares(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.song_has_shares(p_song integer) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT EXISTS (SELECT 1 FROM music.song_writer w WHERE w.song_id = p_song AND w.share > 0)
      OR EXISTS (SELECT 1 FROM music.song_publisher p WHERE p.song_id = p_song AND p.share > 0)
$$;

--
-- Name: FUNCTION song_has_shares(p_song integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.song_has_shares(p_song integer) IS 'Whether any writer or publisher holds a share above 0. A public domain song with none is free to use; one with shares is an arrangement, judged by its shares like any song (#11).';

--
-- Name: song_in_use(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.song_in_use() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM music.account WHERE id = OLD.account_id) THEN
    RETURN OLD;
  END IF;
  IF EXISTS (SELECT 1 FROM music.recording_song WHERE song_id = OLD.id) THEN
    RAISE EXCEPTION '"%" has recordings, so it cannot be deleted. Remove it from its recordings first.', OLD.title
      USING ERRCODE = 'foreign_key_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM music.statement_line WHERE song_id = OLD.id) THEN
    RAISE EXCEPTION '"%" has statement lines, so it cannot be deleted. Match those lines to another song first.', OLD.title
      USING ERRCODE = 'foreign_key_violation';
  END IF;
  RETURN OLD;
END;
$$;

--
-- Name: FUNCTION song_in_use(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.song_in_use() IS 'Refuses deleting a song that a recording records or a statement line is matched to, naming which, unless its whole account is being deleted. The foreign keys refuse it too, including lines the caller''s role cannot see.';

--
-- Name: song_search_doc(integer); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.song_search_doc(p_song integer) RETURNS tsvector
    LANGUAGE sql STABLE
    AS $$
  SELECT music.search_doc(
    s.title, s.iswc,
    (SELECT string_agg(concat_ws(' ', c.display_name, c.credit_name), ' ')
       FROM music.song_writer w JOIN music.contact c ON c.id = w.contact_id WHERE w.song_id = s.id),
    (SELECT string_agg(coalesce(o.name, c.display_name), ' ')
       FROM music.song_publisher p
       LEFT JOIN music.organization o ON o.id = p.organization_id
       LEFT JOIN music.contact c ON c.id = p.contact_id
      WHERE p.song_id = s.id),
    (SELECT string_agg(t.title, ' ') FROM music.song_title t WHERE t.song_id = s.id),
    (SELECT string_agg(r.work_number, ' ') FROM music.song_registration r WHERE r.song_id = s.id))
  FROM music.song s WHERE s.id = p_song
$$;

--
-- Name: FUNCTION song_search_doc(p_song integer); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.song_search_doc(p_song integer) IS 'What the song search box matches: title, ISWC, writers and their credit names, publishers, alt titles and work numbers, read from the tables rather than the api.song view, so a search does not compute every column of every song.';

--
-- Name: song_writer_default_pro(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.song_writer_default_pro() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW.pro_code IS NULL THEN
    SELECT c.pro_code INTO NEW.pro_code
      FROM music.contact c WHERE c.id = NEW.contact_id;
  END IF;
  RETURN NEW;
END;
$$;

--
-- Name: statement_line_side(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.statement_line_side() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _side text;
BEGIN
  IF num_nonnulls(NEW.song_id, NEW.recording_id, NEW.release_id) = 0 THEN
    RETURN NEW;
  END IF;
  SELECT side INTO _side FROM music.statement WHERE id = NEW.statement_id;
  IF _side = 'publishing' AND NEW.song_id IS NULL THEN
    RAISE EXCEPTION 'A line of a publishing statement is matched to a song, not a recording or release'
      USING ERRCODE = 'check_violation';
  ELSIF _side = 'master' AND NEW.song_id IS NOT NULL THEN
    RAISE EXCEPTION 'A line of a master statement is matched to a recording or release, not a song'
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION statement_line_side(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.statement_line_side() IS 'Refuses matching a line to the wrong side: songs on publishing statements, recordings and releases on master statements.';

--
-- Name: statement_payout(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.statement_payout() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _currency text;
BEGIN
  SELECT currency_code INTO _currency FROM music.account WHERE id = NEW.account_id;
  IF NEW.payout_amount IS NULL AND NEW.currency_code IS DISTINCT FROM _currency THEN
    RAISE EXCEPTION 'A statement in % needs its payout in %', NEW.currency_code, _currency
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION statement_payout(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.statement_payout() IS 'Refuses a statement in another currency than the account''s without its payout, since its lines could not be converted.';

--
-- Name: statement_value(jsonb, jsonb, text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.statement_value(p_data jsonb, p_mapping jsonb, p_field text) RETURNS text
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    AS $$
  SELECT x.v
    FROM jsonb_array_elements_text(
           CASE jsonb_typeof(p_mapping -> p_field)
             WHEN 'array' THEN p_mapping -> p_field
             WHEN 'string' THEN jsonb_build_array(p_mapping -> p_field)
             ELSE '[]'::jsonb
           END) WITH ORDINALITY AS h(header, n)
   CROSS JOIN LATERAL (SELECT nullif(btrim(p_data ->> h.header), '') AS v) x
   WHERE x.v IS NOT NULL
   ORDER BY h.n
   LIMIT 1
$$;

--
-- Name: FUNCTION statement_value(p_data jsonb, p_mapping jsonb, p_field text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.statement_value(p_data jsonb, p_mapping jsonb, p_field text) IS 'The value of one mapped field in a statement row: the first of the field''s headers with a value, trimmed; null when none has one.';

--
-- Name: sync_documents(text, text, integer, jsonb); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.sync_documents(p_table text, p_col text, p_parent integer, p_docs jsonb) RETURNS void
    LANGUAGE plpgsql
    AS $_$
DECLARE
  d     jsonb;
  _doc  integer;
  _uri  text;
  _kind text;
  _keep integer[] := '{}';
BEGIN
  FOR d IN SELECT * FROM jsonb_array_elements(coalesce(p_docs, '[]'::jsonb))
  LOOP
    IF nullif(btrim(coalesce(d->>'title','')), '') IS NULL THEN
      CONTINUE;
    END IF;

    _uri := btrim(coalesce(d->>'storage_uri', ''));

    _kind := CASE
      WHEN _uri ~* '^https?://' THEN 'url'
      ELSE coalesce(nullif(d->>'storage_kind',''), 'url')
    END;

    IF d->>'id' IS NOT NULL THEN
      _doc := (d->>'id')::integer;
      UPDATE music.document
         SET title            = btrim(d->>'title'),
             document_type_id = nullif(d->>'document_type_id','')::integer,
             storage_kind     = _kind,
             storage_uri      = coalesce(nullif(_uri,''), storage_uri),
             mime_type        = nullif(d->>'mime_type',''),
             byte_size        = nullif(d->>'byte_size','')::bigint,
             document_date    = nullif(d->>'document_date','')::date,
             signed_on        = nullif(d->>'signed_on','')::date,
             expires_on       = nullif(d->>'expires_on','')::date,
             notes            = nullif(d->>'notes',''),
             external_ref     = CASE WHEN d ? 'external_ref'
                                     THEN nullif(btrim(coalesce(d->>'external_ref','')), '')
                                     ELSE external_ref END,
             file_name        = CASE WHEN d ? 'file_name'
                                     THEN nullif(btrim(coalesce(d->>'file_name','')), '')
                                     ELSE file_name END,
             claimant_contact_id      = CASE WHEN d ? 'claimant_contact_id'
                                             THEN nullif(d->>'claimant_contact_id','')::integer
                                             ELSE claimant_contact_id END,
             claimant_organization_id = CASE WHEN d ? 'claimant_organization_id'
                                             THEN nullif(d->>'claimant_organization_id','')::integer
                                             ELSE claimant_organization_id END
       WHERE id = _doc;
    ELSE
      _doc := NULL;
      IF _kind IN ('local', 's3') THEN
        SELECT id INTO _doc FROM music.document
         WHERE account_id = music.current_account()
           AND storage_uri = _uri
           AND storage_kind IN ('local', 's3');
      END IF;
      IF _doc IS NULL THEN
        INSERT INTO music.document
          (title, document_type_id, storage_kind, storage_uri,
           mime_type, byte_size, document_date, signed_on, expires_on, notes,
           external_ref, file_name, claimant_contact_id, claimant_organization_id)
        VALUES (btrim(d->>'title'),
                nullif(d->>'document_type_id','')::integer,
                _kind,
                _uri,
                nullif(d->>'mime_type',''),
                nullif(d->>'byte_size','')::bigint,
                nullif(d->>'document_date','')::date,
                nullif(d->>'signed_on','')::date,
                nullif(d->>'expires_on','')::date,
                nullif(d->>'notes',''),
                nullif(btrim(coalesce(d->>'external_ref','')), ''),
                nullif(btrim(coalesce(d->>'file_name','')), ''),
                nullif(d->>'claimant_contact_id','')::integer,
                nullif(d->>'claimant_organization_id','')::integer)
        RETURNING id INTO _doc;
      ELSE
        UPDATE music.document
           SET document_type_id = coalesce(document_type_id, nullif(d->>'document_type_id','')::integer),
               mime_type        = coalesce(mime_type, nullif(d->>'mime_type','')),
               byte_size        = coalesce(byte_size, nullif(d->>'byte_size','')::bigint),
               document_date    = coalesce(document_date, nullif(d->>'document_date','')::date),
               signed_on        = coalesce(signed_on, nullif(d->>'signed_on','')::date),
               expires_on       = coalesce(expires_on, nullif(d->>'expires_on','')::date),
               notes            = coalesce(notes, nullif(d->>'notes','')),
               external_ref     = coalesce(external_ref, nullif(btrim(coalesce(d->>'external_ref','')), '')),
               file_name        = coalesce(file_name, nullif(btrim(coalesce(d->>'file_name','')), '')),
               claimant_contact_id      = CASE WHEN num_nonnulls(claimant_contact_id, claimant_organization_id) = 0
                                               THEN nullif(d->>'claimant_contact_id','')::integer
                                               ELSE claimant_contact_id END,
               claimant_organization_id = CASE WHEN num_nonnulls(claimant_contact_id, claimant_organization_id) = 0
                                               THEN nullif(d->>'claimant_organization_id','')::integer
                                               ELSE claimant_organization_id END
         WHERE id = _doc;
      END IF;
    END IF;

    _keep := _keep || _doc;

    EXECUTE format(
      'INSERT INTO music.%I (%I, document_id) VALUES ($1, $2)
         ON CONFLICT DO NOTHING', p_table, p_col)
      USING p_parent, _doc;
  END LOOP;

  EXECUTE format(
    'DELETE FROM music.%I WHERE %I = $1 AND document_id <> ALL ($2)',
    p_table, p_col)
    USING p_parent, _keep;
END;
$_$;

--
-- Name: FUNCTION sync_documents(p_table text, p_col text, p_parent integer, p_docs jsonb); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.sync_documents(p_table text, p_col text, p_parent integer, p_docs jsonb) IS 'Saves the documents listed on a song, recording, person, company, or release and links them to it. A new row whose file is already a document links that document instead of creating a second one; its blank fields are filled from the row. Rows no longer listed are detached; the document itself survives.';

--
-- Name: title_key(text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.title_key(p_title text) RETURNS text
    LANGUAGE sql STABLE PARALLEL SAFE
    AS $_$
  SELECT nullif(btrim(
           regexp_replace(
             regexp_replace(
               regexp_replace(' ' || music.match_key(p_title) || ' ',
                              '( [a-z]+[0-9][a-z0-9]*)+ $', ' '),
               ' (the|el|la|los|las|lo|le|les|il) $', ' '),
             '^ (the|a|an|el|la|los|las|lo|le|les|il|l) ', ' ')), '')
$_$;

--
-- Name: FUNCTION title_key(p_title text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.title_key(p_title text) IS 'A title folded for matching (see match_key), without a leading article (the, a, an, el, la, los, las, lo, le, les, il), an article moved to the end as payers write it (RUMBA ESTA BUENA LA), or trailing codes such as ADM008. La Rumba esta Buena, RUMBA ESTA BUENA, RUMBA ESTA BUENA LA and LA RUMBA ESTA BUENA ADM008 give the same key.';

--
-- Name: transaction_amount(); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.transaction_amount() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  _currency text;
BEGIN
  SELECT currency_code INTO _currency FROM music.account WHERE id = NEW.account_id;
  IF NEW.currency_code = _currency THEN
    NEW.account_amount := NEW.amount;
  ELSIF NEW.account_amount IS NULL THEN
    RAISE EXCEPTION 'A transaction in % needs its amount in %', NEW.currency_code, _currency
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END;
$$;

--
-- Name: FUNCTION transaction_amount(); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.transaction_amount() IS 'Sets the account-currency amount from the amount when the transaction is in the account currency, and refuses a transaction in another currency without it.';

--
-- Name: update_account(uuid, text, text); Type: FUNCTION; Schema: music; Owner: -
--

CREATE FUNCTION music.update_account(p_account uuid, p_name text, p_owner_email text) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'public'
    AS $$
DECLARE
  _name text := btrim(coalesce(p_name, ''));
  _email text := lower(btrim(coalesce(p_owner_email, '')));
  _old text;
  _current text;
  _invite uuid;
  _token text := encode(gen_random_bytes(32), 'hex');
BEGIN
  IF NOT music.is_site_admin() THEN
    RAISE EXCEPTION 'Only the site admin can change accounts.'
      USING ERRCODE = 'insufficient_privilege';
  END IF;

  SELECT a.name INTO _old FROM music.account a WHERE a.id = p_account FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'This account no longer exists.'
      USING ERRCODE = 'no_data_found';
  END IF;

  IF _name = '' THEN
    RAISE EXCEPTION 'Enter a name for the account.'
      USING ERRCODE = 'check_violation';
  END IF;
  IF _name <> _old THEN
    IF EXISTS (SELECT 1 FROM music.account a
                WHERE lower(a.name) = lower(_name) AND a.id <> p_account) THEN
      RAISE EXCEPTION 'An account named % already exists.', _name
        USING ERRCODE = 'unique_violation';
    END IF;
    UPDATE music.account SET name = _name WHERE id = p_account;
  END IF;

  SELECT lower(s.owner_email) INTO _current FROM music.site_account() s WHERE s.id = p_account;
  IF _email = coalesce(_current, '') THEN
    RETURN;
  END IF;

  IF EXISTS (SELECT 1 FROM music.user_account u WHERE u.account_id = p_account) THEN
    RAISE EXCEPTION 'Someone has signed in to this account, so its Owners change its users on the Users page.'
      USING ERRCODE = 'check_violation';
  END IF;
  IF _email = '' THEN
    RAISE EXCEPTION 'Enter the Owner''s email.'
      USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM music.user_account u WHERE lower(u.email) = _email) THEN
    RAISE EXCEPTION '% already has a login, and a login belongs to one account. Invite a different address.', _email
      USING ERRCODE = 'unique_violation';
  END IF;

  SELECT i.id INTO _invite
    FROM music.user_invite i
    JOIN music.account_role r ON r.id = i.role_id
   WHERE i.account_id = p_account AND r.name = 'Owner' AND i.accepted_at IS NULL
   ORDER BY i.sent_at DESC
   LIMIT 1
     FOR UPDATE OF i;

  IF _invite IS NULL THEN
    INSERT INTO music.user_invite (account_id, email, role_id, token_hash)
    VALUES (p_account, _email,
            (SELECT r.id FROM music.account_role r WHERE r.name = 'Owner'),
            sha256(convert_to(_token, 'UTF8')))
    RETURNING id INTO _invite;
  ELSE
    UPDATE music.user_invite
       SET email = _email,
           token_hash = sha256(convert_to(_token, 'UTF8')),
           sent_at = now(),
           expires_at = now() + interval '7 days'
     WHERE id = _invite;
  END IF;

  PERFORM music.send_invite(_invite, _token);
END;
$$;

--
-- Name: FUNCTION update_account(p_account uuid, p_name text, p_owner_email text); Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON FUNCTION music.update_account(p_account uuid, p_name text, p_owner_email text) IS 'Site admin only: renames an account, and while nobody has signed in to it, moves its Owner invite to a corrected email and sends a new link there. Owner rights because the account is not the signed-in user''s.';

--
-- Name: fold; Type: TEXT SEARCH CONFIGURATION; Schema: api; Owner: -
--

CREATE TEXT SEARCH CONFIGURATION api.fold (
    PARSER = pg_catalog."default" );

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR asciiword WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR word WITH public.unaccent, simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR numword WITH public.unaccent, simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR email WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR url WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR host WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR sfloat WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR version WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR hword_numpart WITH public.unaccent, simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR hword_part WITH public.unaccent, simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR hword_asciipart WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR numhword WITH public.unaccent, simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR asciihword WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR hword WITH public.unaccent, simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR url_path WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR file WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR "float" WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR "int" WITH simple;

ALTER TEXT SEARCH CONFIGURATION api.fold
    ADD MAPPING FOR uint WITH simple;

--
-- Name: TEXT SEARCH CONFIGURATION fold; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON TEXT SEARCH CONFIGURATION api.fold IS 'Words lowercased with accents removed, so Canción, cancion and CANCION match. Searches send search=fts(fold).term:* and the database folds the typed words the same way as the stored ones.';

--
-- Name: user_invite; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.user_invite (
    id uuid DEFAULT uuidv7() NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    email music.email_address NOT NULL,
    role_id integer NOT NULL,
    token_hash bytea NOT NULL,
    invited_by uuid DEFAULT music.current_app_user(),
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    sent_at timestamp with time zone DEFAULT now() NOT NULL,
    expires_at timestamp with time zone DEFAULT (now() + '7 days'::interval) NOT NULL,
    accepted_at timestamp with time zone
);

ALTER TABLE ONLY music.user_invite FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE user_invite; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.user_invite IS 'An invitation to join an account with a role. Only a hash of the link code is kept; the code itself goes out once, in the email.';

--
-- Name: COLUMN user_invite.token_hash; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.user_invite.token_hash IS 'sha256 of the code in the emailed link.';

--
-- Name: account_invite; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.account_invite WITH (security_invoker='true') AS
 SELECT id,
    email,
    role_id,
    created_at,
    sent_at,
    expires_at,
    accepted_at,
        CASE
            WHEN (accepted_at IS NOT NULL) THEN 'Accepted'::text
            WHEN (expires_at <= now()) THEN 'Expired'::text
            ELSE 'Pending'::text
        END AS status,
    false AS resend
   FROM music.user_invite i;

--
-- Name: VIEW account_invite; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.account_invite IS 'The signed-in account''s invites. Insert to invite; update with resend true to send a new link; delete to cancel.';

--
-- Name: account_mail; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.account_mail (
    account_id uuid NOT NULL,
    from_name text,
    from_address music.email_address NOT NULL,
    smtp_host text NOT NULL,
    smtp_port integer DEFAULT 587 NOT NULL,
    smtp_security text DEFAULT 'starttls'::text NOT NULL,
    smtp_username text NOT NULL,
    smtp_password text,
    password_set boolean GENERATED ALWAYS AS ((smtp_password IS NOT NULL)) STORED,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT account_mail_business_address_check CHECK ((NOT music.personal_mail_domain((from_address)::text))),
    CONSTRAINT account_mail_port_check CHECK (((smtp_port >= 1) AND (smtp_port <= 65535))),
    CONSTRAINT account_mail_security_check CHECK ((smtp_security = ANY (ARRAY['starttls'::text, 'tls'::text]))),
    CONSTRAINT account_mail_service_check CHECK ((NOT music.mailbox_host(smtp_host)))
);

ALTER TABLE ONLY music.account_mail FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE account_mail; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.account_mail IS 'The account''s email sending service (#70): Amazon SES or one like it (Postmark, Mailgun, SendGrid, Brevo, SMTP2GO), reached over SMTP. Email from the app is sent only through it, from from_address with the sending user as Reply-To; mailbox providers and personal addresses are refused, since they cannot send in bulk. The password is written with api.set_account_mail_password and read only by the upload service.';

--
-- Name: COLUMN account_mail.smtp_security; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.account_mail.smtp_security IS 'starttls (usually port 587) or tls (usually 465). Mail is never sent unencrypted.';

--
-- Name: COLUMN account_mail.smtp_password; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.account_mail.smtp_password IS 'Plain text, deliberately, as music.account_storage.secret_key: not exposed through the api schema.';

--
-- Name: account_mail; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.account_mail WITH (security_invoker='true') AS
 SELECT account_id AS id,
    from_name,
    from_address,
    smtp_host,
    smtp_port,
    smtp_security,
    smtp_username,
    password_set,
    updated_at
   FROM music.account_mail m;

--
-- Name: VIEW account_mail; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.account_mail IS 'The account''s email sending service (#70), without the password: password_set says whether one is saved. Everyone in the account reads it, to know whether email can be sent; settings.edit changes it.';

--
-- Name: account_role; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.account_role (
    id integer NOT NULL,
    name text NOT NULL,
    description text NOT NULL,
    CONSTRAINT account_role_description_trimmed CHECK (((description = btrim(description)) AND (description <> ''::text))),
    CONSTRAINT account_role_name_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: TABLE account_role; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.account_role IS 'What a user may do in their account. A role is a named set of permissions; adding one is adding rows here and in account_role_permission.';

--
-- Name: account_role_permission; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.account_role_permission (
    role_id integer NOT NULL,
    permission_id integer NOT NULL
);

--
-- Name: TABLE account_role_permission; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.account_role_permission IS 'Which permissions each account role has.';

--
-- Name: account_role; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.account_role WITH (security_invoker='true') AS
 SELECT id,
    name,
    description,
    COALESCE(( SELECT array_agg(rp.permission_id ORDER BY rp.permission_id) AS array_agg
           FROM music.account_role_permission rp
          WHERE (rp.role_id = r.id)), '{}'::integer[]) AS permission_ids
   FROM music.account_role r;

--
-- Name: VIEW account_role; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.account_role IS 'The roles an Owner can give a user, the same for every account, with the permissions each grants. Only the site admin inserts, updates or deletes them.';

--
-- Name: account_setting; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.account_setting WITH (security_invoker='true') AS
 SELECT id,
    currency_code
   FROM music.account
  WHERE (id = music.current_account());

--
-- Name: VIEW account_setting; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.account_setting IS 'The signed-in account''s own settings, one row. Update currency_code to change the currency the account reports in.';

--
-- Name: account_storage; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.account_storage (
    account_id uuid NOT NULL,
    kind text DEFAULT 'local'::text NOT NULL,
    endpoint text,
    region text,
    bucket text,
    base_path text,
    public_base_url text,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    access_key_enc bytea,
    secret_key_enc bytea,
    access_key_id text,
    secret_key text,
    CONSTRAINT account_storage_bucket_trimmed CHECK (((bucket IS NULL) OR (bucket = btrim(bucket)))),
    CONSTRAINT account_storage_kind CHECK ((kind = ANY (ARRAY['local'::text, 's3'::text, 'webdav'::text, 'sftp'::text]))),
    CONSTRAINT account_storage_s3 CHECK (((kind <> 's3'::text) OR (bucket IS NOT NULL)))
);

ALTER TABLE ONLY music.account_storage FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN account_storage.secret_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.account_storage.secret_key IS 'Plain text, deliberately. Not exposed through the api schema. Backups
are the realistic exposure, so keep the backup repository encrypted and
scope the S3 key to one bucket.';

--
-- Name: account_storage; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.account_storage WITH (security_invoker='true') AS
 SELECT account_id,
    kind,
    endpoint,
    region,
    bucket,
    base_path,
    public_base_url,
    access_key_id,
    ((secret_key IS NOT NULL) AND (secret_key <> ''::text)) AS key_set,
    notes
   FROM music.account_storage;

--
-- Name: user_account; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.user_account (
    id uuid DEFAULT uuidv7() CONSTRAINT app_user_id_not_null NOT NULL,
    account_id uuid CONSTRAINT app_user_account_id_not_null NOT NULL,
    email music.email_address CONSTRAINT app_user_email_not_null NOT NULL,
    created_at timestamp with time zone DEFAULT now() CONSTRAINT app_user_created_at_not_null NOT NULL,
    password_hash text NOT NULL,
    role_id integer NOT NULL,
    is_site_admin boolean DEFAULT false NOT NULL
);

ALTER TABLE ONLY music.user_account FORCE ROW LEVEL SECURITY;

--
-- Name: COLUMN user_account.role_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.user_account.role_id IS 'The user''s account role. Required, with no default, so access is always granted on purpose.';

--
-- Name: COLUMN user_account.is_site_admin; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.user_account.is_site_admin IS 'The operator of this installation, not tied to one account. Sees the shared lists.';

--
-- Name: account_user; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.account_user WITH (security_invoker='true') AS
 SELECT id,
    email,
    role_id,
    created_at,
    (id = music.current_app_user()) AS is_me
   FROM music.user_account u;

--
-- Name: VIEW account_user; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.account_user IS 'The signed-in account''s users. Only the role can be changed here; removing a row removes the user from the account.';

--
-- Name: artist_member; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.artist_member WITH (security_invoker='true') AS
 SELECT artist_id,
    contact_id,
    begin_date,
    end_date,
    notes
   FROM music.artist_member;

--
-- Name: ask_correction; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.ask_correction (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    note text NOT NULL,
    question text,
    active boolean DEFAULT true NOT NULL,
    added_by uuid DEFAULT music.current_app_user(),
    added_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ask_correction_note_length CHECK ((length(note) <= 2000)),
    CONSTRAINT ask_correction_note_present CHECK ((btrim(note) <> ''::text))
);

ALTER TABLE ONLY music.ask_correction FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE ask_correction; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.ask_correction IS 'What the account''s users told ask-db''s model after a wrong answer (#71); the active ones go with every question (api.ask_notes). question is the question it was written under. Turn one off with active = false.';

--
-- Name: ask_correction; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.ask_correction WITH (security_invoker='true') AS
 SELECT id,
    note,
    question,
    active,
    added_by,
    ( SELECT (u.email)::text AS email
           FROM music.user_account u
          WHERE (u.id = c.added_by)) AS added_by_email,
    added_at,
    updated_at
   FROM music.ask_correction c;

--
-- Name: VIEW ask_correction; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.ask_correction IS 'Corrections for ask-db''s model, of the account (#71). added_by_email is who wrote it.';

--
-- Name: ask_saved; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.ask_saved (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    name text NOT NULL,
    question text,
    query text NOT NULL,
    settings jsonb DEFAULT '{}'::jsonb NOT NULL,
    saved_by uuid DEFAULT music.current_app_user(),
    saved_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ask_saved_name_present CHECK ((btrim(name) <> ''::text)),
    CONSTRAINT ask_saved_query_present CHECK ((btrim(query) <> ''::text)),
    CONSTRAINT ask_saved_settings_object CHECK ((jsonb_typeof(settings) = 'object'::text))
);

ALTER TABLE ONLY music.ask_saved FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE ask_saved; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.ask_saved IS 'Saved ask-db questions (#71), shared by the account''s users. Running one runs its stored query with api.ask_run(query, settings): no model, the same query every time. settings holds the values the query''s {{name}} placeholders start from.';

--
-- Name: ask_saved; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.ask_saved WITH (security_invoker='true') AS
 SELECT id,
    name,
    question,
    query,
    settings,
    saved_by,
    ( SELECT (u.email)::text AS email
           FROM music.user_account u
          WHERE (u.id = s.saved_by)) AS saved_by_email,
    saved_at
   FROM music.ask_saved s;

--
-- Name: VIEW ask_saved; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.ask_saved IS 'Saved ask-db questions of the account (#71). saved_by_email is who saved it.';

--
-- Name: change_log; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.change_log (
    id bigint NOT NULL,
    account_id uuid NOT NULL,
    xact xid8 DEFAULT pg_current_xact_id() NOT NULL,
    changed_at timestamp with time zone DEFAULT now() NOT NULL,
    user_id uuid,
    user_email text,
    db_user text DEFAULT SESSION_USER NOT NULL,
    record_type text NOT NULL,
    record_id integer NOT NULL,
    record_label text,
    table_name text NOT NULL,
    row_label text,
    op text NOT NULL,
    old_values jsonb,
    new_values jsonb,
    names jsonb DEFAULT '{}'::jsonb NOT NULL,
    CONSTRAINT change_log_op_check CHECK ((op = ANY (ARRAY['insert'::text, 'update'::text, 'delete'::text])))
);

ALTER TABLE ONLY music.change_log FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE change_log; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.change_log IS 'Who changed what and when, one row per row changed in a logged table (#78). Written only by music.log_change(); nobody writes it through the API. Removed with its account.';

--
-- Name: COLUMN change_log.xact; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.change_log.xact IS 'The transaction: one save, or one SQL statement run by hand, and the rows a delete took with it.';

--
-- Name: COLUMN change_log.user_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.change_log.user_id IS 'The signed-in user; null for a change made outside the app, such as in pgAdmin.';

--
-- Name: COLUMN change_log.user_email; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.change_log.user_email IS 'The user''s email when the change was made, kept after the user is removed.';

--
-- Name: COLUMN change_log.db_user; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.change_log.db_user IS 'The database login, which tells who made a change outside the app.';

--
-- Name: COLUMN change_log.record_type; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.change_log.record_type IS 'The record whose history this belongs to: song, recording, release, contact, organization or artist.';

--
-- Name: COLUMN change_log.record_label; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.change_log.record_label IS 'The record''s title or name when the change was made, so a deleted record still has one.';

--
-- Name: COLUMN change_log.table_name; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.change_log.table_name IS 'The table the changed row is in: the record''s own, or a child such as song_writer.';

--
-- Name: COLUMN change_log.row_label; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.change_log.row_label IS 'Which child row changed, in words: the writer''s name, the society, the ISRC.';

--
-- Name: COLUMN change_log.old_values; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.change_log.old_values IS 'Before: on an update the changed columns only, on a delete the whole row.';

--
-- Name: COLUMN change_log.new_values; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.change_log.new_values IS 'After: on an update the changed columns only, on an insert the whole row.';

--
-- Name: COLUMN change_log.names; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.change_log.names IS 'Names for the ids in old_values and new_values, keyed column:value, looked up when the change was made.';

--
-- Name: change_log; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.change_log WITH (security_invoker='true') AS
 SELECT id,
    (xact)::text AS change_set,
    changed_at,
    COALESCE(user_email, 'Outside the app'::text) AS changed_by,
    record_type,
    record_id,
    record_label,
    table_name,
    row_label,
    op,
    old_values,
    new_values,
    names
   FROM music.change_log l;

--
-- Name: VIEW change_log; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.change_log IS 'A record''s history (#78): filter on record_type and record_id, newest first by id. Read only.';

--
-- Name: contact_email; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.contact_email WITH (security_invoker='true') AS
 SELECT id,
    contact_id,
    email,
    is_primary,
    note,
    retired_at,
    created_at,
    updated_at
   FROM music.contact_email;

--
-- Name: contact_organization; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.contact_organization WITH (security_invoker='true') AS
 SELECT contact_id,
    organization_id,
    title,
    is_primary,
    notes,
    created_at
   FROM music.contact_organization;

--
-- Name: contact_phone; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.contact_phone WITH (security_invoker='true') AS
 SELECT id,
    contact_id,
    country_code,
    number,
    extension,
    is_primary,
    note,
    created_at,
    updated_at
   FROM music.contact_phone;

--
-- Name: deleted_record; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.deleted_record WITH (security_invoker='true') AS
 SELECT id,
    record_type,
    record_id,
    record_label,
    changed_at AS deleted_at,
    COALESCE(user_email, 'Outside the app'::text) AS deleted_by,
    old_values,
    names,
    ( SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'table_name', c.table_name, 'row_label', c.row_label, 'old_values', c.old_values, 'names', c.names) ORDER BY c.id), '[]'::jsonb) AS "coalesce"
           FROM music.change_log c
          WHERE ((c.xact = l.xact) AND (c.record_type = l.record_type) AND (c.record_id = l.record_id) AND (c.op = 'delete'::text) AND (c.id <> l.id))) AS child_rows
   FROM music.change_log l
  WHERE ((op = 'delete'::text) AND (table_name = record_type));

--
-- Name: VIEW deleted_record; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.deleted_record IS 'Songs, recordings, releases, people, companies and artists that were deleted, with their last values and the child rows the delete took with it (#78). Read only.';

--
-- Name: document_expiring; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.document_expiring WITH (security_invoker='true') AS
 SELECT d.id,
    d.title,
    d.expires_on,
    t.name AS document_type,
    (d.expires_on - CURRENT_DATE) AS days_left
   FROM (music.document d
     LEFT JOIN music.document_type t ON ((t.id = d.document_type_id)))
  WHERE ((d.expires_on IS NOT NULL) AND (d.expires_on <= (CURRENT_DATE + 90)));

--
-- Name: release_document; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.release_document (
    release_id integer NOT NULL,
    document_id integer NOT NULL
);

ALTER TABLE ONLY music.release_document FORCE ROW LEVEL SECURITY;

--
-- Name: transaction_document; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.transaction_document (
    transaction_id integer NOT NULL,
    document_id integer NOT NULL
);

ALTER TABLE ONLY music.transaction_document FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE transaction_document; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.transaction_document IS 'Receipts, invoices and other documents of a transaction.';

--
-- Name: document_orphan; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.document_orphan WITH (security_invoker='true') AS
 SELECT d.id,
    d.title,
    t.name AS document_type,
    d.storage_kind,
    d.storage_uri,
    d.document_date,
    d.created_at,
    d.file_name
   FROM (music.document d
     LEFT JOIN music.document_type t ON ((t.id = d.document_type_id)))
  WHERE ((NOT (EXISTS ( SELECT 1
           FROM music.song_document x
          WHERE (x.document_id = d.id)))) AND (NOT (EXISTS ( SELECT 1
           FROM music.recording_document x
          WHERE (x.document_id = d.id)))) AND (NOT (EXISTS ( SELECT 1
           FROM music.contact_document x
          WHERE (x.document_id = d.id)))) AND (NOT (EXISTS ( SELECT 1
           FROM music.organization_document x
          WHERE (x.document_id = d.id)))) AND (NOT (EXISTS ( SELECT 1
           FROM music.release_document x
          WHERE (x.document_id = d.id)))) AND (NOT (EXISTS ( SELECT 1
           FROM music.transaction_document x
          WHERE (x.document_id = d.id)))));

--
-- Name: document_usage; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.document_usage WITH (security_invoker='true') AS
 SELECT id AS document_id,
    ( SELECT count(*) AS count
           FROM music.song_document x
          WHERE (x.document_id = d.id)) AS song_count,
    ( SELECT count(*) AS count
           FROM music.recording_document x
          WHERE (x.document_id = d.id)) AS recording_count,
    ( SELECT count(*) AS count
           FROM music.contact_document x
          WHERE (x.document_id = d.id)) AS contact_count,
    ( SELECT count(*) AS count
           FROM music.organization_document x
          WHERE (x.document_id = d.id)) AS organization_count
   FROM music.document d;

--
-- Name: email_duplicate; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.email_duplicate WITH (security_invoker='true') AS
 SELECT lower((email)::text) AS email,
    count(*) AS contact_count,
    array_agg(contact_id ORDER BY contact_id) AS contact_ids
   FROM music.contact_email e
  WHERE (retired_at IS NULL)
  GROUP BY (lower((email)::text))
 HAVING (count(*) > 1);

--
-- Name: file_unnamed; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.file_unnamed WITH (security_invoker='true') AS
 SELECT ('audio-'::text || f.id) AS id,
    'Audio'::text AS kind,
    f.recording_id,
    NULL::integer AS document_id,
    r.title,
    r.version_label,
    concat_ws(', '::text, t.name, f.title) AS detail,
    f.storage_uri,
    f.byte_size,
    f.created_at
   FROM ((music.audio_file f
     JOIN music.recording r ON ((r.id = f.recording_id)))
     LEFT JOIN music.audio_file_type t ON ((t.id = f.file_type_id)))
  WHERE ((f.file_name IS NULL) AND (f.storage_kind = ANY (ARRAY['local'::text, 's3'::text])))
UNION ALL
 SELECT ('document-'::text || d.id) AS id,
    'Document'::text AS kind,
    NULL::integer AS recording_id,
    d.id AS document_id,
    d.title,
    NULL::text AS version_label,
    t.name AS detail,
    d.storage_uri,
    d.byte_size,
    d.created_at
   FROM (music.document d
     LEFT JOIN music.document_type t ON ((t.id = d.document_type_id)))
  WHERE ((d.file_name IS NULL) AND (d.storage_kind = ANY (ARRAY['local'::text, 's3'::text])));

--
-- Name: VIEW file_unnamed; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.file_unnamed IS 'Stored audio files and documents with no original file name, uploaded before names were kept. Dropping the original files on the report names them through api.name_files.';

--
-- Name: mail_sent; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.mail_sent (
    id bigint NOT NULL,
    account_id uuid NOT NULL,
    user_id uuid,
    from_address text NOT NULL,
    to_addresses text[] NOT NULL,
    cc_addresses text[] DEFAULT '{}'::text[] NOT NULL,
    subject text NOT NULL,
    record_type text,
    record_id integer,
    attachments jsonb DEFAULT '[]'::jsonb NOT NULL,
    sent_at timestamp with time zone DEFAULT now() NOT NULL,
    error text,
    recipients text[] DEFAULT '{}'::text[] NOT NULL,
    CONSTRAINT mail_sent_record_type_check CHECK ((record_type = ANY (ARRAY['test'::text, 'song'::text, 'recording'::text, 'release'::text, 'contact'::text, 'organization'::text, 'document'::text])))
);

ALTER TABLE ONLY music.mail_sent FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE mail_sent; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.mail_sent IS 'Every email the app sent, or tried to send (#70): from, to, subject, what it was about and its attachments. user_id is who sent it. error is null when the sending service accepted it. Written by the upload service.';

--
-- Name: COLUMN mail_sent.recipients; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.mail_sent.recipients IS 'Every To and Cc address, bare and lower case, so a sent email can be found on the people and companies it went to.';

--
-- Name: mail_sent; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.mail_sent WITH (security_invoker='true') AS
 SELECT id,
    sent_at,
    user_id,
    from_address,
    to_addresses,
    cc_addresses,
    subject,
    record_type,
    record_id,
    attachments,
    error,
    music.mail_about(record_type, record_id, recipients, attachments) AS about
   FROM music.mail_sent s;

--
-- Name: VIEW mail_sent; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.mail_sent IS 'Email sent from the app in the signed-in account (#70), newest first by id. Read only.';

--
-- Name: permission; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.permission (
    id integer NOT NULL,
    code text NOT NULL,
    description text NOT NULL
);

--
-- Name: TABLE permission; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.permission IS 'Actions the database checks by code. The set is fixed by the code that checks it.';

--
-- Name: COLUMN permission.description; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.permission.description IS 'Completes the sentence "Your role does not allow ..." in the error a refused user sees.';

--
-- Name: permission; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.permission WITH (security_invoker='true') AS
 SELECT id,
    code,
    description
   FROM music.permission;

--
-- Name: VIEW permission; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.permission IS 'The actions the database checks, which a role may grant. Fixed by the code that checks them, so read only.';

--
-- Name: pitch_setting; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.pitch_setting (
    account_id uuid DEFAULT music.current_account() NOT NULL,
    default_contact_id integer
);

ALTER TABLE ONLY music.pitch_setting FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE pitch_setting; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.pitch_setting IS 'Per-account pitching defaults. default_contact_id is the person named in a
pitch comment when a recording has no pitch contact of its own.';

--
-- Name: pitch_setting; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.pitch_setting WITH (security_invoker='true') AS
 SELECT account_id AS id,
    default_contact_id
   FROM music.pitch_setting
  WHERE (account_id = music.current_account());

--
-- Name: pro; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.pro (
    code text NOT NULL,
    name text NOT NULL,
    cisac_code music.cisac_society_code,
    home_country music.iso_3166_alpha2 NOT NULL,
    CONSTRAINT pro_name_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: pro; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.pro WITH (security_invoker='true') AS
 SELECT p.code,
    p.name,
    p.cisac_code,
    p.home_country,
    c.name AS home_country_name
   FROM (music.pro p
     JOIN music.country c ON (((c.code)::text = (p.home_country)::text)));

--
-- Name: pro_territory; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.pro_territory (
    pro_code text NOT NULL,
    country_code music.iso_3166_alpha2 NOT NULL
);

--
-- Name: pro_territory; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.pro_territory WITH (security_invoker='true') AS
 SELECT pro_code,
    country_code
   FROM music.pro_territory;

--
-- Name: recording_cover; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.recording_cover WITH (security_invoker='true') AS
 SELECT r.id,
    r.title,
    r.version_label,
    r.isrc,
    s.title AS composition,
    ( SELECT string_agg(c.display_name, ', '::text ORDER BY c.display_name) AS string_agg
           FROM (music.song_writer w
             JOIN music.contact c ON ((c.id = w.contact_id)))
          WHERE (w.song_id = s.id)) AS writers
   FROM ((music.recording r
     JOIN music.recording_song rs ON ((rs.recording_id = r.id)))
     JOIN music.song s ON ((s.id = rs.song_id)))
  WHERE (NOT (EXISTS ( SELECT 1
           FROM music.song_writer w
          WHERE ((w.song_id = s.id) AND w.controlled))));

--
-- Name: recording_credit_display; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.recording_credit_display WITH (security_invoker='true') AS
 SELECT c.id,
    c.recording_id,
    r.title AS recording_title,
    c.contact_id,
    c.organization_id,
    COALESCE(c.credited_as, ct.credit_name, ct.display_name, o.name) AS credited_name,
    ct.display_name AS legal_name,
    ( SELECT string_agg(ro.name, ', '::text ORDER BY ro.name) AS string_agg
           FROM (music.recording_credit_role cr
             JOIN music.role ro ON ((ro.id = cr.role_id)))
          WHERE (cr.credit_id = c.id)) AS roles,
    ( SELECT string_agg(i.name, ', '::text ORDER BY i.name) AS string_agg
           FROM (music.recording_credit_instrument ci
             JOIN music.instrument i ON ((i.id = ci.instrument_id)))
          WHERE (ci.credit_id = c.id)) AS instruments
   FROM (((music.recording_credit c
     JOIN music.recording r ON ((r.id = c.recording_id)))
     LEFT JOIN music.contact ct ON ((ct.id = c.contact_id)))
     LEFT JOIN music.organization o ON ((o.id = c.organization_id)));

--
-- Name: recording_unregistered; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.recording_unregistered WITH (security_invoker='true') AS
 SELECT id,
    title,
    version_label,
    music.artist_billing(id, NULL::integer) AS artist_names,
    ( SELECT string_agg(rl.title, ', '::text ORDER BY rl.title) AS string_agg
           FROM (music.release_track t
             JOIN music.release rl ON ((rl.id = t.release_id)))
          WHERE (t.recording_id = r.id)) AS release_titles
   FROM music.recording r
  WHERE ((music.recording_copyright(id)).number IS NULL);

--
-- Name: VIEW recording_unregistered; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.recording_unregistered IS 'Recordings with no copyright registration of their own, through an attached Copyright Registration document, or through a release they are on.';

--
-- Name: role; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.role WITH (security_invoker='true') AS
 SELECT id,
    name,
    role_group_id,
    description,
    ddex_code,
    credit_role
   FROM music.role;

--
-- Name: role_group; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.role_group (
    id integer NOT NULL,
    name text NOT NULL,
    purpose text,
    sort_order smallint DEFAULT 0 NOT NULL,
    CONSTRAINT role_group_trimmed CHECK (((name = btrim(name)) AND (name <> ''::text)))
);

--
-- Name: role_group; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.role_group WITH (security_invoker='true') AS
 SELECT id,
    name,
    purpose,
    sort_order
   FROM music.role_group;

--
-- Name: schema_type; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.schema_type (
    id integer NOT NULL,
    class_name text NOT NULL,
    vocabulary text NOT NULL,
    CONSTRAINT schema_type_class_form CHECK ((class_name ~ '^[A-Za-z][A-Za-z0-9_]*$'::text))
);

--
-- Name: vocabulary; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.vocabulary (
    prefix text NOT NULL,
    name text NOT NULL,
    base_uri text NOT NULL,
    CONSTRAINT vocabulary_base_form CHECK ((base_uri ~ '^https?://.*[/#]$'::text)),
    CONSTRAINT vocabulary_prefix_form CHECK ((prefix ~ '^[a-z][a-z0-9]*$'::text))
);

--
-- Name: schema_type; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.schema_type WITH (security_invoker='true') AS
 SELECT s.id,
    s.class_name,
    s.vocabulary,
    (v.base_uri || s.class_name) AS uri,
    ((s.vocabulary || ':'::text) || s.class_name) AS curie
   FROM (music.schema_type s
     JOIN music.vocabulary v ON ((v.prefix = s.vocabulary)));

--
-- Name: site_account; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.site_account WITH (security_invoker='true') AS
 SELECT id,
    name,
    created_at,
    user_count,
    owner_email,
    status,
    invite_expires_at,
    false AS resend,
    (id = music.current_account()) AS is_mine
   FROM music.site_account() site_account(id, name, created_at, user_count, owner_email, status, invite_expires_at);

--
-- Name: VIEW site_account; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.site_account IS 'Site admin only: every account. Insert a name and owner_email to create an account and invite its first Owner; update name and owner_email to rename it or correct the invite, or set resend true to send a new link; delete to remove an account and everything in it, other than the site admin''s own.';

--
-- Name: site_setting; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.site_setting (
    id integer DEFAULT 1 NOT NULL,
    allow_local_storage boolean DEFAULT false NOT NULL,
    CONSTRAINT site_setting_one_row CHECK ((id = 1))
);

--
-- Name: TABLE site_setting; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.site_setting IS 'Settings for the whole installation: one row, changed only by the site admin. With no row, every setting takes its default.';

--
-- Name: COLUMN site_setting.allow_local_storage; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.site_setting.allow_local_storage IS 'Whether accounts other than the site admin''s may keep their files on this server''s disk. Off by default, so a hosted installation does not share its disk with its customers.';

--
-- Name: site_setting; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.site_setting WITH (security_invoker='true') AS
 SELECT 1 AS id,
    COALESCE(s.allow_local_storage, false) AS allow_local_storage
   FROM (( SELECT 1 AS "?column?") one
     LEFT JOIN music.site_setting s ON ((s.id = 1)));

--
-- Name: VIEW site_setting; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.site_setting IS 'The installation''s settings, always one row with id 1. Every user reads it; only the site admin updates it.';

--
-- Name: song_split_check; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.song_split_check WITH (security_invoker='true') AS
 SELECT id,
    title,
    COALESCE(( SELECT sum(w.share) AS sum
           FROM music.song_writer w
          WHERE (w.song_id = s.id)), (0)::numeric) AS writer_total,
    COALESCE(( SELECT sum(p.share) AS sum
           FROM music.song_publisher p
          WHERE (p.song_id = s.id)), (0)::numeric) AS publisher_total
   FROM music.song s
  WHERE (public_domain_p = false);

--
-- Name: song_no_writers_check; Type: VIEW; Schema: api; Owner: -

CREATE VIEW api.song_no_writers_check WITH (security_invoker='true') AS
 SELECT s.id,
    s.title
   FROM music.song s
  WHERE (s.public_domain_p = false)
    AND NOT EXISTS (
        SELECT 1
          FROM music.song_writer w
         WHERE (w.song_id = s.id));

--
-- Name: song_unregistered; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.song_unregistered WITH (security_invoker='true') AS
 SELECT id,
    title,
    (EXISTS ( SELECT 1
           FROM music.song_registration r
          WHERE ((r.song_id = s.id) AND (r.pro_code = 'MLC'::text)))) AS on_mlc,
    (EXISTS ( SELECT 1
           FROM music.song_registration r
          WHERE ((r.song_id = s.id) AND (r.pro_code <> ALL (ARRAY['MLC'::text, 'HFA'::text]))))) AS on_pro,
    ((music.song_copyright(id)).number IS NOT NULL) AS copyright_filed
   FROM music.song s
  WHERE (public_domain_p = false);

--
-- Name: statement; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.statement (
    id integer NOT NULL,
    account_id uuid DEFAULT music.current_account() NOT NULL,
    organization_id integer NOT NULL,
    currency_code music.iso_4217_code NOT NULL,
    payout_amount numeric,
    mapping jsonb NOT NULL,
    file_name text NOT NULL,
    storage_kind text NOT NULL,
    storage_uri text NOT NULL,
    sha256 text NOT NULL,
    notes text,
    imported_by uuid DEFAULT music.current_app_user(),
    imported_at timestamp with time zone DEFAULT now() NOT NULL,
    statement_date date NOT NULL,
    side text DEFAULT 'publishing'::text NOT NULL,
    recipient_contact_id integer,
    recipient_organization_id integer,
    CONSTRAINT statement_file_name_trimmed CHECK (((file_name = btrim(file_name)) AND (file_name <> ''::text))),
    CONSTRAINT statement_mapping CHECK ((jsonb_typeof(mapping) = 'object'::text)),
    CONSTRAINT statement_one_recipient CHECK ((num_nonnulls(recipient_contact_id, recipient_organization_id) = 1)),
    CONSTRAINT statement_sha256 CHECK ((sha256 ~ '^[0-9a-f]{64}$'::text)),
    CONSTRAINT statement_side CHECK ((side = ANY (ARRAY['publishing'::text, 'master'::text]))),
    CONSTRAINT statement_storage_kind CHECK ((storage_kind = ANY (ARRAY['local'::text, 's3'::text])))
);

ALTER TABLE ONLY music.statement FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE statement; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.statement IS 'One imported statement file from a payer: any company, such as a society, the MLC, a publisher, an administrator or a distributor. The file is kept, content addressed, and the same file is imported once per account. Every statement is taken as paid; payments are not recorded.';

--
-- Name: COLUMN statement.organization_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement.organization_id IS 'The company that sent the statement.';

--
-- Name: COLUMN statement.currency_code; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement.currency_code IS 'The currency the statement''s amounts are in.';

--
-- Name: COLUMN statement.payout_amount; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement.payout_amount IS 'What the statement paid, in the account currency. Required when the statement is in another currency; each line is converted at payout over the statement total. Blank means the amounts are already in the account currency.';

--
-- Name: COLUMN statement.mapping; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement.mapping IS 'How the file was read: each field the importer uses (amount, work_ref, iswc, title, writers) and the list of file headers it came from. Several amount headers are added together; for the other fields the first header with a value wins. The import of the next statement from the same payer starts from it.';

--
-- Name: COLUMN statement.sha256; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement.sha256 IS 'SHA-256 of the file, which refuses a second import of the same file.';

--
-- Name: COLUMN statement.statement_date; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement.statement_date IS 'The date of the statement as the payer gives it, such as the MLC''s distribution date. Income is reported by this date; the usage periods are on the lines.';

--
-- Name: COLUMN statement.side; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement.side IS 'publishing: the lines are on compositions and match songs (societies, the MLC, publishers). master: the lines are on recordings and match recordings or releases (labels, distributors). The next statement from the same payer starts from the same side. Changing it unmatches every line and matches them again.';

--
-- Name: COLUMN statement.recipient_contact_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement.recipient_contact_id IS 'The person the statement pays, such as the writer on a society''s writer statement. Exactly one of recipient_contact_id and recipient_organization_id. The import starts from the payer''s last statement.';

--
-- Name: COLUMN statement.recipient_organization_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement.recipient_organization_id IS 'The company the statement pays, such as the publishing company on a society''s publisher statement. Exactly one of recipient_contact_id and recipient_organization_id.';

--
-- Name: statement_line; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.statement_line (
    id integer NOT NULL,
    statement_id integer NOT NULL,
    row_number integer NOT NULL,
    data jsonb NOT NULL,
    amount numeric NOT NULL,
    work_ref text,
    song_id integer,
    match_method text,
    usage_start date,
    usage_end date,
    recording_id integer,
    release_id integer,
    isrc text,
    upc text,
    CONSTRAINT statement_line_data CHECK ((jsonb_typeof(data) = 'object'::text)),
    CONSTRAINT statement_line_isrc CHECK ((isrc ~ '^[A-Z0-9]+$'::text)),
    CONSTRAINT statement_line_match CHECK (((num_nonnulls(song_id, recording_id, release_id) = 0) = ((match_method IS NULL) OR (match_method = 'not_in_catalog'::text)))),
    CONSTRAINT statement_line_match_method CHECK ((match_method = ANY (ARRAY['iswc'::text, 'isrc'::text, 'upc'::text, 'work_ref'::text, 'title_writer'::text, 'title'::text, 'manual'::text, 'not_in_catalog'::text]))),
    CONSTRAINT statement_line_one_target CHECK ((num_nonnulls(song_id, recording_id, release_id) <= 1)),
    CONSTRAINT statement_line_row_number CHECK ((row_number > 0)),
    CONSTRAINT statement_line_upc CHECK ((upc ~ '^[0-9]+$'::text)),
    CONSTRAINT statement_line_usage CHECK (COALESCE((usage_end >= usage_start), ((usage_start IS NULL) AND (usage_end IS NULL)))),
    CONSTRAINT statement_line_work_ref_trimmed CHECK (((work_ref IS NULL) OR ((work_ref = btrim(work_ref)) AND (work_ref <> ''::text))))
);

ALTER TABLE ONLY music.statement_line FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE statement_line; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.statement_line IS 'One row of an imported statement file, kept for audit. data, amount, work_ref, isrc, upc and the usage period never change after import; only what the line is matched to does: a song on a publishing statement, a recording or release on a master statement.';

--
-- Name: COLUMN statement_line.row_number; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement_line.row_number IS 'The row''s line number in the file.';

--
-- Name: COLUMN statement_line.data; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement_line.data IS 'The row exactly as in the file, keyed by header, every value as text.';

--
-- Name: COLUMN statement_line.amount; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement_line.amount IS 'The row''s amount in the statement currency, read through the amount headers of the statement''s mapping. A blank amount is 0.';

--
-- Name: COLUMN statement_line.work_ref; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement_line.work_ref IS 'The payer''s own identifier for the work, such as a BMI title number, ASCAP work ID or MLC song code. A line matches the song of an earlier matched line from the same payer with the same work_ref. Blank when the file gives none, or only zeros, as BMI does for lines that are not one work (cable retransmission, unreported works); the raw row keeps what the file said.';

--
-- Name: COLUMN statement_line.match_method; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement_line.match_method IS 'How the line was matched: iswc, isrc, upc, work_ref (an earlier line from the same payer), title_writer, title or manual; or not_in_catalog, income that is on nothing in the catalog, such as cable retransmission. Blank exactly when the line is unmatched.';

--
-- Name: COLUMN statement_line.usage_start; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement_line.usage_start IS 'The first day of the period the line pays for, read at import from the columns mapped as usage, such as the MLC''s usage period start and end dates. Blank when the file gives none or it could not be read. Never changes, like amount.';

--
-- Name: COLUMN statement_line.usage_end; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement_line.usage_end IS 'The last day of the period the line pays for; see usage_start.';

--
-- Name: COLUMN statement_line.recording_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement_line.recording_id IS 'The recording a master statement line is income for.';

--
-- Name: COLUMN statement_line.release_id; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement_line.release_id IS 'The release a master statement line is income for, when the line is on a whole release rather than a track, such as an album download.';

--
-- Name: COLUMN statement_line.isrc; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement_line.isrc IS 'The ISRC read at import from the headers mapped as isrc, upper case without separators. On a master statement it matches the recording with that ISRC, or an earlier matched line from the same payer with the same ISRC. Blank when the file gives none.';

--
-- Name: COLUMN statement_line.upc; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.statement_line.upc IS 'The barcode (UPC or EAN) read at import from the headers mapped as upc, digits only. On a master statement, a line with no ISRC matches the release with that barcode.';

--
-- Name: statement; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.statement WITH (security_invoker='true') AS
 SELECT s.id,
    s.organization_id,
    o.name AS payer_name,
    s.statement_date,
    s.side,
    s.currency_code,
    s.payout_amount,
    a.currency_code AS account_currency,
    t.total,
    COALESCE(s.payout_amount, t.total) AS total_converted,
    t.line_count,
    t.unmatched_count,
    t.not_in_catalog_count,
    t.usage_start,
    t.usage_end,
    s.mapping,
    s.file_name,
    s.storage_kind,
    s.storage_uri,
    s.sha256,
    s.notes,
    s.imported_by,
    s.imported_at,
    s.recipient_contact_id,
    s.recipient_organization_id,
    COALESCE(rc.display_name, ro.name) AS recipient_name
   FROM (((((music.statement s
     JOIN music.organization o ON ((o.id = s.organization_id)))
     JOIN music.account a ON ((a.id = s.account_id)))
     LEFT JOIN music.contact rc ON ((rc.id = s.recipient_contact_id)))
     LEFT JOIN music.organization ro ON ((ro.id = s.recipient_organization_id)))
     CROSS JOIN LATERAL ( SELECT COALESCE(sum(l.amount), (0)::numeric) AS total,
            count(*) AS line_count,
            count(*) FILTER (WHERE (l.match_method IS NULL)) AS unmatched_count,
            count(*) FILTER (WHERE (l.match_method = 'not_in_catalog'::text)) AS not_in_catalog_count,
            min(l.usage_start) AS usage_start,
            max(l.usage_end) AS usage_end
           FROM music.statement_line l
          WHERE (l.statement_id = s.id)) t);

--
-- Name: VIEW statement; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.statement IS 'Imported statements with their payer, recipient, side, line counts and totals. total is in the statement currency; total_converted is in the account currency. unmatched_count counts lines not yet matched or marked; not_in_catalog_count counts lines marked as income on nothing in the catalog. usage_start and usage_end span the lines'' usage periods. recipient_name is the person or company the statement pays, blank for the account as a whole.';

--
-- Name: statement_line; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.statement_line WITH (security_invoker='true') AS
 SELECT l.id,
    l.statement_id,
    s.organization_id,
    o.name AS payer_name,
    s.statement_date,
    l.row_number,
    music.statement_value(l.data, s.mapping, 'title'::text) AS title,
    music.statement_value(l.data, s.mapping, 'writers'::text) AS writers,
    music.statement_value(l.data, s.mapping, 'iswc'::text) AS iswc,
    l.work_ref,
    l.usage_start,
    l.usage_end,
    l.amount,
    s.currency_code,
        CASE
            WHEN (s.payout_amount IS NULL) THEN l.amount
            ELSE ((l.amount * s.payout_amount) / NULLIF(( SELECT sum(t.amount) AS sum
               FROM music.statement_line t
              WHERE (t.statement_id = l.statement_id)), (0)::numeric))
        END AS amount_converted,
    l.song_id,
    l.match_method,
    l.data,
    s.side,
    l.recording_id,
    l.release_id,
    l.isrc,
    l.upc,
    music.statement_value(l.data, s.mapping, 'artist'::text) AS artist,
    music.statement_value(l.data, s.mapping, 'release_title'::text) AS release_title
   FROM ((music.statement_line l
     JOIN music.statement s ON ((s.id = l.statement_id)))
     JOIN music.organization o ON ((o.id = s.organization_id)));

--
-- Name: VIEW statement_line; Type: COMMENT; Schema: api; Owner: -
--

COMMENT ON VIEW api.statement_line IS 'Statement lines with the mapped title, writers, artist, release title and ISWC read from the raw row, the ISRC, barcode and usage period read at import, and the amount converted into the account currency at the statement''s payout. Only song_id, recording_id, release_id and match_method can be changed.';

--
-- Name: user_preference; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.user_preference (
    user_id uuid DEFAULT music.current_app_user() NOT NULL,
    country_code music.iso_3166_alpha2,
    language_codes text[],
    parental_warning text,
    website_ids integer[],
    CONSTRAINT user_preference_language_codes CHECK ((array_to_string(language_codes, ','::text) ~ '^([a-z]{2,3}(,|$))*$'::text)),
    CONSTRAINT user_preference_parental_warning CHECK ((parental_warning = ANY (ARRAY['Explicit'::text, 'NotExplicit'::text, 'ExplicitContentEdited'::text])))
);

ALTER TABLE ONLY music.user_preference FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE user_preference; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.user_preference IS 'Each user''s own defaults, one row per user. country_code is listed first in every country picker and fills the countries of a new recording; United States when unset. language_codes are listed first in every language picker; English when unset. parental_warning fills the explicit content of a new recording. Users edit their own row whatever their role, so it has no permission trigger.';

--
-- Name: COLUMN user_preference.language_codes; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.user_preference.language_codes IS 'Languages listed first in every language picker, in this order, as ISO 639 codes. English alone when unset. A code no longer in the language list is skipped.';

--
-- Name: COLUMN user_preference.parental_warning; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.user_preference.parental_warning IS 'The explicit content value a new recording starts on, as recording.parental_warning: Explicit, NotExplicit or ExplicitContentEdited. Blank leaves new recordings unset.';

--
-- Name: COLUMN user_preference.website_ids; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON COLUMN music.user_preference.website_ids IS 'The websites a new recording starts on, as music.website ids. A deleted website is dropped from what api.me returns.';

--
-- Name: user_preference; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.user_preference WITH (security_invoker='true') AS
 SELECT user_id AS id,
    country_code,
    language_codes,
    parental_warning,
    website_ids
   FROM music.user_preference
  WHERE (user_id = music.current_app_user());

--
-- Name: vocabulary; Type: VIEW; Schema: api; Owner: -
--

CREATE VIEW api.vocabulary WITH (security_invoker='true') AS
 SELECT prefix,
    name,
    base_uri
   FROM music.vocabulary;

--
-- Name: login_failure; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.login_failure (
    email text NOT NULL,
    ip inet,
    failed_at timestamp with time zone DEFAULT now() NOT NULL
);

--
-- Name: TABLE login_failure; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.login_failure IS 'Failed sign-ins, kept one day. Written and read only by api.login.';

--
-- Name: COLUMN login_failure.email; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON COLUMN auth.login_failure.email IS 'The email as typed, trimmed and lower cased, whether or not a user has it.';

--
-- Name: COLUMN login_failure.ip; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON COLUMN auth.login_failure.ip IS 'The client address Cloudflare reports in CF-Connecting-IP. Empty when the header is missing or not an address.';

--
-- Name: account_role_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.account_role ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.account_role_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: artist_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.artist ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.artist_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: ask_correction_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.ask_correction ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.ask_correction_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: ask_saved_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.ask_saved ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.ask_saved_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: asset_status_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.asset_status ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.asset_status_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: audio_file_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.audio_file ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.audio_file_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: audio_file_type_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.audio_file_type ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.audio_file_type_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: change_log_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.change_log ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.change_log_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: contact_email_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.contact_email ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.contact_email_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: contact_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.contact ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.contact_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: contact_phone_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.contact_phone ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.contact_phone_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: document_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.document ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.document_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: document_type_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.document_type ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.document_type_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: genre_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.genre ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.genre_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: instrument_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.instrument ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.instrument_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: mail_sent_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.mail_sent ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.mail_sent_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: mood_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.mood ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.mood_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: organization_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.organization ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.organization_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: permission_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.permission ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.permission_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: recording_credit_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.recording_credit ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.recording_credit_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: recording_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.recording ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.recording_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: recording_owner_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.recording_owner ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.recording_owner_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: recording_representation_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.recording_representation ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.recording_representation_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: release_distribution_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.release_distribution ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.release_distribution_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: release_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.release ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.release_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: release_track_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.release_track ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.release_track_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: role_group_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.role_group ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.role_group_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: role_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.role ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.role_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: schema_type_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.schema_type ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.schema_type_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: slug_alias; Type: TABLE; Schema: music; Owner: -
--

CREATE TABLE music.slug_alias (
    table_name text NOT NULL,
    account_id uuid NOT NULL,
    slug text NOT NULL,
    record_id integer NOT NULL
);

ALTER TABLE ONLY music.slug_alias FORCE ROW LEVEL SECURITY;

--
-- Name: TABLE slug_alias; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON TABLE music.slug_alias IS 'Addresses a record had before it was renamed, so an old link or bookmark still finds it (#60). Written by music.set_slug.';

--
-- Name: song_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.song ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.song_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: song_publisher_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.song_publisher ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.song_publisher_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: song_registration_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.song_registration ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.song_registration_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: song_title_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.song_title ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.song_title_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: song_writer_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.song_writer ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.song_writer_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: statement_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.statement ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.statement_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: statement_line_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.statement_line ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.statement_line_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: theme_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.theme ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.theme_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: transaction_category_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.transaction_category ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.transaction_category_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: transaction_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.transaction ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.transaction_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: transaction_split_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.transaction_split ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.transaction_split_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: vocal_type_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.vocal_type ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.vocal_type_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: website_id_seq; Type: SEQUENCE; Schema: music; Owner: -
--

ALTER TABLE music.website ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME music.website_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

--
-- Name: account_mail account_mail_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.account_mail
    ADD CONSTRAINT account_mail_pkey PRIMARY KEY (account_id);

--
-- Name: account account_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.account
    ADD CONSTRAINT account_pkey PRIMARY KEY (id);

--
-- Name: account_role_permission account_role_permission_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.account_role_permission
    ADD CONSTRAINT account_role_permission_pkey PRIMARY KEY (role_id, permission_id);

--
-- Name: account_role account_role_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.account_role
    ADD CONSTRAINT account_role_pkey PRIMARY KEY (id);

--
-- Name: account_storage account_storage_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.account_storage
    ADD CONSTRAINT account_storage_pkey PRIMARY KEY (account_id);

--
-- Name: user_account app_user_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.user_account
    ADD CONSTRAINT app_user_pkey PRIMARY KEY (id);

--
-- Name: artist artist_isni_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.artist
    ADD CONSTRAINT artist_isni_key UNIQUE (account_id, isni);

--
-- Name: CONSTRAINT artist_isni_key ON artist; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON CONSTRAINT artist_isni_key ON music.artist IS 'An ISNI is used once per account; other accounts keep their own record of the same artist.';

--
-- Name: artist_member artist_member_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.artist_member
    ADD CONSTRAINT artist_member_pkey PRIMARY KEY (artist_id, contact_id);

--
-- Name: artist artist_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.artist
    ADD CONSTRAINT artist_pkey PRIMARY KEY (id);

--
-- Name: ask_correction ask_correction_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.ask_correction
    ADD CONSTRAINT ask_correction_pkey PRIMARY KEY (id);

--
-- Name: ask_saved ask_saved_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.ask_saved
    ADD CONSTRAINT ask_saved_pkey PRIMARY KEY (id);

--
-- Name: asset_status asset_status_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.asset_status
    ADD CONSTRAINT asset_status_pkey PRIMARY KEY (id);

--
-- Name: audio_file audio_file_once_per_recording; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.audio_file
    ADD CONSTRAINT audio_file_once_per_recording UNIQUE (recording_id, storage_uri);

--
-- Name: audio_file audio_file_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.audio_file
    ADD CONSTRAINT audio_file_pkey PRIMARY KEY (id);

--
-- Name: audio_file_type audio_file_type_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.audio_file_type
    ADD CONSTRAINT audio_file_type_pkey PRIMARY KEY (id);

--
-- Name: change_log change_log_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.change_log
    ADD CONSTRAINT change_log_pkey PRIMARY KEY (id);

--
-- Name: contact_document contact_document_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact_document
    ADD CONSTRAINT contact_document_pkey PRIMARY KEY (contact_id, document_id);

--
-- Name: contact_email contact_email_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact_email
    ADD CONSTRAINT contact_email_pkey PRIMARY KEY (id);

--
-- Name: contact contact_ipi_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact
    ADD CONSTRAINT contact_ipi_key UNIQUE (account_id, member_ipi);

--
-- Name: CONSTRAINT contact_ipi_key ON contact; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON CONSTRAINT contact_ipi_key ON music.contact IS 'An IPI is used once per account; other accounts keep their own record of the same person.';

--
-- Name: contact contact_isni_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact
    ADD CONSTRAINT contact_isni_key UNIQUE (account_id, isni);

--
-- Name: CONSTRAINT contact_isni_key ON contact; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON CONSTRAINT contact_isni_key ON music.contact IS 'An ISNI is used once per account; other accounts keep their own record of the same person.';

--
-- Name: contact_organization contact_organization_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact_organization
    ADD CONSTRAINT contact_organization_pkey PRIMARY KEY (contact_id, organization_id);

--
-- Name: contact_phone contact_phone_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact_phone
    ADD CONSTRAINT contact_phone_pkey PRIMARY KEY (id);

--
-- Name: contact contact_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact
    ADD CONSTRAINT contact_pkey PRIMARY KEY (id);

--
-- Name: country country_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.country
    ADD CONSTRAINT country_pkey PRIMARY KEY (code);

--
-- Name: document document_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.document
    ADD CONSTRAINT document_pkey PRIMARY KEY (id);

--
-- Name: document_type document_type_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.document_type
    ADD CONSTRAINT document_type_pkey PRIMARY KEY (id);

--
-- Name: genre genre_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.genre
    ADD CONSTRAINT genre_pkey PRIMARY KEY (id);

--
-- Name: instrument instrument_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.instrument
    ADD CONSTRAINT instrument_pkey PRIMARY KEY (id);

--
-- Name: key_signature key_sig_unique; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.key_signature
    ADD CONSTRAINT key_sig_unique UNIQUE (tonic, mode);

--
-- Name: key_signature key_signature_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.key_signature
    ADD CONSTRAINT key_signature_pkey PRIMARY KEY (name);

--
-- Name: language language_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.language
    ADD CONSTRAINT language_pkey PRIMARY KEY (code);

--
-- Name: mail_sent mail_sent_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.mail_sent
    ADD CONSTRAINT mail_sent_pkey PRIMARY KEY (id);

--
-- Name: mood mood_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.mood
    ADD CONSTRAINT mood_pkey PRIMARY KEY (id);

--
-- Name: organization_document organization_document_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.organization_document
    ADD CONSTRAINT organization_document_pkey PRIMARY KEY (organization_id, document_id);

--
-- Name: organization organization_ipi_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.organization
    ADD CONSTRAINT organization_ipi_key UNIQUE (account_id, member_ipi);

--
-- Name: CONSTRAINT organization_ipi_key ON organization; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON CONSTRAINT organization_ipi_key ON music.organization IS 'An IPI is used once per account; other accounts keep their own record of the same company.';

--
-- Name: organization organization_isni_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.organization
    ADD CONSTRAINT organization_isni_key UNIQUE (account_id, isni);

--
-- Name: CONSTRAINT organization_isni_key ON organization; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON CONSTRAINT organization_isni_key ON music.organization IS 'An ISNI is used once per account; other accounts keep their own record of the same company.';

--
-- Name: organization organization_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.organization
    ADD CONSTRAINT organization_pkey PRIMARY KEY (id);

--
-- Name: permission permission_code_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.permission
    ADD CONSTRAINT permission_code_key UNIQUE (code);

--
-- Name: permission permission_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.permission
    ADD CONSTRAINT permission_pkey PRIMARY KEY (id);

--
-- Name: pitch_setting pitch_setting_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.pitch_setting
    ADD CONSTRAINT pitch_setting_pkey PRIMARY KEY (account_id);

--
-- Name: pro pro_cisac_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.pro
    ADD CONSTRAINT pro_cisac_key UNIQUE (cisac_code);

--
-- Name: pro pro_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.pro
    ADD CONSTRAINT pro_pkey PRIMARY KEY (code);

--
-- Name: pro_territory pro_territory_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.pro_territory
    ADD CONSTRAINT pro_territory_pkey PRIMARY KEY (pro_code, country_code);

--
-- Name: recording recording_account_id_id_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_account_id_id_key UNIQUE (account_id, id);

--
-- Name: recording_artist recording_artist_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_artist
    ADD CONSTRAINT recording_artist_pkey PRIMARY KEY (recording_id, artist_id);

--
-- Name: recording_credit_instrument recording_credit_instrument_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit_instrument
    ADD CONSTRAINT recording_credit_instrument_pkey PRIMARY KEY (credit_id, instrument_id);

--
-- Name: recording_credit recording_credit_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit
    ADD CONSTRAINT recording_credit_pkey PRIMARY KEY (id);

--
-- Name: recording_credit_role recording_credit_role_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit_role
    ADD CONSTRAINT recording_credit_role_pkey PRIMARY KEY (credit_id, role_id);

--
-- Name: recording_credit recording_credit_unique; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit
    ADD CONSTRAINT recording_credit_unique UNIQUE NULLS NOT DISTINCT (recording_id, contact_id, organization_id);

--
-- Name: recording_document recording_document_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_document
    ADD CONSTRAINT recording_document_pkey PRIMARY KEY (recording_id, document_id);

--
-- Name: recording_genre recording_genre_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_genre
    ADD CONSTRAINT recording_genre_pkey PRIMARY KEY (recording_id, genre_id);

--
-- Name: recording recording_isrc_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_isrc_key UNIQUE (account_id, isrc);

--
-- Name: recording_isrc recording_isrc_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_isrc
    ADD CONSTRAINT recording_isrc_pkey PRIMARY KEY (recording_id, isrc);

--
-- Name: recording_isrc recording_isrc_unique; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_isrc
    ADD CONSTRAINT recording_isrc_unique UNIQUE (account_id, isrc);

--
-- Name: recording_mood recording_mood_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_mood
    ADD CONSTRAINT recording_mood_pkey PRIMARY KEY (recording_id, mood_id);

--
-- Name: recording_owner recording_owner_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_owner
    ADD CONSTRAINT recording_owner_pkey PRIMARY KEY (id);

--
-- Name: recording_owner recording_owner_unique; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_owner
    ADD CONSTRAINT recording_owner_unique UNIQUE NULLS NOT DISTINCT (recording_id, contact_id, organization_id);

--
-- Name: recording recording_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_pkey PRIMARY KEY (id);

--
-- Name: recording_representation recording_representation_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_representation
    ADD CONSTRAINT recording_representation_pkey PRIMARY KEY (id);

--
-- Name: recording_song recording_song_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_song
    ADD CONSTRAINT recording_song_pkey PRIMARY KEY (recording_id, song_id);

--
-- Name: recording_theme recording_theme_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_theme
    ADD CONSTRAINT recording_theme_pkey PRIMARY KEY (recording_id, theme_id);

--
-- Name: recording_website recording_website_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_website
    ADD CONSTRAINT recording_website_pkey PRIMARY KEY (recording_id, website_id);

--
-- Name: release_artist release_artist_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_artist
    ADD CONSTRAINT release_artist_pkey PRIMARY KEY (release_id, artist_id);

--
-- Name: release_distribution release_distribution_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_distribution
    ADD CONSTRAINT release_distribution_pkey PRIMARY KEY (id);

--
-- Name: release_document release_document_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_document
    ADD CONSTRAINT release_document_pkey PRIMARY KEY (release_id, document_id);

--
-- Name: release release_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release
    ADD CONSTRAINT release_pkey PRIMARY KEY (id);

--
-- Name: release_track release_track_once; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_track
    ADD CONSTRAINT release_track_once UNIQUE (release_id, recording_id);

--
-- Name: release_track release_track_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_track
    ADD CONSTRAINT release_track_pkey PRIMARY KEY (id);

--
-- Name: release_track release_track_position; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_track
    ADD CONSTRAINT release_track_position UNIQUE (release_id, disc_number, track_number) DEFERRABLE INITIALLY DEFERRED;

--
-- Name: release release_upc_unique; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release
    ADD CONSTRAINT release_upc_unique UNIQUE (account_id, upc);

--
-- Name: role_group role_group_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.role_group
    ADD CONSTRAINT role_group_pkey PRIMARY KEY (id);

--
-- Name: role role_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.role
    ADD CONSTRAINT role_pkey PRIMARY KEY (id);

--
-- Name: schema_type schema_type_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.schema_type
    ADD CONSTRAINT schema_type_pkey PRIMARY KEY (id);

--
-- Name: schema_type schema_type_unique; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.schema_type
    ADD CONSTRAINT schema_type_unique UNIQUE (vocabulary, class_name);

--
-- Name: site_setting site_setting_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.site_setting
    ADD CONSTRAINT site_setting_pkey PRIMARY KEY (id);

--
-- Name: slug_alias slug_alias_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.slug_alias
    ADD CONSTRAINT slug_alias_pkey PRIMARY KEY (account_id, table_name, slug);

--
-- Name: song_document song_document_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_document
    ADD CONSTRAINT song_document_pkey PRIMARY KEY (song_id, document_id);

--
-- Name: song song_iswc_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song
    ADD CONSTRAINT song_iswc_key UNIQUE (account_id, iswc);

--
-- Name: song song_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song
    ADD CONSTRAINT song_pkey PRIMARY KEY (id);

--
-- Name: song_publisher song_publisher_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_publisher
    ADD CONSTRAINT song_publisher_pkey PRIMARY KEY (id);

--
-- Name: song_publisher song_publisher_unique; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_publisher
    ADD CONSTRAINT song_publisher_unique UNIQUE NULLS NOT DISTINCT (song_id, contact_id, organization_id, role_id, for_writer_id);

--
-- Name: song_registration song_reg_unique; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_registration
    ADD CONSTRAINT song_reg_unique UNIQUE (song_id, pro_code);

--
-- Name: song_registration song_registration_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_registration
    ADD CONSTRAINT song_registration_pkey PRIMARY KEY (id);

--
-- Name: song_title song_title_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_title
    ADD CONSTRAINT song_title_pkey PRIMARY KEY (id);

--
-- Name: song_title song_title_unique; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_title
    ADD CONSTRAINT song_title_unique UNIQUE (song_id, title);

--
-- Name: song_writer song_writer_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_writer
    ADD CONSTRAINT song_writer_pkey PRIMARY KEY (id);

--
-- Name: song_writer song_writer_unique; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_writer
    ADD CONSTRAINT song_writer_unique UNIQUE (song_id, contact_id, role_id);

--
-- Name: statement_line statement_line_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement_line
    ADD CONSTRAINT statement_line_pkey PRIMARY KEY (id);

--
-- Name: statement_line statement_line_row; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement_line
    ADD CONSTRAINT statement_line_row UNIQUE (statement_id, row_number);

--
-- Name: statement statement_one_per_file; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement
    ADD CONSTRAINT statement_one_per_file UNIQUE (account_id, sha256);

--
-- Name: statement statement_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement
    ADD CONSTRAINT statement_pkey PRIMARY KEY (id);

--
-- Name: theme theme_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.theme
    ADD CONSTRAINT theme_pkey PRIMARY KEY (id);

--
-- Name: transaction_category transaction_category_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction_category
    ADD CONSTRAINT transaction_category_pkey PRIMARY KEY (id);

--
-- Name: transaction_document transaction_document_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction_document
    ADD CONSTRAINT transaction_document_pkey PRIMARY KEY (transaction_id, document_id);

--
-- Name: transaction transaction_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction
    ADD CONSTRAINT transaction_pkey PRIMARY KEY (id);

--
-- Name: transaction_split transaction_split_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction_split
    ADD CONSTRAINT transaction_split_pkey PRIMARY KEY (id);

--
-- Name: transaction_split transaction_split_unique; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction_split
    ADD CONSTRAINT transaction_split_unique UNIQUE NULLS NOT DISTINCT (transaction_id, song_id, recording_id, release_id);

--
-- Name: user_invite user_invite_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.user_invite
    ADD CONSTRAINT user_invite_pkey PRIMARY KEY (id);

--
-- Name: user_invite user_invite_token_hash_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.user_invite
    ADD CONSTRAINT user_invite_token_hash_key UNIQUE (token_hash);

--
-- Name: user_preference user_preference_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.user_preference
    ADD CONSTRAINT user_preference_pkey PRIMARY KEY (user_id);

--
-- Name: vocabulary vocabulary_base_uri_key; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.vocabulary
    ADD CONSTRAINT vocabulary_base_uri_key UNIQUE (base_uri);

--
-- Name: vocabulary vocabulary_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.vocabulary
    ADD CONSTRAINT vocabulary_pkey PRIMARY KEY (prefix);

--
-- Name: vocal_type vocal_type_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.vocal_type
    ADD CONSTRAINT vocal_type_pkey PRIMARY KEY (id);

--
-- Name: website website_pkey; Type: CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.website
    ADD CONSTRAINT website_pkey PRIMARY KEY (id);

--
-- Name: login_failure_email_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX login_failure_email_idx ON auth.login_failure USING btree (email, failed_at);

--
-- Name: login_failure_ip_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX login_failure_ip_idx ON auth.login_failure USING btree (ip, failed_at);

--
-- Name: account_role_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX account_role_name_key ON music.account_role USING btree (lower(name));

--
-- Name: INDEX account_role_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.account_role_name_key IS 'A role name is used once, regardless of case.';

--
-- Name: app_user_account_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX app_user_account_id_idx ON music.user_account USING btree (account_id);

--
-- Name: app_user_email_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX app_user_email_key ON music.user_account USING btree (lower((email)::text));

--
-- Name: INDEX app_user_email_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.app_user_email_key IS 'One login per email address regardless of case.';

--
-- Name: artist_member_contact_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX artist_member_contact_id_idx ON music.artist_member USING btree (contact_id);

--
-- Name: artist_slug_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX artist_slug_key ON music.artist USING btree (account_id, slug);

--
-- Name: ask_correction_account_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX ask_correction_account_id_idx ON music.ask_correction USING btree (account_id);

--
-- Name: ask_saved_account_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX ask_saved_account_id_idx ON music.ask_saved USING btree (account_id);

--
-- Name: asset_status_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX asset_status_name_key ON music.asset_status USING btree (lower(name));

--
-- Name: INDEX asset_status_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.asset_status_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: audio_file_recording_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX audio_file_recording_id_idx ON music.audio_file USING btree (recording_id);

--
-- Name: audio_file_type_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX audio_file_type_idx ON music.audio_file USING btree (file_type_id);

--
-- Name: audio_file_type_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX audio_file_type_name_key ON music.audio_file_type USING btree (lower(name));

--
-- Name: INDEX audio_file_type_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.audio_file_type_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: change_log_record_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX change_log_record_idx ON music.change_log USING btree (account_id, record_type, record_id, id DESC);

--
-- Name: change_log_xact_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX change_log_xact_idx ON music.change_log USING btree (xact);

--
-- Name: contact_account_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX contact_account_id_idx ON music.contact USING btree (account_id);

--
-- Name: contact_document_doc_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX contact_document_doc_idx ON music.contact_document USING btree (document_id);

--
-- Name: contact_email_contact_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX contact_email_contact_id_idx ON music.contact_email USING btree (contact_id);

--
-- Name: contact_email_lower_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX contact_email_lower_idx ON music.contact_email USING btree (lower((email)::text));

--
-- Name: contact_email_no_dupe; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX contact_email_no_dupe ON music.contact_email USING btree (contact_id, lower((email)::text));

--
-- Name: contact_email_one_primary; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX contact_email_one_primary ON music.contact_email USING btree (contact_id) WHERE (is_primary AND (retired_at IS NULL));

--
-- Name: contact_lower_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX contact_lower_idx ON music.contact USING btree (lower(sort_name));

--
-- Name: contact_org_one_primary; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX contact_org_one_primary ON music.contact_organization USING btree (contact_id) WHERE is_primary;

--
-- Name: contact_organization_organization_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX contact_organization_organization_id_idx ON music.contact_organization USING btree (organization_id);

--
-- Name: contact_phone_contact_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX contact_phone_contact_id_idx ON music.contact_phone USING btree (contact_id);

--
-- Name: contact_phone_one_primary; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX contact_phone_one_primary ON music.contact_phone USING btree (contact_id) WHERE is_primary;

--
-- Name: contact_pro_code_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX contact_pro_code_idx ON music.contact USING btree (pro_code);

--
-- Name: contact_slug_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX contact_slug_key ON music.contact USING btree (account_id, slug);

--
-- Name: country_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX country_name_key ON music.country USING btree (lower(name));

--
-- Name: INDEX country_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.country_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: document_expires_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX document_expires_idx ON music.document USING btree (expires_on) WHERE (expires_on IS NOT NULL);

--
-- Name: document_one_per_file; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX document_one_per_file ON music.document USING btree (account_id, storage_uri) WHERE (storage_kind = ANY (ARRAY['local'::text, 's3'::text]));

--
-- Name: INDEX document_one_per_file; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.document_one_per_file IS 'A stored file is one document, attached wherever it applies. Files are named by their contents, so the same file uploaded twice has the same storage_uri.';

--
-- Name: document_slug_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX document_slug_key ON music.document USING btree (account_id, slug);

--
-- Name: document_type_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX document_type_name_key ON music.document_type USING btree (lower(name));

--
-- Name: INDEX document_type_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.document_type_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: genre_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX genre_name_key ON music.genre USING btree (lower(name));

--
-- Name: INDEX genre_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.genre_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: genre_parent_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX genre_parent_id_idx ON music.genre USING btree (parent_id);

--
-- Name: genre_schema_class_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX genre_schema_class_id_idx ON music.genre USING btree (schema_class_id);

--
-- Name: instrument_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX instrument_name_key ON music.instrument USING btree (lower(name));

--
-- Name: INDEX instrument_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.instrument_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: language_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX language_name_key ON music.language USING btree (lower(name));

--
-- Name: INDEX language_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.language_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: mail_sent_record_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX mail_sent_record_idx ON music.mail_sent USING btree (account_id, record_type, record_id, sent_at DESC);

--
-- Name: mood_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX mood_name_key ON music.mood USING btree (lower(name));

--
-- Name: INDEX mood_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.mood_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: organization_account_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX organization_account_id_idx ON music.organization USING btree (account_id);

--
-- Name: organization_document_doc_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX organization_document_doc_idx ON music.organization_document USING btree (document_id);

--
-- Name: organization_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX organization_name_key ON music.organization USING btree (account_id, lower(name));

--
-- Name: INDEX organization_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.organization_name_key IS 'A company name is used once per account, regardless of case. Two companies that really share a name are told apart in the name itself, for example by country or entity type.';

--
-- Name: organization_pro_code_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX organization_pro_code_idx ON music.organization USING btree (pro_code);

--
-- Name: organization_slug_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX organization_slug_key ON music.organization USING btree (account_id, slug);

--
-- Name: pro_home_country_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX pro_home_country_idx ON music.pro USING btree (home_country);

--
-- Name: pro_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX pro_name_key ON music.pro USING btree (lower(name));

--
-- Name: INDEX pro_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.pro_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: pro_territory_country_code_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX pro_territory_country_code_idx ON music.pro_territory USING btree (country_code);

--
-- Name: recording_account_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_account_id_idx ON music.recording USING btree (account_id);

--
-- Name: recording_artist_artist_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_artist_artist_idx ON music.recording_artist USING btree (artist_id);

--
-- Name: recording_credit_contact_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_credit_contact_id_idx ON music.recording_credit USING btree (contact_id);

--
-- Name: recording_credit_instrument_inst_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_credit_instrument_inst_idx ON music.recording_credit_instrument USING btree (instrument_id);

--
-- Name: recording_credit_organization_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_credit_organization_id_idx ON music.recording_credit USING btree (organization_id);

--
-- Name: recording_credit_recording_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_credit_recording_id_idx ON music.recording_credit USING btree (recording_id);

--
-- Name: recording_credit_role_role_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_credit_role_role_idx ON music.recording_credit_role USING btree (role_id);

--
-- Name: recording_document_doc_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_document_doc_idx ON music.recording_document USING btree (document_id);

--
-- Name: recording_genre_genre_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_genre_genre_id_idx ON music.recording_genre USING btree (genre_id);

--
-- Name: recording_is_cover_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_is_cover_idx ON music.recording USING btree (is_cover) WHERE is_cover;

--
-- Name: recording_language_code_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_language_code_idx ON music.recording USING btree (language_code);

--
-- Name: recording_lower_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_lower_idx ON music.recording USING btree (lower(title));

--
-- Name: recording_mood_mood_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_mood_mood_id_idx ON music.recording_mood USING btree (mood_id);

--
-- Name: recording_owner_contact_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_owner_contact_idx ON music.recording_owner USING btree (contact_id);

--
-- Name: recording_owner_organization_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_owner_organization_idx ON music.recording_owner USING btree (organization_id);

--
-- Name: recording_owner_recording_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_owner_recording_idx ON music.recording_owner USING btree (recording_id);

--
-- Name: recording_representation_contact_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_representation_contact_idx ON music.recording_representation USING btree (contact_id);

--
-- Name: recording_representation_organization_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_representation_organization_idx ON music.recording_representation USING btree (organization_id);

--
-- Name: recording_representation_recording_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_representation_recording_idx ON music.recording_representation USING btree (recording_id);

--
-- Name: recording_slug_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX recording_slug_key ON music.recording USING btree (account_id, slug);

--
-- Name: recording_song_song_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_song_song_id_idx ON music.recording_song USING btree (song_id);

--
-- Name: recording_status_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_status_id_idx ON music.recording USING btree (status_id);

--
-- Name: recording_theme_theme_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_theme_theme_id_idx ON music.recording_theme USING btree (theme_id);

--
-- Name: recording_website_website_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX recording_website_website_id_idx ON music.recording_website USING btree (website_id);

--
-- Name: release_distribution_release_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX release_distribution_release_idx ON music.release_distribution USING btree (release_id);

--
-- Name: release_slug_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX release_slug_key ON music.release USING btree (account_id, slug);

--
-- Name: release_track_recording_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX release_track_recording_idx ON music.release_track USING btree (recording_id);

--
-- Name: role_group_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX role_group_name_key ON music.role_group USING btree (lower(name));

--
-- Name: INDEX role_group_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.role_group_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: role_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX role_name_key ON music.role USING btree (lower(name));

--
-- Name: INDEX role_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.role_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: role_role_group_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX role_role_group_id_idx ON music.role USING btree (role_group_id);

--
-- Name: schema_type_vocabulary_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX schema_type_vocabulary_idx ON music.schema_type USING btree (vocabulary);

--
-- Name: song_account_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_account_id_idx ON music.song USING btree (account_id);

--
-- Name: song_derived_from_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_derived_from_id_idx ON music.song USING btree (derived_from_id);

--
-- Name: song_document_document_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_document_document_id_idx ON music.song_document USING btree (document_id);

--
-- Name: song_language_code_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_language_code_idx ON music.song USING btree (language_code);

--
-- Name: song_lower_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_lower_idx ON music.song USING btree (lower(title));

--
-- Name: song_publisher_contact_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_publisher_contact_id_idx ON music.song_publisher USING btree (contact_id);

--
-- Name: song_publisher_for_writer_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_publisher_for_writer_id_idx ON music.song_publisher USING btree (for_writer_id);

--
-- Name: song_publisher_organization_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_publisher_organization_id_idx ON music.song_publisher USING btree (organization_id);

--
-- Name: song_publisher_song_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_publisher_song_id_idx ON music.song_publisher USING btree (song_id);

--
-- Name: song_registration_song_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_registration_song_id_idx ON music.song_registration USING btree (song_id);

--
-- Name: song_registration_work_number_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_registration_work_number_idx ON music.song_registration USING btree (work_number);

--
-- Name: song_slug_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX song_slug_key ON music.song USING btree (account_id, slug);

--
-- Name: song_title_lower_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_title_lower_idx ON music.song_title USING btree (lower(title));

--
-- Name: song_title_song_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_title_song_id_idx ON music.song_title USING btree (song_id);

--
-- Name: song_writer_contact_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_writer_contact_id_idx ON music.song_writer USING btree (contact_id);

--
-- Name: song_writer_pro_code_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_writer_pro_code_idx ON music.song_writer USING btree (pro_code);

--
-- Name: song_writer_song_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX song_writer_song_id_idx ON music.song_writer USING btree (song_id);

--
-- Name: statement_line_isrc_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX statement_line_isrc_idx ON music.statement_line USING btree (isrc) WHERE (isrc IS NOT NULL);

--
-- Name: statement_line_recording_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX statement_line_recording_id_idx ON music.statement_line USING btree (recording_id) WHERE (recording_id IS NOT NULL);

--
-- Name: statement_line_release_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX statement_line_release_id_idx ON music.statement_line USING btree (release_id) WHERE (release_id IS NOT NULL);

--
-- Name: statement_line_song_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX statement_line_song_id_idx ON music.statement_line USING btree (song_id);

--
-- Name: statement_line_unmatched_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX statement_line_unmatched_idx ON music.statement_line USING btree (id) INCLUDE (statement_id) WHERE (match_method IS NULL);

--
-- Name: INDEX statement_line_unmatched_idx; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.statement_line_unmatched_idx IS 'The Unmatched lines list and its count, newest first.';

--
-- Name: statement_line_work_ref_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX statement_line_work_ref_idx ON music.statement_line USING btree (work_ref) WHERE (song_id IS NOT NULL);

--
-- Name: statement_organization_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX statement_organization_id_idx ON music.statement USING btree (organization_id);

--
-- Name: statement_recipient_contact_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX statement_recipient_contact_idx ON music.statement USING btree (recipient_contact_id) WHERE (recipient_contact_id IS NOT NULL);

--
-- Name: statement_recipient_organization_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX statement_recipient_organization_idx ON music.statement USING btree (recipient_organization_id) WHERE (recipient_organization_id IS NOT NULL);

--
-- Name: theme_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX theme_name_key ON music.theme USING btree (lower(name));

--
-- Name: INDEX theme_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.theme_name_key IS 'Names are unique regardless of case, so Love and love cannot both exist.';

--
-- Name: transaction_account_date_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX transaction_account_date_idx ON music.transaction USING btree (account_id, transaction_date);

--
-- Name: transaction_category_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX transaction_category_id_idx ON music.transaction USING btree (category_id);

--
-- Name: transaction_category_name_unique; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX transaction_category_name_unique ON music.transaction_category USING btree (account_id, lower(name));

--
-- Name: transaction_document_document_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX transaction_document_document_id_idx ON music.transaction_document USING btree (document_id);

--
-- Name: transaction_split_recording_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX transaction_split_recording_id_idx ON music.transaction_split USING btree (recording_id) WHERE (recording_id IS NOT NULL);

--
-- Name: transaction_split_release_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX transaction_split_release_id_idx ON music.transaction_split USING btree (release_id) WHERE (release_id IS NOT NULL);

--
-- Name: transaction_split_song_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX transaction_split_song_id_idx ON music.transaction_split USING btree (song_id) WHERE (song_id IS NOT NULL);

--
-- Name: user_invite_one_pending; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX user_invite_one_pending ON music.user_invite USING btree (account_id, lower((email)::text)) WHERE (accepted_at IS NULL);

--
-- Name: INDEX user_invite_one_pending; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.user_invite_one_pending IS 'One open invite per email per account, regardless of case; resend it instead of inviting again.';

--
-- Name: vocal_type_name_key; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX vocal_type_name_key ON music.vocal_type USING btree (lower(name));

--
-- Name: INDEX vocal_type_name_key; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON INDEX music.vocal_type_name_key IS 'Names are unique regardless of case, so Rock and rock cannot both exist.';

--
-- Name: website_account_id_idx; Type: INDEX; Schema: music; Owner: -
--

CREATE INDEX website_account_id_idx ON music.website USING btree (account_id);

--
-- Name: website_name_unique; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX website_name_unique ON music.website USING btree (account_id, lower(name));

--
-- Name: website_url_unique; Type: INDEX; Schema: music; Owner: -
--

CREATE UNIQUE INDEX website_url_unique ON music.website USING btree (account_id, url);

--
-- Name: account_invite account_invite_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_invite_del INSTEAD OF DELETE ON api.account_invite FOR EACH ROW EXECUTE FUNCTION api.account_invite_write();

--
-- Name: account_invite account_invite_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_invite_ins INSTEAD OF INSERT ON api.account_invite FOR EACH ROW EXECUTE FUNCTION api.account_invite_write();

--
-- Name: account_invite account_invite_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_invite_upd INSTEAD OF UPDATE ON api.account_invite FOR EACH ROW EXECUTE FUNCTION api.account_invite_write();

--
-- Name: account_mail account_mail_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_mail_del INSTEAD OF DELETE ON api.account_mail FOR EACH ROW EXECUTE FUNCTION api.account_mail_write();

--
-- Name: account_mail account_mail_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_mail_ins INSTEAD OF INSERT ON api.account_mail FOR EACH ROW EXECUTE FUNCTION api.account_mail_write();

--
-- Name: account_mail account_mail_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_mail_upd INSTEAD OF UPDATE ON api.account_mail FOR EACH ROW EXECUTE FUNCTION api.account_mail_write();

--
-- Name: account_role account_role_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_role_del INSTEAD OF DELETE ON api.account_role FOR EACH ROW EXECUTE FUNCTION api.account_role_write();

--
-- Name: account_role account_role_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_role_ins INSTEAD OF INSERT ON api.account_role FOR EACH ROW EXECUTE FUNCTION api.account_role_write();

--
-- Name: account_role account_role_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_role_upd INSTEAD OF UPDATE ON api.account_role FOR EACH ROW EXECUTE FUNCTION api.account_role_write();

--
-- Name: account_storage account_storage_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_storage_del INSTEAD OF DELETE ON api.account_storage FOR EACH ROW EXECUTE FUNCTION api.account_storage_write();

--
-- Name: account_storage account_storage_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_storage_ins INSTEAD OF INSERT ON api.account_storage FOR EACH ROW EXECUTE FUNCTION api.account_storage_write();

--
-- Name: account_storage account_storage_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_storage_upd INSTEAD OF UPDATE ON api.account_storage FOR EACH ROW EXECUTE FUNCTION api.account_storage_write();

--
-- Name: account_user account_user_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_user_del INSTEAD OF DELETE ON api.account_user FOR EACH ROW EXECUTE FUNCTION api.account_user_write();

--
-- Name: account_user account_user_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER account_user_upd INSTEAD OF UPDATE ON api.account_user FOR EACH ROW EXECUTE FUNCTION api.account_user_write();

--
-- Name: artist artist_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER artist_del INSTEAD OF DELETE ON api.artist FOR EACH ROW EXECUTE FUNCTION api.artist_write();

--
-- Name: artist artist_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER artist_ins INSTEAD OF INSERT ON api.artist FOR EACH ROW EXECUTE FUNCTION api.artist_write();

--
-- Name: artist artist_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER artist_upd INSTEAD OF UPDATE ON api.artist FOR EACH ROW EXECUTE FUNCTION api.artist_write();

--
-- Name: contact contact_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER contact_del INSTEAD OF DELETE ON api.contact FOR EACH ROW EXECUTE FUNCTION api.contact_write();

--
-- Name: contact contact_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER contact_ins INSTEAD OF INSERT ON api.contact FOR EACH ROW EXECUTE FUNCTION api.contact_write();

--
-- Name: contact contact_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER contact_upd INSTEAD OF UPDATE ON api.contact FOR EACH ROW EXECUTE FUNCTION api.contact_write();

--
-- Name: document document_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER document_del INSTEAD OF DELETE ON api.document FOR EACH ROW EXECUTE FUNCTION api.document_write();

--
-- Name: document document_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER document_ins INSTEAD OF INSERT ON api.document FOR EACH ROW EXECUTE FUNCTION api.document_write();

--
-- Name: document_orphan document_orphan_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER document_orphan_del INSTEAD OF DELETE ON api.document_orphan FOR EACH ROW EXECUTE FUNCTION api.document_orphan_delete();

--
-- Name: document document_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER document_upd INSTEAD OF UPDATE ON api.document FOR EACH ROW EXECUTE FUNCTION api.document_write();

--
-- Name: organization organization_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER organization_del INSTEAD OF DELETE ON api.organization FOR EACH ROW EXECUTE FUNCTION api.organization_write();

--
-- Name: organization organization_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER organization_ins INSTEAD OF INSERT ON api.organization FOR EACH ROW EXECUTE FUNCTION api.organization_write();

--
-- Name: organization organization_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER organization_upd INSTEAD OF UPDATE ON api.organization FOR EACH ROW EXECUTE FUNCTION api.organization_write();

--
-- Name: recording recording_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER recording_del INSTEAD OF DELETE ON api.recording FOR EACH ROW EXECUTE FUNCTION api.recording_write();

--
-- Name: recording recording_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER recording_ins INSTEAD OF INSERT ON api.recording FOR EACH ROW EXECUTE FUNCTION api.recording_write();

--
-- Name: recording recording_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER recording_upd INSTEAD OF UPDATE ON api.recording FOR EACH ROW EXECUTE FUNCTION api.recording_write();

--
-- Name: release release_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER release_del INSTEAD OF DELETE ON api.release FOR EACH ROW EXECUTE FUNCTION api.release_write();

--
-- Name: release release_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER release_ins INSTEAD OF INSERT ON api.release FOR EACH ROW EXECUTE FUNCTION api.release_write();

--
-- Name: release release_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER release_upd INSTEAD OF UPDATE ON api.release FOR EACH ROW EXECUTE FUNCTION api.release_write();

--
-- Name: site_account site_account_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER site_account_del INSTEAD OF DELETE ON api.site_account FOR EACH ROW EXECUTE FUNCTION api.site_account_write();

--
-- Name: site_account site_account_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER site_account_ins INSTEAD OF INSERT ON api.site_account FOR EACH ROW EXECUTE FUNCTION api.site_account_write();

--
-- Name: site_account site_account_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER site_account_upd INSTEAD OF UPDATE ON api.site_account FOR EACH ROW EXECUTE FUNCTION api.site_account_write();

--
-- Name: site_setting site_setting_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER site_setting_upd INSTEAD OF UPDATE ON api.site_setting FOR EACH ROW EXECUTE FUNCTION api.site_setting_write();

--
-- Name: song song_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER song_del INSTEAD OF DELETE ON api.song FOR EACH ROW EXECUTE FUNCTION api.song_write();

--
-- Name: song song_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER song_ins INSTEAD OF INSERT ON api.song FOR EACH ROW EXECUTE FUNCTION api.song_write();

--
-- Name: song song_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER song_upd INSTEAD OF UPDATE ON api.song FOR EACH ROW EXECUTE FUNCTION api.song_write();

--
-- Name: statement statement_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER statement_del INSTEAD OF DELETE ON api.statement FOR EACH ROW EXECUTE FUNCTION api.statement_write();

--
-- Name: statement_line statement_line_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER statement_line_upd INSTEAD OF UPDATE ON api.statement_line FOR EACH ROW EXECUTE FUNCTION api.statement_line_write();

--
-- Name: statement statement_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER statement_upd INSTEAD OF UPDATE ON api.statement FOR EACH ROW EXECUTE FUNCTION api.statement_write();

--
-- Name: transaction transaction_del; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER transaction_del INSTEAD OF DELETE ON api.transaction FOR EACH ROW EXECUTE FUNCTION api.transaction_write();

--
-- Name: transaction transaction_ins; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER transaction_ins INSTEAD OF INSERT ON api.transaction FOR EACH ROW EXECUTE FUNCTION api.transaction_write();

--
-- Name: transaction transaction_upd; Type: TRIGGER; Schema: api; Owner: -
--

CREATE TRIGGER transaction_upd INSTEAD OF UPDATE ON api.transaction FOR EACH ROW EXECUTE FUNCTION api.transaction_write();

--
-- Name: account account_currency_fixed; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_currency_fixed BEFORE UPDATE OF currency_code ON music.account FOR EACH ROW WHEN (((old.currency_code)::text IS DISTINCT FROM (new.currency_code)::text)) EXECUTE FUNCTION music.account_currency_fixed();

--
-- Name: account account_currency_money_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_currency_money_edit_permission BEFORE UPDATE OF currency_code ON music.account FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('money.edit');

--
-- Name: account account_currency_money_view_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_currency_money_view_permission BEFORE UPDATE OF currency_code ON music.account FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('money.view');

--
-- Name: account_mail account_mail_settings_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_mail_settings_permission BEFORE INSERT OR DELETE OR UPDATE ON music.account_mail FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('settings.edit');

--
-- Name: account_mail account_mail_touch; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_mail_touch BEFORE UPDATE ON music.account_mail FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: account_role_permission account_role_permission_protect_owner; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_role_permission_protect_owner BEFORE DELETE OR UPDATE ON music.account_role_permission FOR EACH ROW EXECUTE FUNCTION music.protect_owner_role();

--
-- Name: account_role_permission account_role_permission_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_role_permission_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.account_role_permission FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin('the roles');

--
-- Name: account_role account_role_protect_owner; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_role_protect_owner BEFORE DELETE OR UPDATE ON music.account_role FOR EACH ROW EXECUTE FUNCTION music.protect_owner_role();

--
-- Name: account_role account_role_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_role_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.account_role FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin('the roles');

--
-- Name: account_storage account_storage_local_allowed; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_storage_local_allowed BEFORE INSERT OR UPDATE OF kind ON music.account_storage FOR EACH ROW EXECUTE FUNCTION music.check_local_storage();

--
-- Name: account_storage account_storage_settings_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_storage_settings_permission BEFORE INSERT OR DELETE OR UPDATE ON music.account_storage FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('settings.edit');

--
-- Name: account_storage account_storage_touch; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER account_storage_touch BEFORE UPDATE ON music.account_storage FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: artist artist_delete_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER artist_delete_permission BEFORE DELETE ON music.artist FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.delete');

--
-- Name: artist artist_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER artist_edit_permission BEFORE INSERT OR UPDATE ON music.artist FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: artist_member artist_member_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER artist_member_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.artist_member FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: artist artist_slug; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER artist_slug BEFORE INSERT OR UPDATE ON music.artist FOR EACH ROW EXECUTE FUNCTION music.set_slug();

--
-- Name: ask_correction ask_correction_delete_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER ask_correction_delete_permission BEFORE DELETE ON music.ask_correction FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.delete');

--
-- Name: ask_correction ask_correction_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER ask_correction_edit_permission BEFORE INSERT OR UPDATE ON music.ask_correction FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: ask_correction ask_correction_touch; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER ask_correction_touch BEFORE UPDATE ON music.ask_correction FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: ask_saved ask_saved_delete_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER ask_saved_delete_permission BEFORE DELETE ON music.ask_saved FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.delete');

--
-- Name: ask_saved ask_saved_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER ask_saved_edit_permission BEFORE INSERT OR UPDATE ON music.ask_saved FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: asset_status asset_status_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER asset_status_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.asset_status FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: audio_file audio_file_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER audio_file_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.audio_file FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: audio_file audio_file_touch; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER audio_file_touch BEFORE UPDATE ON music.audio_file FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: audio_file_type audio_file_type_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER audio_file_type_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.audio_file_type FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: artist change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.artist FOR EACH ROW EXECUTE FUNCTION music.log_change('artist', 'id');

--
-- Name: artist_member change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.artist_member FOR EACH ROW EXECUTE FUNCTION music.log_change('artist', 'artist_id');

--
-- Name: audio_file change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.audio_file FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: contact change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.contact FOR EACH ROW EXECUTE FUNCTION music.log_change('contact', 'id');

--
-- Name: contact_document change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.contact_document FOR EACH ROW EXECUTE FUNCTION music.log_change('contact', 'contact_id');

--
-- Name: contact_email change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.contact_email FOR EACH ROW EXECUTE FUNCTION music.log_change('contact', 'contact_id', 'organization', 'organization_id');

--
-- Name: contact_organization change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.contact_organization FOR EACH ROW EXECUTE FUNCTION music.log_change('contact', 'contact_id');

--
-- Name: contact_phone change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.contact_phone FOR EACH ROW EXECUTE FUNCTION music.log_change('contact', 'contact_id', 'organization', 'organization_id');

--
-- Name: organization change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.organization FOR EACH ROW EXECUTE FUNCTION music.log_change('organization', 'id');

--
-- Name: organization_document change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.organization_document FOR EACH ROW EXECUTE FUNCTION music.log_change('organization', 'organization_id');

--
-- Name: recording change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'id');

--
-- Name: recording_artist change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_artist FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_credit change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_credit FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_credit_instrument change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_credit_instrument FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'credit_id');

--
-- Name: recording_credit_role change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_credit_role FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'credit_id');

--
-- Name: recording_document change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_document FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_genre change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_genre FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_isrc change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_isrc FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_mood change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_mood FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_owner change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_owner FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_representation change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_representation FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_song change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_song FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_theme change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_theme FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_website change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.recording_website FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: release change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.release FOR EACH ROW EXECUTE FUNCTION music.log_change('release', 'id');

--
-- Name: release_artist change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.release_artist FOR EACH ROW EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: release_distribution change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.release_distribution FOR EACH ROW EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: release_document change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.release_document FOR EACH ROW EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: release_track change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.release_track FOR EACH ROW EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: song change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.song FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'id');

--
-- Name: song_document change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.song_document FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_publisher change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.song_publisher FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_registration change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.song_registration FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_title change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.song_title FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_writer change_log_delete; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_delete BEFORE DELETE ON music.song_writer FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: artist change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.artist FOR EACH ROW EXECUTE FUNCTION music.log_change('artist', 'id');

--
-- Name: artist_member change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.artist_member FOR EACH ROW EXECUTE FUNCTION music.log_change('artist', 'artist_id');

--
-- Name: audio_file change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.audio_file FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: contact change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.contact FOR EACH ROW EXECUTE FUNCTION music.log_change('contact', 'id');

--
-- Name: contact_document change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.contact_document FOR EACH ROW EXECUTE FUNCTION music.log_change('contact', 'contact_id');

--
-- Name: contact_email change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.contact_email FOR EACH ROW EXECUTE FUNCTION music.log_change('contact', 'contact_id', 'organization', 'organization_id');

--
-- Name: contact_organization change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.contact_organization FOR EACH ROW EXECUTE FUNCTION music.log_change('contact', 'contact_id');

--
-- Name: contact_phone change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.contact_phone FOR EACH ROW EXECUTE FUNCTION music.log_change('contact', 'contact_id', 'organization', 'organization_id');

--
-- Name: organization change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.organization FOR EACH ROW EXECUTE FUNCTION music.log_change('organization', 'id');

--
-- Name: organization_document change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.organization_document FOR EACH ROW EXECUTE FUNCTION music.log_change('organization', 'organization_id');

--
-- Name: recording change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'id');

--
-- Name: recording_artist change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_artist FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_credit change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_credit FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_credit_instrument change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_credit_instrument FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'credit_id');

--
-- Name: recording_credit_role change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_credit_role FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'credit_id');

--
-- Name: recording_document change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_document FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_genre change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_genre FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_isrc change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_isrc FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_mood change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_mood FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_owner change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_owner FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_representation change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_representation FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_song change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_song FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_theme change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_theme FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_website change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.recording_website FOR EACH ROW EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: release change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.release FOR EACH ROW EXECUTE FUNCTION music.log_change('release', 'id');

--
-- Name: release_artist change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.release_artist FOR EACH ROW EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: release_distribution change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.release_distribution FOR EACH ROW EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: release_document change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.release_document FOR EACH ROW EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: release_track change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.release_track FOR EACH ROW EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: song change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.song FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'id');

--
-- Name: song_document change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.song_document FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_publisher change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.song_publisher FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_registration change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.song_registration FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_title change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.song_title FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_writer change_log_insert; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_insert AFTER INSERT ON music.song_writer FOR EACH ROW EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: artist change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.artist FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('artist', 'id');

--
-- Name: artist_member change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.artist_member FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('artist', 'artist_id');

--
-- Name: audio_file change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.audio_file FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: contact change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.contact FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('contact', 'id');

--
-- Name: contact_document change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.contact_document FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('contact', 'contact_id');

--
-- Name: contact_email change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.contact_email FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('contact', 'contact_id', 'organization', 'organization_id');

--
-- Name: contact_organization change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.contact_organization FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('contact', 'contact_id');

--
-- Name: contact_phone change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.contact_phone FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('contact', 'contact_id', 'organization', 'organization_id');

--
-- Name: organization change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.organization FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('organization', 'id');

--
-- Name: organization_document change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.organization_document FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('organization', 'organization_id');

--
-- Name: recording change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'id');

--
-- Name: recording_artist change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_artist FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_credit change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_credit FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_credit_instrument change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_credit_instrument FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'credit_id');

--
-- Name: recording_credit_role change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_credit_role FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'credit_id');

--
-- Name: recording_document change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_document FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_genre change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_genre FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_isrc change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_isrc FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_mood change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_mood FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_owner change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_owner FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_representation change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_representation FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_song change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_song FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_theme change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_theme FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: recording_website change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.recording_website FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('recording', 'recording_id');

--
-- Name: release change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.release FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('release', 'id');

--
-- Name: release_artist change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.release_artist FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: release_distribution change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.release_distribution FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: release_document change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.release_document FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: release_track change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.release_track FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('release', 'release_id');

--
-- Name: song change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.song FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('song', 'id');

--
-- Name: song_document change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.song_document FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_publisher change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.song_publisher FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_registration change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.song_registration FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_title change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.song_title FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: song_writer change_log_update; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER change_log_update AFTER UPDATE ON music.song_writer FOR EACH ROW WHEN ((old.* IS DISTINCT FROM new.*)) EXECUTE FUNCTION music.log_change('song', 'song_id');

--
-- Name: contact contact_delete_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER contact_delete_permission BEFORE DELETE ON music.contact FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.delete');

--
-- Name: contact_document contact_document_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER contact_document_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.contact_document FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: contact contact_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER contact_edit_permission BEFORE INSERT OR UPDATE ON music.contact FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: contact_email contact_email_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER contact_email_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.contact_email FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: contact_email contact_email_touch; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER contact_email_touch BEFORE UPDATE ON music.contact_email FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: contact_organization contact_organization_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER contact_organization_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.contact_organization FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: contact_phone contact_phone_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER contact_phone_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.contact_phone FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: contact_phone contact_phone_touch; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER contact_phone_touch BEFORE UPDATE ON music.contact_phone FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: contact contact_slug; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER contact_slug BEFORE INSERT OR UPDATE ON music.contact FOR EACH ROW EXECUTE FUNCTION music.set_slug();

--
-- Name: contact contact_touch; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER contact_touch BEFORE UPDATE ON music.contact FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: country country_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER country_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.country FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: document document_delete_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER document_delete_permission BEFORE DELETE ON music.document FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.delete');

--
-- Name: document document_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER document_edit_permission BEFORE INSERT OR UPDATE ON music.document FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: document document_slug; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER document_slug BEFORE INSERT OR UPDATE ON music.document FOR EACH ROW EXECUTE FUNCTION music.set_slug();

--
-- Name: document document_storage_kind; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER document_storage_kind BEFORE INSERT OR UPDATE ON music.document FOR EACH ROW EXECUTE FUNCTION music.document_storage_kind();

--
-- Name: document_type document_type_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER document_type_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.document_type FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: genre genre_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER genre_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.genre FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: instrument instrument_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER instrument_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.instrument FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: key_signature key_signature_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER key_signature_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.key_signature FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: language language_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER language_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.language FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: mood mood_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER mood_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.mood FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: organization organization_delete_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER organization_delete_permission BEFORE DELETE ON music.organization FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.delete');

--
-- Name: organization_document organization_document_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER organization_document_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.organization_document FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: organization organization_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER organization_edit_permission BEFORE INSERT OR UPDATE ON music.organization FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: organization organization_slug; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER organization_slug BEFORE INSERT OR UPDATE ON music.organization FOR EACH ROW EXECUTE FUNCTION music.set_slug();

--
-- Name: organization organization_touch; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER organization_touch BEFORE UPDATE ON music.organization FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: pitch_setting pitch_setting_settings_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER pitch_setting_settings_permission BEFORE INSERT OR DELETE OR UPDATE ON music.pitch_setting FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('settings.edit');

--
-- Name: recording_artist recording_artist_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_artist_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_artist FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording_credit recording_credit_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_credit_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_credit FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording_credit_instrument recording_credit_instrument_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_credit_instrument_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_credit_instrument FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording_credit_role recording_credit_role_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_credit_role_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_credit_role FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording recording_delete_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_delete_permission BEFORE DELETE ON music.recording FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.delete');

--
-- Name: recording_document recording_document_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_document_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_document FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording recording_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_edit_permission BEFORE INSERT OR UPDATE ON music.recording FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording_genre recording_genre_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_genre_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_genre FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording recording_in_statements; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_in_statements BEFORE DELETE ON music.recording FOR EACH ROW EXECUTE FUNCTION music.in_statements();

--
-- Name: recording recording_in_transactions; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_in_transactions BEFORE DELETE ON music.recording FOR EACH ROW EXECUTE FUNCTION music.in_transactions();

--
-- Name: recording_isrc recording_isrc_account; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_isrc_account BEFORE INSERT OR UPDATE OF recording_id ON music.recording_isrc FOR EACH ROW EXECUTE FUNCTION music.recording_isrc_account();

--
-- Name: recording_isrc recording_isrc_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_isrc_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_isrc FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording recording_isrc_once; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_isrc_once BEFORE INSERT OR UPDATE OF isrc ON music.recording FOR EACH ROW EXECUTE FUNCTION music.isrc_once();

--
-- Name: recording_isrc recording_isrc_once; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_isrc_once BEFORE INSERT OR UPDATE ON music.recording_isrc FOR EACH ROW EXECUTE FUNCTION music.isrc_once();

--
-- Name: recording_mood recording_mood_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_mood_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_mood FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording_owner recording_owner_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_owner_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_owner FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording_representation recording_representation_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_representation_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_representation FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording_representation recording_representation_exclusive; Type: TRIGGER; Schema: music; Owner: -
--

CREATE CONSTRAINT TRIGGER recording_representation_exclusive AFTER INSERT OR UPDATE ON music.recording_representation DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION music.check_representation_exclusive();

--
-- Name: recording recording_slug; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_slug BEFORE INSERT OR UPDATE ON music.recording FOR EACH ROW EXECUTE FUNCTION music.set_slug();

--
-- Name: recording_song recording_song_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_song_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_song FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording_theme recording_theme_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_theme_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_theme FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: recording recording_touch; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_touch BEFORE UPDATE ON music.recording FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: recording_website recording_website_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER recording_website_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.recording_website FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: release_artist release_artist_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER release_artist_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.release_artist FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: release release_delete_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER release_delete_permission BEFORE DELETE ON music.release FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.delete');

--
-- Name: release_distribution release_distribution_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER release_distribution_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.release_distribution FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: release_document release_document_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER release_document_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.release_document FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: release release_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER release_edit_permission BEFORE INSERT OR UPDATE ON music.release FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: release release_in_statements; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER release_in_statements BEFORE DELETE ON music.release FOR EACH ROW EXECUTE FUNCTION music.in_statements();

--
-- Name: release release_in_transactions; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER release_in_transactions BEFORE DELETE ON music.release FOR EACH ROW EXECUTE FUNCTION music.in_transactions();

--
-- Name: release release_slug; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER release_slug BEFORE INSERT OR UPDATE ON music.release FOR EACH ROW EXECUTE FUNCTION music.set_slug();

--
-- Name: release_track release_track_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER release_track_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.release_track FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: role_group role_group_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER role_group_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.role_group FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: role role_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER role_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.role FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: site_setting site_setting_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER site_setting_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.site_setting FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin('the site settings');

--
-- Name: slug_alias slug_alias_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER slug_alias_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.slug_alias FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: song song_delete_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_delete_permission BEFORE DELETE ON music.song FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.delete');

--
-- Name: song_document song_document_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_document_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.song_document FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: song song_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_edit_permission BEFORE INSERT OR UPDATE ON music.song FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: song song_in_transactions; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_in_transactions BEFORE DELETE ON music.song FOR EACH ROW EXECUTE FUNCTION music.in_transactions();

--
-- Name: song song_in_use; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_in_use BEFORE DELETE ON music.song FOR EACH ROW EXECUTE FUNCTION music.song_in_use();

--
-- Name: song_publisher song_publisher_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_publisher_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.song_publisher FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: song_registration song_registration_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_registration_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.song_registration FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: song song_slug; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_slug BEFORE INSERT OR UPDATE ON music.song FOR EACH ROW EXECUTE FUNCTION music.set_slug();

--
-- Name: song_title song_title_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_title_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.song_title FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: song song_touch; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_touch BEFORE UPDATE ON music.song FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: song_writer song_writer_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_writer_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.song_writer FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: song_writer song_writer_pro; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER song_writer_pro BEFORE INSERT ON music.song_writer FOR EACH ROW EXECUTE FUNCTION music.song_writer_default_pro();

--
-- Name: statement statement_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER statement_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.statement FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('money.edit');

--
-- Name: statement_line statement_line_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER statement_line_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.statement_line FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('money.edit');

--
-- Name: statement_line statement_line_side; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER statement_line_side BEFORE INSERT OR UPDATE OF song_id, recording_id, release_id ON music.statement_line FOR EACH ROW EXECUTE FUNCTION music.statement_line_side();

--
-- Name: statement statement_payout; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER statement_payout BEFORE INSERT OR UPDATE ON music.statement FOR EACH ROW EXECUTE FUNCTION music.statement_payout();

--
-- Name: theme theme_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER theme_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.theme FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: transaction transaction_amount; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER transaction_amount BEFORE INSERT OR UPDATE ON music.transaction FOR EACH ROW EXECUTE FUNCTION music.transaction_amount();

--
-- Name: transaction_category transaction_category_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER transaction_category_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.transaction_category FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('money.edit');

--
-- Name: transaction_document transaction_document_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER transaction_document_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.transaction_document FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('money.edit');

--
-- Name: transaction transaction_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER transaction_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.transaction FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('money.edit');

--
-- Name: transaction_split transaction_split_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER transaction_split_edit_permission BEFORE INSERT OR DELETE OR UPDATE ON music.transaction_split FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('money.edit');

--
-- Name: transaction transaction_updated_at; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER transaction_updated_at BEFORE UPDATE ON music.transaction FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: user_account user_account_keep_an_owner; Type: TRIGGER; Schema: music; Owner: -
--

CREATE CONSTRAINT TRIGGER user_account_keep_an_owner AFTER DELETE OR UPDATE OF role_id ON music.user_account NOT DEFERRABLE INITIALLY IMMEDIATE FOR EACH ROW EXECUTE FUNCTION music.keep_an_owner();

--
-- Name: user_account user_account_users_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER user_account_users_permission BEFORE DELETE OR UPDATE ON music.user_account FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('users.manage');

--
-- Name: user_invite user_invite_users_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER user_invite_users_permission BEFORE INSERT OR DELETE OR UPDATE ON music.user_invite FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('users.manage');

--
-- Name: vocabulary vocabulary_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER vocabulary_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.vocabulary FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: vocal_type vocal_type_site_admin; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER vocal_type_site_admin BEFORE INSERT OR DELETE OR UPDATE ON music.vocal_type FOR EACH STATEMENT EXECUTE FUNCTION music.require_site_admin();

--
-- Name: website website_delete_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER website_delete_permission BEFORE DELETE ON music.website FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.delete');

--
-- Name: website website_edit_permission; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER website_edit_permission BEFORE INSERT OR UPDATE ON music.website FOR EACH STATEMENT EXECUTE FUNCTION music.require_permission('catalog.edit');

--
-- Name: website website_touch; Type: TRIGGER; Schema: music; Owner: -
--

CREATE TRIGGER website_touch BEFORE UPDATE ON music.website FOR EACH ROW EXECUTE FUNCTION music.set_updated_at();

--
-- Name: account_mail account_mail_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.account_mail
    ADD CONSTRAINT account_mail_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: account_role_permission account_role_permission_permission_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.account_role_permission
    ADD CONSTRAINT account_role_permission_permission_id_fkey FOREIGN KEY (permission_id) REFERENCES music.permission(id) ON DELETE CASCADE;

--
-- Name: account_role_permission account_role_permission_role_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.account_role_permission
    ADD CONSTRAINT account_role_permission_role_id_fkey FOREIGN KEY (role_id) REFERENCES music.account_role(id) ON DELETE CASCADE;

--
-- Name: account_storage account_storage_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.account_storage
    ADD CONSTRAINT account_storage_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: user_account app_user_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.user_account
    ADD CONSTRAINT app_user_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: artist artist_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.artist
    ADD CONSTRAINT artist_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: artist_member artist_member_artist_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.artist_member
    ADD CONSTRAINT artist_member_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES music.artist(id) ON DELETE CASCADE;

--
-- Name: artist_member artist_member_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.artist_member
    ADD CONSTRAINT artist_member_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES music.contact(id) ON DELETE CASCADE;

--
-- Name: ask_correction ask_correction_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.ask_correction
    ADD CONSTRAINT ask_correction_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: ask_correction ask_correction_added_by_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.ask_correction
    ADD CONSTRAINT ask_correction_added_by_fkey FOREIGN KEY (added_by) REFERENCES music.user_account(id) ON DELETE SET NULL;

--
-- Name: ask_saved ask_saved_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.ask_saved
    ADD CONSTRAINT ask_saved_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: ask_saved ask_saved_saved_by_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.ask_saved
    ADD CONSTRAINT ask_saved_saved_by_fkey FOREIGN KEY (saved_by) REFERENCES music.user_account(id) ON DELETE SET NULL;

--
-- Name: audio_file audio_file_file_type_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.audio_file
    ADD CONSTRAINT audio_file_file_type_id_fkey FOREIGN KEY (file_type_id) REFERENCES music.audio_file_type(id);

--
-- Name: audio_file audio_file_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.audio_file
    ADD CONSTRAINT audio_file_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: change_log change_log_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.change_log
    ADD CONSTRAINT change_log_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: contact contact_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact
    ADD CONSTRAINT contact_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: contact_document contact_document_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact_document
    ADD CONSTRAINT contact_document_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES music.contact(id) ON DELETE CASCADE;

--
-- Name: contact_document contact_document_document_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact_document
    ADD CONSTRAINT contact_document_document_id_fkey FOREIGN KEY (document_id) REFERENCES music.document(id) ON DELETE CASCADE;

--
-- Name: contact_email contact_email_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact_email
    ADD CONSTRAINT contact_email_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: contact_organization contact_organization_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact_organization
    ADD CONSTRAINT contact_organization_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES music.contact(id) ON DELETE CASCADE;

--
-- Name: contact_organization contact_organization_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact_organization
    ADD CONSTRAINT contact_organization_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES music.organization(id) ON DELETE CASCADE;

--
-- Name: contact_phone contact_phone_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact_phone
    ADD CONSTRAINT contact_phone_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: contact contact_pro_code_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.contact
    ADD CONSTRAINT contact_pro_code_fkey FOREIGN KEY (pro_code) REFERENCES music.pro(code) ON UPDATE CASCADE;

--
-- Name: document document_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.document
    ADD CONSTRAINT document_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: document document_claimant_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.document
    ADD CONSTRAINT document_claimant_contact_id_fkey FOREIGN KEY (claimant_contact_id) REFERENCES music.contact(id) ON DELETE SET NULL;

--
-- Name: document document_claimant_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.document
    ADD CONSTRAINT document_claimant_organization_id_fkey FOREIGN KEY (claimant_organization_id) REFERENCES music.organization(id) ON DELETE SET NULL;

--
-- Name: document document_document_type_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.document
    ADD CONSTRAINT document_document_type_id_fkey FOREIGN KEY (document_type_id) REFERENCES music.document_type(id);

--
-- Name: genre genre_parent_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.genre
    ADD CONSTRAINT genre_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES music.genre(id) ON DELETE SET NULL;

--
-- Name: genre genre_schema_class_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.genre
    ADD CONSTRAINT genre_schema_class_id_fkey FOREIGN KEY (schema_class_id) REFERENCES music.schema_type(id);

--
-- Name: mail_sent mail_sent_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.mail_sent
    ADD CONSTRAINT mail_sent_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: organization organization_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.organization
    ADD CONSTRAINT organization_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: organization organization_country_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.organization
    ADD CONSTRAINT organization_country_fkey FOREIGN KEY (country) REFERENCES music.country(code) ON UPDATE CASCADE;

--
-- Name: organization_document organization_document_document_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.organization_document
    ADD CONSTRAINT organization_document_document_id_fkey FOREIGN KEY (document_id) REFERENCES music.document(id) ON DELETE CASCADE;

--
-- Name: organization_document organization_document_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.organization_document
    ADD CONSTRAINT organization_document_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES music.organization(id) ON DELETE CASCADE;

--
-- Name: organization organization_pro_code_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.organization
    ADD CONSTRAINT organization_pro_code_fkey FOREIGN KEY (pro_code) REFERENCES music.pro(code) ON UPDATE CASCADE;

--
-- Name: pitch_setting pitch_setting_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.pitch_setting
    ADD CONSTRAINT pitch_setting_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: pitch_setting pitch_setting_default_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.pitch_setting
    ADD CONSTRAINT pitch_setting_default_contact_id_fkey FOREIGN KEY (default_contact_id) REFERENCES music.contact(id) ON DELETE SET NULL;

--
-- Name: pro pro_home_country_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.pro
    ADD CONSTRAINT pro_home_country_fkey FOREIGN KEY (home_country) REFERENCES music.country(code) ON UPDATE CASCADE;

--
-- Name: pro_territory pro_territory_country_code_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.pro_territory
    ADD CONSTRAINT pro_territory_country_code_fkey FOREIGN KEY (country_code) REFERENCES music.country(code) ON UPDATE CASCADE;

--
-- Name: pro_territory pro_territory_pro_code_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.pro_territory
    ADD CONSTRAINT pro_territory_pro_code_fkey FOREIGN KEY (pro_code) REFERENCES music.pro(code) ON UPDATE CASCADE ON DELETE CASCADE;

--
-- Name: recording recording_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: recording_artist recording_artist_artist_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_artist
    ADD CONSTRAINT recording_artist_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES music.artist(id) DEFERRABLE;

--
-- Name: recording_artist recording_artist_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_artist
    ADD CONSTRAINT recording_artist_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: recording recording_claimant_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_claimant_contact_id_fkey FOREIGN KEY (claimant_contact_id) REFERENCES music.contact(id) ON DELETE SET NULL;

--
-- Name: recording recording_claimant_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_claimant_organization_id_fkey FOREIGN KEY (claimant_organization_id) REFERENCES music.organization(id) ON DELETE SET NULL;

--
-- Name: recording recording_commissioned_country_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_commissioned_country_fkey FOREIGN KEY (commissioned_country) REFERENCES music.country(code) ON UPDATE CASCADE;

--
-- Name: recording_credit recording_credit_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit
    ADD CONSTRAINT recording_credit_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES music.contact(id) DEFERRABLE;

--
-- Name: recording_credit_instrument recording_credit_instrument_credit_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit_instrument
    ADD CONSTRAINT recording_credit_instrument_credit_id_fkey FOREIGN KEY (credit_id) REFERENCES music.recording_credit(id) ON DELETE CASCADE;

--
-- Name: recording_credit_instrument recording_credit_instrument_instrument_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit_instrument
    ADD CONSTRAINT recording_credit_instrument_instrument_id_fkey FOREIGN KEY (instrument_id) REFERENCES music.instrument(id);

--
-- Name: recording_credit recording_credit_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit
    ADD CONSTRAINT recording_credit_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: recording_credit recording_credit_performed_country_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit
    ADD CONSTRAINT recording_credit_performed_country_fkey FOREIGN KEY (performed_country) REFERENCES music.country(code) ON UPDATE CASCADE;

--
-- Name: recording_credit recording_credit_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit
    ADD CONSTRAINT recording_credit_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: recording_credit_role recording_credit_role_credit_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit_role
    ADD CONSTRAINT recording_credit_role_credit_id_fkey FOREIGN KEY (credit_id) REFERENCES music.recording_credit(id) ON DELETE CASCADE;

--
-- Name: recording_credit_role recording_credit_role_role_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_credit_role
    ADD CONSTRAINT recording_credit_role_role_id_fkey FOREIGN KEY (role_id) REFERENCES music.role(id);

--
-- Name: recording_document recording_document_document_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_document
    ADD CONSTRAINT recording_document_document_id_fkey FOREIGN KEY (document_id) REFERENCES music.document(id) ON DELETE CASCADE;

--
-- Name: recording_document recording_document_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_document
    ADD CONSTRAINT recording_document_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: recording_genre recording_genre_genre_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_genre
    ADD CONSTRAINT recording_genre_genre_id_fkey FOREIGN KEY (genre_id) REFERENCES music.genre(id) ON DELETE CASCADE;

--
-- Name: recording_genre recording_genre_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_genre
    ADD CONSTRAINT recording_genre_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: recording_isrc recording_isrc_account_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_isrc
    ADD CONSTRAINT recording_isrc_account_fkey FOREIGN KEY (account_id, recording_id) REFERENCES music.recording(account_id, id) ON DELETE CASCADE;

--
-- Name: recording_isrc recording_isrc_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_isrc
    ADD CONSTRAINT recording_isrc_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: recording recording_key_signature_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_key_signature_fkey FOREIGN KEY (key_signature) REFERENCES music.key_signature(name) ON UPDATE CASCADE;

--
-- Name: recording recording_language_code_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_language_code_fkey FOREIGN KEY (language_code) REFERENCES music.language(code) ON UPDATE CASCADE;

--
-- Name: recording_mood recording_mood_mood_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_mood
    ADD CONSTRAINT recording_mood_mood_id_fkey FOREIGN KEY (mood_id) REFERENCES music.mood(id) ON DELETE CASCADE;

--
-- Name: recording_mood recording_mood_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_mood
    ADD CONSTRAINT recording_mood_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: recording_owner recording_owner_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_owner
    ADD CONSTRAINT recording_owner_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES music.contact(id) DEFERRABLE;

--
-- Name: recording_owner recording_owner_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_owner
    ADD CONSTRAINT recording_owner_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: recording_owner recording_owner_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_owner
    ADD CONSTRAINT recording_owner_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: recording recording_pitch_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_pitch_contact_id_fkey FOREIGN KEY (pitch_contact_id) REFERENCES music.contact(id) ON DELETE SET NULL;

--
-- Name: recording recording_recorded_country_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_recorded_country_fkey FOREIGN KEY (recorded_country) REFERENCES music.country(code) ON UPDATE CASCADE;

--
-- Name: recording_representation recording_representation_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_representation
    ADD CONSTRAINT recording_representation_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES music.contact(id) DEFERRABLE;

--
-- Name: recording_representation recording_representation_document_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_representation
    ADD CONSTRAINT recording_representation_document_id_fkey FOREIGN KEY (document_id) REFERENCES music.document(id) ON DELETE SET NULL;

--
-- Name: recording_representation recording_representation_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_representation
    ADD CONSTRAINT recording_representation_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: recording_representation recording_representation_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_representation
    ADD CONSTRAINT recording_representation_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: recording_song recording_song_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_song
    ADD CONSTRAINT recording_song_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: recording_song recording_song_song_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_song
    ADD CONSTRAINT recording_song_song_id_fkey FOREIGN KEY (song_id) REFERENCES music.song(id) DEFERRABLE;

--
-- Name: recording recording_status_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_status_id_fkey FOREIGN KEY (status_id) REFERENCES music.asset_status(id) ON DELETE SET NULL;

--
-- Name: recording_theme recording_theme_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_theme
    ADD CONSTRAINT recording_theme_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: recording_theme recording_theme_theme_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_theme
    ADD CONSTRAINT recording_theme_theme_id_fkey FOREIGN KEY (theme_id) REFERENCES music.theme(id) ON DELETE CASCADE;

--
-- Name: recording recording_vocal_type_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording
    ADD CONSTRAINT recording_vocal_type_id_fkey FOREIGN KEY (vocal_type_id) REFERENCES music.vocal_type(id);

--
-- Name: recording_website recording_website_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_website
    ADD CONSTRAINT recording_website_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) ON DELETE CASCADE;

--
-- Name: recording_website recording_website_website_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.recording_website
    ADD CONSTRAINT recording_website_website_id_fkey FOREIGN KEY (website_id) REFERENCES music.website(id) ON DELETE CASCADE;

--
-- Name: release release_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release
    ADD CONSTRAINT release_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: release_artist release_artist_artist_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_artist
    ADD CONSTRAINT release_artist_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES music.artist(id) DEFERRABLE;

--
-- Name: release_artist release_artist_release_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_artist
    ADD CONSTRAINT release_artist_release_id_fkey FOREIGN KEY (release_id) REFERENCES music.release(id) ON DELETE CASCADE;

--
-- Name: release release_c_line_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release
    ADD CONSTRAINT release_c_line_contact_id_fkey FOREIGN KEY (c_line_contact_id) REFERENCES music.contact(id) ON DELETE SET NULL;

--
-- Name: release release_c_line_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release
    ADD CONSTRAINT release_c_line_organization_id_fkey FOREIGN KEY (c_line_organization_id) REFERENCES music.organization(id) ON DELETE SET NULL;

--
-- Name: release release_claimant_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release
    ADD CONSTRAINT release_claimant_contact_id_fkey FOREIGN KEY (claimant_contact_id) REFERENCES music.contact(id) ON DELETE SET NULL;

--
-- Name: release release_claimant_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release
    ADD CONSTRAINT release_claimant_organization_id_fkey FOREIGN KEY (claimant_organization_id) REFERENCES music.organization(id) ON DELETE SET NULL;

--
-- Name: release_distribution release_distribution_distributor_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_distribution
    ADD CONSTRAINT release_distribution_distributor_id_fkey FOREIGN KEY (distributor_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: release_distribution release_distribution_release_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_distribution
    ADD CONSTRAINT release_distribution_release_id_fkey FOREIGN KEY (release_id) REFERENCES music.release(id) ON DELETE CASCADE;

--
-- Name: release_document release_document_document_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_document
    ADD CONSTRAINT release_document_document_id_fkey FOREIGN KEY (document_id) REFERENCES music.document(id) ON DELETE CASCADE;

--
-- Name: release_document release_document_release_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_document
    ADD CONSTRAINT release_document_release_id_fkey FOREIGN KEY (release_id) REFERENCES music.release(id) ON DELETE CASCADE;

--
-- Name: release release_label_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release
    ADD CONSTRAINT release_label_id_fkey FOREIGN KEY (label_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: release release_primary_genre_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release
    ADD CONSTRAINT release_primary_genre_id_fkey FOREIGN KEY (primary_genre_id) REFERENCES music.genre(id);

--
-- Name: release_track release_track_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_track
    ADD CONSTRAINT release_track_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) DEFERRABLE;

--
-- Name: release_track release_track_release_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.release_track
    ADD CONSTRAINT release_track_release_id_fkey FOREIGN KEY (release_id) REFERENCES music.release(id) ON DELETE CASCADE;

--
-- Name: role role_role_group_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.role
    ADD CONSTRAINT role_role_group_id_fkey FOREIGN KEY (role_group_id) REFERENCES music.role_group(id);

--
-- Name: schema_type schema_type_vocabulary_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.schema_type
    ADD CONSTRAINT schema_type_vocabulary_fkey FOREIGN KEY (vocabulary) REFERENCES music.vocabulary(prefix) ON UPDATE CASCADE;

--
-- Name: slug_alias slug_alias_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.slug_alias
    ADD CONSTRAINT slug_alias_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: song song_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song
    ADD CONSTRAINT song_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: song song_claimant_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song
    ADD CONSTRAINT song_claimant_contact_id_fkey FOREIGN KEY (claimant_contact_id) REFERENCES music.contact(id) ON DELETE SET NULL;

--
-- Name: song song_claimant_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song
    ADD CONSTRAINT song_claimant_organization_id_fkey FOREIGN KEY (claimant_organization_id) REFERENCES music.organization(id) ON DELETE SET NULL;

--
-- Name: song song_derived_from_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song
    ADD CONSTRAINT song_derived_from_id_fkey FOREIGN KEY (derived_from_id) REFERENCES music.song(id) ON DELETE SET NULL;

--
-- Name: song_document song_document_document_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_document
    ADD CONSTRAINT song_document_document_id_fkey FOREIGN KEY (document_id) REFERENCES music.document(id) ON DELETE CASCADE;

--
-- Name: song_document song_document_song_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_document
    ADD CONSTRAINT song_document_song_id_fkey FOREIGN KEY (song_id) REFERENCES music.song(id) ON DELETE CASCADE;

--
-- Name: song song_language_code_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song
    ADD CONSTRAINT song_language_code_fkey FOREIGN KEY (language_code) REFERENCES music.language(code) ON UPDATE CASCADE;

--
-- Name: song_publisher song_publisher_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_publisher
    ADD CONSTRAINT song_publisher_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES music.contact(id) DEFERRABLE;

--
-- Name: song_publisher song_publisher_for_writer_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_publisher
    ADD CONSTRAINT song_publisher_for_writer_id_fkey FOREIGN KEY (for_writer_id) REFERENCES music.song_writer(id) ON DELETE CASCADE;

--
-- Name: song_publisher song_publisher_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_publisher
    ADD CONSTRAINT song_publisher_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: song_publisher song_publisher_role_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_publisher
    ADD CONSTRAINT song_publisher_role_id_fkey FOREIGN KEY (role_id) REFERENCES music.role(id);

--
-- Name: song_publisher song_publisher_song_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_publisher
    ADD CONSTRAINT song_publisher_song_id_fkey FOREIGN KEY (song_id) REFERENCES music.song(id) ON DELETE CASCADE;

--
-- Name: song_registration song_registration_pro_code_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_registration
    ADD CONSTRAINT song_registration_pro_code_fkey FOREIGN KEY (pro_code) REFERENCES music.pro(code) ON UPDATE CASCADE;

--
-- Name: song_registration song_registration_song_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_registration
    ADD CONSTRAINT song_registration_song_id_fkey FOREIGN KEY (song_id) REFERENCES music.song(id) ON DELETE CASCADE;

--
-- Name: song_title song_title_language_code_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_title
    ADD CONSTRAINT song_title_language_code_fkey FOREIGN KEY (language_code) REFERENCES music.language(code) ON UPDATE CASCADE;

--
-- Name: song_title song_title_song_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_title
    ADD CONSTRAINT song_title_song_id_fkey FOREIGN KEY (song_id) REFERENCES music.song(id) ON DELETE CASCADE;

--
-- Name: song_writer song_writer_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_writer
    ADD CONSTRAINT song_writer_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES music.contact(id) DEFERRABLE;

--
-- Name: song_writer song_writer_pro_code_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_writer
    ADD CONSTRAINT song_writer_pro_code_fkey FOREIGN KEY (pro_code) REFERENCES music.pro(code) ON UPDATE CASCADE;

--
-- Name: song_writer song_writer_role_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_writer
    ADD CONSTRAINT song_writer_role_id_fkey FOREIGN KEY (role_id) REFERENCES music.role(id);

--
-- Name: song_writer song_writer_song_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.song_writer
    ADD CONSTRAINT song_writer_song_id_fkey FOREIGN KEY (song_id) REFERENCES music.song(id) ON DELETE CASCADE;

--
-- Name: statement statement_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement
    ADD CONSTRAINT statement_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: statement statement_imported_by_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement
    ADD CONSTRAINT statement_imported_by_fkey FOREIGN KEY (imported_by) REFERENCES music.user_account(id) ON DELETE SET NULL;

--
-- Name: statement_line statement_line_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement_line
    ADD CONSTRAINT statement_line_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) DEFERRABLE;

--
-- Name: statement_line statement_line_release_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement_line
    ADD CONSTRAINT statement_line_release_id_fkey FOREIGN KEY (release_id) REFERENCES music.release(id) DEFERRABLE;

--
-- Name: statement_line statement_line_song_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement_line
    ADD CONSTRAINT statement_line_song_id_fkey FOREIGN KEY (song_id) REFERENCES music.song(id) DEFERRABLE;

--
-- Name: statement_line statement_line_statement_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement_line
    ADD CONSTRAINT statement_line_statement_id_fkey FOREIGN KEY (statement_id) REFERENCES music.statement(id) ON DELETE CASCADE;

--
-- Name: statement statement_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement
    ADD CONSTRAINT statement_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: statement statement_recipient_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement
    ADD CONSTRAINT statement_recipient_contact_id_fkey FOREIGN KEY (recipient_contact_id) REFERENCES music.contact(id) DEFERRABLE;

--
-- Name: statement statement_recipient_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.statement
    ADD CONSTRAINT statement_recipient_organization_id_fkey FOREIGN KEY (recipient_organization_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: transaction transaction_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction
    ADD CONSTRAINT transaction_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: transaction_category transaction_category_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction_category
    ADD CONSTRAINT transaction_category_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: transaction transaction_category_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction
    ADD CONSTRAINT transaction_category_id_fkey FOREIGN KEY (category_id) REFERENCES music.transaction_category(id) DEFERRABLE;

--
-- Name: transaction transaction_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction
    ADD CONSTRAINT transaction_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES music.contact(id) DEFERRABLE;

--
-- Name: transaction_document transaction_document_document_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction_document
    ADD CONSTRAINT transaction_document_document_id_fkey FOREIGN KEY (document_id) REFERENCES music.document(id) ON DELETE CASCADE;

--
-- Name: transaction_document transaction_document_transaction_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction_document
    ADD CONSTRAINT transaction_document_transaction_id_fkey FOREIGN KEY (transaction_id) REFERENCES music.transaction(id) ON DELETE CASCADE;

--
-- Name: transaction transaction_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction
    ADD CONSTRAINT transaction_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: transaction transaction_recoup_contact_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction
    ADD CONSTRAINT transaction_recoup_contact_id_fkey FOREIGN KEY (recoup_contact_id) REFERENCES music.contact(id) DEFERRABLE;

--
-- Name: transaction transaction_recoup_organization_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction
    ADD CONSTRAINT transaction_recoup_organization_id_fkey FOREIGN KEY (recoup_organization_id) REFERENCES music.organization(id) DEFERRABLE;

--
-- Name: transaction_split transaction_split_recording_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction_split
    ADD CONSTRAINT transaction_split_recording_id_fkey FOREIGN KEY (recording_id) REFERENCES music.recording(id) DEFERRABLE;

--
-- Name: transaction_split transaction_split_release_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction_split
    ADD CONSTRAINT transaction_split_release_id_fkey FOREIGN KEY (release_id) REFERENCES music.release(id) DEFERRABLE;

--
-- Name: transaction_split transaction_split_song_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction_split
    ADD CONSTRAINT transaction_split_song_id_fkey FOREIGN KEY (song_id) REFERENCES music.song(id) DEFERRABLE;

--
-- Name: transaction_split transaction_split_transaction_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.transaction_split
    ADD CONSTRAINT transaction_split_transaction_id_fkey FOREIGN KEY (transaction_id) REFERENCES music.transaction(id) ON DELETE CASCADE;

--
-- Name: user_account user_account_role_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.user_account
    ADD CONSTRAINT user_account_role_id_fkey FOREIGN KEY (role_id) REFERENCES music.account_role(id);

--
-- Name: user_invite user_invite_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.user_invite
    ADD CONSTRAINT user_invite_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: user_invite user_invite_invited_by_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.user_invite
    ADD CONSTRAINT user_invite_invited_by_fkey FOREIGN KEY (invited_by) REFERENCES music.user_account(id) ON DELETE SET NULL;

--
-- Name: user_invite user_invite_role_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.user_invite
    ADD CONSTRAINT user_invite_role_id_fkey FOREIGN KEY (role_id) REFERENCES music.account_role(id);

--
-- Name: user_preference user_preference_country_code_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.user_preference
    ADD CONSTRAINT user_preference_country_code_fkey FOREIGN KEY (country_code) REFERENCES music.country(code) ON UPDATE CASCADE;

--
-- Name: user_preference user_preference_user_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.user_preference
    ADD CONSTRAINT user_preference_user_id_fkey FOREIGN KEY (user_id) REFERENCES music.user_account(id) ON DELETE CASCADE;

--
-- Name: website website_account_id_fkey; Type: FK CONSTRAINT; Schema: music; Owner: -
--

ALTER TABLE ONLY music.website
    ADD CONSTRAINT website_account_id_fkey FOREIGN KEY (account_id) REFERENCES music.account(id) ON DELETE CASCADE;

--
-- Name: account; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.account ENABLE ROW LEVEL SECURITY;

--
-- Name: account_mail; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.account_mail ENABLE ROW LEVEL SECURITY;

--
-- Name: account_mail account_mail_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY account_mail_account ON music.account_mail USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: account_mail account_mail_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: account_mail account_mail_upload; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY account_mail_upload ON music.account_mail FOR SELECT TO mamupload USING (true);

--
-- Name: account account_own; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY account_own ON music.account USING ((id = ( SELECT music.current_account() AS current_account)));

--
-- Name: POLICY account_own ON account; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY account_own ON music.account IS 'A signed-in user sees only their own account.';

--
-- Name: account account_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: POLICY account_read_all ON account; Type: COMMENT; Schema: music; Owner: -
--

--
-- Name: account_storage; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.account_storage ENABLE ROW LEVEL SECURITY;

--
-- Name: account_storage account_storage_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY account_storage_account ON music.account_storage USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: POLICY account_storage_account ON account_storage; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY account_storage_account ON music.account_storage IS 'Limits every role without its own policy to rows of the account in the request token.';

--
-- Name: account_storage account_storage_upload; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY account_storage_upload ON music.account_storage FOR SELECT TO mamupload USING (true);

--
-- Name: POLICY account_storage_upload ON account_storage; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY account_storage_upload ON music.account_storage IS 'mam-upload has no request token in the database; it filters by account itself, and sweep reads every account.';

--
-- Name: artist; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.artist ENABLE ROW LEVEL SECURITY;

--
-- Name: artist artist_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY artist_account ON music.artist USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: POLICY artist_account ON artist; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY artist_account ON music.artist IS 'Limits every role without its own policy to rows of the account in the request token.';

--
-- Name: artist_member; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.artist_member ENABLE ROW LEVEL SECURITY;

--
-- Name: artist_member artist_member_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY artist_member_account ON music.artist_member USING (music.own_artist(artist_id)) WITH CHECK ((music.own_artist(artist_id) AND ((contact_id IS NULL) OR music.own_contact(contact_id))));

--
-- Name: POLICY artist_member_account ON artist_member; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY artist_member_account ON music.artist_member IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: artist artist_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: POLICY artist_read_all ON artist; Type: COMMENT; Schema: music; Owner: -
--

--
-- Name: ask_correction; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.ask_correction ENABLE ROW LEVEL SECURITY;

--
-- Name: ask_correction ask_correction_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY ask_correction_account ON music.ask_correction USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: POLICY ask_correction_account ON ask_correction; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY ask_correction_account ON music.ask_correction IS 'Rows of the account in the request token.';

--
-- Name: ask_saved; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.ask_saved ENABLE ROW LEVEL SECURITY;

--
-- Name: ask_saved ask_saved_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY ask_saved_account ON music.ask_saved USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: POLICY ask_saved_account ON ask_saved; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY ask_saved_account ON music.ask_saved IS 'Rows of the account in the request token.';

--
-- Name: audio_file; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.audio_file ENABLE ROW LEVEL SECURITY;

--
-- Name: audio_file audio_file_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY audio_file_account ON music.audio_file USING (music.own_recording(recording_id)) WITH CHECK (music.own_recording(recording_id));

--
-- Name: POLICY audio_file_account ON audio_file; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY audio_file_account ON music.audio_file IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: change_log; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.change_log ENABLE ROW LEVEL SECURITY;

--
-- Name: change_log change_log_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY change_log_account ON music.change_log FOR SELECT USING ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: change_log change_log_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: contact; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.contact ENABLE ROW LEVEL SECURITY;

--
-- Name: contact contact_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY contact_account ON music.contact USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: POLICY contact_account ON contact; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY contact_account ON music.contact IS 'Limits every role without its own policy to rows of the account in the request token.';

--
-- Name: contact_document; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.contact_document ENABLE ROW LEVEL SECURITY;

--
-- Name: contact_document contact_document_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY contact_document_account ON music.contact_document USING (music.own_contact(contact_id)) WITH CHECK ((music.own_contact(contact_id) AND ((document_id IS NULL) OR music.own_document(document_id))));

--
-- Name: POLICY contact_document_account ON contact_document; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY contact_document_account ON music.contact_document IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: contact_email; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.contact_email ENABLE ROW LEVEL SECURITY;

--
-- Name: contact_email contact_email_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY contact_email_account ON music.contact_email USING ((((contact_id IS NULL) OR music.own_contact(contact_id)) AND ((organization_id IS NULL) OR music.own_organization(organization_id)))) WITH CHECK ((((contact_id IS NULL) OR music.own_contact(contact_id)) AND ((organization_id IS NULL) OR music.own_organization(organization_id))));

--
-- Name: POLICY contact_email_account ON contact_email; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY contact_email_account ON music.contact_email IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: contact_organization; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.contact_organization ENABLE ROW LEVEL SECURITY;

--
-- Name: contact_organization contact_organization_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY contact_organization_account ON music.contact_organization USING (music.own_contact(contact_id)) WITH CHECK ((music.own_contact(contact_id) AND ((organization_id IS NULL) OR music.own_organization(organization_id))));

--
-- Name: POLICY contact_organization_account ON contact_organization; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY contact_organization_account ON music.contact_organization IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: contact_phone; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.contact_phone ENABLE ROW LEVEL SECURITY;

--
-- Name: contact_phone contact_phone_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY contact_phone_account ON music.contact_phone USING ((((contact_id IS NULL) OR music.own_contact(contact_id)) AND ((organization_id IS NULL) OR music.own_organization(organization_id)))) WITH CHECK ((((contact_id IS NULL) OR music.own_contact(contact_id)) AND ((organization_id IS NULL) OR music.own_organization(organization_id))));

--
-- Name: POLICY contact_phone_account ON contact_phone; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY contact_phone_account ON music.contact_phone IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: contact contact_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: POLICY contact_read_all ON contact; Type: COMMENT; Schema: music; Owner: -
--

--
-- Name: document; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.document ENABLE ROW LEVEL SECURITY;

--
-- Name: document document_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY document_account ON music.document USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK (((account_id = ( SELECT music.current_account() AS current_account)) AND ((claimant_contact_id IS NULL) OR music.own_contact(claimant_contact_id)) AND ((claimant_organization_id IS NULL) OR music.own_organization(claimant_organization_id))));

--
-- Name: POLICY document_account ON document; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY document_account ON music.document IS 'Limits every role without its own policy to rows of the account in the request token.';

--
-- Name: document document_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: POLICY document_read_all ON document; Type: COMMENT; Schema: music; Owner: -
--

--
-- Name: document document_upload; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY document_upload ON music.document FOR SELECT TO mamupload USING (true);

--
-- Name: POLICY document_upload ON document; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY document_upload ON music.document IS 'mam-upload has no request token in the database; it filters by account itself, and sweep reads every account.';

--
-- Name: mail_sent; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.mail_sent ENABLE ROW LEVEL SECURITY;

--
-- Name: mail_sent mail_sent_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY mail_sent_account ON music.mail_sent FOR SELECT USING ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: mail_sent mail_sent_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: mail_sent mail_sent_upload; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY mail_sent_upload ON music.mail_sent TO mamupload USING (true) WITH CHECK (true);

--
-- Name: organization; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.organization ENABLE ROW LEVEL SECURITY;

--
-- Name: organization organization_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY organization_account ON music.organization USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: POLICY organization_account ON organization; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY organization_account ON music.organization IS 'Limits every role without its own policy to rows of the account in the request token.';

--
-- Name: organization_document; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.organization_document ENABLE ROW LEVEL SECURITY;

--
-- Name: organization_document organization_document_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY organization_document_account ON music.organization_document USING (music.own_organization(organization_id)) WITH CHECK ((music.own_organization(organization_id) AND ((document_id IS NULL) OR music.own_document(document_id))));

--
-- Name: POLICY organization_document_account ON organization_document; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY organization_document_account ON music.organization_document IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: organization organization_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: POLICY organization_read_all ON organization; Type: COMMENT; Schema: music; Owner: -
--

--
-- Name: pitch_setting; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.pitch_setting ENABLE ROW LEVEL SECURITY;

--
-- Name: pitch_setting pitch_setting_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY pitch_setting_account ON music.pitch_setting USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK (((account_id = ( SELECT music.current_account() AS current_account)) AND ((default_contact_id IS NULL) OR music.own_contact(default_contact_id))));

--
-- Name: POLICY pitch_setting_account ON pitch_setting; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY pitch_setting_account ON music.pitch_setting IS 'Limits every role without its own policy to rows of the account in the request token; on write, every linked record must be in the same account.';

--
-- Name: pitch_setting pitch_setting_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: POLICY pitch_setting_read_all ON pitch_setting; Type: COMMENT; Schema: music; Owner: -
--

--
-- Name: recording; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording ENABLE ROW LEVEL SECURITY;

--
-- Name: recording recording_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_account ON music.recording USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK (((account_id = ( SELECT music.current_account() AS current_account)) AND ((pitch_contact_id IS NULL) OR music.own_contact(pitch_contact_id)) AND ((claimant_contact_id IS NULL) OR music.own_contact(claimant_contact_id)) AND ((claimant_organization_id IS NULL) OR music.own_organization(claimant_organization_id))));

--
-- Name: POLICY recording_account ON recording; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_account ON music.recording IS 'Limits every role without its own policy to rows of the account in the request token; on write, every linked record must be in the same account.';

--
-- Name: recording_artist; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_artist ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_artist recording_artist_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_artist_account ON music.recording_artist USING (music.own_recording(recording_id)) WITH CHECK ((music.own_recording(recording_id) AND ((artist_id IS NULL) OR music.own_artist(artist_id))));

--
-- Name: POLICY recording_artist_account ON recording_artist; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_artist_account ON music.recording_artist IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording_credit; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_credit ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_credit recording_credit_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_credit_account ON music.recording_credit USING (music.own_recording(recording_id)) WITH CHECK ((music.own_recording(recording_id) AND ((contact_id IS NULL) OR music.own_contact(contact_id)) AND ((organization_id IS NULL) OR music.own_organization(organization_id))));

--
-- Name: POLICY recording_credit_account ON recording_credit; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_credit_account ON music.recording_credit IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording_credit_instrument; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_credit_instrument ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_credit_instrument recording_credit_instrument_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_credit_instrument_account ON music.recording_credit_instrument USING (music.own_credit(credit_id)) WITH CHECK (music.own_credit(credit_id));

--
-- Name: POLICY recording_credit_instrument_account ON recording_credit_instrument; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_credit_instrument_account ON music.recording_credit_instrument IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording_credit_role; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_credit_role ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_credit_role recording_credit_role_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_credit_role_account ON music.recording_credit_role USING (music.own_credit(credit_id)) WITH CHECK (music.own_credit(credit_id));

--
-- Name: POLICY recording_credit_role_account ON recording_credit_role; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_credit_role_account ON music.recording_credit_role IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording_document; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_document ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_document recording_document_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_document_account ON music.recording_document USING (music.own_recording(recording_id)) WITH CHECK ((music.own_recording(recording_id) AND ((document_id IS NULL) OR music.own_document(document_id))));

--
-- Name: POLICY recording_document_account ON recording_document; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_document_account ON music.recording_document IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording_genre; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_genre ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_genre recording_genre_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_genre_account ON music.recording_genre USING (music.own_recording(recording_id)) WITH CHECK (music.own_recording(recording_id));

--
-- Name: POLICY recording_genre_account ON recording_genre; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_genre_account ON music.recording_genre IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording_isrc; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_isrc ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_isrc recording_isrc_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_isrc_account ON music.recording_isrc USING (music.own_recording(recording_id)) WITH CHECK (music.own_recording(recording_id));

--
-- Name: POLICY recording_isrc_account ON recording_isrc; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_isrc_account ON music.recording_isrc IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording_mood; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_mood ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_mood recording_mood_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_mood_account ON music.recording_mood USING (music.own_recording(recording_id)) WITH CHECK (music.own_recording(recording_id));

--
-- Name: POLICY recording_mood_account ON recording_mood; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_mood_account ON music.recording_mood IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording_owner; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_owner ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_owner recording_owner_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_owner_account ON music.recording_owner USING (music.own_recording(recording_id)) WITH CHECK ((music.own_recording(recording_id) AND ((contact_id IS NULL) OR music.own_contact(contact_id)) AND ((organization_id IS NULL) OR music.own_organization(organization_id))));

--
-- Name: POLICY recording_owner_account ON recording_owner; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_owner_account ON music.recording_owner IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording recording_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: POLICY recording_read_all ON recording; Type: COMMENT; Schema: music; Owner: -
--

--
-- Name: recording_representation; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_representation ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_representation recording_representation_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_representation_account ON music.recording_representation USING (music.own_recording(recording_id)) WITH CHECK ((music.own_recording(recording_id) AND ((contact_id IS NULL) OR music.own_contact(contact_id)) AND ((organization_id IS NULL) OR music.own_organization(organization_id)) AND ((document_id IS NULL) OR music.own_document(document_id))));

--
-- Name: POLICY recording_representation_account ON recording_representation; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_representation_account ON music.recording_representation IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording_song; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_song ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_song recording_song_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_song_account ON music.recording_song USING (music.own_recording(recording_id)) WITH CHECK ((music.own_recording(recording_id) AND ((song_id IS NULL) OR music.own_song(song_id))));

--
-- Name: POLICY recording_song_account ON recording_song; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_song_account ON music.recording_song IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording_theme; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_theme ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_theme recording_theme_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_theme_account ON music.recording_theme USING (music.own_recording(recording_id)) WITH CHECK (music.own_recording(recording_id));

--
-- Name: POLICY recording_theme_account ON recording_theme; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_theme_account ON music.recording_theme IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: recording recording_upload; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_upload ON music.recording FOR SELECT TO mamupload USING (true);

--
-- Name: POLICY recording_upload ON recording; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_upload ON music.recording IS 'mam-upload has no request token in the database; it filters by account itself, and sweep reads every account.';

--
-- Name: recording_website; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.recording_website ENABLE ROW LEVEL SECURITY;

--
-- Name: recording_website recording_website_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY recording_website_account ON music.recording_website USING (music.own_recording(recording_id)) WITH CHECK ((music.own_recording(recording_id) AND music.own_website(website_id)));

--
-- Name: POLICY recording_website_account ON recording_website; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY recording_website_account ON music.recording_website IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: release; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.release ENABLE ROW LEVEL SECURITY;

--
-- Name: release release_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY release_account ON music.release USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK (((account_id = ( SELECT music.current_account() AS current_account)) AND ((c_line_contact_id IS NULL) OR music.own_contact(c_line_contact_id)) AND ((c_line_organization_id IS NULL) OR music.own_organization(c_line_organization_id)) AND ((label_id IS NULL) OR music.own_organization(label_id)) AND ((claimant_contact_id IS NULL) OR music.own_contact(claimant_contact_id)) AND ((claimant_organization_id IS NULL) OR music.own_organization(claimant_organization_id))));

--
-- Name: POLICY release_account ON release; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY release_account ON music.release IS 'Limits every role without its own policy to rows of the account in the request token; on write, every linked record must be in the same account.';

--
-- Name: release_artist; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.release_artist ENABLE ROW LEVEL SECURITY;

--
-- Name: release_artist release_artist_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY release_artist_account ON music.release_artist USING (music.own_release(release_id)) WITH CHECK ((music.own_release(release_id) AND ((artist_id IS NULL) OR music.own_artist(artist_id))));

--
-- Name: POLICY release_artist_account ON release_artist; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY release_artist_account ON music.release_artist IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: release_distribution; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.release_distribution ENABLE ROW LEVEL SECURITY;

--
-- Name: release_distribution release_distribution_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY release_distribution_account ON music.release_distribution USING (music.own_release(release_id)) WITH CHECK ((music.own_release(release_id) AND ((distributor_id IS NULL) OR music.own_organization(distributor_id))));

--
-- Name: POLICY release_distribution_account ON release_distribution; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY release_distribution_account ON music.release_distribution IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: release_document; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.release_document ENABLE ROW LEVEL SECURITY;

--
-- Name: release_document release_document_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY release_document_account ON music.release_document USING (music.own_release(release_id)) WITH CHECK ((music.own_release(release_id) AND ((document_id IS NULL) OR music.own_document(document_id))));

--
-- Name: POLICY release_document_account ON release_document; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY release_document_account ON music.release_document IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: release release_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: POLICY release_read_all ON release; Type: COMMENT; Schema: music; Owner: -
--

--
-- Name: release_track; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.release_track ENABLE ROW LEVEL SECURITY;

--
-- Name: release_track release_track_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY release_track_account ON music.release_track USING (music.own_release(release_id)) WITH CHECK ((music.own_release(release_id) AND ((recording_id IS NULL) OR music.own_recording(recording_id))));

--
-- Name: POLICY release_track_account ON release_track; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY release_track_account ON music.release_track IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: slug_alias; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.slug_alias ENABLE ROW LEVEL SECURITY;

--
-- Name: slug_alias slug_alias_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY slug_alias_account ON music.slug_alias USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: slug_alias slug_alias_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: song; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.song ENABLE ROW LEVEL SECURITY;

--
-- Name: song song_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY song_account ON music.song USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK (((account_id = ( SELECT music.current_account() AS current_account)) AND ((derived_from_id IS NULL) OR music.own_song(derived_from_id)) AND ((claimant_contact_id IS NULL) OR music.own_contact(claimant_contact_id)) AND ((claimant_organization_id IS NULL) OR music.own_organization(claimant_organization_id))));

--
-- Name: POLICY song_account ON song; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY song_account ON music.song IS 'Limits every role without its own policy to rows of the account in the request token; on write, every linked record must be in the same account.';

--
-- Name: song_document; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.song_document ENABLE ROW LEVEL SECURITY;

--
-- Name: song_document song_document_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY song_document_account ON music.song_document USING (music.own_song(song_id)) WITH CHECK ((music.own_song(song_id) AND ((document_id IS NULL) OR music.own_document(document_id))));

--
-- Name: POLICY song_document_account ON song_document; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY song_document_account ON music.song_document IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: song_publisher; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.song_publisher ENABLE ROW LEVEL SECURITY;

--
-- Name: song_publisher song_publisher_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY song_publisher_account ON music.song_publisher USING (music.own_song(song_id)) WITH CHECK ((music.own_song(song_id) AND ((contact_id IS NULL) OR music.own_contact(contact_id)) AND ((organization_id IS NULL) OR music.own_organization(organization_id)) AND ((for_writer_id IS NULL) OR music.own_song_writer(for_writer_id))));

--
-- Name: POLICY song_publisher_account ON song_publisher; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY song_publisher_account ON music.song_publisher IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: song song_read_all; Type: POLICY; Schema: music; Owner: -
--

--
-- Name: POLICY song_read_all ON song; Type: COMMENT; Schema: music; Owner: -
--

--
-- Name: song_registration; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.song_registration ENABLE ROW LEVEL SECURITY;

--
-- Name: song_registration song_registration_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY song_registration_account ON music.song_registration USING (music.own_song(song_id)) WITH CHECK (music.own_song(song_id));

--
-- Name: POLICY song_registration_account ON song_registration; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY song_registration_account ON music.song_registration IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: song_title; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.song_title ENABLE ROW LEVEL SECURITY;

--
-- Name: song_title song_title_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY song_title_account ON music.song_title USING (music.own_song(song_id)) WITH CHECK (music.own_song(song_id));

--
-- Name: POLICY song_title_account ON song_title; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY song_title_account ON music.song_title IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: song_writer; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.song_writer ENABLE ROW LEVEL SECURITY;

--
-- Name: song_writer song_writer_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY song_writer_account ON music.song_writer USING (music.own_song(song_id)) WITH CHECK ((music.own_song(song_id) AND ((contact_id IS NULL) OR music.own_contact(contact_id))));

--
-- Name: POLICY song_writer_account ON song_writer; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY song_writer_account ON music.song_writer IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: statement; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.statement ENABLE ROW LEVEL SECURITY;

--
-- Name: statement statement_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY statement_account ON music.statement USING (((account_id = ( SELECT music.current_account() AS current_account)) AND ( SELECT music.can('money.view'::text) AS can))) WITH CHECK (((account_id = ( SELECT music.current_account() AS current_account)) AND music.own_organization(organization_id) AND ((recipient_contact_id IS NULL) OR music.own_contact(recipient_contact_id)) AND ((recipient_organization_id IS NULL) OR music.own_organization(recipient_organization_id))));

--
-- Name: POLICY statement_account ON statement; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY statement_account ON music.statement IS 'Rows of the account in the request token, and only for a role with money.view; on write, the payer and recipient must be in the same account.';

--
-- Name: statement_line; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.statement_line ENABLE ROW LEVEL SECURITY;

--
-- Name: statement_line statement_line_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY statement_line_account ON music.statement_line USING ((statement_id IN ( SELECT s.id
   FROM music.statement s))) WITH CHECK ((music.own_statement(statement_id) AND ((song_id IS NULL) OR music.own_song(song_id)) AND ((recording_id IS NULL) OR music.own_recording(recording_id)) AND ((release_id IS NULL) OR music.own_release(release_id))));

--
-- Name: POLICY statement_line_account ON statement_line; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY statement_line_account ON music.statement_line IS 'Visible through its parent row''s account; on write, every linked record must be in the same account. Reading tests the statement with one subquery rather than a function per line, since a statement can have many thousands of lines.';

--
-- Name: statement statement_upload; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY statement_upload ON music.statement FOR SELECT TO mamupload USING (true);

--
-- Name: POLICY statement_upload ON statement; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY statement_upload ON music.statement IS 'mam-upload has no request token in the database; it filters by account itself, and sweep reads every account.';

--
-- Name: transaction; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.transaction ENABLE ROW LEVEL SECURITY;

--
-- Name: transaction transaction_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY transaction_account ON music.transaction USING (((account_id = ( SELECT music.current_account() AS current_account)) AND ( SELECT music.can('money.view'::text) AS can))) WITH CHECK (((account_id = ( SELECT music.current_account() AS current_account)) AND music.own_transaction_category(category_id) AND ((contact_id IS NULL) OR music.own_contact(contact_id)) AND ((organization_id IS NULL) OR music.own_organization(organization_id)) AND ((recoup_contact_id IS NULL) OR music.own_contact(recoup_contact_id)) AND ((recoup_organization_id IS NULL) OR music.own_organization(recoup_organization_id))));

--
-- Name: POLICY transaction_account ON transaction; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY transaction_account ON music.transaction IS 'Rows of the account in the request token, and only for a role with money.view; on write, every linked record must be in the same account.';

--
-- Name: transaction_category; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.transaction_category ENABLE ROW LEVEL SECURITY;

--
-- Name: transaction_category transaction_category_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY transaction_category_account ON music.transaction_category USING (((account_id = ( SELECT music.current_account() AS current_account)) AND ( SELECT music.can('money.view'::text) AS can))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: POLICY transaction_category_account ON transaction_category; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY transaction_category_account ON music.transaction_category IS 'Rows of the account in the request token, and only for a role with money.view.';

--
-- Name: transaction_document; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.transaction_document ENABLE ROW LEVEL SECURITY;

--
-- Name: transaction_document transaction_document_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY transaction_document_account ON music.transaction_document USING (music.own_transaction(transaction_id)) WITH CHECK ((music.own_transaction(transaction_id) AND music.own_document(document_id)));

--
-- Name: POLICY transaction_document_account ON transaction_document; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY transaction_document_account ON music.transaction_document IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: transaction_split; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.transaction_split ENABLE ROW LEVEL SECURITY;

--
-- Name: transaction_split transaction_split_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY transaction_split_account ON music.transaction_split USING (music.own_transaction(transaction_id)) WITH CHECK ((music.own_transaction(transaction_id) AND ((song_id IS NULL) OR music.own_song(song_id)) AND ((recording_id IS NULL) OR music.own_recording(recording_id)) AND ((release_id IS NULL) OR music.own_release(release_id))));

--
-- Name: POLICY transaction_split_account ON transaction_split; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY transaction_split_account ON music.transaction_split IS 'Visible through its parent row''s account; on write, every linked record must be in the same account.';

--
-- Name: user_account; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.user_account ENABLE ROW LEVEL SECURITY;

--
-- Name: user_account user_account_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY user_account_account ON music.user_account USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: POLICY user_account_account ON user_account; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY user_account_account ON music.user_account IS 'Limits every role without its own policy to rows of the account in the request token.';

--
-- Name: user_account user_account_upload; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY user_account_upload ON music.user_account FOR SELECT TO mamupload USING (true);

--
-- Name: POLICY user_account_upload ON user_account; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY user_account_upload ON music.user_account IS 'mam-upload checks that the user in a sign-in token still belongs to its account. It sees only ids and account ids.';

--
-- Name: user_invite; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.user_invite ENABLE ROW LEVEL SECURITY;

--
-- Name: user_invite user_invite_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY user_invite_account ON music.user_invite USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: POLICY user_invite_account ON user_invite; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY user_invite_account ON music.user_invite IS 'Limits every role without its own policy to rows of the account in the request token.';

--
-- Name: user_preference; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.user_preference ENABLE ROW LEVEL SECURITY;

--
-- Name: user_preference user_preference_own; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY user_preference_own ON music.user_preference USING ((user_id = ( SELECT music.current_app_user() AS current_app_user))) WITH CHECK ((user_id = ( SELECT music.current_app_user() AS current_app_user)));

--
-- Name: POLICY user_preference_own ON user_preference; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY user_preference_own ON music.user_preference IS 'Each user sees and writes only their own row.';

--
-- Name: website; Type: ROW SECURITY; Schema: music; Owner: -
--

ALTER TABLE music.website ENABLE ROW LEVEL SECURITY;

--
-- Name: website website_account; Type: POLICY; Schema: music; Owner: -
--

CREATE POLICY website_account ON music.website USING ((account_id = ( SELECT music.current_account() AS current_account))) WITH CHECK ((account_id = ( SELECT music.current_account() AS current_account)));

--
-- Name: POLICY website_account ON website; Type: COMMENT; Schema: music; Owner: -
--

COMMENT ON POLICY website_account ON music.website IS 'Rows of the account in the request token.';

--
-- Name: SCHEMA api; Type: ACL; Schema: -; Owner: -
--

GRANT USAGE ON SCHEMA api TO app_user;
GRANT USAGE ON SCHEMA api TO web_anon;

--
-- Name: SCHEMA music; Type: ACL; Schema: -; Owner: -
--

GRANT USAGE ON SCHEMA music TO app_user;
GRANT USAGE ON SCHEMA music TO mamupload;

--
-- Name: TYPE copyright_status; Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON TYPE music.copyright_status TO app_user;

--
-- Name: FUNCTION ipi_valid(p text); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.ipi_valid(p text) TO app_user;

--
-- Name: FUNCTION isni_valid(p text); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.isni_valid(p text) TO app_user;

--
-- Name: FUNCTION iswc_valid(p text); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.iswc_valid(p text) TO app_user;

--
-- Name: FUNCTION accept_invite(token text, pass text); Type: ACL; Schema: api; Owner: -
--

REVOKE ALL ON FUNCTION api.accept_invite(token text, pass text) FROM PUBLIC;
GRANT ALL ON FUNCTION api.accept_invite(token text, pass text) TO web_anon;

--
-- Name: FUNCTION account_role_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.account_role_write() TO app_user;

--
-- Name: FUNCTION account_storage_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.account_storage_write() TO app_user;

--
-- Name: FUNCTION artist_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.artist_write() TO app_user;

--
-- Name: FUNCTION ask_notes(); Type: ACL; Schema: api; Owner: -
--

REVOKE ALL ON FUNCTION api.ask_notes() FROM PUBLIC;
GRANT ALL ON FUNCTION api.ask_notes() TO app_user;

--
-- Name: FUNCTION ask_run(query text, settings jsonb, max_rows integer); Type: ACL; Schema: api; Owner: -
--

REVOKE ALL ON FUNCTION api.ask_run(query text, settings jsonb, max_rows integer) FROM PUBLIC;
GRANT ALL ON FUNCTION api.ask_run(query text, settings jsonb, max_rows integer) TO app_user;

--
-- Name: FUNCTION ask_schema(); Type: ACL; Schema: api; Owner: -
--

REVOKE ALL ON FUNCTION api.ask_schema() FROM PUBLIC;
GRANT ALL ON FUNCTION api.ask_schema() TO app_user;

--
-- Name: FUNCTION check_invite(token text); Type: ACL; Schema: api; Owner: -
--

REVOKE ALL ON FUNCTION api.check_invite(token text) FROM PUBLIC;
GRANT ALL ON FUNCTION api.check_invite(token text) TO web_anon;

--
-- Name: FUNCTION check_session(); Type: ACL; Schema: api; Owner: -
--

REVOKE ALL ON FUNCTION api.check_session() FROM PUBLIC;
GRANT ALL ON FUNCTION api.check_session() TO app_user;
GRANT ALL ON FUNCTION api.check_session() TO web_anon;

--
-- Name: FUNCTION contact_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.contact_write() TO app_user;

--
-- Name: FUNCTION document_orphan_delete(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.document_orphan_delete() TO app_user;

--
-- Name: FUNCTION document_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.document_write() TO app_user;

--
-- Name: FUNCTION import_statement(statement jsonb, lines jsonb); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.import_statement(statement jsonb, lines jsonb) TO app_user;

--
-- Name: FUNCTION login(email text, pass text); Type: ACL; Schema: api; Owner: -
--

REVOKE ALL ON FUNCTION api.login(email text, pass text) FROM PUBLIC;
GRANT ALL ON FUNCTION api.login(email text, pass text) TO web_anon;

--
-- Name: FUNCTION artist_billing(p_recording_id integer, p_release_id integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.artist_billing(p_recording_id integer, p_release_id integer) TO app_user;

--
-- Name: FUNCTION current_account(); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.current_account() TO app_user;

--
-- Name: FUNCTION documents_of(p_table text, p_col text, p_parent integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.documents_of(p_table text, p_col text, p_parent integer) TO app_user;

--
-- Name: FUNCTION recording_copyright(p_recording integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.recording_copyright(p_recording integer) TO app_user;

--
-- Name: FUNCTION recording_language(p_recording integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.recording_language(p_recording integer) TO app_user;

--
-- Name: FUNCTION recording_one_stop_reason(p_recording integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.recording_one_stop_reason(p_recording integer) TO app_user;

--
-- Name: FUNCTION recording_pitch_comment_auto(p_recording integer, p_limit integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.recording_pitch_comment_auto(p_recording integer, p_limit integer) TO app_user;

--
-- Name: FUNCTION recording_pitch_contact(p_recording integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.recording_pitch_contact(p_recording integer) TO app_user;

--
-- Name: TABLE asset_status; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.asset_status TO app_user;

--
-- Name: TABLE audio_file; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.audio_file TO app_user;
GRANT SELECT ON TABLE music.audio_file TO mamupload;

--
-- Name: TABLE audio_file_type; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.audio_file_type TO app_user;
GRANT SELECT ON TABLE music.audio_file_type TO mamupload;

--
-- Name: TABLE contact; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.contact TO app_user;

--
-- Name: TABLE language; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.language TO app_user;

--
-- Name: TABLE organization; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.organization TO app_user;

--
-- Name: TABLE recording; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording TO app_user;
GRANT SELECT ON TABLE music.recording TO mamupload;

--
-- Name: TABLE recording_artist; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_artist TO app_user;

--
-- Name: TABLE recording_credit; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_credit TO app_user;

--
-- Name: TABLE recording_credit_instrument; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_credit_instrument TO app_user;

--
-- Name: TABLE recording_credit_role; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_credit_role TO app_user;

--
-- Name: TABLE recording_genre; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_genre TO app_user;

--
-- Name: TABLE recording_isrc; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_isrc TO app_user;

--
-- Name: TABLE recording_mood; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_mood TO app_user;

--
-- Name: TABLE recording_owner; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_owner TO app_user;

--
-- Name: TABLE recording_representation; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_representation TO app_user;

--
-- Name: TABLE recording_song; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_song TO app_user;

--
-- Name: TABLE recording_theme; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_theme TO app_user;

--
-- Name: TABLE recording_website; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_website TO app_user;

--
-- Name: TABLE song; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.song TO app_user;

--
-- Name: TABLE theme; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.theme TO app_user;

--
-- Name: TABLE website; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.website TO app_user;

--
-- Name: TABLE recording; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.recording TO app_user;

--
-- Name: FUNCTION song_copyright(p_song integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.song_copyright(p_song integer) TO app_user;

--
-- Name: FUNCTION song_one_stop_reason(p_song integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.song_one_stop_reason(p_song integer) TO app_user;

--
-- Name: TABLE song_publisher; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.song_publisher TO app_user;

--
-- Name: TABLE song_registration; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.song_registration TO app_user;

--
-- Name: TABLE song_title; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.song_title TO app_user;

--
-- Name: TABLE song_writer; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.song_writer TO app_user;

--
-- Name: TABLE song; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.song TO app_user;

--
-- Name: FUNCTION mail_recipients(p_record_type text, p_record_id integer); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.mail_recipients(p_record_type text, p_record_id integer) TO app_user;

--
-- Name: FUNCTION match_statement(statement_id integer); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.match_statement(statement_id integer) TO app_user;

--
-- Name: FUNCTION me(); Type: ACL; Schema: api; Owner: -
--

REVOKE ALL ON FUNCTION api.me() FROM PUBLIC;
GRANT ALL ON FUNCTION api.me() TO app_user;

--
-- Name: FUNCTION name_files(files jsonb); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.name_files(files jsonb) TO app_user;

--
-- Name: FUNCTION organization_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.organization_write() TO app_user;

--
-- Name: FUNCTION pre_request(); Type: ACL; Schema: api; Owner: -
--

REVOKE ALL ON FUNCTION api.pre_request() FROM PUBLIC;
GRANT ALL ON FUNCTION api.pre_request() TO web_anon;
GRANT ALL ON FUNCTION api.pre_request() TO app_user;

--
-- Name: FUNCTION recording_suggestions(line_id integer); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.recording_suggestions(line_id integer) TO app_user;

--
-- Name: FUNCTION recording_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.recording_write() TO app_user;

--
-- Name: FUNCTION release_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.release_write() TO app_user;

--
-- Name: FUNCTION request_invite_link(email text); Type: ACL; Schema: api; Owner: -
--

REVOKE ALL ON FUNCTION api.request_invite_link(email text) FROM PUBLIC;
GRANT ALL ON FUNCTION api.request_invite_link(email text) TO web_anon;

--
-- Name: TABLE artist; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.artist TO app_user;

--
-- Name: TABLE artist_member; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.artist_member TO app_user;

--
-- Name: TABLE artist; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.artist TO app_user;

--
-- Name: FUNCTION search(api.artist); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.artist) TO app_user;

--
-- Name: TABLE asset_status; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.asset_status TO app_user;

--
-- Name: FUNCTION search(api.asset_status); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.asset_status) TO app_user;

--
-- Name: TABLE audio_file_type; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.audio_file_type TO app_user;

--
-- Name: FUNCTION search(api.audio_file_type); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.audio_file_type) TO app_user;

--
-- Name: TABLE contact_email; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.contact_email TO app_user;

--
-- Name: TABLE contact_organization; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.contact_organization TO app_user;

--
-- Name: TABLE contact_phone; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.contact_phone TO app_user;

--
-- Name: TABLE contact; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.contact TO app_user;

--
-- Name: FUNCTION search(api.contact); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.contact) TO app_user;

--
-- Name: TABLE country; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.country TO app_user;

--
-- Name: TABLE country; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.country TO app_user;

--
-- Name: FUNCTION search(api.country); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.country) TO app_user;

--
-- Name: TABLE contact_document; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.contact_document TO app_user;

--
-- Name: TABLE document; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.document TO app_user;
GRANT SELECT ON TABLE music.document TO mamupload;

--
-- Name: TABLE organization_document; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.organization_document TO app_user;

--
-- Name: TABLE recording_document; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.recording_document TO app_user;

--
-- Name: TABLE song_document; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.song_document TO app_user;

--
-- Name: TABLE document; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.document TO app_user;

--
-- Name: FUNCTION search(api.document); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.document) TO app_user;

--
-- Name: TABLE document_type; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.document_type TO app_user;

--
-- Name: TABLE document_type; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.document_type TO app_user;

--
-- Name: FUNCTION search(api.document_type); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.document_type) TO app_user;

--
-- Name: TABLE genre; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.genre TO app_user;

--
-- Name: TABLE genre; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.genre TO app_user;

--
-- Name: FUNCTION search(api.genre); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.genre) TO app_user;

--
-- Name: TABLE instrument; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.instrument TO app_user;

--
-- Name: TABLE instrument; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.instrument TO app_user;

--
-- Name: FUNCTION search(api.instrument); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.instrument) TO app_user;

--
-- Name: TABLE key_signature; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.key_signature TO app_user;

--
-- Name: TABLE key_signature; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.key_signature TO app_user;

--
-- Name: FUNCTION search(api.key_signature); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.key_signature) TO app_user;

--
-- Name: TABLE language; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.language TO app_user;

--
-- Name: FUNCTION search(api.language); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.language) TO app_user;

--
-- Name: TABLE mood; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.mood TO app_user;

--
-- Name: TABLE mood; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.mood TO app_user;

--
-- Name: FUNCTION search(api.mood); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.mood) TO app_user;

--
-- Name: TABLE organization; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.organization TO app_user;

--
-- Name: FUNCTION search(api.organization); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.organization) TO app_user;

--
-- Name: FUNCTION search(api.recording); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.recording) TO app_user;

--
-- Name: TABLE role; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.role TO app_user;

--
-- Name: TABLE recording_role; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.recording_role TO app_user;

--
-- Name: FUNCTION search(api.recording_role); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.recording_role) TO app_user;

--
-- Name: FUNCTION gtin_valid(p text); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.gtin_valid(p text) TO app_user;

--
-- Name: FUNCTION release_copyright(p_release integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.release_copyright(p_release integer) TO app_user;

--
-- Name: FUNCTION release_status(p_release integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.release_status(p_release integer) TO app_user;

--
-- Name: TABLE release; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.release TO app_user;

--
-- Name: TABLE release_artist; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.release_artist TO app_user;

--
-- Name: TABLE release_distribution; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.release_distribution TO app_user;

--
-- Name: TABLE release_track; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.release_track TO app_user;

--
-- Name: TABLE release; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.release TO app_user;

--
-- Name: FUNCTION search(api.release); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.release) TO app_user;

--
-- Name: FUNCTION search(api.song); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.song) TO app_user;

--
-- Name: TABLE theme; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.theme TO app_user;

--
-- Name: FUNCTION search(api.theme); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.theme) TO app_user;

--
-- Name: TABLE account; Type: ACL; Schema: music; Owner: -
--

--
-- Name: COLUMN account.id; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(id) ON TABLE music.account TO app_user;

--
-- Name: COLUMN account.name; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(name) ON TABLE music.account TO app_user;

--
-- Name: COLUMN account.currency_code; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(currency_code),UPDATE(currency_code) ON TABLE music.account TO app_user;

--
-- Name: TABLE transaction; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.transaction TO app_user;

--
-- Name: TABLE transaction_category; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.transaction_category TO app_user;

--
-- Name: TABLE transaction_split; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.transaction_split TO app_user;

--
-- Name: TABLE transaction; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.transaction TO app_user;

--
-- Name: FUNCTION search(api.transaction); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.transaction) TO app_user;

--
-- Name: TABLE transaction_category; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.transaction_category TO app_user;

--
-- Name: FUNCTION search(api.transaction_category); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.transaction_category) TO app_user;

--
-- Name: TABLE vocal_type; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.vocal_type TO app_user;

--
-- Name: TABLE vocal_type; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.vocal_type TO app_user;

--
-- Name: FUNCTION search(api.vocal_type); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.vocal_type) TO app_user;

--
-- Name: TABLE website; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.website TO app_user;

--
-- Name: FUNCTION search(api.website); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.search(api.website) TO app_user;

--
-- Name: FUNCTION set_account_mail_password(password text); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.set_account_mail_password(password text) TO app_user;

--
-- Name: FUNCTION set_storage_secret(secret text); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.set_storage_secret(secret text) TO app_user;

--
-- Name: FUNCTION site_account_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.site_account_write() TO app_user;

--
-- Name: FUNCTION site_setting_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.site_setting_write() TO app_user;

--
-- Name: FUNCTION song_suggestions(line_id integer); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.song_suggestions(line_id integer) TO app_user;

--
-- Name: FUNCTION song_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.song_write() TO app_user;

--
-- Name: FUNCTION statement_line_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.statement_line_write() TO app_user;

--
-- Name: FUNCTION statement_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.statement_write() TO app_user;

--
-- Name: FUNCTION transaction_write(); Type: ACL; Schema: api; Owner: -
--

GRANT ALL ON FUNCTION api.transaction_write() TO app_user;

--
-- Name: FUNCTION set_password(p_email text, p_password text); Type: ACL; Schema: auth; Owner: -
--

REVOKE ALL ON FUNCTION auth.set_password(p_email text, p_password text) FROM PUBLIC;

--
-- Name: FUNCTION claimant_name(p_contact_id integer, p_organization_id integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.claimant_name(p_contact_id integer, p_organization_id integer) TO app_user;

--
-- Name: FUNCTION copyright_key(p_number text); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.copyright_key(p_number text) TO app_user;

--
-- Name: FUNCTION copyright_pick(p_number text, p_date date, p_claimant text, p_documents integer[]); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.copyright_pick(p_number text, p_date date, p_claimant text, p_documents integer[]) TO app_user;

--
-- Name: FUNCTION create_account(p_name text, p_owner_email text); Type: ACL; Schema: music; Owner: -
--

REVOKE ALL ON FUNCTION music.create_account(p_name text, p_owner_email text) FROM PUBLIC;
GRANT ALL ON FUNCTION music.create_account(p_name text, p_owner_email text) TO app_user;

--
-- Name: FUNCTION default_audio_file_type(p_format text); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.default_audio_file_type(p_format text) TO app_user;

--
-- Name: FUNCTION delete_account(p_account uuid); Type: ACL; Schema: music; Owner: -
--

REVOKE ALL ON FUNCTION music.delete_account(p_account uuid) FROM PUBLIC;
GRANT ALL ON FUNCTION music.delete_account(p_account uuid) TO app_user;

--
-- Name: FUNCTION delete_account_role(p_role integer); Type: ACL; Schema: music; Owner: -
--

REVOKE ALL ON FUNCTION music.delete_account_role(p_role integer) FROM PUBLIC;
GRANT ALL ON FUNCTION music.delete_account_role(p_role integer) TO app_user;

--
-- Name: FUNCTION in_statements(); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.in_statements() TO app_user;

--
-- Name: FUNCTION in_transactions(); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.in_transactions() TO app_user;

--
-- Name: FUNCTION isrc_once(); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.isrc_once() TO app_user;

--
-- Name: FUNCTION match_key(p_text text); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.match_key(p_text text) TO app_user;

--
-- Name: FUNCTION match_statement(p_statement integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.match_statement(p_statement integer) TO app_user;

--
-- Name: FUNCTION own_statement(p_id integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.own_statement(p_id integer) TO app_user;

--
-- Name: FUNCTION own_transaction(p_id integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.own_transaction(p_id integer) TO app_user;

--
-- Name: FUNCTION own_transaction_category(p_id integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.own_transaction_category(p_id integer) TO app_user;

--
-- Name: FUNCTION own_website(p_id integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.own_website(p_id integer) TO app_user;

--
-- Name: FUNCTION party_name(p_contact_id integer, p_organization_id integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.party_name(p_contact_id integer, p_organization_id integer) TO app_user;

--
-- Name: FUNCTION resend_account_invite(p_account uuid); Type: ACL; Schema: music; Owner: -
--

REVOKE ALL ON FUNCTION music.resend_account_invite(p_account uuid) FROM PUBLIC;
GRANT ALL ON FUNCTION music.resend_account_invite(p_account uuid) TO app_user;

--
-- Name: FUNCTION search_doc(VARIADIC p text[]); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.search_doc(VARIADIC p text[]) TO app_user;

--
-- Name: FUNCTION send_invite(p_invite uuid, p_token text); Type: ACL; Schema: music; Owner: -
--

REVOKE ALL ON FUNCTION music.send_invite(p_invite uuid, p_token text) FROM PUBLIC;
GRANT ALL ON FUNCTION music.send_invite(p_invite uuid, p_token text) TO app_user;

--
-- Name: FUNCTION site_account(); Type: ACL; Schema: music; Owner: -
--

REVOKE ALL ON FUNCTION music.site_account() FROM PUBLIC;
GRANT ALL ON FUNCTION music.site_account() TO app_user;

--
-- Name: FUNCTION song_controlled_share(p_song integer); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.song_controlled_share(p_song integer) TO app_user;

--
-- Name: FUNCTION song_in_use(); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.song_in_use() TO app_user;

--
-- Name: FUNCTION statement_line_side(); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.statement_line_side() TO app_user;

--
-- Name: FUNCTION statement_payout(); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.statement_payout() TO app_user;

--
-- Name: FUNCTION statement_value(p_data jsonb, p_mapping jsonb, p_field text); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.statement_value(p_data jsonb, p_mapping jsonb, p_field text) TO app_user;

--
-- Name: FUNCTION sync_documents(p_table text, p_col text, p_parent integer, p_docs jsonb); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.sync_documents(p_table text, p_col text, p_parent integer, p_docs jsonb) TO app_user;

--
-- Name: FUNCTION title_key(p_title text); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.title_key(p_title text) TO app_user;

--
-- Name: FUNCTION transaction_amount(); Type: ACL; Schema: music; Owner: -
--

GRANT ALL ON FUNCTION music.transaction_amount() TO app_user;

--
-- Name: FUNCTION update_account(p_account uuid, p_name text, p_owner_email text); Type: ACL; Schema: music; Owner: -
--

REVOKE ALL ON FUNCTION music.update_account(p_account uuid, p_name text, p_owner_email text) FROM PUBLIC;
GRANT ALL ON FUNCTION music.update_account(p_account uuid, p_name text, p_owner_email text) TO app_user;

--
-- Name: TABLE user_invite; Type: ACL; Schema: music; Owner: -
--

GRANT DELETE ON TABLE music.user_invite TO app_user;

--
-- Name: COLUMN user_invite.id; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(id) ON TABLE music.user_invite TO app_user;

--
-- Name: COLUMN user_invite.account_id; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(account_id) ON TABLE music.user_invite TO app_user;

--
-- Name: COLUMN user_invite.email; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(email),INSERT(email) ON TABLE music.user_invite TO app_user;

--
-- Name: COLUMN user_invite.role_id; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(role_id),INSERT(role_id) ON TABLE music.user_invite TO app_user;

--
-- Name: COLUMN user_invite.token_hash; Type: ACL; Schema: music; Owner: -
--

GRANT INSERT(token_hash),UPDATE(token_hash) ON TABLE music.user_invite TO app_user;

--
-- Name: COLUMN user_invite.invited_by; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(invited_by) ON TABLE music.user_invite TO app_user;

--
-- Name: COLUMN user_invite.created_at; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(created_at) ON TABLE music.user_invite TO app_user;

--
-- Name: COLUMN user_invite.sent_at; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(sent_at),UPDATE(sent_at) ON TABLE music.user_invite TO app_user;

--
-- Name: COLUMN user_invite.expires_at; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(expires_at),UPDATE(expires_at) ON TABLE music.user_invite TO app_user;

--
-- Name: COLUMN user_invite.accepted_at; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(accepted_at) ON TABLE music.user_invite TO app_user;

--
-- Name: TABLE account_invite; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.account_invite TO app_user;

--
-- Name: TABLE account_mail; Type: ACL; Schema: music; Owner: -
--

GRANT INSERT,DELETE,UPDATE ON TABLE music.account_mail TO app_user;
GRANT SELECT ON TABLE music.account_mail TO mamupload;

--
-- Name: COLUMN account_mail.account_id; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(account_id) ON TABLE music.account_mail TO app_user;

--
-- Name: COLUMN account_mail.from_name; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(from_name) ON TABLE music.account_mail TO app_user;

--
-- Name: COLUMN account_mail.from_address; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(from_address) ON TABLE music.account_mail TO app_user;

--
-- Name: COLUMN account_mail.smtp_host; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(smtp_host) ON TABLE music.account_mail TO app_user;

--
-- Name: COLUMN account_mail.smtp_port; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(smtp_port) ON TABLE music.account_mail TO app_user;

--
-- Name: COLUMN account_mail.smtp_security; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(smtp_security) ON TABLE music.account_mail TO app_user;

--
-- Name: COLUMN account_mail.smtp_username; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(smtp_username) ON TABLE music.account_mail TO app_user;

--
-- Name: COLUMN account_mail.password_set; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(password_set) ON TABLE music.account_mail TO app_user;

--
-- Name: COLUMN account_mail.updated_at; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(updated_at) ON TABLE music.account_mail TO app_user;

--
-- Name: TABLE account_mail; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.account_mail TO app_user;

--
-- Name: TABLE account_role; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,UPDATE ON TABLE music.account_role TO app_user;

--
-- Name: TABLE account_role_permission; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE ON TABLE music.account_role_permission TO app_user;

--
-- Name: TABLE account_role; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.account_role TO app_user;

--
-- Name: TABLE account_setting; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,UPDATE ON TABLE api.account_setting TO app_user;

--
-- Name: TABLE account_storage; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.account_storage TO app_user;
GRANT SELECT ON TABLE music.account_storage TO mamupload;

--
-- Name: COLUMN account_storage.account_id; Type: ACL; Schema: music; Owner: -
--

--
-- Name: COLUMN account_storage.kind; Type: ACL; Schema: music; Owner: -
--

--
-- Name: COLUMN account_storage.endpoint; Type: ACL; Schema: music; Owner: -
--

--
-- Name: COLUMN account_storage.region; Type: ACL; Schema: music; Owner: -
--

--
-- Name: COLUMN account_storage.bucket; Type: ACL; Schema: music; Owner: -
--

--
-- Name: COLUMN account_storage.base_path; Type: ACL; Schema: music; Owner: -
--

--
-- Name: COLUMN account_storage.public_base_url; Type: ACL; Schema: music; Owner: -
--

--
-- Name: COLUMN account_storage.notes; Type: ACL; Schema: music; Owner: -
--

--
-- Name: COLUMN account_storage.created_at; Type: ACL; Schema: music; Owner: -
--

--
-- Name: COLUMN account_storage.updated_at; Type: ACL; Schema: music; Owner: -
--

--
-- Name: TABLE account_storage; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.account_storage TO app_user;

--
-- Name: TABLE user_account; Type: ACL; Schema: music; Owner: -
--

GRANT DELETE ON TABLE music.user_account TO app_user;

--
-- Name: COLUMN user_account.id; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(id) ON TABLE music.user_account TO app_user;
GRANT SELECT(id) ON TABLE music.user_account TO mamupload;

--
-- Name: COLUMN user_account.account_id; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(account_id) ON TABLE music.user_account TO app_user;
GRANT SELECT(account_id) ON TABLE music.user_account TO mamupload;

--
-- Name: COLUMN user_account.email; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(email) ON TABLE music.user_account TO app_user;
GRANT SELECT(email) ON TABLE music.user_account TO mamupload;

--
-- Name: COLUMN user_account.created_at; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(created_at) ON TABLE music.user_account TO app_user;

--
-- Name: COLUMN user_account.role_id; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT(role_id),UPDATE(role_id) ON TABLE music.user_account TO app_user;

--
-- Name: TABLE account_user; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,DELETE,UPDATE ON TABLE api.account_user TO app_user;

--
-- Name: TABLE artist_member; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.artist_member TO app_user;

--
-- Name: TABLE ask_correction; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.ask_correction TO app_user;

--
-- Name: TABLE ask_correction; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.ask_correction TO app_user;

--
-- Name: TABLE ask_saved; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.ask_saved TO app_user;

--
-- Name: TABLE ask_saved; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.ask_saved TO app_user;

--
-- Name: TABLE change_log; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT ON TABLE music.change_log TO app_user;

--
-- Name: TABLE change_log; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.change_log TO app_user;

--
-- Name: TABLE contact_email; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.contact_email TO app_user;

--
-- Name: TABLE contact_organization; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.contact_organization TO app_user;

--
-- Name: TABLE contact_phone; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.contact_phone TO app_user;

--
-- Name: TABLE deleted_record; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.deleted_record TO app_user;

--
-- Name: TABLE document_expiring; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.document_expiring TO app_user;

--
-- Name: TABLE release_document; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.release_document TO app_user;

--
-- Name: TABLE transaction_document; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.transaction_document TO app_user;

--
-- Name: TABLE document_orphan; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,DELETE ON TABLE api.document_orphan TO app_user;

--
-- Name: TABLE document_usage; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.document_usage TO app_user;

--
-- Name: TABLE email_duplicate; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.email_duplicate TO app_user;

--
-- Name: TABLE file_unnamed; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.file_unnamed TO app_user;

--
-- Name: TABLE mail_sent; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT ON TABLE music.mail_sent TO app_user;
GRANT SELECT,INSERT ON TABLE music.mail_sent TO mamupload;

--
-- Name: TABLE mail_sent; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.mail_sent TO app_user;

--
-- Name: TABLE permission; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT ON TABLE music.permission TO app_user;

--
-- Name: TABLE permission; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.permission TO app_user;

--
-- Name: TABLE pitch_setting; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,UPDATE ON TABLE music.pitch_setting TO app_user;

--
-- Name: TABLE pitch_setting; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,UPDATE ON TABLE api.pitch_setting TO app_user;

--
-- Name: TABLE pro; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT ON TABLE music.pro TO app_user;

--
-- Name: TABLE pro; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.pro TO app_user;

--
-- Name: TABLE pro_territory; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT ON TABLE music.pro_territory TO app_user;

--
-- Name: TABLE pro_territory; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.pro_territory TO app_user;

--
-- Name: TABLE recording_cover; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.recording_cover TO app_user;

--
-- Name: TABLE recording_credit_display; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.recording_credit_display TO app_user;

--
-- Name: TABLE recording_unregistered; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.recording_unregistered TO app_user;

--
-- Name: TABLE role; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.role TO app_user;

--
-- Name: TABLE role_group; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.role_group TO app_user;

--
-- Name: TABLE role_group; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.role_group TO app_user;

--
-- Name: TABLE schema_type; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT ON TABLE music.schema_type TO app_user;

--
-- Name: TABLE vocabulary; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.vocabulary TO app_user;

--
-- Name: TABLE schema_type; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.schema_type TO app_user;

--
-- Name: TABLE site_account; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.site_account TO app_user;

--
-- Name: TABLE site_setting; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,UPDATE ON TABLE music.site_setting TO app_user;

--
-- Name: TABLE site_setting; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,UPDATE ON TABLE api.site_setting TO app_user;

--
-- Name: TABLE song_split_check; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.song_split_check TO app_user;
GRANT SELECT ON TABLE api.song_no_writers_check TO app_user;

--
-- Name: TABLE song_unregistered; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT ON TABLE api.song_unregistered TO app_user;

--
-- Name: TABLE statement; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE ON TABLE music.statement TO app_user;
GRANT SELECT ON TABLE music.statement TO mamupload;

--
-- Name: COLUMN statement.organization_id; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(organization_id) ON TABLE music.statement TO app_user;

--
-- Name: COLUMN statement.currency_code; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(currency_code) ON TABLE music.statement TO app_user;

--
-- Name: COLUMN statement.payout_amount; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(payout_amount) ON TABLE music.statement TO app_user;

--
-- Name: COLUMN statement.notes; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(notes) ON TABLE music.statement TO app_user;

--
-- Name: COLUMN statement.statement_date; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(statement_date) ON TABLE music.statement TO app_user;

--
-- Name: COLUMN statement.side; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(side) ON TABLE music.statement TO app_user;

--
-- Name: COLUMN statement.recipient_contact_id; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(recipient_contact_id) ON TABLE music.statement TO app_user;

--
-- Name: COLUMN statement.recipient_organization_id; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(recipient_organization_id) ON TABLE music.statement TO app_user;

--
-- Name: TABLE statement_line; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT ON TABLE music.statement_line TO app_user;

--
-- Name: COLUMN statement_line.song_id; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(song_id) ON TABLE music.statement_line TO app_user;

--
-- Name: COLUMN statement_line.match_method; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(match_method) ON TABLE music.statement_line TO app_user;

--
-- Name: COLUMN statement_line.recording_id; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(recording_id) ON TABLE music.statement_line TO app_user;

--
-- Name: COLUMN statement_line.release_id; Type: ACL; Schema: music; Owner: -
--

GRANT UPDATE(release_id) ON TABLE music.statement_line TO app_user;

--
-- Name: TABLE statement; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,DELETE,UPDATE ON TABLE api.statement TO app_user;

--
-- Name: TABLE statement_line; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,UPDATE ON TABLE api.statement_line TO app_user;

--
-- Name: TABLE user_preference; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,UPDATE ON TABLE music.user_preference TO app_user;

--
-- Name: TABLE user_preference; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,UPDATE ON TABLE api.user_preference TO app_user;

--
-- Name: TABLE vocabulary; Type: ACL; Schema: api; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE api.vocabulary TO app_user;

--
-- Name: SEQUENCE artist_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.artist_id_seq TO app_user;

--
-- Name: SEQUENCE ask_correction_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.ask_correction_id_seq TO app_user;

--
-- Name: SEQUENCE ask_saved_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.ask_saved_id_seq TO app_user;

--
-- Name: SEQUENCE asset_status_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.asset_status_id_seq TO app_user;

--
-- Name: SEQUENCE audio_file_type_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.audio_file_type_id_seq TO app_user;

--
-- Name: SEQUENCE contact_email_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.contact_email_id_seq TO app_user;

--
-- Name: SEQUENCE contact_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.contact_id_seq TO app_user;

--
-- Name: SEQUENCE contact_phone_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.contact_phone_id_seq TO app_user;

--
-- Name: SEQUENCE document_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.document_id_seq TO app_user;

--
-- Name: SEQUENCE document_type_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.document_type_id_seq TO app_user;

--
-- Name: SEQUENCE genre_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.genre_id_seq TO app_user;

--
-- Name: SEQUENCE instrument_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.instrument_id_seq TO app_user;

--
-- Name: SEQUENCE mood_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.mood_id_seq TO app_user;

--
-- Name: SEQUENCE organization_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.organization_id_seq TO app_user;

--
-- Name: TABLE slug_alias; Type: ACL; Schema: music; Owner: -
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE music.slug_alias TO app_user;

--
-- Name: SEQUENCE statement_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.statement_id_seq TO app_user;

--
-- Name: SEQUENCE statement_line_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.statement_line_id_seq TO app_user;

--
-- Name: SEQUENCE theme_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.theme_id_seq TO app_user;

--
-- Name: SEQUENCE transaction_category_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.transaction_category_id_seq TO app_user;

--
-- Name: SEQUENCE transaction_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.transaction_id_seq TO app_user;

--
-- Name: SEQUENCE transaction_split_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.transaction_split_id_seq TO app_user;

--
-- Name: SEQUENCE vocal_type_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.vocal_type_id_seq TO app_user;

--
-- Name: SEQUENCE website_id_seq; Type: ACL; Schema: music; Owner: -
--

GRANT USAGE ON SEQUENCE music.website_id_seq TO app_user;

--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: api; Owner: -
--

--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: music; Owner: -
--

--
-- PostgreSQL database dump complete
--

