// Lader der 3D-Startanimation (app/web/intro3d.js, klein). Die Szene selbst
// (Three.js) steckt in intro3d_worker.js und läuft dort in einem Web Worker
// auf einer OffscreenCanvas: So friert sie nicht ein, während Flutter auf dem
// Hauptthread startet. Kann der Browser das nicht (kein OffscreenCanvas oder
// kein WebGL im Worker, z. B. Safari vor 17), läuft dieselbe Szene wie früher
// auf dem Hauptthread. ?intro3d=main erzwingt das zum Vergleichen.
// Quelle: app/tool/intro3d/, bauen mit npm run build.

const WORKER_URL = new URL('./intro3d_worker.js', import.meta.url);

export function start(box, opts = {}) {
  const view = () => ({
    w: box.clientWidth || window.innerWidth,
    h: box.clientHeight || window.innerHeight,
    dpr: window.devicePixelRatio || 1,
    mobile: Math.min(window.innerWidth, window.innerHeight) < 600,
  });
  let canvas = null, worker = null, local = null;
  let stopped = false, leaving = false, failed = false, mainStats = null;
  const fresh = () => {
    if (canvas) canvas.remove();
    canvas = document.createElement('canvas');
    canvas.className = 'intro3d';
    box.insertBefore(canvas, box.firstChild);
  };
  const fail = () => {
    if (failed) return;
    failed = true;
    if (canvas) canvas.remove();
    if (opts.onFail) opts.onFail();
  };

  // Rückfall: Szene auf dem Hauptthread (frische Leinwand, die alte gehört
  // schon dem Worker)
  const onMain = () => {
    if (stopped || local || failed) return;
    if (worker) { worker.terminate(); worker = null; }
    fresh();
    import(WORKER_URL.href).then((m) => {
      if (stopped) return;
      // Bildlücken der Szene (> 50 ms), für den Messschalter ?messung=1
      let last = 0, frames = 0;
      const gaps = [];
      const onFrame = (ts) => { if (last && ts - last > 50) gaps.push([Math.round(last), Math.round(ts - last)]); last = ts; frames++; };
      mainStats = () => ({ where: 'Hauptthread', frames, gaps });
      local = m.run(canvas, view(), { onArrive: opts.onArrive, onFrame });
      if (leaving) local.leave();
      if (opts.onMode) opts.onMode('main');
    }).catch(fail);
  };

  const onResize = () => {
    if (worker) worker.postMessage({ type: 'resize', view: view() });
    else if (local) local.resize(view());
  };
  window.addEventListener('resize', onResize);

  fresh();
  const canWorker = typeof OffscreenCanvas !== 'undefined'
    && typeof canvas.transferControlToOffscreen === 'function'
    && !/[?&]intro3d=main/.test(location.search);
  if (canWorker) {
    try {
      worker = new Worker(WORKER_URL, { type: 'module' });
      worker.onmessage = (e) => {
        const t = e.data && e.data.type;
        if (t === 'arrive') { if (opts.onArrive) opts.onArrive(); }
        else if (t === 'running') { if (opts.onMode) opts.onMode('worker'); }
        else if (t === 'stats') { if (opts.onStats) opts.onStats(e.data); }
        else if (t === 'fail') onMain();
      };
      worker.onerror = (e) => { if (e && e.preventDefault) e.preventDefault(); onMain(); };
      const off = canvas.transferControlToOffscreen();
      worker.postMessage({ type: 'start', canvas: off, view: view() }, [off]);
    } catch (e) {
      onMain();
    }
  } else {
    onMain();
  }

  return {
    leave() {
      leaving = true;
      if (worker) worker.postMessage({ type: 'leave' });
      if (local) local.leave();
    },
    stop() {
      stopped = true;
      window.removeEventListener('resize', onResize);
      if (worker) {
        const w = worker;
        worker = null;
        w.postMessage({ type: 'stop' });
        setTimeout(() => w.terminate(), 300);
      }
      if (local) {
        local.stop();
        if (mainStats && opts.onStats) opts.onStats(mainStats());
      }
    },
  };
}
