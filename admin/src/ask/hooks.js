import { useEffect, useState } from 'react';
import { useDataProvider } from 'react-admin';
import { modelNow } from './answer';

// The Ask page's data: the models ask-db offers (ModelPicker.jsx) and the
// account's corrections (Corrections.jsx).

const PICK_KEY = 'music.ask.model';
export const FREE_ONLY_KEY = 'music.ask.freeOnly';

// The models ask-db offers this site, its default, and the one picked,
// remembered in this browser.
export const useModels = () => {
  const [models, setModels] = useState([]);
  const [fallback, setFallback] = useState('');
  const [picked, setPicked] = useState(() => localStorage.getItem(PICK_KEY) ?? '');
  const [error, setError] = useState(null);
  useEffect(() => {
    fetch('/ask/models')
      .then(async (res) => {
        const json = await res.json().catch(() => ({}));
        if (typeof json.default === 'string') setFallback(json.default);
        if (!res.ok) throw new Error(json.error || `The list of models didn't load (${res.status}).`);
        setModels(json.models ?? []);
      })
      .catch((e) => setError(e.message));
  }, []);
  const pick = (id) => {
    setPicked(id);
    localStorage.setItem(PICK_KEY, id);
  };
  return {
    models, fallback, pick, error,
    current: modelNow(models, picked, fallback),
    info: (id) => models.find((m) => m.id === id),
  };
};

// The account's active corrections, oldest first, as ask-db sends them.
export const useCorrections = () => {
  const dataProvider = useDataProvider();
  const [items, setItems] = useState([]);
  const [error, setError] = useState(null);
  const reload = () => dataProvider.getList('ask_correction', {
    filter: { active: true }, sort: { field: 'added_at', order: 'ASC' }, pagination: { page: 1, perPage: 500 },
  }).then(({ data }) => { setItems(data); setError(null); }).catch((e) => setError(e.message));
  // eslint-disable-next-line react-hooks/exhaustive-deps
  useEffect(() => { reload(); }, [dataProvider]);
  return { items, error, reload };
};
