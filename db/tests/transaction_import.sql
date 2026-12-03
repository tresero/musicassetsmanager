-- Imported transactions keep the row they came from: typed columns for
-- totals, the original row in imported_data, unchanged by later edits.
BEGIN;
\ir setup.psql
SELECT plan(6);

SELECT tests.sign_in('a');
INSERT INTO api.transaction_category (name) VALUES ('Mastering');

INSERT INTO api.transaction (kind, transaction_date, category_id, description, amount, imported_data)
SELECT 'expense', '2020-03-01', id, 'Mastering, two songs', -150,
       '{"Date": "3/1/2020", "Item": "Mastering, two songs", "Amount": "-150.00"}'
  FROM api.transaction_category WHERE name = 'Mastering';

SELECT is((SELECT imported_data->>'Amount' FROM api.transaction WHERE description = 'Mastering, two songs'),
          '-150.00', 'an imported transaction keeps its original row');
SELECT is((SELECT account_amount FROM api.transaction WHERE description = 'Mastering, two songs'),
          -150::numeric, 'and its typed amount, for totals');

UPDATE api.transaction SET description = 'Mastering', imported_data = '{"Item": "changed"}'
 WHERE description = 'Mastering, two songs';
SELECT is((SELECT imported_data->>'Item' FROM api.transaction WHERE description = 'Mastering'),
          'Mastering, two songs', 'editing the transaction leaves the original row as imported');

INSERT INTO api.transaction (kind, transaction_date, category_id, description, amount)
SELECT 'income', '2020-04-01', id, 'Sync fee', 500
  FROM api.transaction_category WHERE name = 'Mastering';
SELECT is((SELECT imported_data FROM api.transaction WHERE description = 'Sync fee'),
          NULL, 'a transaction entered by hand has no original row');

SELECT throws_ok(
  $$UPDATE music.transaction SET imported_data = '["not", "a", "row"]' WHERE description = 'Sync fee'$$,
  '23514', NULL, 'the original row is a JSON object');

SELECT tests.sign_in('b');
SELECT is_empty($$SELECT 1 FROM api.transaction WHERE imported_data IS NOT NULL$$,
                'another account sees none of them');

SELECT * FROM finish();
ROLLBACK;
