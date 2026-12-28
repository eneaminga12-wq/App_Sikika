// Browser counterpart of backend/sikika/api.py. Images and landmarks stay on this device.
import {
  MIN_PER_LABEL, NoSingleHand, addSample, checkTrainable, counts, emptyDataset, modelStatus, predict,
} from './core.js';
import { detectorReady, extract, initDetector } from './detector.js';
import { transaction } from './store.js';

const TRANSLATIONS = {
  HELP: 'NISAIDIE', YES: 'NDIYO', NO: 'HAPANA', WATER: 'MAJI', PAIN: 'MAUMIVU', DOCTOR: 'DAKTARI',
  MEDICINE: 'DAWA', EMERGENCY: 'DHARURA', STOP: 'SIMAMA', FOOD: 'CHAKULA', TOILET: 'CHOONI', 'THANK YOU': 'ASANTE',
};
const LABELS = [...'ABCDEFGHIJKLMNOPQRSTUVWXYZ', ...Object.keys(TRANSLATIONS)];

let worker;
let seq = 0;
function compute(op, ...args) {
  worker ??= new Worker(new URL('./worker.js', import.meta.url), { type: 'module' });
  const id = ++seq;
  return new Promise((resolve, reject) => {
    const done = (e) => {
      if (e.data.id !== id) return;
      worker.removeEventListener('message', done);
      if (e.data.error) reject(new Error(e.data.error));
      else resolve(e.data.result);
    };
    worker.addEventListener('message', done);
    worker.addEventListener('error', () => {
      worker = undefined;
      reject(new Error('The model could not run in this browser.'));
    }, { once: true });
    worker.postMessage({ id, op, args });
  });
}

const consented = (fields) => fields?.consent === 'true';

async function status() {
  try {
    await initDetector();
  } catch {}
  return transaction((s) => ({
    ...counts(s.dataset),
    ...modelStatus(s.model, s.dataset.train_revision),
    detector_ready: detectorReady(),
    min_per_label: MIN_PER_LABEL,
    experimental: true,
    on_device: true,
  }));
}

const routes = {
  'GET /health': () => ({ status: 'ok', app: 'SIKIKA', version: '1.0.0', experimental: true }),
  'GET /api/status': status,
  'GET /api/labels': () => ({
    labels: LABELS,
    note: 'Labels only; verify every sign with Tanzania Sign Language users. Static one-hand signs only.',
  }),
  'GET /api/training/export': () =>
    transaction(({ dataset: d }) => ({
      schema: 'sikika-landmarks-v1',
      revision: d.revision,
      train_revision: d.train_revision,
      samples: d.samples.map(({ key, feature, ...s }) => ({ ...s, feature: Array.from(feature) })),
      warning: 'Use consented research data only; anonymized landmark features can still be sensitive.',
    })),
  'POST /api/training/sample': async ({ bytes, fields }) => {
    if (!consented(fields)) throw new Error('Consent and sign-label verification are required.');
    const { feature, hand } = await extract(bytes);
    return transaction(({ dataset }, kv) => {
      const sample_id = addSample(dataset, fields.label, fields.participant, fields.split, feature);
      kv.put(dataset, 'dataset');
      return { saved: true, sample_id, handedness: hand, ...counts(dataset) };
    }, true);
  },
  'POST /api/training/train': async () => {
    const d = await transaction((s) => s.dataset);
    checkTrainable(d.samples);
    const model = await compute('train', d.samples, d.train_revision);
    return transaction(({ dataset }, kv) => {
      kv.put(model, 'model');
      return modelStatus(model, dataset.train_revision);
    }, true);
  },
  'POST /api/training/evaluate': async () => {
    const { dataset, model } = await transaction((s) => s);
    return compute('evaluate', model, dataset.samples, dataset.train_revision);
  },
  'POST /api/training/clear': () =>
    transaction((_, kv) => {
      kv.put(emptyDataset(), 'dataset');
      kv.delete('model');
      return { cleared: true };
    }, true),
  'POST /api/ai/predict': async ({ bytes, fields }) => {
    if (!consented(fields)) throw new Error('Consent is required to process a camera image.');
    const before = await transaction((s) => modelStatus(s.model, s.dataset.train_revision));
    if (!before.trained || before.stale) {
      return { recognized: false, label: null, reason: before.stale ? 'model_stale' : 'model_not_trained', score: null };
    }
    let found;
    try {
      found = await extract(bytes);
    } catch (e) {
      if (e instanceof NoSingleHand) {
        return { recognized: false, label: null, reason: 'no_single_hand', message: e.message, score: null };
      }
      throw e;
    }
    const result = await transaction((s) => predict(s.model, found.feature, s.dataset.train_revision));
    result.handedness = found.hand;
    if (result.label) {
      result.text_en = result.label;
      result.text_sw = Object.hasOwn(TRANSLATIONS, result.label) ? TRANSLATIONS[result.label] : result.label;
    }
    return result;
  },
};

window.sikikaOnDevice = async (method, path, fieldsJson, bytes) => {
  try {
    const route = routes[`${method} ${path}`];
    if (!route) throw new Error('Unknown request.');
    const data = await route({ fields: fieldsJson ? JSON.parse(fieldsJson) : {}, bytes });
    return JSON.stringify({ data });
  } catch (e) {
    return JSON.stringify({ error: e?.message || 'Something went wrong. Try again.' });
  }
};
