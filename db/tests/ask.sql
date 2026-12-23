-- ask-db (#71): a question's query runs read-only as the signed-in user,
-- sees only their account, can't change who is asking, and gets a time
-- limit. Saved questions and corrections belong to one account.
-- The checks that write come first: once the transaction is read-only it
-- stays so.
BEGIN;
\ir setup.psql
SELECT plan(20);

SELECT ok(has_function_privilege('authenticator', 'pg_catalog.set_config(text,text,boolean)', 'EXECUTE'),
          'PostgREST''s login role keeps set_config()');
SELECT ok(NOT has_function_privilege('app_user', 'pg_catalog.set_config(text,text,boolean)', 'EXECUTE')
          AND NOT has_function_privilege('web_anon', 'pg_catalog.set_config(text,text,boolean)', 'EXECUTE')
          AND NOT has_function_privilege('mamupload', 'pg_catalog.set_config(text,text,boolean)', 'EXECUTE'),
          'no other role may call it');

SELECT tests.sign_in('a');
SELECT throws_ok($$SELECT api.ask_run('select 1 as one')$$, '25006', NULL,
                 'ask_run refuses a read-write transaction');
SELECT throws_ok($$SELECT set_config('request.jwt.claims', '{}', true)$$, '42501', NULL,
                 'a signed-in user can''t call set_config()');

SELECT lives_ok(format($$INSERT INTO api.ask_saved (name, question, query)
                         VALUES ('Our song', 'which song is ours', 'select id from song where id = %s')$$,
                       tests.id('a_song')),
                'a saves a question');
SELECT is((SELECT saved_by FROM api.ask_saved WHERE name = 'Our song'),
          (SELECT user_id FROM tests.account WHERE key = 'a'), 'a saved question records who saved it');
SELECT throws_ok($$INSERT INTO api.ask_saved (name, query) VALUES ('  ', 'select 1')$$,
                 '23514', NULL, 'a saved question needs a name');
SELECT lives_ok($$INSERT INTO api.ask_correction (note, question)
                  VALUES ('A cover is a recording, not a song.', 'how many covers')$$,
                'a adds a correction');
SELECT is(api.ask_notes()::jsonb, '["A cover is a recording, not a song."]',
          'ask_notes gives the model the active corrections');
SELECT lives_ok($$UPDATE api.ask_correction SET active = false$$, 'a turns it off');
SELECT is(api.ask_notes()::jsonb, '[]', 'and the model no longer gets it');

SELECT ok((SELECT bool_and(t ->> 'name' NOT IN ('ask_saved', 'ask_correction', 'account_user', 'account_invite',
                                                'account_mail', 'account_storage', 'site_account', 'user_preference'))
             FROM json_array_elements(api.ask_schema()) t),
          'ask_schema leaves out users, keys, settings, saved questions and corrections');
SELECT ok((SELECT t ->> 'comment' IS NOT NULL FROM json_array_elements(api.ask_schema()) t WHERE t ->> 'name' = 'statement'),
          'ask_schema gives the descriptions');
SELECT todo('#71: the catalog views are not described yet', 1);
SELECT ok((SELECT t ->> 'comment' IS NOT NULL FROM json_array_elements(api.ask_schema()) t WHERE t ->> 'name' = 'song'),
          'ask_schema describes the catalog views');

SELECT tests.sign_in('b');
SELECT is_empty($$SELECT 1 FROM api.ask_saved UNION ALL SELECT 1 FROM api.ask_correction$$,
                'another account sees none of a''s saved questions or corrections');

SELECT tests.sign_out();
SELECT set_config('request.path', '/rpc/ask_run', true);
SET LOCAL ROLE web_anon;
SELECT api.pre_request();
SELECT is(current_setting('statement_timeout'), '15s', 'pre_request gives ask_run a 15-second limit, signed in or not');
RESET ROLE;
SELECT set_config('statement_timeout', '0', true);

-- Read-only from here, as PostgREST runs ask_run.
SELECT tests.sign_in('a');
SET TRANSACTION READ ONLY;
SELECT is((api.ask_run(format('select id from song where id in (%s, %s)', tests.id('a_song'), tests.id('b_song'))) -> 'rows')::jsonb,
          format('[[%s]]', tests.id('a_song'))::jsonb, 'a question sees only its account''s rows');
SELECT is((api.ask_run('select {{n}}::int * 2 as x', '{"n": 21}') -> 'rows')::jsonb, '[[42]]',
          'settings fill placeholders');
SELECT throws_ok($$SELECT api.ask_run($q$select set_config('request.jwt.claims', '{}', true)$q$)$$, '42501', NULL,
                 'a query can''t call set_config()');
SELECT throws_ok($$SELECT api.ask_run('select 1; select 2')$$, '42601', NULL, 'one statement only');

SELECT * FROM finish();
ROLLBACK;
