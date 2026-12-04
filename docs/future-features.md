# Future features

Ideas and planned work. What exists today is in [features.md](features.md).
The Next section is what comes after it; the rest is the longer list,
including things that may never get built.

Ordered roughly by value against effort.

---

## Next

Decided and next in line. Nothing here is built yet.

### Releases

Track and disc sequencing, UPC, catalog number, label, release date per
territory, format, artwork. Distinct from playlists: a release has commercial
identity and gets delivered to DSPs.

### Playlists and tracked share links

A playlist is an ad-hoc set of recordings pulled from across the catalog, which
is what you actually send a supervisor.

One share link per recipient, each with its own token, so analytics tell you
which of the five people you sent it to actually listened. Expiry dates,
password protection, disable and re-enable, download permission per link,
optional stem access.

Events logged per link: opened, played, played to completion, downloaded track,
downloaded all.

### Pitch tracking

Opportunities, briefs, submissions, status, history. Which tracks went where,
when, and what came back.

Pure schema, no service required. Contacts and recordings already exist, so
most of it is junctions and a status vocabulary.

### Conversion

A button on a lossless file that makes an MP3 of it, 320 kbps by default, and
adds it to the recording as another file. The service pulls the master from
storage, runs ffmpeg, and stores the result. Synchronous is fine at this
scale: a five-minute song converts in a few seconds. Other targets (a 16-bit
44.1 kHz WAV for distributors, a 30-second clip) are more buttons on the same
path. The MP3 gets the recording's pitch comment in its comment tag, so the
contact and one-stop line travel with the file.

### Streaming

Every file on a recording can be streamed or downloaded by whoever a playlist
is shared with; there is no designated preview. Playback of a tracked share
link proxies through the service rather than handing out presigned URLs,
because a presigned URL is shareable and would defeat the tracking. Range
requests so scrubbing works.

### Role-based access

Postgres roles are already how PostgREST switches identity per request, so this
is grants and JWT claims rather than schema. An editor can maintain the catalog
without reaching storage settings or deleting works.

---

## Planned

### Ad hoc report builder

The fixed reports answer fixed questions: splits that do not total, unregistered
songs, expiring documents. A builder would let you pick a subject, choose
columns and filters, and save the result as a named report, without writing SQL.
The views are already shaped for it; the work is the interface.

### Shared vocabularies for hosted accounts

In a hosted version, moods, genres, instruments, and roles would be curated
globally and read-only to customers. An account could add private terms visible
only to itself, enforced by row-level security, and private terms that several
accounts invent independently could be promoted into the global list. Global
terms keep their DDEX codes; private ones export as UserDefined.

### MCP server

An MCP server so AI assistants can read the catalog directly: look up a song's
splits, find unregistered works, draft a cue sheet. It has to be open source,
like the rest of the project.


### Royalty and project reporting

Statement import, matching to songs, recordings and releases, and
hand-entered transactions are built; see [features](features.md). Still to
come: profit and loss per song, recording, release and period (#58), payee
balances for recoupable expenses, and payouts to writers and other payees (#63).

Reporting, not bookkeeping. It answers "what earns" rather than replacing an
accountant.

### AI metadata suggestion

Analyze audio and suggest genre, mood, instruments, tempo, key, and keywords
against the existing vocabularies. Review and accept rather than auto-apply.

Bring your own key. A provider column so OpenRouter, OpenAI, Anthropic, or a
local model all work. No key, no feature, no cost.

### Split sheet generation

The splits are already in the database and more complete than most split sheet
tools produce. Generating the PDF is the easy half.

Signature is either a third-party integration or a token-and-timestamp
acknowledgement, depending on how much legal weight is wanted.

### Contracts

Term, territory, parties, covered works. Distinct from the document that
evidences it.

Answers questions a PDF cannot: what expires in ninety days, do I control this
in Germany, which works revert in 2028. Reversion belongs here, on the deal
that granted the rights (#69), not on the song.

### Metadata embedding

Write ID3, BWF, and Vorbis tags into files on export, populated from the
catalog. Deliverables that arrive correctly tagged. The generated pitch comment
is the first of these, and the rest follow the same path.

### JSON-LD output

The vocabulary and schema_type tables already exist. Assemble `@context` from
the vocabulary table and emit a document per entity.

### Public catalog site

Astro consuming the same API through a restricted anonymous role. Artist pages,
release pages, and a browsable catalog for sync pitching. Each site builds from
the recordings put on it under Settings > Websites (#90).

### Row-level security policies

The scaffolding is in place. The policies wait until there is a second user,
because writing security policies against a case that does not exist is how you
get policies that do not work.

---

## Considered

### Watermarking

Encode a unique inaudible identifier per recipient per track for leak tracing.

Real feature, expensive: a separate encoded file per share per track multiplies
both storage and CPU. Wrong time.

### CWR file generation

The data model is aligned with CWR. Producing the file is a separate piece of
work, and pays off only for someone registering enough works to feel the
manual entry.

### DDEX ERN and RIN delivery

Same reasoning. The model supports it; generating the XML is its own project.

Sessions are the one gap. ERN 4.3 models recording location as
`LocationAndDateOfSession`, any number per sound recording: a session type, a
date range, venues with a territory code, and the contributors at each. Today
a recording has a country of recording and each credit a country of
performance (#42), which is what the societies ask for. A sessions list (a
child table, its write function and a form tab) waits until an ERN export or
a RIN import is planned.

### Similarity search

Audio embeddings and nearest-neighbor search over the catalog. pgvector makes
the storage side straightforward; the embedding model is the question.

### Inbox and submissions

Receive files from collaborators or from a brief, with metadata, into a holding
area. The reverse of sharing.

### Instrumental generation

Stem-separate a master to produce an instrumental version automatically.
Plausible with current models, unclear whether the quality is good enough to
pitch.

### Bulk import

CSV and spreadsheet import for catalogs arriving from elsewhere. Also useful as
an escape hatch for anyone leaving.

### Lyric transcription

Speech to text on the master, populating the lyric table. Cheap once audio is
reachable and an AI provider is configured.

### User manual

The docs here explain the model. A separate manual would explain the workflow:
how to enter a session, when a cover is a cover, what controlled means in
practice, how to run a registration gap report before a quarterly filing.

---

## Rejected

### Hosted signup

Self-hosted by design. Whether a hosted version ever exists depends on demand,
and the schema already supports multiple accounts either way.

### General ledger accounting

Invoicing, tax, payments and bank reconciliation. That is what an
accountant's software is for. Expenses are recorded only as far as the catalog
needs them: what a song, recording or release cost against what it earned.

### Social features

Discovery, following, public commenting. This is a rights database with a
sharing layer, not a network.

## Revision history

| Date | Revision |
|---|---|
| 2026-09-30 | Conversion writes the pitch comment into the MP3; shared vocabularies for hosted accounts added under Planned. |
| 2026-11-13 | Statement import built; recording matching and earnings reports remain. |
| 2026-11-15 | Recording matching and transactions built; general ledger excludes expenses no longer. |
| 2026-11-22 | Contracts: reversion belongs to the deal (#69); reversion fields dropped from songs. |
| 2026-11-22 | Sessions for ERN and RIN noted under DDEX delivery (#42). |
| 2026-12-03 | Public catalog site builds from Settings > Websites (#90). |
