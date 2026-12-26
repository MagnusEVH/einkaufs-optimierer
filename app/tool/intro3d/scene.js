// 3D-Startanimation: Einkaufswagen mit Prozentzeichen fährt eine luftige,
// minimalistische Einkaufsstraße hinauf. Läuft im Web Worker (worker.js) auf
// einer OffscreenCanvas, damit Flutters Start die Szene nicht anhält; sonst
// auf dem Hauptthread (Lader: intro3d.js). Hier kein DOM: nur Leinwand + Maße.
// Bauen: cd app/tool/intro3d && npm ci && npm run build
import {
  WebGLRenderer, Scene, PerspectiveCamera, FogExp2, HemisphereLight, DirectionalLight,
  Group, Mesh, InstancedMesh, Object3D, BoxGeometry, CylinderGeometry, CapsuleGeometry,
  TorusGeometry, PlaneGeometry, SphereGeometry, MeshStandardMaterial, MeshPhysicalMaterial,
  MeshBasicMaterial, CanvasTexture, PMREMGenerator, ACESFilmicToneMapping, SRGBColorSpace,
  PCFShadowMap, AdditiveBlending, Vector3, Quaternion, Matrix4, MathUtils,
  Timer, Sprite, SpriteMaterial, RepeatWrapping,
} from 'three';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';

const BG = 0xF3ECE1;
// Leinwand für Texturen: im Worker gibt es kein document
const makeCanvas = () => (typeof document !== 'undefined' ? document.createElement('canvas') : new OffscreenCanvas(1, 1));
// requestAnimationFrame gibt es im Worker erst ab Safari 16.4 / Chrome 69
const raf = typeof requestAnimationFrame === 'function'
  ? (f) => requestAnimationFrame(f)
  : (f) => setTimeout(() => f(performance.now()), 16);
const deg = MathUtils.degToRad;
const clamp = (x, lo, hi) => (x < lo ? lo : x > hi ? hi : x);
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };

// Palette aus dem Wappen: Creme, warmer Stein, Wappenrot, Burgund, Gold
const C = {
  ground: 0xECE4D8, road: 0xDDD3C5, curb: 0xF2EBE0, stone: 0xE2D6C4,
  walls: [0xF2EADD, 0xE9DDCB, 0xEFE3D2],
  red: 0x9C2F2C, burgundy: 0x6A1F25, gold: 0xC49A4A, cream: 0xEADCC0,
  bronze: 0x4A3B2E, trunk: 0x8C7A66, leaf: [0xB7B48C, 0xA9A77E, 0xC2BC93],
  // Supermärkte unterscheidbar: warmes Rot, Sonnengelb, Tiefblau
  shop: [0xB8362F, 0xE2AE38, 0x1F4C8F],
  route: 0x14233F, // Marineblau der Marke
};

// Gläserne Preis-Schilder (-30 %, Bestpreis, Top) als Bild für ein Sprite
function tagTexture(label, color) {
  const W = 512, H = 224, x = 24, y = 24, w = W - 48, h = H - 48, r = 84;
  const c = makeCanvas();
  c.width = W; c.height = H;
  const g = c.getContext('2d');
  const path = () => {
    g.beginPath();
    g.moveTo(x + r, y); g.lineTo(x + w - r, y); g.arcTo(x + w, y, x + w, y + r, r);
    g.lineTo(x + w, y + h - r); g.arcTo(x + w, y + h, x + w - r, y + h, r);
    g.lineTo(x + r, y + h); g.arcTo(x, y + h, x, y + h - r, r);
    g.lineTo(x, y + r); g.arcTo(x, y, x + r, y, r); g.closePath();
  };
  g.shadowColor = 'rgba(70,45,25,0.28)'; g.shadowBlur = 26; g.shadowOffsetY = 10;
  path(); g.fillStyle = 'rgba(255,253,248,0.74)'; g.fill();
  g.shadowColor = 'transparent';
  const edge = g.createLinearGradient(0, y, 0, y + h);
  edge.addColorStop(0, 'rgba(255,255,255,0.95)'); edge.addColorStop(0.55, 'rgba(255,255,255,0.15)'); edge.addColorStop(1, 'rgba(255,255,255,0.45)');
  g.lineWidth = 4; g.strokeStyle = edge; path(); g.stroke();
  g.fillStyle = color;
  g.beginPath(); g.arc(x + 74, H / 2, 17, 0, Math.PI * 2); g.fill();
  let fs = 84;
  const font = (n) => '700 ' + n + 'px -apple-system, "SF Pro Display", "Segoe UI", Roboto, sans-serif';
  g.font = font(fs);
  while (g.measureText(label).width > w - 170 && fs > 40) { fs -= 4; g.font = font(fs); }
  g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText(label, x + 74 + 30 + (w - 74 - 30) / 2 - 10, H / 2 + 4);
  const t = new CanvasTexture(c);
  t.colorSpace = SRGBColorSpace;
  return t;
}

