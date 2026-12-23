import { describe, expect, test } from 'vitest';
import {
  tableOf, sortRows, totalOf, toCsv, csvName, isFree, byPrice, priceLabel, askError, modelNow,
} from './answer';

const result = (columns, rows) => ({ columns, rows, truncated: false });

describe('tableOf', () => {
  test('numbers in a column named for money are money, other numbers are numbers', () => {
    const { columns } = tableOf(result(['title', 'amount_converted', 'plays', 'total_royalties'],
      [['A', 1.5, 3, -2], ['B', -0.25, 4, 1]]));
    expect(columns.map((c) => c.type)).toEqual(['text', 'money', 'number', 'money']);
  });

  test('ISO dates are dates; a column with blanks keeps the type of its values', () => {
    const { columns } = tableOf(result(['statement_date', 'n'], [['2026-12-14', null], [null, 2]]));
    expect(columns.map((c) => c.type)).toEqual(['date', 'number']);
  });

  test('two columns with one name stay apart, and objects show as JSON', () => {
    const { columns, rows } = tableOf(result(['name', 'name'], [['a', { x: 1 }]]));
    expect(columns.map((c) => c.key)).toEqual(['c0', 'c1']);
    expect(rows[0]).toEqual({ c0: 'a', c1: '{"x":1}' });
  });
});

describe('sortRows and totalOf', () => {
  const rows = [{ c0: 'b', c1: 2 }, { c0: 'a', c1: null }, { c0: 'c', c1: -1 }];

  test('sorts either way, blanks last', () => {
    expect(sortRows(rows, 'c1', 'asc').map((r) => r.c0)).toEqual(['c', 'b', 'a']);
    expect(sortRows(rows, 'c1', 'desc').map((r) => r.c0)).toEqual(['b', 'c', 'a']);
    expect(sortRows(rows, 'c0', 'desc').map((r) => r.c0)).toEqual(['c', 'b', 'a']);
  });

  test('totals keep negative lines and skip blanks, without float dust', () => {
    expect(totalOf([{ c: 0.1 }, { c: 0.2 }, { c: -0.05 }, { c: null }], 'c')).toBe(0.25);
  });
});

describe('toCsv', () => {
  test('quotes what needs quoting and leaves blanks empty', () => {
    const { columns, rows } = tableOf(result(['title', 'note', 'n'],
      [['Say "hi"', 'a, b', 1], ['x', null, null]]));
    expect(toCsv(columns, rows)).toBe('title,note,n\r\n"Say ""hi""","a, b",1\r\nx,,\r\n');
  });

  test('a cell starting like a formula is kept as text', () => {
    const { columns, rows } = tableOf(result(['t'], [['=SUM(A1)']]));
    expect(toCsv(columns, rows)).toBe("t\r\n'=SUM(A1)\r\n");
  });
});

test('csvName makes a file name from the question', () => {
  expect(csvName('Royalties by payer, last year?')).toBe('royalties-by-payer-last-year.csv');
  expect(csvName('???')).toBe('answer.csv');
});

describe('models', () => {
  const free = { id: 'f', name: 'F', in: 0, out: 0 };
  const paid = { id: 'p', name: 'P', in: 5, out: 25 };

  test('free models come first', () => {
    expect(isFree(free)).toBe(true);
    expect(byPrice([paid, free])).toEqual({ free: [free], paid: [paid] });
  });

  test('a paid model shows its price and about what a question costs', () => {
    expect(priceLabel(free)).toBe('Free');
    expect(priceLabel(paid)).toBe('$5 in / $25 out per million tokens · about $0.15 a question');
  });

  test('a remembered model no longer offered falls back to the default', () => {
    expect(modelNow([free, paid], 'p', 'f')).toBe('p');
    expect(modelNow([free, paid], 'gone', 'f')).toBe('f');
  });
});

describe('askError', () => {
  test('uses ask-db\'s message and its explanation', () => {
    expect(askError(400, { error: 'The query failed.', answer: 'No column x.' }))
      .toBe('The query failed. No column x.');
  });

  test('a refused sign-in says to sign in again', () => {
    expect(askError(401, {})).toMatch(/sign in again/i);
  });

  test('says what failed when ask-db gives nothing', () => {
    expect(askError(502, null)).toBe("The question service didn't answer (502).");
  });
});
