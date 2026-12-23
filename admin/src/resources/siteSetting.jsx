import { Edit, SimpleForm, BooleanInput, Toolbar, SaveButton } from 'react-admin';

// Settings for the whole installation, for the site admin. The view always
// has one row, id 1, so Site settings opens straight on its form rather than
// a one-row list; the database refuses changes from anyone else.
const SiteSettingForm = () => (
  <Edit id={1} mutationMode="pessimistic" redirect={false} title="Site settings" actions={false}>
    <SimpleForm toolbar={<Toolbar><SaveButton /></Toolbar>}>
      <BooleanInput source="allow_local_storage"
                    label="Let accounts store files on this server's disk"
                    helperText="Off: only your own account can choose Local disk, and every other account brings its own storage, such as S3. Accounts already on Local disk keep it." />
    </SimpleForm>
  </Edit>
);

export default {
  list: SiteSettingForm,
  edit: SiteSettingForm,
};