// Leuchtende Routenlinie: Marineblau mit hellen Impulsen
function routeTexture() {
  const c = makeCanvas();
  c.width = 8; c.height = 128;
  const g = c.getContext('2d');
  const grd = g.createLinearGradient(0, 0, 0, 128);
  grd.addColorStop(0, '#14233F'); grd.addColorStop(0.62, '#14233F');
  grd.addColorStop(0.8, '#C39A5B'); grd.addColorStop(0.86, '#14233F'); grd.addColorStop(1, '#14233F');
  g.fillStyle = grd; g.fillRect(0, 0, 8, 128);
  const t = new CanvasTexture(c);
  t.colorSpace = SRGBColorSpace;
  t.wrapS = t.wrapT = RepeatWrapping;
  return t;
}

function haloTexture() {
  const c = makeCanvas();
  c.width = 64; c.height = 4;
  const g = c.getContext('2d');
  const grd = g.createLinearGradient(0, 0, 64, 0);
  grd.addColorStop(0, 'rgba(20,35,63,0)'); grd.addColorStop(0.5, 'rgba(70,100,160,0.45)'); grd.addColorStop(1, 'rgba(20,35,63,0)');
  g.fillStyle = grd; g.fillRect(0, 0, 64, 4);
  const t = new CanvasTexture(c);
  t.colorSpace = SRGBColorSpace;
  return t;
}

const matte = (c, r = 0.9) => new MeshStandardMaterial({ color: c, roughness: r, metalness: 0 });

function radialTexture(stops) {
  const c = makeCanvas();
  c.width = c.height = 128;
  const g = c.getContext('2d');
  const grd = g.createRadialGradient(64, 64, 0, 64, 64, 64);
  for (const [o, col] of stops) grd.addColorStop(o, col);
  g.fillStyle = grd;
  g.fillRect(0, 0, 128, 128);
  const t = new CanvasTexture(c);
  t.colorSpace = SRGBColorSpace;
  return t;
}

// Flacher Bodenfleck (Kontaktschatten, Lichtschein)
function decal(tex, w, d, opacity, additive) {
  const mat = new MeshBasicMaterial({ map: tex, transparent: true, depthWrite: false, opacity });
  if (additive) mat.blending = AdditiveBlending;
  const m = new Mesh(new PlaneGeometry(w, d), mat);
  m.rotation.x = -Math.PI / 2;
  m.renderOrder = 1;
  return m;
}

function shadowed(obj, cast = true, receive = true) {
  obj.traverse((o) => { if (o.isMesh) { o.castShadow = cast; o.receiveShadow = receive; } });
  return obj;
}

function rodGeo(a, b, r) {
  const dir = new Vector3().subVectors(b, a);
  const len = dir.length();
  const g = new CylinderGeometry(r, r, len, 10, 1);
  const q = new Quaternion().setFromUnitVectors(new Vector3(0, 1, 0), dir.clone().normalize());
  g.applyMatrix4(new Matrix4().compose(a.clone().addScaledVector(dir, 0.5), q, new Vector3(1, 1, 1)));
  return g;
}

