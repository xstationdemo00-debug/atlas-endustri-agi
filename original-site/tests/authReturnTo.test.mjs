import test from 'node:test';
import assert from 'node:assert/strict';
import { authPagePath, safeReturnTo } from '../src/lib/authReturnTo.js';

const origin = 'https://atlas.example';

test('the services and support entry points keep their hash-router destination across auth pages', () => {
  for (const route of ['/guvenli-talep', '/destek']) {
    const entry = new URL(`/#/login?returnTo=${encodeURIComponent(route)}`, origin);
    assert.equal(entry.search, '');
    const routeSearch = entry.hash.slice(entry.hash.indexOf('?'));
    const registerPath = authPagePath('/register', safeReturnTo(routeSearch, origin));
    const loginPath = authPagePath('/login', safeReturnTo(new URL(registerPath, origin).search, origin));
    assert.equal(safeReturnTo(new URL(loginPath, origin).search, origin), route);
  }
});

test('default auth navigation has no return destination', () => {
  assert.equal(safeReturnTo('', origin), '/');
  assert.equal(authPagePath('/login', '/'), '/login');
});

test('external and ambiguous redirect destinations fall back to the dashboard', () => {
  for (const target of ['https://outside.example/', '//outside.example/', '/\\outside.example/', '/.//outside.example/']) {
    const search = `?${new URLSearchParams({ returnTo: target })}`;
    assert.equal(safeReturnTo(search, origin), '/', target);
  }
});

test('valid flow parameters survive while legacy auth bootstrap parameters are removed', () => {
  const returnTo = '/destek?topic=technical%20help&clear_access_token=1&from_url=%2Flogin';
  assert.equal(safeReturnTo(`?${new URLSearchParams({ returnTo })}`, origin), '/destek?topic=technical+help');
});
