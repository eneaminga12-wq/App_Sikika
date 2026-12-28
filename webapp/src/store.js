import { emptyDataset, MODEL_SCHEMA } from './core.js';

let opening = null;

function open() {
  opening ??= new Promise((resolve, reject) => {
    let req;
    try {
      req = indexedDB.open('sikika-research', 1);
    } catch (e) {
      reject(e);
      return;
    }
    req.onupgradeneeded = () => req.result.createObjectStore('kv');
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  }).catch(() => {
    opening = null;
    throw new Error('This browser is blocking local storage, so training data cannot be saved.');
  });
  return opening;
}

// Runs fn atomically inside one IndexedDB transaction.
export async function transaction(fn, write = false) {
  const db = await open();
  return new Promise((resolve, reject) => {
    const tx = db.transaction('kv', write ? 'readwrite' : 'readonly');
    const kv = tx.objectStore('kv');
    const state = {};
    let pending = 2;
    let out;
    let failure;
    for (const key of ['dataset', 'model']) {
      const r = kv.get(key);
      r.onsuccess = () => {
        state[key] = r.result;
        if (--pending) return;
        state.dataset ??= emptyDataset();
        if (state.model?.schema !== MODEL_SCHEMA) state.model = null;
        try {
          out = fn(state, kv);
        } catch (e) {
          failure = e;
          tx.abort();
        }
      };
    }
    tx.oncomplete = () => resolve(out);
    tx.onabort = tx.onerror = () =>
      reject(failure ?? new Error('This browser could not save training data. Free up storage and try again.'));
  });
}
