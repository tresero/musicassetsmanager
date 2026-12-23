import { useEffect, useMemo, useState } from 'react';
import { Confirm, Title, downloadCSV, useDataProvider } from 'react-admin';
import {
  Alert, Box, Button, Card, CardContent, IconButton, Stack, Table, TableBody, TableCell, TableContainer,
  TableFooter, TableHead, TableRow, TableSortLabel, TextField, Tooltip, Typography,
} from '@mui/material';
import AskIcon from '@mui/icons-material/QuestionAnswer';
import DeleteIcon from '@mui/icons-material/Delete';
import DownloadIcon from '@mui/icons-material/Download';
import RunIcon from '@mui/icons-material/PlayArrow';
import SaveIcon from '@mui/icons-material/Save';
import { useAccountCurrency, useCan } from '../permissions';
import { rpc } from '../rpc';
import { askError, csvName, sortRows, tableOf, toCsv, totalOf } from './answer';
import { ModelPicker } from './ModelPicker';
import { CorrectionBox, CorrectionList } from './Corrections';
import { useCorrections, useModels } from './hooks';

// Ask (#71): a question about the catalog and royalties in plain English.
// ask-db (github.com/tresero/ask-db, at /ask; Caddy names this app) has the
// model picked write a query, runs it as the person signed in, so it sees
// only their account and what their role may read, and returns the answer
// with its rows. A saved question runs its query again with api.ask_run: no
// AI and no cost. A correction written under a wrong answer is sent with
// every question after (Corrections.jsx). The page is at /questions because
// /ask is ask-db's own address.

const EXAMPLES = [
  'Royalties by payer last year',
  'Which songs earned the most this year?',
  'Songs with no recording',
  'What did we spend on each recording?',
];