function buildCart(tex) {
  // Hochglänzendes Chrom: wenig Rauheit, kräftige Spiegelung der Umgebung
  const chrome = new MeshPhysicalMaterial({ color: 0xE4E6E8, metalness: 1, roughness: 0.12, clearcoat: 0.6, clearcoatRoughness: 0.08, envMap: tex.env, envMapIntensity: 1.5 });
  const rubber = matte(0x221D19, 0.6);
  const leather = new MeshPhysicalMaterial({ color: C.burgundy, roughness: 0.5, clearcoat: 0.35, clearcoatRoughness: 0.35, envMap: tex.env, envMapIntensity: 0.6 });
  const cart = new Group();   // Fahrposition
  const body = new Group();   // Federung (Nicken, Wippen)
  cart.add(body);

  const V = (x, y, z) => new Vector3(x, y, z);
  const T = { x: 0.29, y: 0.96, z0: -0.47, z1: 0.42 };
  const B = { x: 0.23, y: 0.5, z0: -0.3, z1: 0.38 };
  const top = [V(-T.x, T.y, T.z0), V(T.x, T.y, T.z0), V(T.x, T.y, T.z1), V(-T.x, T.y, T.z1)];
  const bot = [V(-B.x, B.y, B.z0), V(B.x, B.y, B.z0), V(B.x, B.y, B.z1), V(-B.x, B.y, B.z1)];
  const rods = [];
  const L = MathUtils.lerp;
  for (let i = 0; i < 4; i++) {
    rods.push(rodGeo(top[i], top[(i + 1) % 4], 0.015), rodGeo(bot[i], bot[(i + 1) % 4], 0.012), rodGeo(bot[i], top[i], 0.012));
  }
  for (let k = 1; k < 7; k++) {
    const f = k / 7;
    for (const s of [-1, 1]) rods.push(rodGeo(V(s * B.x, B.y, L(B.z0, B.z1, f)), V(s * T.x, T.y, L(T.z0, T.z1, f)), 0.0075));
  }
  for (let k = 1; k < 5; k++) {
    const f = k / 5;
    rods.push(rodGeo(V(L(-B.x, B.x, f), B.y, B.z0), V(L(-T.x, T.x, f), T.y, T.z0), 0.0075));
    rods.push(rodGeo(V(L(-B.x, B.x, f), B.y, B.z1), V(L(-T.x, T.x, f), T.y, T.z1), 0.0075));
    rods.push(rodGeo(V(L(-B.x, B.x, f), B.y, B.z0), V(L(-B.x, B.x, f), B.y, B.z1), 0.0075));
  }
  for (const s of [-1, 1]) {
    const mid = L(T.y, B.y, 0.5);
    rods.push(rodGeo(V(s * L(T.x, B.x, 0.5), mid, L(T.z0, B.z0, 0.5)), V(s * L(T.x, B.x, 0.5), mid, L(T.z1, B.z1, 0.5)), 0.009));
  }
  const hA = V(-T.x, 1.08, 0.6), hB = V(T.x, 1.08, 0.6);
  rods.push(rodGeo(top[3], hA, 0.014), rodGeo(top[2], hB, 0.014));
  const base = [V(-0.24, 0.13, -0.38), V(0.24, 0.13, -0.38), V(0.25, 0.13, 0.4), V(-0.25, 0.13, 0.4)];
  for (let i = 0; i < 4; i++) rods.push(rodGeo(base[i], base[(i + 1) % 4], 0.013));
  rods.push(rodGeo(bot[3], base[3], 0.013), rodGeo(bot[2], base[2], 0.013));
  rods.push(rodGeo(V(-B.x, B.y, B.z0 + 0.05), base[0], 0.011), rodGeo(V(B.x, B.y, B.z0 + 0.05), base[1], 0.011));
  // Alle Streben in eine Zeichnung zusammenfassen
  body.add(shadowed(new Mesh(mergeGeometries(rods), chrome), true, false));

  const grip = new Mesh(new CapsuleGeometry(0.036, 0.5, 8, 20), leather);
  grip.rotation.z = Math.PI / 2;
  grip.position.set(0, 1.08, 0.6);
  body.add(shadowed(grip, true, false));

  const wheels = [];
  const wGeo = new CylinderGeometry(0.068, 0.068, 0.044, 28);
  const hubGeo = new CylinderGeometry(0.028, 0.028, 0.052, 16);
  for (const p of base) {
    const w = new Group();
    w.position.set(p.x, 0.068, p.z);
    const tire = new Mesh(wGeo, rubber); tire.rotation.z = Math.PI / 2;
    const hub = new Mesh(hubGeo, chrome); hub.rotation.z = Math.PI / 2;
    w.add(tire, hub);
    cart.add(shadowed(w, true, false));
    wheels.push(w);
    // Satter Kontaktschatten direkt unter jedem Rad
    const c = decal(tex.contact, 0.2, 0.2, 0.85);
    c.position.set(p.x, 0.004, p.z);
    cart.add(c);
  }
  const under = decal(tex.contact, 0.95, 1.25, 0.55);
  under.position.y = 0.003;
  cart.add(under);

  // Prozentzeichen: satinierter Lack in Wappenrot mit goldener Lichtkante
  const satin = new MeshPhysicalMaterial({
    color: 0x8A2320, roughness: 0.45, metalness: 0.05, clearcoat: 0.6, clearcoatRoughness: 0.35,
    sheen: 0.55, sheenColor: 0xE9C27A, sheenRoughness: 0.35, envMap: tex.env, envMapIntensity: 1.0,
  });
  const pct = new Group();
  const ring = new TorusGeometry(0.085, 0.04, 28, 56);
  const r1 = new Mesh(ring, satin); r1.position.set(-0.11, 0.11, 0);
  const r2 = new Mesh(ring, satin); r2.position.set(0.11, -0.11, 0);
  const bar = new Mesh(new CapsuleGeometry(0.04, 0.34, 10, 28), satin);
  bar.rotation.z = deg(-42);
  pct.add(r1, r2, bar);
  shadowed(pct, true, true);
  const pctHolder = new Group();
  pctHolder.position.set(0, 0.86, 0.02);
  pctHolder.scale.setScalar(1.2);
  pctHolder.add(pct);
  body.add(pctHolder);

  return { cart, body, wheels, pct, pctHolder };
}

