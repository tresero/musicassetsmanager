#!/usr/bin/env python3
"""Refreshes db/schema.sql from the production database after a migration.

Dumps the music, api and auth schemas as jon (schema only, no owners) and
cleans the dump to the committed layout, so `git diff db/schema.sql` shows
only the migration. Run from anywhere: db/refresh-schema.py

What it removes exists only on this server: pg_dump's restrict lines and
timestamps, grants to jon and claude_ro, jon's default privileges, and the
*_read_all policies that let claude_ro read (their "-- Name:" headers stay).
The four extensions go right after `SET row_security = off;`, so a fresh
database can load the file.
"""
import pathlib
import re
import subprocess

EXTENSIONS = ['pgcrypto', 'unaccent', 'pg_trgm', 'fuzzystrmatch']
SCHEMA = pathlib.Path(__file__).resolve().parent / 'schema.sql'


def dump():
    return subprocess.run(
        ['pg_dump', '-U', 'jon', '-d', 'music_tracker', '--schema-only', '--no-owner',
         '-n', 'music', '-n', 'api', '-n', 'auth'],
        check=True, capture_output=True, text=True).stdout


def skip_statement(lines, i):
    """Index of the line after the statement starting at lines[i]."""
    while not lines[i].rstrip().endswith(';'):
        i += 1
    return i + 1


def clean(text):
    lines, out, i = text.split('\n'), [], 0
    while i < len(lines):
        line = lines[i]
        if line.startswith(('\\restrict', '\\unrestrict', '-- Dumped')):
            i += 1
        elif re.match(r'^(GRANT|REVOKE) .* (TO|FROM) (jon|claude_ro);$', line):
            i += 1
        elif line.startswith('ALTER DEFAULT PRIVILEGES FOR ROLE jon'):
            i += 1
        elif re.match(r'^COMMENT ON POLICY \w+_read_all ON ', line):
            i = skip_statement(lines, i)
        elif re.match(r'^CREATE POLICY \w+_read_all ON .* TO claude_ro', line):
            i = skip_statement(lines, i)
        else:
            out.append(line)
            if line == 'SET row_security = off;':
                out += [f'CREATE EXTENSION IF NOT EXISTS {e} WITH SCHEMA public;' for e in EXTENSIONS]
            i += 1
    return re.sub(r'\n{3,}', '\n\n', '\n'.join(out))


if __name__ == '__main__':
    SCHEMA.write_text(clean(dump()))
    print(f'wrote {SCHEMA}; check it with: git diff db/schema.sql')