const askDb = async (question, model) => {
  const res = await fetch('/ask', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${localStorage.getItem('token')}`,
    },
    body: JSON.stringify({ question, ...(model ? { model } : {}) }),
  });
  const json = await res.json().catch(() => null);
  if (!res.ok) throw new Error(askError(res.status, json));
  return json;
};

const AnswerTable = ({ columns, rows, name }) => {
  const currency = useAccountCurrency();
  const [sort, setSort] = useState({ key: null, order: 'asc' });
  const shown = useMemo(() => (sort.key ? sortRows(rows, sort.key, sort.order) : rows), [rows, sort]);
  const money = (v) => {
    const small = v !== 0 && Math.abs(v) < 1;
    return v.toLocaleString(undefined, {
      style: 'currency', currency, minimumFractionDigits: 2, maximumFractionDigits: small ? 4 : 2,
    });
  };
  const show = (c, v) => {
    if (v === null || v === undefined) return '';
    if (c.type === 'money') return money(v);
    if (c.type === 'number') return v.toLocaleString();
    if (c.type === 'date') return new Date(`${v}T00:00:00`).toLocaleDateString();
    return String(v);
  };
  const numeric = (c) => c.type === 'money' || c.type === 'number';
  const totals = columns.some((c) => c.type === 'money') && rows.length > 1;
  const by = (key) => setSort((s) => ({ key, order: s.key === key && s.order === 'asc' ? 'desc' : 'asc' }));
  return (
    <Stack spacing={1}>
      <TableContainer sx={{ maxHeight: 560, border: 1, borderColor: 'divider', borderRadius: 1 }}>
        <Table size="small" stickyHeader>
          <TableHead>
            <TableRow>
              {columns.map((c) => (
                <TableCell key={c.key} align={numeric(c) ? 'right' : 'left'}
                  sortDirection={sort.key === c.key ? sort.order : false}>
                  <TableSortLabel active={sort.key === c.key} direction={sort.key === c.key ? sort.order : 'asc'}
                    onClick={() => by(c.key)}>{c.label}</TableSortLabel>
                </TableCell>
              ))}
            </TableRow>
          </TableHead>
          <TableBody>
            {shown.map((r, i) => (
              <TableRow key={i} hover>
                {columns.map((c) => (
                  <TableCell key={c.key} align={numeric(c) ? 'right' : 'left'}
                    sx={{ whiteSpace: numeric(c) || c.type === 'date' ? 'nowrap' : 'normal' }}>
                    {show(c, r[c.key])}
                  </TableCell>
                ))}
              </TableRow>
            ))}
          </TableBody>
          {totals && (
            <TableFooter>
              <TableRow>
                {columns.map((c, i) => (
                  <TableCell key={c.key} align={numeric(c) ? 'right' : 'left'}
                    sx={{ fontWeight: 'bold', color: 'text.primary', whiteSpace: 'nowrap' }}>
                    {c.type === 'money' ? money(totalOf(rows, c.key)) : i === 0 ? 'Total' : ''}
                  </TableCell>
                ))}
              </TableRow>
            </TableFooter>
          )}
        </Table>
      </TableContainer>
      <Box>
        <Button size="small" startIcon={<DownloadIcon />}
          onClick={() => downloadCSV(toCsv(columns, rows), csvName(name).replace(/\.csv$/, ''))}>
          Download as CSV
        </Button>
      </Box>
    </Stack>
  );
};

export const AskPage = () => {
  const dataProvider = useDataProvider();
  const canSave = useCan('catalog.edit');
  const canDelete = useCan('catalog.delete');
  const [question, setQuestion] = useState('');
  const [asked, setAsked] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);
  const [answer, setAnswer] = useState(null);
  const [saved, setSaved] = useState([]);
  const [saveName, setSaveName] = useState('');
  const [savedOne, setSavedOne] = useState(false);
  const [deleting, setDeleting] = useState(null);
  // The last question the AI was asked (not a saved one run again): what a
  // correction is written under.
  const [aiQuestion, setAiQuestion] = useState('');
  const models = useModels();
  const corrections = useCorrections();

  const loadSaved = () => dataProvider.getList('ask_saved', {
    pagination: { page: 1, perPage: 500 }, sort: { field: 'name', order: 'ASC' }, filter: {},
  }).then(({ data }) => setSaved(data)).catch((e) => setError(e.message));
  // eslint-disable-next-line react-hooks/exhaustive-deps
  useEffect(() => { loadSaved(); }, [dataProvider]);

  const ask = async (q = question) => {
    const text = q.trim();
    if (!text || busy) return;
    setQuestion(text);
    setBusy(true); setError(null); setAnswer(null); setSavedOne(false); setAiQuestion(text);
    try {
      const a = await askDb(text, models.current);
      setAnswer(a); setAsked(text); setSaveName(text);
    } catch (e) {
      setError(e.message);
    } finally {
      setBusy(false);
    }
  };

  const runSaved = async (s) => {
    setBusy(true); setError(null); setAnswer(null); setSavedOne(true); setAiQuestion('');
    try {
      const r = await rpc('ask_run', { query: s.query, settings: s.settings ?? {} });
      setAnswer({ ...r, query: s.query, settings: s.settings ?? {} });
      setAsked(s.name); setQuestion(s.question ?? '');
    } catch (e) {
      setError(e.message);
    } finally {
      setBusy(false);
    }
  };

  const save = async () => {
    if (!answer || !saveName.trim()) return;
    try {
      await dataProvider.create('ask_saved', {
        data: { name: saveName.trim(), question: asked, query: answer.query, settings: answer.settings ?? {} },
      });
      setSavedOne(true);
      loadSaved();
    } catch (e) {
      setError(e.message);
    }
  };

  const remove = async () => {
    const s = deleting;
    setDeleting(null);
    try {
      await dataProvider.delete('ask_saved', { id: s.id, previousData: s });
      loadSaved();
    } catch (e) {
      setError(e.message);
    }
  };

  const table = useMemo(() => (answer ? tableOf(answer) : null), [answer]);

  return (
    <Stack spacing={2} sx={{ py: 2 }}>
      <Title title="Ask" />
      <Box>
        <Typography variant="h5">Ask</Typography>
        <Typography variant="body2" color="text.secondary" sx={{ maxWidth: 900 }}>
          A question about the catalog and royalties in plain English. The AI model you pick writes the query and it
          runs as you, in your account, seeing only what your role may see. A question takes up to a minute; a saved
          question runs again free. Cheaper and free models get more questions wrong: check the query. When it gets
          something wrong, say so under the answer: the AI reads your corrections with every question.
        </Typography>
      </Box>

      <Card><CardContent>
        <Stack spacing={2}>
          <TextField multiline minRows={2} value={question} placeholder={EXAMPLES[0]}
            slotProps={{ htmlInput: { maxLength: 2000 } }}
            onChange={(e) => setQuestion(e.target.value)}
            onKeyDown={(e) => { if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); ask(); } }} />
          <ModelPicker models={models.models} current={models.current} fallback={models.fallback}
            onPick={models.pick} disabled={busy} />
          {models.error && (
            <Typography variant="caption" color="text.secondary">{models.error} Questions use the default model.</Typography>
          )}
          <Stack direction="row" spacing={1} useFlexGap sx={{ flexWrap: 'wrap', alignItems: 'center' }}>
            <Button variant="contained" startIcon={<AskIcon />} onClick={() => ask()} disabled={busy || !question.trim()}>
              {busy ? 'Working on it…' : 'Ask'}
            </Button>
            {EXAMPLES.map((q) => (
              <Button key={q} size="small" variant="outlined" disabled={busy} onClick={() => ask(q)}>{q}</Button>
            ))}
          </Stack>
        </Stack>
      </CardContent></Card>

      {error && <Alert severity="error" sx={{ whiteSpace: 'pre-wrap' }}>{error}</Alert>}

      {answer && table && (
        <Card><CardContent>
          <Stack spacing={1.5}>
            <Box>
              <Typography variant="h6">{asked}</Typography>
              {answer.model && (
                <Typography variant="caption" color="text.secondary">
                  Answered by {models.info(answer.model)?.name ?? answer.model}
                  {typeof answer.cost === 'number' ? ` · cost $${answer.cost.toFixed(3)}` : ''}
                </Typography>
              )}
            </Box>
            {answer.answer && <Typography variant="body2" sx={{ whiteSpace: 'pre-wrap' }}>{answer.answer}</Typography>}
            {answer.truncated && (
              <Typography variant="body2" color="text.secondary">Only the first {answer.rows.length} rows are shown.</Typography>
            )}
            {table.rows.length
              ? <AnswerTable columns={table.columns} rows={table.rows} name={asked} />
              : <Typography variant="body2" color="text.secondary">The query found no rows.</Typography>}
            <Box component="details" sx={{ typography: 'body2' }}>
              <Box component="summary" sx={{ cursor: 'pointer', color: 'text.secondary' }}>The query</Box>
              <Box component="pre" sx={{ mt: 1, p: 1.5, bgcolor: 'action.hover', borderRadius: 1, whiteSpace: 'pre-wrap', fontSize: 12 }}>
                {answer.query}
              </Box>
              {Object.keys(answer.settings ?? {}).length > 0 && (
                <Box component="pre" sx={{ mt: 1, p: 1.5, bgcolor: 'action.hover', borderRadius: 1, fontSize: 12 }}>
                  {JSON.stringify(answer.settings, null, 2)}
                </Box>
              )}
            </Box>
            {!savedOne && canSave && (
              <Stack direction="row" spacing={1} useFlexGap sx={{ flexWrap: 'wrap', alignItems: 'center' }}>
                <TextField value={saveName} onChange={(e) => setSaveName(e.target.value)} sx={{ flex: 1, maxWidth: 480 }}
                  label="Name for the saved question" />
                <Button variant="outlined" startIcon={<SaveIcon />} onClick={save} disabled={!saveName.trim()}>
                  Save the question
                </Button>
              </Stack>
            )}
          </Stack>
        </CardContent></Card>
      )}

      {aiQuestion && !busy && (answer || error) && canSave && (
        <CorrectionBox key={aiQuestion} question={aiQuestion} busy={busy} onSaved={corrections.reload}
          onAskAgain={() => ask(aiQuestion)} />
      )}

      <Card><CardContent>
        <Stack spacing={1}>
          <Typography variant="h6">Saved questions</Typography>
          {saved.length === 0
            ? <Typography variant="body2" color="text.secondary">None yet. Ask one, then save it to run it again for free.</Typography>
            : saved.map((s) => (
              <Stack key={s.id} direction="row" spacing={1}
                sx={{ alignItems: 'center', py: 0.5, borderTop: 1, borderColor: 'divider' }}>
                <Tooltip title={s.question ?? ''}><Typography variant="body2" sx={{ flex: 1 }}>{s.name}</Typography></Tooltip>
                <Button size="small" variant="outlined" startIcon={<RunIcon />} disabled={busy}
                  onClick={() => runSaved(s)}>Run</Button>
                {canDelete && (
                  <IconButton size="small" aria-label={`Delete ${s.name}`} onClick={() => setDeleting(s)}>
                    <DeleteIcon fontSize="small" />
                  </IconButton>
                )}
              </Stack>
            ))}
        </Stack>
      </CardContent></Card>

      <CorrectionList {...corrections} canEdit={canSave} />

      <Confirm isOpen={!!deleting} title="Delete this saved question?"
        content={deleting ? `"${deleting.name}" is deleted for everyone in this account.` : ''}
        confirm="Delete" onConfirm={remove} onClose={() => setDeleting(null)} />
    </Stack>
  );
};