// Moderner, freistehender Pavillon mit abgerundeten Kanten
function pavilion(s, w, h, d, accent, wall, tex) {
  const g = new Group();
  const winH = Math.min(1.15, h * 0.5);
  const plinth = new Mesh(new RoundedBoxGeometry(w + 0.34, 0.1, d + 0.34, 3, 0.04), matte(C.stone));
  plinth.position.y = 0.05;
  const body = new Mesh(new RoundedBoxGeometry(w, h, d, 4, 0.16), matte(wall, 0.85));
  body.position.y = 0.1 + h / 2;
  const roof = new Mesh(new RoundedBoxGeometry(w + 0.3, 0.12, d + 0.3, 3, 0.05), matte(C.cream, 0.6));
  roof.position.y = 0.1 + h + 0.06;
  g.add(shadowed(plinth, false, true), shadowed(body), shadowed(roof));
  // Großes Schaufenster mit warmem Innenlicht
  const glass = new Mesh(new PlaneGeometry(d * 0.62, winH), new MeshStandardMaterial({
    color: 0xFFF1DA, emissive: 0xFFC98A, emissiveIntensity: 0.9, roughness: 0.15,
  }));
  glass.rotation.y = -s * Math.PI / 2;
  glass.position.set(-s * (w / 2 + 0.004), 0.25 + winH / 2, -d * 0.08);
  const frame = new Mesh(new RoundedBoxGeometry(0.04, winH + 0.1, d * 0.62 + 0.1, 2, 0.015), matte(C.bronze, 0.5));
  frame.position.set(-s * (w / 2 - 0.012), glass.position.y, glass.position.z);
  g.add(frame, glass);
  // Ladenschild mit sanftem Leuchten in der Farbe des Markts
  const sign = new Mesh(new RoundedBoxGeometry(0.06, 0.2, d * 0.66, 2, 0.025), new MeshStandardMaterial({
    color: accent, emissive: accent, emissiveIntensity: 0.35, roughness: 0.4,
  }));
  sign.position.set(-s * (w / 2 + 0.03), 0.25 + winH + 0.55, -d * 0.08);
  g.add(sign);
  // Markise in der Farbe des Markts
  const awn = new Mesh(new RoundedBoxGeometry(0.62, 0.05, d * 0.74, 2, 0.02), matte(accent, 0.75));
  awn.position.set(-s * (w / 2 + 0.28), 0.25 + winH + 0.22, -d * 0.08);
  awn.rotation.z = s * deg(-14);
  g.add(shadowed(awn, true, false));
  // Tür
  const door = new Mesh(new PlaneGeometry(0.42, 0.95), matte(C.bronze, 0.55));
  door.rotation.y = -s * Math.PI / 2;
  door.position.set(-s * (w / 2 + 0.004), 0.58, d * 0.36);
  g.add(door);
  // Lichtschein vor dem Fenster und Umgebungsverdeckung am Sockel
  const glow = decal(tex.glow, 1.6, d * 0.9, 0.55, true);
  glow.position.set(-s * (w / 2 + 0.75), 0.006, -d * 0.08);
  const ao = decal(tex.contact, w + 1.0, d + 1.0, 0.35);
  ao.position.y = 0.005;
  g.add(glow, ao);
  return g;
}

function tree(leaf, tex) {
  const g = new Group();
  const planter = new Mesh(new RoundedBoxGeometry(0.56, 0.32, 0.56, 3, 0.06), matte(C.stone));
  planter.position.y = 0.16;
  const trunk = new Mesh(new CylinderGeometry(0.035, 0.05, 1.2, 10), matte(C.trunk, 0.8));
  trunk.position.y = 0.85;
  const crown = new Mesh(new SphereGeometry(0.5, 32, 24), matte(leaf, 0.95));
  crown.scale.set(1, 1.3, 1);
  crown.position.y = 1.75;
  g.add(shadowed(planter), shadowed(trunk), shadowed(crown));
  const ao = decal(tex.contact, 1.1, 1.1, 0.4);
  ao.position.y = 0.005;
  g.add(ao);
  return g;
}

