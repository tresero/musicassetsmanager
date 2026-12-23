# Upload service, storage and email

Reference for changing `upload/` (the Go service `mam-upload`), file storage
or email. The user-facing behavior is in `docs/features.md`.

## Files and storage

- Files are content addressed: `<base_path>/<kind>/<sha256>.<ext>`, with kind
  `documents`, `audio`, `artwork` or `statements`. The browser hashes the file before
  uploading, and presign reports when the object already exists.
- The storage backend comes from the account, not from the form.
- A recording's stems and multitrack tracks are stored one file each and
  zipped on download by `/upload/zip` (`upload/zip.go`), behind a short-lived
  link signed like the local backend's file links.
- `mam-upload sweep -dry-run` lists objects nothing references; without
  `-dry-run` it deletes those older than the grace period (`-grace 24h`).

## Email

- Email goes out only through the account's sending service
  (`music.account_mail`, Settings > Account settings, Email sending), sent by `upload/mail.go`
  from the account's address with the user as Reply-To, and logged in
  `music.mail_sent`; the site's mail server sends invites only (#70).
- Only bulk sending services qualify (Amazon SES and the like, #86):
  constraints refuse mailbox hosts and personal From addresses. The SMTP
  password is read only by `mamupload`.
- A new kind of record that can send needs a branch in `music.mail_parties`,
  the `mail_sent_record_type_check` and `recordTypes` in `upload/mail.go`.

## Grants

`mamupload` reads and writes only what it is granted, column by column. Prove
each new query in a pgTAP test under `SET LOCAL ROLE mamupload`: a copy of the
service run as the schema owner passes without the grant.

## Build

Rebuild with `cd upload && go build -o mam-upload`, install the binary to
`/usr/local/bin/`, then restart the service. Tests: `cd upload && go test ./...`.

## Waiting on a decision

Make MP3 (#65) waits on the maintainer's choice: tag the MP3 when it is made, or tag
files as mam-upload serves a download, as DISCO does. Tags written into a
stored file change its hash and go stale. The ID3 tag map is in the issue.

## Revision History

| Date | Revision |
|---|---|
| 2026-12-03 | Moved out of `AGENTS.md`. |
| 2026-12-22 | Email sending is a section of Account settings. |
