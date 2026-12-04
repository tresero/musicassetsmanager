import { useState } from 'react';
import { useCreate, useCreateSuggestionContext, useGetList, useNotify } from 'react-admin';
import {
  Dialog, DialogActions, DialogContent, DialogTitle,
  Button, TextField, Stack, MenuItem, Autocomplete,
} from '@mui/material';

/*
 * Quick-create dialogs for the autocomplete inputs.
 *
 * Each sends the minimum the record needs. Everything else comes from
 * column defaults and the INSTEAD OF triggers, so a change to a view's
 * column set cannot break these.
 */

const useQuickCreate = (resource) => {
  const [create] = useCreate();
  const notify = useNotify();

  return (data, onCreate) =>
    create(resource, { data }, {
      onSuccess: (created) => onCreate(created),
      onError: (err) => {
        console.error(`${resource} create failed`, err);
        notify(err?.message || `Could not create the ${resource}`,
               { type: 'error' });
      },
    });
};

/* one field: genre, mood, instrument, organization, document_type */
export const QuickCreateName = ({ resource }) => {
  const { filter, onCancel, onCreate } = useCreateSuggestionContext();
  const [value, setValue] = useState(filter || '');
  const save = useQuickCreate(resource);

  const submit = (e) => {
    e.preventDefault();
    save({ name: value.trim() }, (created) => { setValue(''); onCreate(created); });
  };

  return (
    <Dialog open onClose={onCancel}>
      <form onSubmit={submit}>
        <DialogTitle>New {resource.replace(/_/g, ' ')}</DialogTitle>
        <DialogContent>
          <TextField autoFocus label="Name" value={value} fullWidth
                     onChange={(e) => setValue(e.target.value)} />
        </DialogContent>
        <DialogActions>
          <Button onClick={onCancel}>Cancel</Button>
          <Button type="submit" disabled={!value.trim()}>Save</Button>
        </DialogActions>
      </form>
    </Dialog>
  );
};

/* two fields: a website, its name and address. What was typed in the
   picker fills the address when it looks like one, else the name. */
