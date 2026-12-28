// Builds the Flutter web app and the on-device SIKIKA API into dist/.
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { copyFileSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync, cpSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { build } from 'vite';

const repo = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const cache = process.env.SIKIKA_BUILD_CACHE || join(repo, '.cache');
const dist = join(repo, 'dist');
const mobile = join(repo, 'mobile');
const FLUTTER_TAG = '3.50.4';
const MODEL_URL =
  'https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/1/hand_landmarker.task';
const MODEL_SHA = 'fbc2a30080c3c557093b5ddfc334698132eb341044ccee322ccf8bcf3607cde1';

mkdirSync(cache, { recursive: true });
rmSync(dist, { recursive: true, force: true });

function flutterBin() {
  if (process.env.FLUTTER_BIN) return process.env.FLUTTER_BIN;
  const sdk = join(cache, `flutter-${FLUTTER_TAG}`);
  if (!existsSync(join(sdk, 'bin/flutter'))) {
    rmSync(sdk, { recursive: true, force: true });
    execFileSync('git', ['clone', '--depth', '1', '-b', FLUTTER_TAG, 'https://github.com/flutter/flutter.git', sdk], {
      stdio: 'inherit',
    });
  }
  return join(sdk, 'bin/flutter');
}

const flutter = flutterBin();
const env = { ...process.env, CI: 'true', FLUTTER_SUPPRESS_ANALYTICS: 'true' };
const run = (...args) => execFileSync(flutter, ['--suppress-analytics', '--no-version-check', ...args], { cwd: mobile, stdio: 'inherit', env });
run('pub', 'get', '--enforce-lockfile');
run('build', 'web', '--release', '--no-web-resources-cdn', '--no-wasm-dry-run', '--dart-define=SIKIKA_ON_DEVICE=true', '-o', dist);

const apiOut = join(cache, 'api');
await build({
  configFile: false,
  root: join(repo, 'webapp'),
  base: '/ondevice/',
  publicDir: false,
  logLevel: 'warn',
  worker: { format: 'es' },
  build: {
    outDir: apiOut,
    emptyOutDir: true,
    rollupOptions: {
      input: join(repo, 'webapp/src/api.js'),
      output: { entryFileNames: 'sikika-ondevice.js' },
    },
  },
});
cpSync(apiOut, join(dist, 'ondevice'), { recursive: true });

const wasmSrc = join(repo, 'node_modules/@mediapipe/tasks-vision/wasm');
const wasmDst = join(dist, 'mediapipe/wasm');
mkdirSync(wasmDst, { recursive: true });
for (const name of ['vision_wasm_internal', 'vision_wasm_nosimd_internal']) {
  for (const ext of ['js', 'wasm']) copyFileSync(join(wasmSrc, `${name}.${ext}`), join(wasmDst, `${name}.${ext}`));
}

const sha = (buf) => createHash('sha256').update(buf).digest('hex');
const model = join(cache, 'hand_landmarker.task');
if (!existsSync(model) || sha(readFileSync(model)) !== MODEL_SHA) {
  const res = await fetch(MODEL_URL);
  if (!res.ok) throw new Error(`Hand detector download failed: HTTP ${res.status}`);
  const buf = Buffer.from(await res.arrayBuffer());
  if (sha(buf) !== MODEL_SHA) throw new Error('Hand detector verification failed.');
  writeFileSync(model, buf);
}
copyFileSync(model, join(dist, 'mediapipe/hand_landmarker.task'));

const indexPath = join(dist, 'index.html');
const html = readFileSync(indexPath, 'utf8');
const marker = '<script src="flutter_bootstrap.js"';
if (!html.includes(marker)) throw new Error('Flutter bootstrap script not found.');
writeFileSync(indexPath, html.replace(marker, `<script type="module" src="/ondevice/sikika-ondevice.js"></script>\n  ${marker}`));
