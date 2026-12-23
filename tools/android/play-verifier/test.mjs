import { test } from 'node:test';
import assert from 'node:assert/strict';
import { decision, server } from './server.mjs';

const order = (state, details = {}, productId = 'acorn_arithmetic_full') => ({
  productLineItem: [{ productId, productOfferDetails: details }],
  purchaseStateContext: { purchaseState: state }
});

test('only a completed single permanent Arithmetic unlock qualifies', () => {
  assert.equal(decision(order('PURCHASED')), 'owned');
  assert.equal(decision(order('PENDING')), 'pending');
  assert.equal(decision(order('CANCELLED')), 'revoked');
  assert.equal(decision(order('PURCHASED', { refundableQuantity: 0 })), 'revoked');
  assert.equal(decision(order('PURCHASED', { consumptionState: 'CONSUMPTION_STATE_CONSUMED' })), 'revoked');
  assert.equal(decision(order('PURCHASED', { rentOfferDetails: {} })), 'invalid');
  assert.equal(decision(order('PURCHASED', { preorderOfferDetails: {} })), 'invalid');
  assert.equal(decision(order('PURCHASED', {}, 'other_game')), 'invalid');
  assert.equal(decision(order('PURCHASED', { quantity: 2 })), 'invalid');
  assert.equal(decision(order('UNKNOWN')), 'invalid');
  assert.equal(decision({}), 'invalid');
});

test('only a token is accepted, and neither customer data nor errors are returned', async (t) => {
  const requests = [];
  const app = server(async (token) => {
    requests.push(token);
    if (token === 'unavailable') throw new Error('sensitive');
    return { ...order('PURCHASED'), orderId: 'private' };
  });
  await new Promise((resolve) => app.listen(0, '127.0.0.1', resolve));
  t.after(() => app.close());
  const url = 'http://127.0.0.1:' + app.address().port + '/verify';
  const send = (body) => fetch(url, { method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body) });
  for (const body of [{ token: 'real', child: 'secret' }, { token: '..' }, {}, { token: 'x'.repeat(4096) }]) {
    assert.equal((await send(body)).status, 400);
  }
  assert.equal((await fetch(url)).status, 404);
  for (let i = 0; i < 2; i++) {
    const result = await send({ token: 'test-1' });
    assert.equal(result.headers.get('cache-control'), 'no-store');
    assert.deepEqual(await result.json(), { state: 'owned' });
  }
  const outage = await send({ token: 'unavailable' });
  assert.equal(outage.status, 503);
  assert.deepEqual(await outage.json(), { state: 'unavailable' });
  assert.deepEqual(requests, ['test-1', 'test-1', 'unavailable']);
});
