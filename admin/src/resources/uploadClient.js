import { createSHA256 } from 'hash-wasm';
import { requireSession } from '../session';

const CHUNK = 8 * 1024 * 1024;

// SHA-256 of a file, read in pieces so a large master is never held in
// memory whole.
export const sha256File = async (file, onProgress) => {
  const hasher = await createSHA256();
  hasher.init();
  for (let offset = 0; offset < file.size; offset += CHUNK) {
    const piece = await file.slice(offset, offset + CHUNK).arrayBuffer();
    hasher.update(new Uint8Array(piece));
    onProgress?.(Math.min(1, (offset + CHUNK) / file.size));
  }
  return hasher.digest('hex');
};

/*
 * Hash the file, ask the service where it goes, and send it unless an
 * identical file is already stored. Resolves to { key, backend, exists,
 * sha256 }.
 */
export const uploadFile = async (file, { kind, onHashProgress, onUploadProgress } = {}) => {
  const sha256 = await sha256File(file, onHashProgress);
  const token = localStorage.getItem('token');

  const res = await fetch('/upload/presign', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify({
      filename: file.name,
      content_type: file.type || 'application/octet-stream',
      kind,
      sha256,
    }),
  });
  requireSession(res);
  if (!res.ok) throw new Error(await res.text());
  const plan = await res.json();

  if (plan.exists) {
    onUploadProgress?.(1);
    return { ...plan, sha256 };
  }

  await new Promise((resolve, reject) => {
    const xhr = new XMLHttpRequest();
    xhr.open(plan.method, plan.url);
    Object.entries(plan.headers || {}).forEach(([k, v]) => xhr.setRequestHeader(k, v));
    if (plan.backend === 'local') xhr.setRequestHeader('Authorization', `Bearer ${token}`);
    xhr.upload.onprogress = (e) => {
      if (e.lengthComputable) onUploadProgress?.(e.loaded / e.total);
    };
    xhr.onload = () =>
      (xhr.status >= 200 && xhr.status < 300)
        ? resolve()
        : reject(new Error(`upload failed (${xhr.status})`));
    xhr.onerror = () => reject(new Error('upload failed'));
    xhr.send(file);
  });

  return { ...plan, sha256 };
};
// A short-lived link to a stored file, served under the given name.
export const fileUrl = async (key, name) => {
  const q = new URLSearchParams({ key, name });
  const res = await fetch(`/upload/download?${q}`, {
    headers: { Authorization: `Bearer ${localStorage.getItem('token')}` },
  });
  requireSession(res);
  if (!res.ok) throw new Error(await res.text());
  const { url } = await res.json();
  return url;
};

// A short-lived link to a zip of a recording's stems or multitrack tracks
// (kind 'stems' or 'multitracks'), built by the upload service as it is
// downloaded.
export const zipUrl = async (recordingId, kind) => {
  const res = await fetch('/upload/zip-link', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${localStorage.getItem('token')}`,
    },
    body: JSON.stringify({ recording_id: recordingId, kind }),
  });
  requireSession(res);
  if (!res.ok) throw new Error(await res.text());
  const { url } = await res.json();
  return url;
};

// Sends the signed-in user a test email through their own mail settings
// (#70); the error says what the mail server answered.
export const sendTestMail = async () => {
  const res = await fetch('/upload/mail/test', {
    method: 'POST',
    headers: { Authorization: `Bearer ${localStorage.getItem('token')}` },
  });
  requireSession(res);
  if (!res.ok) {
    const body = await res.json().catch(() => null);
    throw new Error(body?.message || 'The test email could not be sent');
  }
  return res.json();
};

// Sends an email through the signed-in user's own mail account (#70):
// { to, cc, subject, text, record_type, record_id, document_ids }.
export const sendMail = async (body) => {
  const res = await fetch('/upload/mail/send', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${localStorage.getItem('token')}`,
    },
    body: JSON.stringify(body),
  });
  requireSession(res);
  if (!res.ok) {
    const err = await res.json().catch(() => null);
    throw new Error(err?.message || 'The email could not be sent');
  }
  return res.json();
};