function lamp(s, tex) {
  const g = new Group();
  const bronze = new MeshStandardMaterial({ color: C.bronze, metalness: 0.7, roughness: 0.35, envMap: tex.env, envMapIntensity: 0.8 });
  const pole = new Mesh(new CylinderGeometry(0.028, 0.04, 2.6, 12), bronze);
  pole.position.y = 1.3;
  const arm = new Mesh(new RoundedBoxGeometry(0.5, 0.04, 0.06, 2, 0.015), bronze);
  arm.position.set(-s * 0.22, 2.58, 0);
  const head = new Mesh(new RoundedBoxGeometry(0.22, 0.06, 0.14, 2, 0.025), new MeshStandardMaterial({ color: 0xFFF3DD, emissive: 0xFFD8A0, emissiveIntensity: 1.2 }));
  head.position.set(-s * 0.44, 2.54, 0);
  g.add(shadowed(pole), shadowed(arm), head);
  const glow = decal(tex.glow, 1.2, 1.2, 0.35, true);
  glow.position.set(-s * 0.44, 0.006, 0);
  g.add(glow);
  return g;
}

function bollard() {
  const m = new Mesh(new CapsuleGeometry(0.06, 0.34, 6, 16), new MeshStandardMaterial({ color: C.bronze, metalness: 0.6, roughness: 0.4 }));
  m.position.y = 0.23;
  return shadowed(m);
}

function lowWall(len) {
  const m = new Mesh(new RoundedBoxGeometry(0.26, 0.55, len, 3, 0.07), matte(C.stone, 0.85));
  m.position.y = 0.275;
  return shadowed(m);
}

function buildStreet(tex) {
  const street = new Group();
  const ground = new Mesh(new PlaneGeometry(60, 140), matte(C.ground, 1));
  ground.rotation.x = -Math.PI / 2;
  ground.position.z = -55;
  ground.receiveShadow = true;
  street.add(ground);
  const road = new Mesh(new PlaneGeometry(2.4, 140), matte(C.road, 0.95));
  road.rotation.x = -Math.PI / 2;
  road.position.set(0, 0.002, -55);
  road.receiveShadow = true;
  street.add(road);
  for (const s of [-1, 1]) {
    const curb = new Mesh(new BoxGeometry(0.9, 0.08, 140), matte(C.curb, 0.9));
    curb.position.set(s * 1.65, 0.04, -55);
    curb.receiveShadow = true;
    street.add(curb);
  }
  // Optimierungs-Route: leuchtende Linie in Marineblau mittig auf der Straße
  const routeTex = routeTexture();
  routeTex.repeat.set(1, 46);
  const route = new Mesh(new PlaneGeometry(0.16, 140), new MeshBasicMaterial({ map: routeTex }));
  route.rotation.x = -Math.PI / 2;
  route.position.set(0, 0.008, -55);
  const halo = new Mesh(new PlaneGeometry(1.3, 140), new MeshBasicMaterial({ map: haloTexture(), transparent: true, depthWrite: false, opacity: 0.85 }));
  halo.rotation.x = -Math.PI / 2;
  halo.position.set(0, 0.006, -55);
  street.add(halo, route);

  // Luftige Anordnung: 3 Pavillons je Seite, dazwischen Negativraum mit
  // Bäumen, Mauern, Pollern und Laternen. Alles scrollt und wird hinten
  // (im Nebel) wieder eingereiht.
  const SEG = 42;
  const props = [];
  const put = (obj, s, x, z) => { obj.position.set(s * x, 0, z); obj.userData.z = z; street.add(obj); props.push(obj); };
  const layout = {
    '-1': [
      ['lamp', 2.5], ['pav', -2.5, 2.0, 2.3, 3.2, C.shop[0], 0], ['tree', -7.5, 0], ['wall', -10.5, 3.2],
      ['pav', -15.5, 2.2, 3.1, 2.8, C.shop[1], 1], ['lamp', -19.5], ['bol', -21], ['bol', -22.2],
      ['tree', -25.5, 1], ['pav', -31, 1.9, 2.0, 3.6, C.shop[2], 2], ['tree', -36.5, 2],
    ],
    '1': [
      ['tree', 1.5, 1], ['bol', -1.2], ['bol', -2.4], ['pav', -7, 2.1, 2.8, 3.0, C.shop[2], 1],
      ['lamp', -11], ['wall', -13.5, 2.6], ['tree', -17, 2], ['pav', -22.5, 2.0, 2.1, 3.4, C.shop[0], 2],
      ['lamp', -27.5], ['pav', -34, 2.2, 3.4, 2.8, C.shop[1], 0], ['tree', -39, 0],
    ],
  };
  for (const s of [-1, 1]) {
    for (const it of layout[s]) {
      const [kind, z] = it;
      if (kind === 'pav') put(pavilion(s, it[2], it[3], it[4], it[5], C.walls[it[6]], tex), s, 2.35 + it[2] / 2, z);
      else if (kind === 'tree') put(tree(C.leaf[it[2]], tex), s, 2.75, z);
      else if (kind === 'lamp') put(lamp(s, tex), s, 1.95, z);
      else if (kind === 'bol') put(bollard(), s, 1.32, z);
      else if (kind === 'wall') put(lowWall(it[2]), s, 2.9, z);
    }
  }
  return { street, routeTex, props, SEG };
}