export const QuickCreateWebsite = () => {
  const { filter, onCancel, onCreate } = useCreateSuggestionContext();
  const typed = (filter || '').trim();
  const isUrl = /^https?:\/\//i.test(typed) || /^[^\s]+\.[a-z]{2,}(\/|$)/i.test(typed);
  const [name, setName] = useState(isUrl ? '' : typed);
  const [url, setUrl] = useState(isUrl ? (/^https?:\/\//i.test(typed) ? typed : `https://${typed}`) : 'https://');
  const save = useQuickCreate('website');
  const ok = name.trim() && /^https?:\/\/\S+$/.test(url.trim());

  const submit = (e) => {
    e.preventDefault();
    save({ name: name.trim(), url: url.trim() }, onCreate);
  };

  return (
    <Dialog open onClose={onCancel}>
      <form onSubmit={submit}>
        <DialogTitle>New website</DialogTitle>
        <DialogContent>
          <Stack spacing={2} sx={{ mt: 1, minWidth: 320 }}>
            <TextField autoFocus={!name} label="Name" value={name}
                       helperText="As it appears in the website picker"
                       onChange={(e) => setName(e.target.value)} />
            <TextField autoFocus={!!name} label="Address" value={url}
                       helperText="The site's address, starting with https://"
                       onChange={(e) => setUrl(e.target.value)} />
          </Stack>
        </DialogContent>
        <DialogActions>
          <Button onClick={onCancel}>Cancel</Button>
          <Button type="submit" disabled={!ok}>Save</Button>
        </DialogActions>
      </form>
    </Dialog>
  );
};

/* two fields: a person */
export const QuickCreateContact = () => {
  const { filter, onCancel, onCreate } = useCreateSuggestionContext();
  const parts = (filter || '').trim().split(/\s+/);
  const [first, setFirst] = useState(parts[0] || '');
  const [last, setLast] = useState(parts.slice(1).join(' '));
  const save = useQuickCreate('contact');

  const submit = (e) => {
    e.preventDefault();
    save({
      first_name: first.trim() || null,
      last_name: last.trim() || null,
    }, onCreate);
  };

  return (
    <Dialog open onClose={onCancel}>
      <form onSubmit={submit}>
        <DialogTitle>New person</DialogTitle>
        <DialogContent>
          <Stack spacing={2} sx={{ mt: 1, minWidth: 320 }}>
            <TextField autoFocus label="First name" value={first}
                       onChange={(e) => setFirst(e.target.value)} />
            <TextField label="Last name" value={last}
                       onChange={(e) => setLast(e.target.value)} />
          </Stack>
        </DialogContent>
        <DialogActions>
          <Button onClick={onCancel}>Cancel</Button>
          <Button type="submit" disabled={!first.trim() && !last.trim()}>
            Save
          </Button>
        </DialogActions>
      </form>
    </Dialog>
  );
};

/* the person behind a solo artist, searched as you type */
const PersonPicker = ({ value, onChange, initialSearch }) => {
  const [text, setText] = useState('');
  const q = text || initialSearch;
  const { data = [], isPending } = useGetList('contact', {
    filter: q ? { q } : {},
    sort: { field: 'sort_name', order: 'ASC' },
    pagination: { page: 1, perPage: 20 },
  });
  return (
    <Autocomplete options={data} value={value} loading={isPending}
                  onChange={(e, person) => onChange(person)}
                  onInputChange={(e, typed, reason) => { if (reason === 'input') setText(typed); }}
                  getOptionLabel={(c) => c.display_name ?? ''}
                  isOptionEqualToValue={(a, b) => a.id === b.id}
                  filterOptions={(options) => options}
                  renderInput={(params) => (
                    <TextField {...params} label="Who is it"
                               helperText="The person in People, if they are there: they become the artist's member, and their ISNI carries over" />
                  )} />
  );
};

/*
 * An artist needs a name and whether it is one person or a group. A person
 * already in People is chosen as who it is, so the artist is linked to them
 * instead of standing alone; a group's members are added on its page.
 */
export const QuickCreateArtist = () => {
  const { filter, onCancel, onCreate } = useCreateSuggestionContext();
  const [name, setName] = useState(filter || '');
  const [kind, setKind] = useState('person');
  const [person, setPerson] = useState(null);
  const save = useQuickCreate('artist');

  // Choosing the person fills in their credited name, unless a different
  // name (a stage name) has been typed.
  const choose = (chosen) => {
    setPerson(chosen);
    const billed = chosen?.credit_name || chosen?.display_name;
    const typed = name.trim().toLowerCase();
    if (billed && (!typed || billed.toLowerCase().startsWith(typed))) setName(billed);
  };

  const submit = (e) => {
    e.preventDefault();
    const members = kind === 'person' && person ? [{ contact_id: person.id }] : [];
    save({ name: name.trim(), kind, members }, onCreate);
  };

  return (
    <Dialog open onClose={onCancel}>
      <form onSubmit={submit}>
        <DialogTitle>New artist</DialogTitle>
        <DialogContent>
          <Stack spacing={2} sx={{ mt: 1, minWidth: { sm: 400 } }}>
            <TextField select label="Kind" value={kind}
                       onChange={(e) => setKind(e.target.value)}>
              <MenuItem value="person">Person</MenuItem>
              <MenuItem value="group">Group</MenuItem>
            </TextField>
            {kind === 'person' && (
              <PersonPicker value={person} onChange={choose} initialSearch={filter} />
            )}
            <TextField autoFocus label="Name" value={name}
                       onChange={(e) => setName(e.target.value)}
                       helperText="As it appears on the release" />
          </Stack>
        </DialogContent>
        <DialogActions>
          <Button onClick={onCancel}>Cancel</Button>
          <Button type="submit" disabled={!name.trim()}>Save</Button>
        </DialogActions>
      </form>
    </Dialog>
  );
};

/* a document needs a title and somewhere it lives */
export const QuickCreateDocument = () => {
  const { filter, onCancel, onCreate } = useCreateSuggestionContext();
  const [title, setTitle] = useState(filter || '');
  const [uri, setUri] = useState('');
  const save = useQuickCreate('document');

  const submit = (e) => {
    e.preventDefault();
    save({
      title: title.trim(),
      storage_kind: 'url',
      storage_uri: uri.trim(),
    }, onCreate);
  };

  return (
    <Dialog open onClose={onCancel}>
      <form onSubmit={submit}>
        <DialogTitle>New document</DialogTitle>
        <DialogContent>
          <Stack spacing={2} sx={{ mt: 1, minWidth: 420 }}>
            <TextField autoFocus label="Title" value={title}
                       onChange={(e) => setTitle(e.target.value)} />
            <TextField label="URL or path" value={uri}
                       onChange={(e) => setUri(e.target.value)}
                       helperText="Type and storage settings can be edited later" />
          </Stack>
        </DialogContent>
        <DialogActions>
          <Button onClick={onCancel}>Cancel</Button>
          <Button type="submit" disabled={!title.trim() || !uri.trim()}>
            Save
          </Button>
        </DialogActions>
      </form>
    </Dialog>
  );
};
