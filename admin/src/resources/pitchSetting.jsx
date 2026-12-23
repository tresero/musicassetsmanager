import {
  EditBase, CreateBase, SimpleForm, Toolbar, SaveButton, useGetList, useNotify,
} from 'react-admin';
import { Navigate } from 'react-router';
import { Alert, CircularProgress } from '@mui/material';
import { PersonInput } from './partyInputs';

const PitchSettingForm = () => (
  <SimpleForm toolbar={<Toolbar><SaveButton /></Toolbar>}>
    <Alert severity="info" sx={{ width: '100%', mb: 2 }}>
      Set this up first, with Storage, before adding recordings. Each
      recording&apos;s pitch comment, the line that travels with the file to
      whoever you send it to, names who to call about it: the recording&apos;s own
      pitch contact, or this one when it has none.
    </Alert>
    <PersonInput source="default_contact_id" label="Default pitch contact" w={400}
                 helperText="Named in a recording's pitch comment when the recording has no pitch contact of its own" />
  </SimpleForm>
);

// One row per account, a section of Account settings (accountSettings.jsx):
// its form, or the same form to make it when the account has none yet.
export const PitchSection = () => {
  const { data, isPending, refetch } = useGetList('pitch_setting', { pagination: { page: 1, perPage: 1 } });
  const notify = useNotify();
  if (isPending) return <CircularProgress size={24} />;
  const row = data?.[0];
  const saved = { onSuccess: () => { notify('Pitch settings saved'); refetch(); } };
  return row
    ? <EditBase resource="pitch_setting" id={row.id} mutationMode="pessimistic" redirect={false}
                mutationOptions={saved}><PitchSettingForm /></EditBase>
    : <CreateBase resource="pitch_setting" redirect={false} mutationOptions={saved}><PitchSettingForm /></CreateBase>;
};

// The old address opens the section in Account settings.
export default {
  list: () => <Navigate to="/settings#pitch" replace />,
};
