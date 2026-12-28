import { trainModel, evaluate } from './core.js';

self.onmessage = ({ data: { id, op, args } }) => {
  try {
    const result = op === 'train' ? trainModel(...args) : evaluate(...args);
    self.postMessage({ id, result });
  } catch (e) {
    self.postMessage({ id, error: e.message });
  }
};
