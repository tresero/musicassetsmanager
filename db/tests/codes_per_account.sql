-- ISRCs and ISWCs per account (#75): two accounts can each hold the same
-- codes, as when two companies license the same recording; within one
-- account a code is on one record, and a duplicate names its constraint so
-- the form marks the field.
BEGIN;
\ir setup.psql
SELECT plan(12);

SELECT tests.sign_in('a');
SELECT lives_ok($$UPDATE music.recording SET isrc = 'USABC2600001' WHERE id = tests.id('a_recording')$$,
                'a gives its recording an ISRC');
SELECT lives_ok($$UPDATE api.recording SET other_isrcs = ARRAY['USABC2600002'] WHERE id = tests.id('a_recording')$$,
                'and another ISRC');
SELECT lives_ok($$UPDATE music.song SET iswc = 'T0345246801' WHERE id = tests.id('a_song')$$,
                'a gives its song an ISWC');

SELECT tests.sign_in('b');
SELECT lives_ok($$UPDATE music.recording SET isrc = 'USABC2600001' WHERE id = tests.id('b_recording')$$,
                'b can give its recording the ISRC a has');
SELECT lives_ok($$UPDATE api.recording SET other_isrcs = ARRAY['USABC2600002'] WHERE id = tests.id('b_recording')$$,
                'and the other ISRC a has');
SELECT is((SELECT other_isrcs FROM api.recording WHERE id = tests.id('b_recording')), ARRAY['USABC2600002'],
          'b''s recording keeps that other ISRC');
SELECT lives_ok($$UPDATE music.song SET iswc = 'T0345246801' WHERE id = tests.id('b_song')$$,
                'b can give its song the ISWC a has');

INSERT INTO music.recording (account_id, title)
  SELECT account_id, 'B Second' FROM tests.account WHERE key = 'b';
INSERT INTO music.song (account_id, title)
  SELECT account_id, 'B Second' FROM tests.account WHERE key = 'b';
SELECT throws_ok($$UPDATE music.recording SET isrc = 'USABC2600001' WHERE title = 'B Second'$$,
                 '23505', 'duplicate key value violates unique constraint "recording_isrc_key"',
                 'within b, a second recording can''t have the same ISRC');
SELECT throws_ok($$UPDATE api.recording SET other_isrcs = ARRAY['USABC2600002'] WHERE title = 'B Second'$$,
                 '23505', 'duplicate key value violates unique constraint "recording_isrc_unique"',
                 'nor the same other ISRC, and saying so rather than dropping it');
SELECT throws_ok($$UPDATE music.recording SET isrc = 'USABC2600002' WHERE title = 'B Second'$$,
                 '23505', NULL,
                 'nor make another recording''s other ISRC its own');
SELECT throws_ok($$UPDATE music.song SET iswc = 'T0345246801' WHERE title = 'B Second'$$,
                 '23505', 'duplicate key value violates unique constraint "song_iswc_key"',
                 'within b, a second song can''t have the same ISWC');

SELECT tests.sign_in('a');
SELECT results_eq($$SELECT isrc::text, other_isrcs FROM api.recording WHERE id = tests.id('a_recording')$$,
                  $$VALUES ('USABC2600001', ARRAY['USABC2600002'])$$,
                  'a''s codes are unchanged');

SELECT * FROM finish();
ROLLBACK;
