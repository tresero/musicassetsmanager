import { useState } from 'react';
import {
  Autocomplete, Box, Chip, FormControlLabel, Stack, Switch, TextField, Tooltip, Typography,
  createFilterOptions,
} from '@mui/material';
import { byPrice, isFree, priceLabel } from './answer';
import { FREE_ONLY_KEY } from './hooks';

// The model for the next question: any model ask-db offers this site, free or
// paid, with its prices, from /ask/models (useModels in hooks.js). The pick
// and the Free only switch are remembered in this browser.

const FreeChip = () => <Chip size="small" color="success" variant="outlined" label="Free" />;
const TrainsChip = () => (
  <Tooltip title="Every host for this model may keep and train on what it is sent: the question, the table descriptions and any result rows.">
    <Chip size="small" color="warning" variant="outlined" label="Trains on your data" />
  </Tooltip>
);

const filter = createFilterOptions({
  stringify: (m) => `${m.name} ${m.id}${isFree(m) ? ' free' : ''}${m.trains ? ' trains' : ''}`,
});

export const ModelPicker = ({ models, current, fallback, onPick, disabled }) => {
  const [freeOnly, setFreeOnly] = useState(() => localStorage.getItem(FREE_ONLY_KEY) === 'true');
  const chooseFreeOnly = (on) => {
    setFreeOnly(on);
    localStorage.setItem(FREE_ONLY_KEY, String(on));
  };
  const { free, paid } = byPrice(models);
  const options = freeOnly ? free : [...free, ...paid];
  const chosen = models.find((m) => m.id === current) ?? null;
  return (
    <Stack direction={{ xs: 'column', sm: 'row' }} spacing={2} sx={{ alignItems: { sm: 'flex-start' } }}>
      <Autocomplete
        sx={{ flex: 1, maxWidth: 640 }}
        options={options}
        value={chosen}
        disabled={disabled || !models.length}
        disableClearable={!!chosen}
        filterOptions={filter}
        groupBy={(m) => (isFree(m) ? `Free (${free.length})` : `Paid (${paid.length})`)}
        getOptionLabel={(m) => m.name}
        isOptionEqualToValue={(a, b) => a.id === b.id}
        onChange={(_, m) => { if (m) onPick(m.id); }}
        renderOption={({ key, ...props }, m) => (
          <Box component="li" key={key} {...props}>
            <Box>
              <Stack direction="row" spacing={1} sx={{ alignItems: 'center', flexWrap: 'wrap' }}>
                <span>{m.name}</span>
                {m.id === fallback && <Typography variant="body2" color="text.secondary">(default)</Typography>}
                {isFree(m) && <FreeChip />}
                {m.trains && <TrainsChip />}
              </Stack>
              {!isFree(m) && <Typography variant="caption" color="text.secondary">{priceLabel(m)}</Typography>}
            </Box>
          </Box>
        )}
        renderInput={(params) => (
          <TextField {...params} label="Model for the question"
            placeholder={models.length ? `Search ${options.length} models (try "claude")` : 'Loading the models…'}
            helperText={chosen ? priceLabel(chosen) : ' '} />
        )}
      />
      <Stack direction="row" spacing={1} sx={{ alignItems: 'center', minHeight: 40 }}>
        {chosen && isFree(chosen) && <FreeChip />}
        {chosen?.trains && <TrainsChip />}
        <FormControlLabel label={`Free only (${free.length})`}
          control={<Switch size="small" checked={freeOnly} onChange={(e) => chooseFreeOnly(e.target.checked)} />} />
      </Stack>
    </Stack>
  );
};
