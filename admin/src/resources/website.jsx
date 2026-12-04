import {
  List, Datagrid, TextField, NumberField, UrlField, Edit, Create, SimpleForm,
  TextInput, SaveButton, DeleteButton, Toolbar, ReferenceArrayInput,
  AutocompleteArrayInput, required,
} from 'react-admin';
import { useCan } from '../permissions';
import { QuickCreateWebsite } from './quickCreate';

/*
 * The account's websites (#90): a name and an address each. A recording is
 * put on any number of them, so a site such as a label's can be built from
 * the catalog. Deleting a website takes it off its recordings, after a
 * confirmation.
 */
const WebsiteList = () => {
  const canEdit = useCan('catalog.edit');
  return (
    <List sort={{ field: 'name', order: 'ASC' }} perPage={100}>
      <Datagrid rowClick={canEdit ? 'edit' : false} bulkActionButtons={false}>
        <TextField source="name" />
        <UrlField source="url" label="Address" target="_blank" rel="noopener" />
        <NumberField source="recording_count" label="Recordings" />
      </Datagrid>
    </List>
  );
};

const WebsiteToolbar = () => {
  const canDelete = useCan('catalog.delete');
  return (
    <Toolbar sx={{ display: 'flex', justifyContent: 'space-between' }}>
      <SaveButton />
      {canDelete && (
        <DeleteButton mutationMode="pessimistic"
                      confirmTitle="Delete this website?"
                      confirmContent="It comes off every recording it is on. The recordings themselves stay." />
      )}
    </Toolbar>
  );
};

const WebsiteInputs = () => (
  <>
    <TextInput source="name" validate={required()}
               helperText="As it appears in the website picker, such as the label's or artist's name. Must be unique." />
    <TextInput source="url" label="Address" validate={required()} fullWidth
               helperText="The site's address, starting with https://" />
  </>
);

const onlyOwn = ({ name, url }) => ({ name, url });

export default {
  list: WebsiteList,
  edit: () => (
    <Edit mutationMode="pessimistic" transform={onlyOwn}>
      <SimpleForm toolbar={<WebsiteToolbar />}><WebsiteInputs /></SimpleForm>
    </Edit>
  ),
  create: () => (
    <Create redirect="list" transform={onlyOwn}><SimpleForm><WebsiteInputs /></SimpleForm></Create>
  ),
  recordRepresentation: 'name',
};

// Picks any number of the account's websites, on a recording and as the
// default in My settings. A role that may add one does it from the picker.
export const WebsitesInput = ({ source = 'website_ids', label = 'Websites', helperText, ...rest }) => {
  const canAdd = useCan('catalog.edit');
  return (
    <ReferenceArrayInput source={source} reference="website" perPage={200}
                         sort={{ field: 'name', order: 'ASC' }}>
      <AutocompleteArrayInput optionText="name" label={label} helperText={helperText}
                              create={canAdd ? <QuickCreateWebsite /> : undefined}
                              createLabel={canAdd ? 'Type to search or add a website' : undefined}
                              sx={{ width: '100%' }} {...rest} />
    </ReferenceArrayInput>
  );
};
