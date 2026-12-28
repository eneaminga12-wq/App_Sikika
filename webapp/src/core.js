// Browser counterpart of backend/sikika/{vision,store,model}.py.
// Keep these rules in step with the Python service.

export const MAX_BYTES = 8 * 1024 * 1024;
export const MAX_SAMPLES = 1000;
export const MIN_PER_LABEL = 5;
export const MODEL_SCHEMA = 'sikika-mediapipe-static-v1';
const FEATURES = 63;
const TREES = 180;

export class DataError extends Error {}
export class NoSingleHand extends Error {}
export class InvalidImage extends Error {}
export class VisionUnavailable extends Error {}

export function sanitizeLabel(value) {
  value = String(value ?? '').trim().toUpperCase();
  if (value.length < 1 || value.length > 40 || !/^[A-Z0-9][A-Z0-9 _'-]*$/.test(value)) {
    throw new DataError("Use a short sign label (letters, digits, spaces, hyphens).");
  }
  return value;
}

export function sanitizeParticipant(value) {
  value = String(value ?? '').trim().toLowerCase();
  if (!/^[a-z0-9][a-z0-9_-]{1,29}$/.test(value)) {
    throw new DataError('Use an anonymous participant code such as p01, not a name.');
  }
  return value;
}

export function validFeature(feature) {
  if (!feature || feature.length !== FEATURES) throw new DataError('Invalid normalized hand features.');
  const a = Float32Array.from(feature);
  for (const v of a) {
    if (!Number.isFinite(v) || Math.abs(v) > 1.01) throw new DataError('Invalid normalized hand features.');
  }
  return a;
}

// Relative to the wrist, scaled by the farthest joint; left hands are mirrored.
export function normalize(points, handedness) {
  if (!points || points.length !== 21 || points.some((p) => p.length !== 3 || !p.every(Number.isFinite))) {
    throw new NoSingleHand('Invalid hand landmarks.');
  }
  const [wx, wy, wz] = points[0];
  const rel = points.map(([x, y, z]) => [x - wx, y - wy, z - wz]);
  const scale = Math.max(...rel.map((p) => Math.hypot(...p)));
  if (scale < 1e-5) throw new NoSingleHand('Hand is too small or unclear. Try again.');
  const flip = String(handedness).toLowerCase() === 'left' ? -1 : 1;
  const out = new Float32Array(FEATURES);
  rel.forEach(([x, y, z], i) => {
    out[i * 3] = (x / scale) * flip;
    out[i * 3 + 1] = y / scale;
    out[i * 3 + 2] = z / scale;
  });
  return out;
}

export function featureKey(feature) {
  return Array.from(feature, (v) => Math.round(v * 1e4)).join(',');
}

export function emptyDataset() {
  return { revision: 0, train_revision: 0, next_id: 1, samples: [] };
}

export function addSample(ds, label, participant, split, feature) {
  label = sanitizeLabel(label);
  participant = sanitizeParticipant(participant);
  if (split !== 'train' && split !== 'test') throw new DataError('Choose training or testing.');
  const arr = validFeature(feature);
  if (ds.samples.some((s) => s.participant === participant && s.split !== split)) {
    throw new DataError('This participant code is already used in the other split. Test with a different person.');
  }
  if (ds.samples.length >= MAX_SAMPLES) {
    throw new DataError('This browser’s dataset limit is reached. Use the Python backend for larger datasets.');
  }
  const key = featureKey(arr);
  if (ds.samples.some((s) => s.key === key)) throw new DataError('Duplicate sample; perform a different example.');
  const id = ds.next_id++;
  ds.samples.push({ id, label, participant, split, feature: arr, key, created_at: new Date().toISOString() });
  ds.revision += 1;
  if (split === 'train') ds.train_revision += 1;
  return id;
}

export function counts(ds) {
  const byLabel = new Map();
  const people = { train: new Set(), test: new Set() };
  const totals = { train: 0, test: 0 };
  for (const s of ds.samples) {
    if (!byLabel.has(s.label)) byLabel.set(s.label, { label: s.label, train: 0, test: 0 });
    byLabel.get(s.label)[s.split] += 1;
    people[s.split].add(s.participant);
    totals[s.split] += 1;
  }
  return {
    revision: ds.revision,
    train_revision: ds.train_revision,
    train_count: totals.train,
    test_count: totals.test,
    train_participants: people.train.size,
    test_participants: people.test.size,
    labels: [...byLabel.values()].sort((a, b) => (a.label < b.label ? -1 : 1)),
  };
}

function rng(seed) {
  let t = seed >>> 0;
  return () => {
    t = (t + 0x6d2b79f5) >>> 0;
    let r = Math.imul(t ^ (t >>> 15), 1 | t);
    r = (r + Math.imul(r ^ (r >>> 7), 61 | r)) ^ r;
    return ((r ^ (r >>> 14)) >>> 0) / 4294967296;
  };
}

// Gini decision tree on one bootstrap sample, using sqrt(features) at each split.
function buildTree(x, y, k, rand) {
  const n = x.length;
  const draws = new Map();
  const classCount = new Float64Array(k);
  for (let i = 0; i < n; i++) {
    const j = Math.floor(rand() * n);
    draws.set(j, (draws.get(j) ?? 0) + 1);
    classCount[y[j]] += 1;
  }
  const present = classCount.filter((c) => c > 0).length;
  const weight = new Float64Array(n);
  for (const [j, c] of draws) weight[j] = (c * n) / (present * classCount[y[j]]);
  const maxFeatures = Math.max(1, Math.floor(Math.sqrt(FEATURES)));
  const nodes = [];

  const grow = (idx) => {
    const dist = new Float64Array(k);
    let total = 0;
    let kinds = 0;
    for (const i of idx) {
      if (dist[y[i]] === 0) kinds++;
      dist[y[i]] += weight[i];
      total += weight[i];
    }
    const at = nodes.length;
    nodes.push(null);
    const leaf = () => {
      nodes[at] = Array.from(dist, (d) => d / total);
      return at;
    };
    if (kinds < 2) return leaf();

    const order = Array.from({ length: FEATURES }, (_, f) => f);
    let best = null;
    let visited = 0;
    for (let o = 0; o < FEATURES && (o < maxFeatures || visited === 0); o++) {
      const r = o + Math.floor(rand() * (FEATURES - o));
      [order[o], order[r]] = [order[r], order[o]];
      const f = order[o];
      const sorted = idx.slice().sort((a, b) => x[a][f] - x[b][f]);
      if (x[sorted[0]][f] === x[sorted[sorted.length - 1]][f]) continue;
      visited++;
      const left = new Float64Array(k);
      let wl = 0;
      let sqL = 0;
      let sqR = 0;
      for (const d of dist) sqR += d * d;
      for (let s = 0; s < sorted.length - 1; s++) {
        const i = sorted[s];
        const c = y[i];
        const w = weight[i];
        const l = left[c];
        const rr = dist[c] - l;
        sqL += 2 * l * w + w * w;
        sqR += w * w - 2 * rr * w;
        left[c] += w;
        wl += w;
        const a = x[i][f];
        const b = x[sorted[s + 1]][f];
        if (a === b) continue;
        const score = sqL / wl + sqR / (total - wl);
        if (!best || score > best.score) best = { score, f, t: (a + b) / 2 };
      }
    }
    if (!best) return leaf();
    const L = [];
    const R = [];
    for (const i of idx) (x[i][best.f] <= best.t ? L : R).push(i);
    if (!L.length || !R.length) return leaf();
    nodes[at] = { f: best.f, t: best.t, l: grow(L), r: grow(R) };
    return at;
  };
  grow([...draws.keys()]);
  return nodes;
}

function distance(a, b) {
  let s = 0;
  for (let i = 0; i < FEATURES; i++) s += (a[i] - b[i]) ** 2;
  return Math.sqrt(s);
}

function nearest(points, q, skip = -1) {
  let best = Infinity;
  for (let i = 0; i < points.length; i++) {
    if (i !== skip) best = Math.min(best, distance(points[i], q));
  }
  return best;
}

function quantile(values, q) {
  const v = values.slice().sort((a, b) => a - b);
  const pos = (v.length - 1) * q;
  const lo = Math.floor(pos);
  const hi = Math.ceil(pos);
  return v[lo] + (v[hi] - v[lo]) * (pos - lo);
}

export function checkTrainable(samples) {
  const train = samples.filter((s) => s.split === 'train');
  const labels = [...new Set(train.map((s) => s.label))].sort();
  if (labels.length < 2) throw new DataError('Collect at least two different verified sign labels.');
  for (const label of labels) {
    if (train.filter((s) => s.label === label).length < MIN_PER_LABEL) {
      throw new DataError(`Collect at least ${MIN_PER_LABEL} training examples of ${label}.`);
    }
  }
  return { train, labels };
}

export function trainModel(samples, trainRevision) {
  const { train, labels } = checkTrainable(samples);
  const x = train.map((s) => validFeature(s.feature));
  const y = train.map((s) => labels.indexOf(s.label));
  const rand = rng(42);
  const trees = Array.from({ length: TREES }, () => buildTree(x, y, labels.length, rand));
  const groups = labels.map((_, c) => x.filter((_, i) => y[i] === c));
  const thresholds = groups.map((g) => {
    const d = g.map((p, i) => nearest(g, p, i));
    return Math.min(1.8, Math.max(0.12, quantile(d, 0.9) * 1.65));
  });
  return {
    schema: MODEL_SCHEMA,
    classes: labels,
    trees,
    groups,
    thresholds,
    train_revision: trainRevision,
    version: crypto.randomUUID().replaceAll('-', '').slice(0, 12),
    samples: train.length,
    created_at: new Date().toISOString(),
  };
}

export function modelStatus(model, trainRevision) {
  return {
    trained: Boolean(model),
    stale: Boolean(model && model.train_revision !== trainRevision),
    model_version: model ? model.version : null,
    trained_labels: model ? [...model.classes] : [],
    trained_samples: model ? model.samples : 0,
    model_load_error: false,
  };
}

export function predict(model, feature, trainRevision) {
  const q = validFeature(feature);
  if (!model) return { recognized: false, label: null, reason: 'model_not_trained', score: null };
  if (model.train_revision !== trainRevision) {
    return { recognized: false, label: null, reason: 'model_stale', score: null };
  }
  const probs = new Float64Array(model.classes.length);
  for (const tree of model.trees) {
    let node = tree[0];
    while (!Array.isArray(node)) node = tree[q[node.f] <= node.t ? node.l : node.r];
    node.forEach((p, i) => (probs[i] += p));
  }
  let best = 0;
  for (let i = 1; i < probs.length; i++) if (probs[i] > probs[best]) best = i;
  const score = probs[best] / model.trees.length;
  const accepted = score >= 0.68 && nearest(model.groups[best], q) <= model.thresholds[best];
  return {
    recognized: accepted,
    label: accepted ? model.classes[best] : null,
    reason: accepted ? 'match' : 'uncertain',
    score: Math.round(score * 1000) / 1000,
    score_description: 'Random Forest vote fraction; not calibrated confidence.',
    requires_confirmation: true,
    model_version: model.version,
  };
}

export function evaluate(model, samples, trainRevision) {
  const status = modelStatus(model, trainRevision);
  if (!status.trained || status.stale) throw new DataError('Train or retrain the current dataset first.');
  const tests = samples.filter((s) => s.split === 'test');
  if (!tests.length) throw new DataError('Collect separate test examples from participant codes not used for training.');
  const matrix = {};
  let correct = 0;
  let rejected = 0;
  for (const t of tests) {
    const p = predict(model, t.feature, trainRevision);
    const actual = t.label;
    const guess = p.label ?? 'UNKNOWN';
    if (!Object.hasOwn(matrix, actual)) matrix[actual] = {};
    matrix[actual][guess] = (Object.hasOwn(matrix[actual], guess) ? matrix[actual][guess] : 0) + 1;
    correct += guess === actual;
    rejected += !p.recognized;
  }
  return {
    total: tests.length,
    correct,
    accuracy: correct / tests.length,
    rejected,
    test_participants: new Set(tests.map((t) => t.participant)).size,
    matrix,
    model_version: status.model_version,
    note: 'Held-out sample result, not clinical accuracy. Use verified signs and varied signers.',
  };
}
