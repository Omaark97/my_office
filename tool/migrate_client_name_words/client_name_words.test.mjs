import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { clientNameWords, maxClientNameWords } from './client_name_words.mjs';

const cases = JSON.parse(
  readFileSync(new URL('./client_name_words_cases.json', import.meta.url), 'utf8'),
);

test('gives the same words as the app for every shared case', () => {
  assert.ok(cases.length > 10);
  for (const { name, words } of cases) {
    assert.deepEqual(clientNameWords(name), words, name);
  }
});

test('"Khatib" is found in every spelling of El Khatib', () => {
  for (const name of ['El Khatib', 'El-Khatib', 'Elkhatib', 'Al-Khatib']) {
    assert.ok(clientNameWords(name).includes('khatib'), name);
  }
});

test('stays within the size the security rules allow', () => {
  const name = 'Alexandrinos '.repeat(10).substring(0, 100);
  assert.ok(clientNameWords(name).length <= maxClientNameWords);
});
