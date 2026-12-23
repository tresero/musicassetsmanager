import { SESSION_EXPIRED } from '../session';

// What the Ask page (AskPage.jsx) does with ask-db's answers and its list of
// models, kept apart from the page so it can be tested.

const MONEY = /(^|_)(amount|amounts|royalty|royalties|income|expense|expenses|profit|total|totals|earned|spent|net|paid|payout|cost|costs|converted)($|_)/i;
const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;

const present = (v) => v !== null && v !== undefined;

// The table for an answer: each column's type from its values (money when the
// name says so), keyed by position, since two columns can share a name.
export const tableOf = ({ columns, rows }) => {
  const cols = columns.map((label, i) => {
    const values = rows.map((row) => row[i]).filter(present);
    let type = 'text';
    if (values.length && values.every((v) => typeof v === 'number')) {
      type = MONEY.test(label) ? 'money' : 'number';
    } else if (values.length && values.every((v) => typeof v === 'string' && ISO_DATE.test(v))) {
      type = 'date';
    }
    return { key: `c${i}`, label, type };
  });
  const out = rows.map((row) => Object.fromEntries(row.map((v, i) =>
    [`c${i}`, present(v) && typeof v === 'object' ? JSON.stringify(v) : v])));
  return { columns: cols, rows: out };
};

// Rows sorted on one column; blanks go last whichever way.
export const sortRows = (rows, key, order) => {
  const sign = order === 'desc' ? -1 : 1;
  return [...rows].sort((a, b) => {
    const x = a[key];
    const y = b[key];
    if (!present(x)) return present(y) ? 1 : 0;
    if (!present(y)) return -1;
    if (typeof x === 'number' && typeof y === 'number') return sign * (x - y);
    return sign * String(x).localeCompare(String(y), undefined, { numeric: true });
  });
};

// The sum of a column, negative lines included, rounded clear of float error.
export const totalOf = (rows, key) =>
  Math.round(rows.reduce((s, r) => s + (typeof r[key] === 'number' ? r[key] : 0), 0) * 1e8) / 1e8;

const csvCell = (v) => {
  if (!present(v)) return '';
  let s = String(v);
  if (typeof v === 'string' && /^[=+\-@]/.test(s)) s = `'${s}`;
  return /[",\r\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
};

// The answer as CSV, with a cell that starts like a spreadsheet formula kept
// as text.
export const toCsv = (columns, rows) =>
  [columns.map((c) => csvCell(c.label)), ...rows.map((r) => columns.map((c) => csvCell(r[c.key])))]
    .map((line) => `${line.join(',')}\r\n`).join('');

export const csvName = (question) =>
  `${question.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 60) || 'answer'}.csv`;

// Models, as ask-db lists them at /ask/models: in and out are dollars per
// million tokens.
export const isFree = (m) => m.in === 0 && m.out === 0;
export const byPrice = (models) => ({ free: models.filter(isFree), paid: models.filter((m) => !isFree(m)) });
const dollars = (n) => (n >= 1 ? `$${n.toFixed(2).replace(/\.00$/, '')}` : `$${n.toPrecision(2)}`);
// A question has used about 20,000 tokens in and 2,000 out.
const perQuestion = (m) => (20000 * m.in + 2000 * m.out) / 1e6;
export const priceLabel = (m) => (isFree(m) ? 'Free'
  : `${dollars(m.in)} in / ${dollars(m.out)} out per million tokens · about ${dollars(perQuestion(m))} a question`);

// The model the next question uses: the one picked, while ask-db still offers
// it, else ask-db's default.
export const modelNow = (models, picked, fallback) =>
  (models.some((m) => m.id === picked) ? picked : fallback);

// What to show when ask-db refuses or fails.
export const askError = (status, json) => {
  if (status === 401) return SESSION_EXPIRED;
  const detail = typeof json?.answer === 'string' && json.answer ? ` ${json.answer}` : '';
  return (json?.error || `The question service didn't answer (${status}).`) + detail;
};
