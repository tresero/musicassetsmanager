// Calls that bypass the data provider (uploads, file links, emails, RPCs)
// don't reach authProvider.checkError, so a refused sign-in would show the
// server's bare "invalid token" or "JWT expired". Each checks its response
// here first, so the user is told to sign in again (#99).
export const SESSION_EXPIRED =
  'Your sign-in has expired or no longer works. Sign in again and repeat this; nothing was saved.';

export const requireSession = (res) => {
  if (res.status === 401) throw new Error(SESSION_EXPIRED);
  return res;
};