// view: { w, h, dpr, mobile } (Maße des Startbilds in CSS-Pixeln)
export function run(canvas, view, opts = {}) {
  const mobile = view.mobile;
  const renderer = new WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(view.dpr || 1, 1.5));
  renderer.setClearColor(BG);
  renderer.toneMapping = ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.0;
  renderer.outputColorSpace = SRGBColorSpace;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = PCFShadowMap;

  const tex = {
    contact: radialTexture([[0, 'rgba(38,26,18,0.9)'], [0.35, 'rgba(38,26,18,0.45)'], [1, 'rgba(38,26,18,0)']]),
    glow: radialTexture([[0, 'rgba(255,196,120,0.55)'], [0.5, 'rgba(255,196,120,0.18)'], [1, 'rgba(255,196,120,0)']]),
    horizon: radialTexture([[0, 'rgba(255,252,244,1)'], [0.45, 'rgba(255,250,240,0.6)'], [1, 'rgba(255,250,240,0)']]),
  };

  const scene = new Scene();
  // Weicher Nebel in Creme: die Straße verschwindet hinten im Licht
  scene.fog = new FogExp2(BG, 0.05);
  // Spiegelungen nur für Chrom, Lack und Bronze; matte Flächen bekommen
  // weiches Himmelslicht, damit die Schatten sichtbar bleiben
  tex.env = new PMREMGenerator(renderer).fromScene(new RoomEnvironment(), 0.04).texture;
  scene.add(new HemisphereLight(0xFFF4E4, 0xD2C2AC, 1.3));
  // Tiefe Sonne schräg von vorn links: lange, weiche Schatten laufen diagonal
  // über Gehweg und Straße auf den Betrachter zu
  const sun = new DirectionalLight(0xFFE6C4, 2.4);
  sun.position.set(-9, 6.5, -9);
  sun.target.position.set(0, 0, -2);
  sun.castShadow = true;
  sun.shadow.mapSize.set(mobile ? 1024 : 2048, mobile ? 1024 : 2048);
  Object.assign(sun.shadow.camera, { left: -14, right: 14, top: 14, bottom: -14, near: 1, far: 40 });
  sun.shadow.camera.updateProjectionMatrix();
  sun.shadow.bias = -0.0004;
  sun.shadow.normalBias = 0.02;
  sun.shadow.radius = 6; // weiche Kanten
  sun.shadow.blurSamples = 16;
  scene.add(sun, sun.target);
  // Gegenlicht für feine Lichtkanten (Rim Light) an Wagen und Prozentzeichen
  const rim = new DirectionalLight(0xFFE2B8, 1.8);
  rim.position.set(1.5, 3.5, -6);
  scene.add(rim);

  // Heller Horizont hinter dem Nebel
  const glowPlane = new Mesh(new PlaneGeometry(90, 34), new MeshBasicMaterial({ map: tex.horizon, transparent: true, depthWrite: false, fog: false }));
  glowPlane.position.set(0, 3, -70);
  scene.add(glowPlane);

  // Kamera tief und leicht nach oben gerichtet (Untersicht)
  const camera = new PerspectiveCamera(52, 1, 0.1, 120);
  camera.position.set(0, 1.25, 5.2);

  const { street, routeTex, props, SEG } = buildStreet(tex);
  scene.add(street);
  const { cart, body, wheels, pct, pctHolder } = buildCart(tex);
  cart.rotation.y = deg(-14); // leichte Dreiviertelansicht, folgt der Route
  scene.add(cart);

  // Fahrtwind: helle Linien, die an der Kamera vorbeiziehen (eine Zeichnung)
  const STREAKS = 36;
  const streakMat = new MeshBasicMaterial({ color: 0xFFFFFF, transparent: true, opacity: 0, depthWrite: false, fog: false });
  const streaks = new InstancedMesh(new BoxGeometry(0.008, 0.008, 1.4), streakMat, STREAKS);
  const sd = [];
  for (let i = 0; i < STREAKS; i++) {
    const side = i % 2 ? 1 : -1;
    sd.push({ x: side * (0.45 + Math.random() * 1.4), y: 0.15 + Math.random() * 1.9, z: -18 + Math.random() * 22, k: 0.8 + Math.random() * 0.6 });
  }
  scene.add(streaks);

  let baseFov = 50;
  function resize(v) {
    const w = Math.max(1, v.w), h = Math.max(1, v.h);
    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    // Hochformat: weiter, stärker nach oben, Straße etwas schmaler
    const portrait = w / h < 0.8;
    baseFov = portrait ? 56 : 46;
    camera.fov = baseFov;
    camera.rotation.x = deg(portrait ? 12 : 9);
    street.scale.x = portrait ? 0.8 : 1;
    camera.updateProjectionMatrix();
  }
  resize(view);

  const dummy = new Object3D();
  const REST = 0.8;
  let z = 5.0, v = -7.5;          // Wagen kommt schon in Fahrt von unten herein
  let pitch = 0, pv = 0;          // Federung (Nicken)
  let ax = 0, axv = 0, az = 0, azv = 0, ay = 0, ayv = 0; // Trägheit des Prozentzeichens
  let scroll = 0, speed = 0, wheelRot = 0, zoom = 0;
  let exiting = false, arrived = false, alive = true;
  const timer = new Timer();      // alle Bewegungen über deltaTime (Nachfolger von THREE.Clock)

  // Preis-Schilder: ploppen neben den Märkten auf und werden zum Wagen gezogen
  const TAGS = [['−30 %', '#B8362F', -1, 0.25], ['Bestpreis', '#14233F', 1, 0.7], ['★ Top', '#A87A22', -1, 1.15]];
  const tagMats = TAGS.map(([label, col]) => new SpriteMaterial({ map: tagTexture(label, col), transparent: true, depthWrite: false, fog: false }));
  const tags = [];
  let nextTag = 0;
  const toCart = new Vector3();

  function frame(ts) {
    if (!alive) return;
    if (opts.onFrame) opts.onFrame(ts);
    timer.update(ts);
    const dt = Math.min(0.05, timer.getDelta());
    const t = timer.getElapsed();

    // Fahrt: kräftige, gut gedämpfte Feder ins Ziel
    const acc = -20 * (z - REST) - 2 * 0.92 * Math.sqrt(20) * v;
    v += acc * dt;
    z += v * dt;

    // Straße zieht mit Tiefenwirkung vorbei; danach rollt alles sanft weiter
    const cruise = 6 * (1 - smooth(0.15, 1.5, t)) + 0.7 * smooth(0.8, 2.2, t);
    speed = Math.max(0, -v) * 1.3 + cruise;
    scroll += speed * dt;

    // Federung: Bremsen lässt den Wagen nach vorn nicken und nachwippen
    pv += (-120 * pitch - 7 * pv + 0.012 * acc) * dt;
    pitch += pv * dt;
    body.rotation.x = clamp(pitch, -0.12, 0.12);
    body.position.y = Math.abs(pitch) * 0.08 + Math.sin(t * 38) * 0.002 * clamp(speed / 6, 0, 1);

    // Prozentzeichen: träge in allen drei Achsen, danach schwebt und dreht es sanft
    axv += (-150 * ax - 4.5 * axv + 0.03 * acc) * dt; ax += axv * dt;
    azv += (-130 * az - 4 * azv + 0.6 * pv) * dt; az += azv * dt;
    ayv += (-90 * ay - 3.5 * ayv + 0.02 * acc * Math.sin(t * 3)) * dt; ay += ayv * dt;
    const calm = smooth(1.5, 2.6, t);
    pct.rotation.set(
      deg(-18) + clamp(ax, -0.5, 0.5),
      deg(30) + clamp(ay, -0.4, 0.4) + calm * 0.38 * Math.sin(t * 0.9),
      clamp(az, -0.4, 0.4) + calm * 0.05 * Math.sin(t * 1.3),
    );
    pctHolder.position.y = 0.86 + clamp(-ax * 0.04, -0.03, 0.03) + calm * 0.028 * Math.sin(t * 1.8);

    cart.position.z = z;
    wheelRot += (speed - v) * dt / 0.068 * 0.5;
    for (const w of wheels) w.rotation.x = -wheelRot;

    // Pavillons und Straßenmöbel einreihen (Sprung passiert hinten im Nebel)
    const off = scroll % SEG;
    for (const p of props) {
      let zz = p.userData.z + off;
      if (zz > 7) zz -= SEG;
      p.position.z = zz;
    }
    // Route: Boden zieht mit, helle Impulse laufen voraus
    routeTex.offset.y = scroll * 46 / 140 - t * 0.9;

    // Windlinien: schneller als die Straße, Deckkraft je Tempo
    streakMat.opacity = clamp((speed - 1) / 7, 0, 1) * 0.7;
    for (let i = 0; i < STREAKS; i++) {
      const p = sd[i];
      p.z += speed * 2.4 * p.k * dt;
      if (p.z > 5.5) p.z -= 24;
      dummy.position.set(p.x, p.y, p.z);
      dummy.scale.set(1, 1, 0.4 + clamp(speed / 8, 0, 1) * p.k);
      dummy.updateMatrix();
      streaks.setMatrixAt(i, dummy.matrix);
    }
    streaks.instanceMatrix.needsUpdate = true;

    // Preis-Schilder
    if (!exiting && nextTag < TAGS.length && t >= TAGS[nextTag][3]) {
      const sp = new Sprite(tagMats[nextTag]);
      sp.position.set(TAGS[nextTag][2] * 1.75 * street.scale.x, 1.55, -4.5);
      sp.scale.set(0.001, 0.001, 1);
      sp.renderOrder = 5;
      scene.add(sp);
      tags.push({ sp, age: 0, from: null, w: 1.15, h: 1.15 * 224 / 512 });
      nextTag++;
    }
    for (let i = tags.length - 1; i >= 0; i--) {
      const g = tags[i];
      g.age += dt;
      if (g.age < 0.6) {
        // Aufploppen mit leichtem Überschwingen, zieht mit dem Laden vorbei
        const p = clamp(g.age / 0.38, 0, 1);
        const k = 1 + 2.70158 * Math.pow(p - 1, 3) + 1.70158 * Math.pow(p - 1, 2);
        g.sp.scale.set(g.w * k, g.h * k, 1);
        g.sp.position.z += speed * dt * 0.55;
        g.sp.material.opacity = 1;
      } else {
        // Sanft in den Wagen gezogen
        if (!g.from) g.from = g.sp.position.clone();
        const p = clamp((g.age - 0.6) / 0.7, 0, 1);
        const e = p * p * (3 - 2 * p);
        toCart.set(cart.position.x, 1.05, cart.position.z);
        g.sp.position.lerpVectors(g.from, toCart, e);
        const sc = 1 - 0.75 * e;
        g.sp.scale.set(g.w * sc, g.h * sc, 1);
        g.sp.material.opacity = 1 - p * p;
        if (p >= 1) { scene.remove(g.sp); tags.splice(i, 1); }
      }
    }

    // Kamera schwebt bis zum Ende (leichter Dolly und Drift), beim Abschluss Zoom
    if (exiting) zoom = Math.min(1, zoom + dt / 0.9);
    const ez = zoom * zoom * (3 - 2 * zoom);
    camera.position.set(
      Math.sin(t * 0.45) * 0.12,
      1.25 + Math.sin(t * 0.7) * 0.03,
      5.2 - smooth(0.6, 6, t) * 0.45 - ez * 1.3,
    );
    camera.rotation.y = Math.sin(t * 0.45) * 0.012;
    camera.fov = baseFov * (1 - 0.12 * ez);
    camera.updateProjectionMatrix();

    if (!arrived && t > 1.1 && Math.abs(v) < 0.35 && Math.abs(z - REST) < 0.15) {
      arrived = true;
      if (opts.onArrive) opts.onArrive();
    }

    renderer.render(scene, camera);
    raf(frame);
  }
  raf(frame);

  return {
    leave() { exiting = true; }, // Kamera zoomt heran, die Seite blendet aus
    resize,
    stop() {
      alive = false;
      renderer.dispose();
    },
  };
}
