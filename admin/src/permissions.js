import { usePermissions, useGetOne } from 'react-admin';

/*
 * The signed-in user's role, permission codes and site admin flag come from
 * api.me and are read fresh, so a role change applies without signing in
 * again. The database enforces every permission; these only hide what the
 * role can't use.
 */
export const fetchPermissions = async () => {
  const token = localStorage.getItem('token');
  if (!token) return null;
  const res = await fetch('/api/rpc/me', {
    headers: { Authorization: `Bearer ${token}` },
  });
  return res.ok ? res.json() : null;
};

export const can = (permissions, code) =>
  !!permissions?.permissions?.includes(code);

export const useCan = (code) => can(usePermissions().permissions, code);

export const useIsSiteAdmin = () => !!usePermissions().permissions?.site_admin;

// The user's default country from My settings, United States when unset.
export const useDefaultCountry = () => usePermissions().permissions?.country ?? 'US';

// The languages listed first in language pickers, from My settings, English
// when unset.
export const useFirstLanguages = () => usePermissions().permissions?.languages ?? ['en'];

// The explicit content a new recording starts on, from My settings; none
// when unset.
export const useDefaultParentalWarning = () => usePermissions().permissions?.parental_warning ?? null;

// The websites a new recording starts on, from My settings; none when unset.
export const useDefaultWebsites = () => usePermissions().permissions?.websites ?? [];

// The currency the account reports in, from Currency under Money.
export const useAccountCurrency = () => usePermissions().permissions?.currency ?? 'USD';

// The calling code of the user's default country, which a new phone number
// starts on; 1 when the country has none.
export const useDefaultCallingCode = () => {
  const { data } = useGetOne('country', { id: useDefaultCountry() });
  return data?.calling_code ?? 1;
};
