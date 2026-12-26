-- Change history (#78): music.log_change, api.change_log, api.deleted_record.
BEGIN;
\ir setup.psql
SELECT plan(18);

SELECT tests.sign_in('a');

-- A form save that changes nothing leaves nothing.
SELECT lives_ok(format('UPDATE api.song SET title = title WHERE id = %s', tests.id('a_song')),
                'a saves its song unchanged');
SELECT is_empty($$SELECT 1 FROM api.change_log WHERE changed_by = 'a@example.com'$$,
                'an unchanged save is not logged');

-- A changed share is one entry holding only the share.
SELECT lives_ok(format($$UPDATE api.song s
                            SET writers = (SELECT jsonb_agg(x || '{"share": 60}')
                                             FROM jsonb_array_elements(s.writers) x)
                          WHERE id = %s$$, tests.id('a_song')),
                'a changes a writer share');
SELECT results_eq($$SELECT table_name, row_label, op, old_values, new_values
                      FROM api.change_log WHERE changed_by = 'a@example.com'$$,
                  $$VALUES ('song_writer', 'Ada Example', 'update',
                            '{"share": 100.0000}'::jsonb, '{"share": 60.0000}'::jsonb)$$,
                  'the change is logged with the writer''s name, before and after');

-- Nobody writes the log through the app.
SELECT throws_ok($$INSERT INTO api.change_log (record_type) VALUES ('song')$$, '42501', NULL,
                 'a cannot add to its history through the API');
SELECT throws_ok($$DELETE FROM music.change_log$$, '42501', NULL,
                 'a cannot delete its history');

-- A deleted song is listed with the writer its delete took with it.
SELECT lives_ok(format($$INSERT INTO api.song (title, writers)
                          VALUES ('Gone Song', '[{"contact_id": %s, "role_id": %s, "share": 100}]')$$,
                       tests.id('a_contact'), (SELECT id FROM music.role WHERE ddex_code = 'Composer')),
                'a adds a song with a writer');
SELECT lives_ok($$DELETE FROM api.song WHERE title = 'Gone Song'$$, 'a deletes it');
SELECT results_eq($$SELECT record_label, deleted_by, child_rows->0->>'row_label'
                      FROM api.deleted_record$$,
                  $$VALUES ('Gone Song', 'a@example.com', 'Ada Example')$$,
                  'Deleted records lists the song, who deleted it, and its writer');

-- A fix made outside the app is logged with no user.
SELECT tests.sign_out();
UPDATE music.song SET notes = 'Fixed by hand' WHERE id = tests.id('a_song');
SELECT results_eq($$SELECT changed_by, record_label FROM api.change_log
                     WHERE table_name = 'song' AND op = 'update'$$,
                  $$VALUES ('Outside the app', 'A Song')$$,
                  'a change in SQL is logged as made outside the app');

-- Every table holding a record's rows is logged. Money tables are not.
SELECT is_empty($$
  SELECT c.relname FROM pg_class c
   WHERE c.relnamespace = 'music'::regnamespace AND c.relkind = 'r'
     AND (c.relname IN ('song', 'recording', 'release', 'contact', 'organization', 'artist')
          OR EXISTS (SELECT 1 FROM pg_attribute a
                      WHERE a.attrelid = c.oid AND NOT a.attisdropped
                        AND a.attname IN ('song_id', 'recording_id', 'release_id', 'artist_id',
                                          'credit_id', 'contact_id', 'organization_id')))
     AND c.relname NOT IN ('statement', 'statement_line', 'transaction', 'transaction_split',
                           'transaction_document', 'change_log')
     AND NOT EXISTS (SELECT 1 FROM pg_trigger t
                      WHERE t.tgrelid = c.oid AND t.tgname = 'change_log_delete')$$,
  'every table holding a song''s, recording''s, release''s, person''s, company''s or artist''s rows is logged');

-- Deleting an account works and takes its history with it (#80), though its
-- song is on a recording, and statement lines and a transaction are matched
-- to its song, recording and release.
INSERT INTO music.statement (account_id, organization_id, currency_code, mapping, file_name, side,
                             storage_kind, storage_uri, sha256, statement_date, recipient_organization_id)
SELECT account_id, tests.id('a_organization'), 'USD', '{}', v.file_name, v.side, 's3', 'statements/' || v.file_name,
       repeat(v.hex, 64), '2026-01-01', tests.id('a_organization')
  FROM tests.account, (VALUES ('a.csv', 'publishing', 'a'), ('a-master.csv', 'master', 'b')) v (file_name, side, hex)
 WHERE key = 'a';
INSERT INTO music.statement_line (statement_id, row_number, data, amount, song_id, recording_id, release_id, match_method)
SELECT s.id, v.n, '{}', 1, v.song_id, v.recording_id, v.release_id, v.method
  FROM music.statement s
  JOIN (VALUES ('a.csv', 1, tests.id('a_song'), NULL::integer, NULL::integer, 'iswc'),
               ('a-master.csv', 1, NULL, tests.id('a_recording'), NULL, 'isrc'),
               ('a-master.csv', 2, NULL, NULL, tests.id('a_release'), 'upc'))
       v (file_name, n, song_id, recording_id, release_id, method) ON v.file_name = s.file_name;
INSERT INTO music.transaction_category (account_id, name)
SELECT account_id, 'Mastering' FROM tests.account WHERE key = 'a';
INSERT INTO music.transaction (account_id, kind, transaction_date, category_id, description,
                               currency_code, amount, account_amount)
SELECT account_id, 'expense', '2026-01-02', id, 'Mastering', 'USD', -100, -100
  FROM music.transaction_category WHERE name = 'Mastering';
INSERT INTO music.transaction_split (transaction_id, song_id, recording_id, release_id)
SELECT t.id, v.song_id, v.recording_id, v.release_id
  FROM music.transaction t,
       (VALUES (tests.id('a_song'), NULL::integer, NULL::integer),
               (NULL, tests.id('a_recording'), NULL),
               (NULL, NULL, tests.id('a_release'))) v (song_id, recording_id, release_id)
 WHERE t.description = 'Mastering';

SELECT throws_ok($$DELETE FROM music.song WHERE id = tests.id('a_song')$$, '23503', NULL,
                 'while its account is there, a song in use is still refused');
-- As the app does it: the site admin deletes the account from Settings, Accounts.
UPDATE music.user_account SET is_site_admin = true
 WHERE id = (SELECT user_id FROM tests.account WHERE key = 'b');
SELECT tests.sign_in('b');
SELECT lives_ok($$DELETE FROM api.site_account WHERE id = (SELECT account_id FROM tests.account WHERE key = 'a')$$,
                'the site admin can delete account a');
SELECT tests.sign_out();
SELECT lives_ok('SET CONSTRAINTS ALL IMMEDIATE', 'and nothing is left pointing at its rows');
SELECT is_empty($$SELECT 1 FROM music.change_log
                   WHERE account_id = (SELECT account_id FROM tests.account WHERE key = 'a')$$,
                'its history went with it');
SELECT is_empty($$SELECT 1 FROM music.statement_line l JOIN music.statement s ON s.id = l.statement_id
                   WHERE s.file_name IN ('a.csv', 'a-master.csv')
                   UNION ALL
                  SELECT 1 FROM music.transaction_split sp JOIN music.transaction t ON t.id = sp.transaction_id
                   WHERE t.description = 'Mastering'$$,
                'and so did its statement lines and transactions');

SELECT lives_ok($$DELETE FROM music.account WHERE id = (SELECT account_id FROM tests.account WHERE key = 'b')$$,
                'account b, with no song on a recording, can be deleted');
SELECT is_empty($$SELECT 1 FROM music.change_log
                   WHERE account_id = (SELECT account_id FROM tests.account WHERE key = 'b')$$,
                'b''s history went with it');

SELECT * FROM finish();
ROLLBACK;
