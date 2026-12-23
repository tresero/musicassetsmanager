import { useEffect } from 'react';
import { useLocation } from 'react-router';
import { Title } from 'react-admin';
import { Card, CardContent, Stack, Typography } from '@mui/material';
import { useCan } from '../permissions';
import { StorageSection } from './accountStorage';
import { CurrencySection } from './accountSetting';
import { MailSection } from './accountMail';
import { PitchSection } from './pitchSetting';

// Account settings: everything set once per account, on one page, each part
// saved on its own since each is its own table with its own permission.
// Storage, Email sending and Pitch need settings.edit; Currency shows to
// money.view and changes with money.edit. The old pages' addresses open
// their section here (#storage, #currency, #email, #pitch).

const Section = ({ id, title, children }) => (
  <Card id={id} sx={{ scrollMarginTop: 72 }}>
    <CardContent>
      <Typography variant="h6" gutterBottom>{title}</Typography>
      {children}
    </CardContent>
  </Card>
);

const AccountSettingsPage = () => {
  const canSettings = useCan('settings.edit');
  const canMoney = useCan('money.view');
  const { hash } = useLocation();
  // Sections load on their own, so wait a moment before scrolling to one.
  useEffect(() => {
    if (!hash) return undefined;
    const t = setTimeout(() => document.getElementById(hash.slice(1))?.scrollIntoView({ behavior: 'smooth' }), 400);
    return () => clearTimeout(t);
  }, [hash]);
  return (
    <Stack spacing={2} sx={{ py: 2, maxWidth: 900 }}>
      <Title title="Account settings" />
      {canSettings && <Section id="storage" title="Storage"><StorageSection /></Section>}
      {canMoney && <Section id="currency" title="Currency"><CurrencySection /></Section>}
      {canSettings && <Section id="email" title="Email sending"><MailSection /></Section>}
      {canSettings && <Section id="pitch" title="Pitch"><PitchSection /></Section>}
      {!canSettings && !canMoney && (
        <Typography variant="body2">Your role doesn&apos;t change the account&apos;s settings.</Typography>
      )}
    </Stack>
  );
};

export default AccountSettingsPage;
