-- A separate fixed check for songs without writers (#64).
BEGIN;
\ir setup.psql
SELECT plan(1);

DO $$
DECLARE
  account uuid := (SELECT account_id FROM tests.account WHERE key = 'a');
  composer integer := (SELECT id FROM music.role WHERE ddex_code = 'Composer');
  id_zero integer;
  id_99 integer;
  id_100 integer;
BEGIN
  INSERT INTO music.song (account_id, title) VALUES (account, 'No writers');
  INSERT INTO music.song (account_id, title, public_domain_p)
  VALUES (account, 'Public domain without writers', true);
  INSERT INTO music.song (account_id, title) VALUES (account, 'Zero share') RETURNING id INTO id_zero;
  INSERT INTO music.song (account_id, title) VALUES (account, 'Ninety-nine share') RETURNING id INTO id_99;
  INSERT INTO music.song (account_id, title) VALUES (account, 'One hundred share') RETURNING id INTO id_100;
  INSERT INTO music.song_writer (song_id, contact_id, role_id, share, controlled)
  VALUES (id_zero, tests.id('a_contact'), composer, 0, true),
         (id_99, tests.id('a_contact'), composer, 99, true),
         (id_100, tests.id('a_contact'), composer, 100, true);
END $$;

SELECT tests.sign_in('a');
SELECT results_eq(
  $$SELECT title FROM api.song_no_writers_check ORDER BY title$$,
  $$VALUES ('No writers')$$,
  'only the song without writer rows is listed');

SELECT * FROM finish();
ROLLBACK;
