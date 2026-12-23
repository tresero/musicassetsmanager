import { useState } from 'react';
import {
  EditBase, CreateBase, SimpleForm, TextInput, SelectInput, Toolbar, SaveButton,
  useRecordContext, useNotify, useRefresh, useGetOne, useGetList,
} from 'react-admin';
import { Navigate } from 'react-router';
import { Alert, Button, CircularProgress, Stack, TextField as MuiTextField } from '@mui/material';
import { useIsSiteAdmin } from '../permissions';

const kinds = [
  { id: 'local',  name: 'Local disk' },
  { id: 's3',     name: 'S3 compatible' },
  { id: 'webdav', name: 'WebDAV' },
  { id: 'sftp',   name: 'SFTP' },
];

/* Write-only. The API never returns a secret, so this posts to an RPC
   rather than going through the normal form save. */
const SecretKeyField = () => {
  const record = useRecordContext();
  const notify = useNotify();
  const refresh = useRefresh();
  const [value, setValue] = useState('');
  const [busy, setBusy] = useState(false);

  if (!record?.account_id) return null;

  const save = async (secret) => {
    setBusy(true);
    try {
      const res = await fetch('/api/rpc/set_storage_secret', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${localStorage.getItem('token')}`,
        },
        body: JSON.stringify({ secret }),
      });
      if (!res.ok) {
        const body = await res.json().catch(() => ({}));
        throw new Error(body.message || 'Could not save the key');
      }
      setValue('');
      notify(secret ? 'Secret key saved' : 'Secret key cleared', { type: 'info' });
      refresh();
    } catch (e) {
      notify(e.message, { type: 'error' });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Stack spacing={1} sx={{ width: '100%', mb: 2 }}>
      {record.key_set
        ? <Alert severity="success" sx={{ py: 0 }}>
            A secret key is stored. Enter a new one to replace it.
          </Alert>
        : <Alert severity="warning" sx={{ py: 0 }}>
            No secret key stored.
          </Alert>}
      <Stack direction="row" spacing={1} alignItems="center">
        <MuiTextField label="Secret access key" type="password" fullWidth
                      value={value}
                      onChange={(e) => setValue(e.target.value)}
                      helperText="Write only. Never returned by the API." />
        <Button variant="outlined" disabled={!value || busy}
                onClick={() => save(value)}>Save key</Button>
        {record.key_set && (
          <Button color="error" disabled={busy}
                  onClick={() => save('')}>Clear</Button>
        )}
      </Stack>
    </Stack>
  );
};

// Local disk is offered to the site admin, to every account when the
// allow_local_storage site setting is on, and to storage already on it. The
// database refuses any other switch to Local.
const useLocalAllowed = () => {
  const siteAdmin = useIsSiteAdmin();
  const record = useRecordContext();
  const { data } = useGetOne('site_setting', { id: 1 });
  return siteAdmin || !!data?.allow_local_storage || record?.kind === 'local';
};

const StorageFields = () => {
  const localAllowed = useLocalAllowed();
  return (
    <>
      <Alert severity="info" sx={{ width: '100%', mb: 2 }}>
        <strong>Set this up first,</strong> before adding documents or audio:
        every upload in this account goes where it says, and changing it later
        does not move files already stored.
        <br /><br />
        <strong>S3 is recommended.</strong> Large uploads go straight from the
        browser to the bucket, so they never pass through this server. Works with
        AWS, Hetzner Object Storage, Backblaze B2, Cloudflare R2, Wasabi, and
        MinIO. Leave the endpoint blank for AWS; set it to the provider's URL for
        anything else.
        {localAllowed && <>
          <br /><br />
          <strong>Local disk</strong> needs no account and nothing to configure
          beyond a path, but every upload and download passes through this server.
          Fine for documents, slow for audio masters.
        </>}
      </Alert>
      <SelectInput source="kind" label="Backend" required defaultValue="s3"
                   choices={localAllowed ? kinds : kinds.filter((k) => k.id !== 'local')}
                   helperText="Where this account's documents, audio and artwork are kept" />
      <TextInput source="endpoint" fullWidth
                 helperText="S3 only. Hetzner: https://fsn1.your-objectstorage.com. Blank for AWS." />
      <TextInput source="region" helperText="S3 only" />
      <TextInput source="bucket" helperText="S3 only" />
      <TextInput source="access_key_id" label="Access key ID" fullWidth
                 helperText="Not a secret on its own" />
      <TextInput source="base_path" label="Path prefix" fullWidth
                 helperText="Directory for local, key prefix for S3" />
      <TextInput source="public_base_url" label="Public URL base" fullWidth
                 helperText="If public objects are served from a different hostname" />
      <TextInput source="notes" multiline fullWidth helperText="For your own reference" />
    </>
  );
};

const StorageEditForm = () => (
  <SimpleForm toolbar={<Toolbar><SaveButton /></Toolbar>}>
    <StorageFields />
    <SecretKeyField />
  </SimpleForm>
);

const StorageCreateForm = () => (
  <SimpleForm toolbar={<Toolbar><SaveButton /></Toolbar>}>
    <StorageFields />
    <Alert severity="info" sx={{ width: '100%' }}>
      Save first, then add the secret key here.
    </Alert>
  </SimpleForm>
);

const strip = ({ key_set, ...rest }) => rest;

// The account's one storage row, a section of Account settings
// (accountSettings.jsx): its form, or the form to make it when the account
// has none yet. The secret key is saved apart from the form.
export const StorageSection = () => {
  const { data, isPending, refetch } = useGetList('account_storage', { pagination: { page: 1, perPage: 1 } });
  const notify = useNotify();
  if (isPending) return <CircularProgress size={24} />;
  const row = data?.[0];
  const saved = { onSuccess: () => { notify('Storage saved'); refetch(); } };
  return row
    ? <EditBase resource="account_storage" id={row.id} transform={strip} mutationMode="pessimistic"
                redirect={false} mutationOptions={saved}><StorageEditForm /></EditBase>
    : <CreateBase resource="account_storage" transform={strip} redirect={false}
                  mutationOptions={saved}><StorageCreateForm /></CreateBase>;
};

// The old address opens the section in Account settings.
export default {
  list: () => <Navigate to="/settings#storage" replace />,
  recordRepresentation: 'kind',
};
