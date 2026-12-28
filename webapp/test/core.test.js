// Synthetic features check software mechanics only, not sign accuracy.
import test from 'node:test';
import assert from 'node:assert/strict';
import {
  addSample, counts, emptyDataset, evaluate, modelStatus, normalize, predict, trainModel,
} from '../src/core.js';

function features(cls, seed) {
  const a = new Float32Array(63);
  if (cls === 0) a.fill(0.8, 3, 20);
  else a.fill(-0.8, 30, 54);
  let s = seed * 101 + cls + 1;
  for (let i = 0; i < 63; i++) {
    s = (s * 16807) % 2147483647;
    a[i] += ((s / 2147483647) - 0.5) * 0.08;
  }
  return a;
}

test('normalization is translation and scale invariant', () => {
  const pts = Array.from({ length: 21 }, (_, i) => [i * 0.3, (i % 5) * 0.7, i * 0.1]);
  const a = normalize(pts, 'Right');
  const b = normalize(pts.map(([x, y, z]) => [x * 2 + 10, y * 2 + 5, z * 2 + 3]), 'Right');
  a.forEach((v, i) => assert.ok(Math.abs(v - b[i]) < 1e-5));
  assert.equal(normalize(pts, 'Left')[3], -a[3]);
  assert.throws(() => normalize(Array.from({ length: 21 }, () => [0, 0, 0]), 'Right'));
});

test('train, evaluate, predict and stale flow', () => {
  const ds = emptyDataset();
  assert.equal(predict(null, features(0, 1), 0).reason, 'model_not_trained');
  assert.throws(() => trainModel(ds.samples, 0));
  for (const [label, cls] of [['TEST A', 0], ['TEST B', 1]]) {
    for (let i = 0; i < 5; i++) addSample(ds, label, 'p01', 'train', features(cls, i));
  }
  assert.throws(() => addSample(ds, 'TEST A', 'p01', 'test', features(0, 9)), /other split/);
  assert.throws(() => addSample(ds, 'TEST A', 'p01', 'train', features(0, 0)), /Duplicate/);
  for (const [label, cls] of [['TEST A', 0], ['TEST B', 1]]) addSample(ds, label, 'p02', 'test', features(cls, 11));
  assert.equal(counts(ds).train_count, 10);

  const model = structuredClone(trainModel(ds.samples, ds.train_revision));
  assert.ok(modelStatus(model, ds.train_revision).trained);
  const ev = evaluate(model, ds.samples, ds.train_revision);
  assert.equal(ev.total, 2);
  assert.equal(ev.correct, 2);
  assert.equal(predict(model, features(0, 20), ds.train_revision).label, 'TEST A');
  assert.equal(predict(model, features(1, 20), ds.train_revision).label, 'TEST B');
  assert.equal(predict(model, new Float32Array(63).fill(0.95), ds.train_revision).recognized, false);

  addSample(ds, 'TEST A', 'p03', 'train', features(0, 30));
  assert.equal(predict(model, features(0, 20), ds.train_revision).reason, 'model_stale');
});
