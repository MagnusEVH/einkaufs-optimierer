// Web Worker für die 3D-Startanimation: rechnet und zeichnet auf der
// OffscreenCanvas, unabhängig vom Hauptthread (dort startet Flutter).
// Dieselbe Datei dient dem Lader als Rückfall auf dem Hauptthread (run).
import { run } from './scene.js';

export { run };

const inWorker = typeof WorkerGlobalScope !== 'undefined' && self instanceof WorkerGlobalScope;
if (inWorker) {
  let scene = null;
  // Bildlücken der Szene (> 50 ms), für den Messschalter ?messung=1
  let last = 0, frames = 0;
  const gaps = [];
  const onFrame = (ts) => { if (last && ts - last > 50) gaps.push([Math.round(last), Math.round(ts - last)]); last = ts; frames++; };
  self.onmessage = (e) => {
    const m = e.data || {};
    if (m.type === 'start') {
      try {
        scene = run(m.canvas, m.view, { onArrive: () => self.postMessage({ type: 'arrive' }), onFrame });
        self.postMessage({ type: 'running' });
      } catch (err) {
        // z. B. kein WebGL auf OffscreenCanvas (Safari vor 17)
        self.postMessage({ type: 'fail', reason: String(err && err.message || err) });
      }
    } else if (!scene) {
      // nichts
    } else if (m.type === 'resize') scene.resize(m.view);
    else if (m.type === 'leave') scene.leave();
    else if (m.type === 'stop') { self.postMessage({ type: 'stats', frames, gaps }); scene.stop(); scene = null; self.close(); }
  };
}
