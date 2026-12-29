import { List, Datagrid, TextField } from 'react-admin';

const NoWritersList = () => (
  <List sort={{ field: 'title', order: 'ASC' }} perPage={100}
        title="Songs with no writers">
    <Datagrid rowClick={(id) => '/song/' + id}>
      <TextField source="title" />
    </Datagrid>
  </List>
);

export default { list: NoWritersList };
