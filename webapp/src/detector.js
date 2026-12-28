import { FilesetResolver, HandLandmarker } from '@mediapipe/tasks-vision';
import { MAX_BYTES, InvalidImage, NoSingleHand, VisionUnavailable, normalize } from './core.js';

let landmarker = null;
let loading = null;

export function initDetector(base = '/mediapipe') {
  loading ??= (async () => {
    try {
      const files = await FilesetResolver.forVisionTasks(`${base}/wasm`);
      landmarker = await HandLandmarker.createFromOptions(files, {
        baseOptions: { modelAssetPath: `${base}/hand_landmarker.task`, delegate: 'CPU' },
        runningMode: 'IMAGE',
        numHands: 2,
        minHandDetectionConfidence: 0.55,
        minHandPresenceConfidence: 0.55,
      });
      return true;
    } catch {
      loading = null;
      throw new VisionUnavailable('The hand detector could not load. Check your internet connection and try again.');
    }
  })();
  return loading;
}

export const detectorReady = () => landmarker !== null;

async function decode(bytes) {
  if (!bytes?.byteLength || bytes.byteLength > MAX_BYTES) throw new InvalidImage('Choose an image smaller than 8 MB.');
  let bitmap;
  try {
    bitmap = await createImageBitmap(new Blob([bytes]), { imageOrientation: 'from-image' });
  } catch {
    throw new InvalidImage('Not a supported image. Use JPEG or PNG.');
  }
  const { width, height } = bitmap;
  if (width * height > 24_000_000) {
    bitmap.close();
    throw new InvalidImage('Image is too large. Choose a smaller photo.');
  }
  const scale = Math.min(1, 1280 / Math.max(width, height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.round(width * scale));
  canvas.height = Math.max(1, Math.round(height * scale));
  const ctx = canvas.getContext('2d');
  ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  return canvas;
}

export async function extract(bytes) {
  const image = await decode(bytes);
  await initDetector();
  let result;
  try {
    result = landmarker.detect(image);
  } catch {
    throw new InvalidImage('MediaPipe could not process this image.');
  }
  if (result.landmarks.length !== 1) {
    throw new NoSingleHand('Show exactly one clearly visible hand. Moving or two-hand signs are not supported.');
  }
  const { width: w, height: h } = image;
  // MediaPipe z follows the x scale, as in the Python detector.
  const pts = result.landmarks[0].map((p) => [p.x * w, p.y * h, p.z * w]);
  const hand = result.handedness?.[0]?.[0]?.categoryName ?? 'unknown';
  return { feature: normalize(pts, hand), hand };
}
