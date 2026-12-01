import test from 'node:test';
import assert from 'node:assert/strict';
import { createAuthClient } from '@neondatabase/auth';
import { passwordResetRedirect, readPasswordResetCallback } from '../src/lib/passwordRecovery.js';

test('pinned SDK sends the supported password reset payloads with the Atlas callback', async () => {
  const calls = [];
  const client = createAuthClient('https://example.invalid/auth');
  const redirectTo = passwordResetRedirect(
    new URL('https://atlas.example.invalid/preview/?unrelated=1#/forgot-password?returnTo=%2Fprojeler'),
  );
  const email = 'member@example.invalid';
  const token = 'test-reset-value';
  const newPassword = 'test-password-value';
  const originalFetch = globalThis.fetch;
  try {
    globalThis.fetch = async (url, options) => {
      calls.push([String(url), options.method, JSON.parse(options.body)]);
      if (calls.length === 3) {
        return Response.json({ code: 'INVALID_TOKEN', message: 'Invalid token' }, { status: 400 });
      }
      return Response.json({ status: true });
    };
    assert.equal((await client.requestPasswordReset({ email, redirectTo })).data.status, true);
    assert.equal((await client.resetPassword({ token, newPassword })).data.status, true);
    await assert.rejects(client.resetPassword({ token, newPassword }), { code: 'bad_jwt' });
  } finally {
    globalThis.fetch = originalFetch;
  }
  assert.deepEqual(calls, [
    ['https://example.invalid/auth/request-password-reset', 'POST',
      { email, redirectTo: 'https://atlas.example.invalid/preview/#/reset-password' }],
    ['https://example.invalid/auth/reset-password', 'POST', { token, newPassword }],
    ['https://example.invalid/auth/reset-password', 'POST', { token, newPassword }],
  ]);
});

test('callback uses the outer query; cleanup preserves the hash route and other parameters', () => {
  const url = new URL('https://atlas.example.invalid/?locale=tr#/reset-password');
  url.searchParams.set('token', 'test-reset-value');
  assert.deepEqual(readPasswordResetCallback(url.href), {
    token: 'test-reset-value',
    cleanUrl: 'https://atlas.example.invalid/?locale=tr#/reset-password',
  });
  url.searchParams.set('error', 'INVALID_TOKEN');
  assert.deepEqual(readPasswordResetCallback(url.href), {
    token: null,
    cleanUrl: 'https://atlas.example.invalid/?locale=tr#/reset-password',
  });
  assert.equal(readPasswordResetCallback('https://atlas.example.invalid/#/reset-password').token, null);
});
