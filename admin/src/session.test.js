import { describe, expect, test } from 'vitest';
import { SESSION_EXPIRED, requireSession } from './session';

const response = (status) => new Response('invalid token', { status });

describe('requireSession', () => {
  test('a refused sign-in says to sign in again', () => {
    expect(() => requireSession(response(401))).toThrow(SESSION_EXPIRED);
  });

  test('the message says nothing was saved', () => {
    expect(SESSION_EXPIRED).toMatch(/sign in again/i);
    expect(SESSION_EXPIRED).toMatch(/nothing was saved/i);
  });

  test('other answers pass through to the caller', () => {
    expect(requireSession(response(200)).status).toBe(200);
    expect(requireSession(response(400)).status).toBe(400);
    expect(requireSession(response(403)).status).toBe(403);
  });
});
