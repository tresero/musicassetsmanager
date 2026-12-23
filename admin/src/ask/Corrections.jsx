import { useState } from 'react';
import { useDataProvider } from 'react-admin';
import {
  Alert, Box, Button, Card, CardContent, IconButton, Stack, TextField, Tooltip, Typography,
} from '@mui/material';
import CheckIcon from '@mui/icons-material/Check';
import CloseIcon from '@mui/icons-material/Close';
import EditIcon from '@mui/icons-material/Edit';
import QuestionIcon from '@mui/icons-material/QuestionAnswer';
import WrongIcon from '@mui/icons-material/ReportProblemOutlined';

// Corrections: what the AI got wrong, written once under an answer and sent
// with every question after it (api.ask_notes; ask-db's README,
// Corrections). Each account has its own. Editors turn one off rather than
// delete it. The list comes from useCorrections in hooks.js.

const MAX = 2000;

// Under an answer. Keyed by the question, so a new one starts empty.
export const CorrectionBox = ({ question, onSaved, onAskAgain, busy }) => {
  const dataProvider = useDataProvider();
  const [note, setNote] = useState('');
  const [saved, setSaved] = useState(false);
  const [error, setError] = useState(null);

  const save = async () => {
    const text = note.trim();
    if (!text) return;
    try {
      await dataProvider.create('ask_correction', { data: { note: text, question } });
      setSaved(true); setError(null);
      onSaved();
    } catch (e) {
      setError(e.message);
    }
  };

  return (
    <Card><CardContent>
      <Stack spacing={1.5}>
        <Typography variant="h6" sx={{ display: 'flex', alignItems: 'center', gap: 1 }}>
          <WrongIcon fontSize="small" /> Wrong?
        </Typography>
        {saved ? (
          <Stack direction="row" spacing={2} sx={{ alignItems: 'center', flexWrap: 'wrap' }}>
            <Typography variant="body2">Saved. The AI reads it with every question in this account from now on.</Typography>
            <Button size="small" variant="outlined" startIcon={<QuestionIcon />} disabled={busy} onClick={onAskAgain}>
              Ask again
            </Button>
          </Stack>
        ) : (
          <>
            <Box sx={{ typography: 'body2', color: 'text.secondary' }}>
              Tell the AI what it got wrong. The more detail, the better. A good correction says:
              <Box component="ul" sx={{ my: 0.5, pl: 3 }}>
                <li>What you meant (&ldquo;sync fees&rdquo;, &ldquo;my publishing&rdquo;)</li>
                <li>Where it shows in the app: a statement&rsquo;s Side or Payer, a song&rsquo;s Writers, a transaction&rsquo;s Category, a date</li>
                <li>What the answer should have counted or left out</li>
              </Box>
              It&rsquo;s used for every question in this account from now on, so write it so it makes sense on its own.
            </Box>
            <TextField multiline minRows={3} value={note} onChange={(e) => setNote(e.target.value)}
              slotProps={{ htmlInput: { maxLength: MAX } }}
              placeholder="e.g. Royalties from The MLC are mechanicals. Performance royalties are ASCAP and BMI statements." />
            <Box>
              <Button variant="outlined" startIcon={<CheckIcon />} onClick={save} disabled={!note.trim()}>
                Save the correction
              </Button>
            </Box>
          </>
        )}
        {error && <Alert severity="error">{error}</Alert>}
      </Stack>
    </CardContent></Card>
  );
};

// The account's corrections: change one, or turn it off.
export const CorrectionList = ({ items, error, reload, canEdit }) => {
  const dataProvider = useDataProvider();
  const [editing, setEditing] = useState(null);
  const [draft, setDraft] = useState('');
  const [failed, setFailed] = useState(null);

  const change = async (c, data) => {
    try {
      await dataProvider.update('ask_correction', { id: c.id, data, previousData: c });
      setEditing(null); setFailed(null);
      reload();
    } catch (e) {
      setFailed(e.message);
    }
  };

  return (
    <Card><CardContent>
      <Stack spacing={1}>
        <Typography variant="h6">Corrections</Typography>
        <Typography variant="body2" color="text.secondary">
          Sent to the AI with every question in this account, newest last; where one disagrees with what the AI was
          told about the catalog, the correction wins.
        </Typography>
        {(error || failed) && <Alert severity="error">{error || failed}</Alert>}
        {items.length === 0
          ? <Typography variant="body2" color="text.secondary">None yet. When an answer is wrong, correct it under the answer.</Typography>
          : items.map((c) => (
            <Stack key={c.id} direction="row" spacing={1}
              sx={{ alignItems: 'flex-start', py: 1, borderTop: 1, borderColor: 'divider' }}>
              {editing === c.id ? (
                <>
                  <TextField multiline minRows={2} value={draft} sx={{ flex: 1 }}
                    slotProps={{ htmlInput: { maxLength: MAX } }} onChange={(e) => setDraft(e.target.value)} />
                  <Button size="small" variant="outlined" startIcon={<CheckIcon />} disabled={!draft.trim()}
                    onClick={() => change(c, { note: draft.trim() })}>Save</Button>
                  <IconButton size="small" aria-label="Cancel" onClick={() => setEditing(null)}><CloseIcon /></IconButton>
                </>
              ) : (
                <>
                  <Box sx={{ flex: 1 }}>
                    <Typography variant="body2" sx={{ whiteSpace: 'pre-wrap' }}>{c.note}</Typography>
                    {c.question && (
                      <Typography variant="caption" color="text.secondary">Written under: {c.question}</Typography>
                    )}
                  </Box>
                  {canEdit && (
                    <>
                      <Tooltip title="Change it">
                        <IconButton size="small" aria-label="Change it"
                          onClick={() => { setEditing(c.id); setDraft(c.note); }}><EditIcon fontSize="small" /></IconButton>
                      </Tooltip>
                      <Button size="small" onClick={() => change(c, { active: false })}>Turn off</Button>
                    </>
                  )}
                </>
              )}
            </Stack>
          ))}
      </Stack>
    </CardContent></Card>
  );
};
