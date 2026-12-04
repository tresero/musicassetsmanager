-- Websites (#90): each account's own list of sites, the recordings on each,
-- and the sites a user's new recordings start on.
BEGIN;
\ir setup.psql
SELECT plan(15);

SELECT tests.sign_in('a');
SELECT lives_ok($$INSERT INTO api.website (name, url)
                  VALUES ('Example Label', 'https://label.example.com'),
                         ('Example Library', 'https://library.example.com')$$,
                'a adds two websites');
SELECT throws_ok($$INSERT INTO api.website (name, url) VALUES ('Again', 'https://label.example.com')$$,
                 '23505', NULL, 'a website''s address is listed once per account');
SELECT throws_ok($$INSERT INTO api.website (name, url) VALUES ('Example label', 'https://other.example.com')$$,
                 '23505', NULL, 'and its name once, ignoring case');
SELECT throws_ok($$INSERT INTO api.website (name, url) VALUES ('No Scheme', 'label.example.org')$$,
                 '23514', NULL, 'an address starts with http:// or https://');

SELECT lives_ok(format($$UPDATE api.recording
                            SET website_ids = ARRAY(SELECT id FROM api.website ORDER BY name)
                          WHERE id = %s$$, tests.id('a_recording')),
                'a puts its recording on both websites');
SELECT is((SELECT website_names FROM api.recording WHERE id = tests.id('a_recording')),
          'Example Label, Example Library', 'the recording lists its websites by name');
SELECT is((SELECT recording_count FROM api.website WHERE name = 'Example Label'),
          1, 'each website counts its recordings');
SELECT results_eq($$SELECT row_label, op FROM api.change_log
                     WHERE table_name = 'recording_website' ORDER BY row_label$$,
                  $$VALUES ('Example Label', 'insert'), ('Example Library', 'insert')$$,
                  'the recording''s history names each website added');

SELECT lives_ok($$INSERT INTO api.user_preference (website_ids)
                  SELECT ARRAY(SELECT id FROM api.website WHERE name = 'Example Library')$$,
                'a picks a default website in My settings');
SELECT is(api.me()->>'websites',
          (SELECT format('[%s]', id) FROM api.website WHERE name = 'Example Library'),
          'api.me returns it for new recordings');

SELECT lives_ok($$DELETE FROM api.website WHERE name = 'Example Library'$$,
                'a deletes a website');
SELECT is((SELECT website_names FROM api.recording WHERE id = tests.id('a_recording')),
          'Example Label', 'it comes off the recordings that were on it');
SELECT is(api.me()->>'websites', '[]', 'and out of the default');

SELECT id AS label_site FROM api.website WHERE name = 'Example Label' \gset
SELECT tests.sign_in('b');
SELECT is_empty($$SELECT 1 FROM api.website$$, 'another account sees none of a''s websites');
SELECT throws_ok(format($$INSERT INTO music.recording_website (recording_id, website_id)
                          VALUES (%s, %s)$$, tests.id('b_recording'), :label_site),
                 '42501', NULL, 'nor can it put its recording on one of them');

SELECT * FROM finish();
ROLLBACK;
