import assert from 'node:assert/strict';
import test from 'node:test';
import { formatMoney, parseAmount } from '../src/money.js';

test('formats Canadian dollars', () => assert.equal(formatMoney(2500), '$2,500.00'));
test('accepts valid amounts', () => assert.equal(parseAmount(' 10.50 '), 10.5));
test('rejects bad amounts', () => {
  for (const bad of ['', '-5', '0', '1.234', '1e9', '<script>']) assert.equal(parseAmount(bad), null);
});
