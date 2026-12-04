import { describe, expect, test } from 'vitest';
import { HttpError } from 'react-admin';
import { explainDbError } from './dbErrors';
import { CODE_MESSAGES as M } from './codes';

// What ra-data-postgrest throws for a refused save: PostgREST's JSON as body.
const refused = (message, code = '23514') =>
  new HttpError(message, 400, { code, message, details: null, hint: null });

describe('explainDbError', () => {
  test('a code constraint marks its field with the form check wording', () => {
    const e = explainDbError('song',
      refused('value for domain music.iswc violates check constraint "iswc_check_digit"'));
    expect(e.message).toBe(M.iswcDigit);
    expect(e.status).toBe(400);
    expect(e.body.errors).toEqual({ iswc: M.iswcDigit });
  });

  test('a duplicate marks the field', () => {
    const e = explainDbError('recording',
      refused('duplicate key value violates unique constraint "recording_isrc_key"', '23505'));
    expect(e.body.errors).toEqual({ isrc: 'Another recording already has this ISRC' });
  });

  test('a website listed twice marks its name or address', () => {
    const dup = (c) => explainDbError('website',
      refused(`duplicate key value violates unique constraint "${c}"`, '23505')).body.errors;
    expect(dup('website_name_unique')).toEqual({ name: 'Another website already has this name' });
    expect(dup('website_url_unique')).toEqual({ url: 'Another website already has this address' });
    expect(explainDbError('website',
      refused('value for domain music.web_url violates check constraint "url_format"')).body.errors)
      .toEqual({ url: 'An address starts with https:// or http://' });
  });

  test('the field can differ by resource', () => {
    const msg = 'value for domain music.isni_number violates check constraint "isni_format"';
    expect(explainDbError('artist', refused(msg)).body.errors).toEqual({ isni_own: M.isniShape });
    expect(explainDbError('contact', refused(msg)).body.errors).toEqual({ isni: M.isniShape });
  });

  test('the sending service settings mark the field that is wrong', () => {
    const r = (name) => refused(`new row for relation "account_mail" violates check constraint "${name}"`);
    expect(explainDbError('account_mail', r('account_mail_port_check')).body.errors)
      .toEqual({ smtp_port: 'A port is a number from 1 to 65535, usually 587 or 465' });
    expect(explainDbError('account_mail', refused('value for domain music.email_address violates check constraint "email_format"')).body.errors)
      .toEqual({ from_address: 'This is not an email address' });
    expect(explainDbError('account_mail', r('account_mail_business_address_check')).body.errors)
      .toEqual({ from_address: 'Use an address at your own domain. Personal addresses such as Gmail, iCloud or Outlook.com cannot send from the app' });
    expect(explainDbError('account_mail', r('account_mail_service_check')).body.errors)
      .toEqual({ smtp_host: 'That is a mailbox server (Google Workspace, Microsoft 365 and the like), which cannot send in bulk. Use a sending service such as Amazon SES' });
  });

  test('a constraint with no field gets the plain message only', () => {
    const e = explainDbError('release',
      refused('new row for relation "release_distribution" violates check constraint "release_distribution_upc_valid"'));
    expect(e.message).toMatch(/distributor's UPC/);
    expect(e.body.errors).toBeUndefined();
  });

  test('anything else is passed through unchanged', () => {
    const original = refused('Only the site admin can change the roles', 'P0001');
    expect(explainDbError('account_role', original)).toBe(original);
  });
});
