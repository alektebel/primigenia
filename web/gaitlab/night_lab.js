'use strict';
// Night sky lab. Four looks (variants) for one night, five moments. See docs/briefs/night-lab.md and docs/plans/night-sky.md.
(function () {
  const G = NLGEN, SH = NLSH, THREE_ = THREE, $ = id => document.getElementById(id);
  const D2R = Math.PI / 180, LAT = 27 * D2R, EPS = 26.5 * D2R, TURN = 0.3;     // 27 N, axial tilt 26.5 (F11), the dome turns 0.3 deg/s
  const q = new URLSearchParams(location.search);

  // ------------------------------------------------------------------ the four looks: same night, different taste
  const VARIANTS = [
    { id: 'A', name: 'Clear dark site', blurb: 'Closest to a real dark-site photo. True star counts to magnitude 6.5, moon 2x, band at a calm 60% photo strength, natural colour.',
      lim: 6.5, starGain: 1.0, starSize: 1.0, sat: 1.3, band: 1.0, bandSat: 1.0, chroma: 1.0, tint: [1, 1, 1], air: 1.6, haze: 1.0, moonX: 2.0, veil: 0.0035 },
    { id: 'B', name: 'Deep field', blurb: 'Dense and cool. Fainter stars come in (to 7.4), the band is stronger and bluer with sharp dust lanes, moon 1.6x.',
      lim: 7.4, starGain: 0.9, starSize: 0.95, sat: 1.5, band: 1.5, bandSat: 1.1, chroma: 1.15, tint: [0.88, 1.0, 1.2], air: 1.3, haze: 0.9, moonX: 1.6, veil: 0.0035 },
    { id: 'C', name: 'Bold and sparse', blurb: 'Restrained, graphic. Few stars (to 5.3) but bigger and brighter, warm gold band at 45%, big moon 3.5x, strong airglow.',
      lim: 5.3, starGain: 1.35, starSize: 1.45, sat: 1.8, band: 0.7, bandSat: 0.8, chroma: 0.8, tint: [1.1, 1.0, 0.86], air: 2.6, haze: 1.1, moonX: 3.5, veil: 0.0035 },
    { id: 'D', name: 'Cinematic core', blurb: 'The postcard. Normal star count, a big saturated core: amber heart against teal arms, strong airglow, moon 2.6x.',
      lim: 6.3, starGain: 1.1, starSize: 1.1, sat: 1.7, band: 1.9, bandSat: 1.25, chroma: 1.5, tint: [1, 1.02, 1], air: 3.0, haze: 1.1, moonX: 2.6, veil: 0.0035 }
  ];
  // ------------------------------------------------------------------ the five moments (sun longitude, moon elongation, sidereal time, camera)
  // lst: local sidereal time at t=0 (deg). core culminates (south, 34 deg up) at LST 266.4. lamS: sun's ecliptic longitude.
  const SCENES = [
    { id: 'new', name: 'New moon', lamS: 86, elong: 4, lst: 252, az: 182, pitch: 34, fov: 80, env: 0, fg: 3, groundNote: 'moonless: starlight and airglow only',
      lon: { giant: 262, giant2: 296, red: 214, ice: 330, hot: 70 }, evElong: -28 },
    { id: 'full', name: 'Full moon', lamS: 266, elong: 176, lst: 5, aim: 'moon', aimEl: -8, fov: 34, env: 0, fg: 3, groundNote: 'full moon high: the world reads, the faint sky is gone',
      lon: { giant: 112, giant2: 150, red: 58, ice: 16, hot: 250 }, evElong: 30 },
    { id: 'dusk', name: 'Dusk', lamS: 86, elong: 41, lst: 'dusk', sunAlt: -5.5, aim: 'sun', aimEl: 19, fov: 74, env: 0, fg: 3, groundNote: 'last light, first stars, the evening star beside a crescent',
      lon: { giant: 196, giant2: 240, red: 150, ice: 300, hot: 70 }, evElong: 30 },
    { id: 'summit', name: 'Summit above clouds', lamS: 86, elong: 92, lst: 237, az: 200, pitch: 11, fov: 80, env: 1, fg: 3, dip: 1.8, K: 0.62, twk: 0.5, groundNote: 'sea of cloud lit by a half moon; thinner air, less twinkle',
      lon: { giant: 262, giant2: 296, red: 214, ice: 330, hot: 70 }, evElong: -28 },
    { id: 'lake', name: 'Lake reflection', lamS: 86, elong: 4, lst: 262, az: 184, pitch: 11, fov: 78, env: 2, fg: 3, water: 0.10, groundNote: 'windless, moonless: the band doubles in still water',
      lon: { giant: 262, giant2: 296, red: 214, ice: 330, hot: 70 }, evElong: -28 }
  ];
  const TIERS = ['Naked', 'Keen', 'Lens', 'Telephoto'];
  const ZOOM = { wide: 1, mid: 0.5, close: 0.2 };

  const S = {
    scene: q.get('scene') || 'new', view: q.get('view') || 'compare', variant: q.get('v') || 'A', mode: q.get('mode') || 'gaze',
    moons: +(q.get('moons') || 2), fg: q.has('fg') ? +q.get('fg') : null, tier: +(q.get('tier') || 2), body: +(q.get('body') || 0),
    zoom: q.get('zoom') || 'wide', t: +(q.get('t') || 0), run: false, elong: null, az: null, pitch: null, names: q.has('names'), picks: {}, seed: 1337
  };
  try { const st = JSON.parse(localStorage.getItem('nl_picks') || '{}'); if (st && typeof st === 'object') S.picks = st; } catch (e) { }

  // ------------------------------------------------------------------ boot: bake the data, then build GL
  const logs = [];
  function boot() {
    const t0 = performance.now();
    const mw = G.bakeGalaxy(S.seed);
    const cat = G.genCatalogue(S.seed, mw);
    const moonPx = G.bakeMoon(S.seed, 256);
    logs.push('bake ms ' + Math.round(performance.now() - t0) + ' stars ' + cat.length);
    start(mw, cat, moonPx);
  }

  function start(mw, cat, moonPx) {
    const canvas = $('gl');
    let renderer;
    try { renderer = new THREE_.WebGLRenderer({ canvas, antialias: false, alpha: false, preserveDrawingBuffer: true, powerPreference: 'low-power' }); }
    catch (e) { $('loading').textContent = 'WebGL not available'; window.__ready = true; return; }
    const PR = Math.min(window.devicePixelRatio || 1, 1.5);
    renderer.setPixelRatio(PR); renderer.autoClear = false; renderer.sortObjects = false; renderer.setClearColor(0x000000, 1);
    const cam = new THREE_.Camera();

    // --- textures
    const mwTex = new THREE_.DataTexture(mw.px, mw.w, mw.h, THREE_.RGBAFormat, THREE_.UnsignedByteType);
    mwTex.magFilter = mwTex.minFilter = THREE_.LinearFilter; mwTex.wrapS = THREE_.RepeatWrapping; mwTex.wrapT = THREE_.ClampToEdgeWrapping; mwTex.needsUpdate = true;
    const mc = document.createElement('canvas'); mc.width = mc.height = 256; const mctx = mc.getContext('2d');
    const idata = mctx.createImageData(256, 256); idata.data.set(moonPx); mctx.putImageData(idata, 0, 0);
    const moonTex = new THREE_.CanvasTexture(mc); moonTex.generateMipmaps = true; moonTex.minFilter = THREE_.LinearMipmapLinearFilter; moonTex.magFilter = THREE_.LinearFilter; moonTex.flipY = true; moonTex.needsUpdate = true;

    // --- shared uniforms
    const V2 = THREE_.Vector2, V3 = THREE_.Vector3, M3 = THREE_.Matrix3;
    const U = {
      uRes: { value: new V2(1, 1) }, uPx: { value: 0.002 }, uCamF: { value: new V3() }, uCamR: { value: new V3() }, uCamU: { value: new V3() },
      uC2H: { value: new M3() }, uH2G: { value: new M3() }, uMirror: { value: 1 }, uTime: { value: 0 },
      uSunH: { value: new V3() }, uSunAlt: { value: -1 }, uMoonH: { value: new V3() }, uMoonF: { value: 0 }, uMoonOn: { value: 1 },
      uEclPoleH: { value: new V3() }, uK: { value: new V3(0.15, 0.19, 0.26) }, uHaze: { value: 1 }, uHorizon: { value: 0 },
      uBandGain: { value: 1 }, uBandSat: { value: 1 }, uChroma: { value: 1 }, uAirGain: { value: 1 }, uPhotoK: { value: 0.6 }, uBandTint: { value: new V3(1, 1, 1) }, uMW: { value: mwTex },
      uLim: { value: 6.5 }, uSat: { value: 1.5 }, uStarGain: { value: 1 }, uStarSize: { value: 1 }, uSizeScale: { value: 1 }, uTwk: { value: 1.3 }, uVeilL0: { value: 0.0035 }, uVeilP: { value: 0.55 }, uPlanetFlag: { value: 0 },
      uEnv: { value: 0 }, uFg: { value: 3 }, uAz: { value: 0 }, uVolAz: { value: 0 }, uRidgeBase: { value: 0.0 }, uRidgeAmp: { value: 1 }, uCreature: { value: 1 }, uWater: { value: 0.5 }, uCloud: { value: 0 },
      uHorizonY: { value: 0 }, uGroundL: { value: new V3() }, uSkyMir: { value: null }, uMoonF2: { value: 0 }, uTrees: { value: 1 }
    };
    const noDepth = { depthTest: false, depthWrite: false };
    const triGeo = new THREE_.BufferGeometry(); triGeo.setAttribute('position', new THREE_.BufferAttribute(new Float32Array([-1, -1, 0, 3, -1, 0, -1, 3, 0]), 3));
    function fsMesh(mat) { const m = new THREE_.Mesh(triGeo, mat); m.frustumCulled = false; return m; }
    const bgMesh = fsMesh(new THREE_.ShaderMaterial(Object.assign({ uniforms: U, vertexShader: SH.TRI_VS, fragmentShader: SH.BG_FS, blending: THREE_.NoBlending }, noDepth)));
    const addBlend = { blending: THREE_.CustomBlending, blendEquation: THREE_.AddEquation, blendSrc: THREE_.OneFactor, blendDst: THREE_.OneFactor, transparent: true };
    // stars
    const N = cat.length + 1;
    const aDir = new Float32Array(N * 3), aData = new Float32Array(N * 4), aCol = new Float32Array(N * 3);
    const AT = G.transp(G.A_EQ2GAL), r = G.rng(S.seed ^ 77), named = [];
    cat.forEach(function (s, i) {
      const e = G.mulMV(AT, s.v); aDir.set(e, i * 3);
      aData.set([s.m, r() * 1000, r(), 0], i * 4);
      aCol.set(G.tempToRGB(G.bvToTemp(s.bv)), i * 3);
      if (s.named) named.push({ n: s.named, v: e });
    });
    { // the pole star: magnitude 2.0, 1.1 deg from the north celestial pole
      const i = cat.length, a = 0.9, e = G.norm([Math.sin(1.1 * D2R) * Math.cos(a), Math.sin(1.1 * D2R) * Math.sin(a), Math.cos(1.1 * D2R)]);
      aDir.set(e, i * 3); aData.set([2.0, 500, 0.5, 0], i * 4); aCol.set(G.tempToRGB(6000), i * 3); named.push({ n: 'Polaris-like pole star', v: e });
    }
    const starGeo = new THREE_.BufferGeometry();
    starGeo.setAttribute('position', new THREE_.BufferAttribute(new Float32Array(N * 3), 3));
    starGeo.setAttribute('aDir', new THREE_.BufferAttribute(aDir, 3)); starGeo.setAttribute('aData', new THREE_.BufferAttribute(aData, 4)); starGeo.setAttribute('aCol', new THREE_.BufferAttribute(aCol, 3));
    const stars = new THREE_.Points(starGeo, new THREE_.ShaderMaterial(Object.assign({ uniforms: U, vertexShader: SH.STAR_VS, fragmentShader: SH.STAR_FS }, addBlend, noDepth)));
    stars.frustumCulled = false;
    // planets (dynamic positions)
    const PL = [
      { n: 'Evening star', m: -4.0, c: [1.0, 0.97, 0.9], key: 'ev' }, { n: 'Ringed giant', m: -1.9, c: [1.0, 0.86, 0.6], key: 'giant' },
      { n: 'Four-moon giant', m: -1.0, c: [0.97, 0.95, 0.9], key: 'giant2' }, { n: 'Red world', m: 0.7, c: [1.0, 0.56, 0.4], key: 'red' },
      { n: 'Inner world', m: 0.2, c: [0.92, 0.86, 0.8], key: 'hot' }, { n: 'Ice giant (hidden)', m: 7.3, c: [0.7, 0.9, 1.0], key: 'ice' }
    ];
    const pDir = new Float32Array(PL.length * 3), pData = new Float32Array(PL.length * 4), pCol = new Float32Array(PL.length * 3);
    PL.forEach(function (p, i) { pData.set([p.m, i * 100, 0.5, 1], i * 4); pCol.set(G.tempToRGB(5800).map((v, k) => p.c[k] * 1.0), i * 3); });
    const plGeo = new THREE_.BufferGeometry();
    plGeo.setAttribute('position', new THREE_.BufferAttribute(new Float32Array(PL.length * 3), 3));
    plGeo.setAttribute('aDir', new THREE_.BufferAttribute(pDir, 3)); plGeo.setAttribute('aData', new THREE_.BufferAttribute(pData, 4)); plGeo.setAttribute('aCol', new THREE_.BufferAttribute(pCol, 3));
    const planets = new THREE_.Points(plGeo, new THREE_.ShaderMaterial(Object.assign({ uniforms: U, vertexShader: SH.STAR_VS, fragmentShader: SH.STAR_FS }, addBlend, noDepth)));
    planets.frustumCulled = false;
    // moons: quads with their own uniforms
    const quadGeo = new THREE_.BufferGeometry();
    quadGeo.setAttribute('position', new THREE_.BufferAttribute(new Float32Array(18), 3));
    quadGeo.setAttribute('aCorner', new THREE_.BufferAttribute(new Float32Array([-1, -1, 1, -1, 1, 1, -1, -1, 1, 1, -1, 1]), 2));
    function moonMat(shape, has) {
      const u = Object.assign({}, U, { uMDir: { value: new V3() }, uMR: { value: new V3() }, uMU: { value: new V3() }, uMRad: { value: 0.005 }, uMoonTex: { value: moonTex }, uSunL: { value: new V3() }, uShape: { value: shape },
        uMoonGain: { value: 1.9 }, uEarth: { value: 0.02 }, uAlb: { value: 0.78 }, uHas: { value: has }, uLowT: { value: 1 }, uMtrans: { value: new V3(1, 1, 1) } });
      return new THREE_.ShaderMaterial(Object.assign({ uniforms: u, vertexShader: SH.MOON_VS, fragmentShader: SH.MOON_FS, side: THREE_.DoubleSide, transparent: true, blending: THREE_.CustomBlending, blendEquation: THREE_.AddEquation,
        blendSrc: THREE_.SrcAlphaFactor, blendDst: THREE_.OneMinusSrcAlphaFactor }, noDepth));
    }
    const moonA = new THREE_.Mesh(quadGeo, moonMat(0, 1)), moonB = new THREE_.Mesh(quadGeo, moonMat(1, 0)); moonA.frustumCulled = moonB.frustumCulled = false;
    moonB.material.uniforms.uAlb.value = 0.22; moonB.material.uniforms.uMoonGain.value = 2.6;
    const skyScene = new THREE_.Scene(); [bgMesh, stars, planets, moonA, moonB].forEach((o, i) => { o.renderOrder = i; skyScene.add(o); });
    const fgMesh = fsMesh(new THREE_.ShaderMaterial(Object.assign({ uniforms: U, vertexShader: SH.TRI_VS, fragmentShader: SH.FG_FS, transparent: true, blending: THREE_.CustomBlending, blendEquation: THREE_.AddEquation,
      blendSrc: THREE_.OneFactor, blendDst: THREE_.OneMinusSrcAlphaFactor }, noDepth)));
    const fgScene = new THREE_.Scene(); fgScene.add(fgMesh);
    const TU = { tHDR: { value: null }, uExp: { value: 1 }, uPhotoK: { value: 0.6 } };
    const toneScene = new THREE_.Scene(); toneScene.add(fsMesh(new THREE_.ShaderMaterial(Object.assign({ uniforms: TU, vertexShader: SH.TRI_VS, fragmentShader: SH.TONE_FS, blending: THREE_.NoBlending }, noDepth))));
    const IU = { uTier: { value: 2 }, uBody: { value: 0 }, uTime: { value: 0 }, uSeed: { value: 3 }, uSunL: { value: new V3(-0.6, 0.2, 0.77) }, uEarth: { value: 0.02 }, uMoonTex: { value: moonTex }, uAlpha: { value: 1 } };
    const insetScene = new THREE_.Scene(); insetScene.add(fsMesh(new THREE_.ShaderMaterial(Object.assign({ uniforms: IU, vertexShader: SH.TRI_VS, fragmentShader: SH.INSET_FS, transparent: true, blending: THREE_.CustomBlending, blendEquation: THREE_.AddEquation,
      blendSrc: THREE_.SrcAlphaFactor, blendDst: THREE_.OneMinusSrcAlphaFactor }, noDepth))));
    const rts = {};
    function getRT(name, w, h) {
      let rt = rts[name];
      if (!rt) { rt = rts[name] = new THREE_.WebGLRenderTarget(w, h, { type: THREE_.HalfFloatType, format: THREE_.RGBAFormat, minFilter: THREE_.LinearFilter, magFilter: THREE_.LinearFilter, depthBuffer: false, stencilBuffer: false }); rt.texture.generateMipmaps = false; }
      if (rt.width !== w || rt.height !== h) rt.setSize(w, h);
      return rt;
    }

    // ------------------------------------------------------------------ astronomy for a given scene and time
    const scene = () => SCENES.find(s => s.id === S.scene);
    function altOfSun(sc, lstDeg) { const M = G.c2h(lstDeg * D2R, LAT), s = G.mulMV(M, G.eclVec(sc.lamS * D2R, 0, EPS)); return Math.asin(s[1]) / D2R; }
    function solveDusk(sc) { // find the sidereal time at which the setting sun reaches sc.sunAlt
      const ra = Math.atan2(G.eclVec(sc.lamS * D2R, 0, EPS)[1], G.eclVec(sc.lamS * D2R, 0, EPS)[0]) / D2R;
      let best = 0, bd = 1e9; for (let d = 0; d < 180; d += 0.05) { const l = ra + d; const a = altOfSun(sc, l); const e = Math.abs(a - sc.sunAlt); if (e < bd) { bd = e; best = l; } }
      return ((best % 360) + 360) % 360;
    }
    const phaseFlux = ang => Math.pow(10, -0.4 * (0.026 * ang + 4e-9 * Math.pow(ang, 4)));        // Krisciunas-Schaefer lunar phase law, full = 1
    function airmass(elRad) { const e = Math.max(elRad, 0), deg = e / D2R; return 1 / (Math.sin(e) + 0.50572 * Math.pow(deg + 6.07995, -1.6364)); }
    function astro(sc, t) {
      const lstDeg = sc.lstDeg + TURN * t, M = G.c2h(lstDeg * D2R, LAT);
      const A = {}; A.M = M; A.lstDeg = lstDeg;
      const sunC = G.eclVec(sc.lamS * D2R, 0, EPS); A.sunC = sunC; A.sunH = G.mulMV(M, sunC);
      const el = (S.elong != null ? S.elong : sc.elong) + 0.0375 * t;
      const mlon = (sc.lamS + el) * D2R, mlat = 5.1 * D2R * Math.sin(mlon - 20 * D2R);
      A.moonC = G.eclVec(mlon, mlat, EPS); A.moonH = G.mulMV(M, A.moonC);
      const cosE = G.dot(A.moonC, sunC), E = Math.acos(Math.max(-1, Math.min(1, cosE))) / D2R;
      A.elongDeg = E; A.illum = (1 - cosE) / 2; A.F = phaseFlux(180 - E); A.planetPhase = (1 + cosE) / 2;
      // the moonlet: small, fast, inclined orbit
      const llon = (sc.lamS + 130 + 0.55 * t) * D2R, llat = 12 * D2R * Math.sin(llon * 1.0 + 1.0);
      A.letC = G.eclVec(llon, llat, EPS); A.letH = G.mulMV(M, A.letC);
      const cl = G.dot(A.letC, sunC); A.letF = (1 - cl) / 2;
      A.poleH = G.mulMV(M, [0, 0, 1]); A.eclPoleH = G.mulMV(M, G.eclVec(0, Math.PI / 2, EPS));
      A.planets = PL.map(function (p) {
        let lon; if (p.key === 'ev') lon = (sc.lamS + sc.evElong) * D2R; else if (p.key === 'hot') lon = (sc.lamS + (sc.lamS < 150 ? 13 : -13) + 0) * D2R; else lon = (sc.lon[p.key] + 0.002 * t) * D2R;
        const lat = (p.key === 'giant' ? 1.0 : p.key === 'red' ? -1.6 : p.key === 'ice' ? 0.7 : 0.4) * D2R;
        const c = G.eclVec(lon, lat, EPS); return { c: c, h: G.mulMV(M, c) };
      });
      return A;
    }
    function moonBasis(A, dirH, mirror) {
      const pole = A.poleH, d = G.dot(pole, dirH);
      let up = G.norm([pole[0] - dirH[0] * d, pole[1] - dirH[1] * d, pole[2] - dirH[2] * d]);
      const toObs = [-dirH[0], -dirH[1], -dirH[2]], right = G.cross(up, toObs);
      const sun = A.sunH, sL = [G.dot(sun, right), G.dot(sun, up), G.dot(sun, toObs)];
      const f = v => mirror < 0 ? [v[0], -v[1], v[2]] : v;
      return { dir: f(dirH), right: f(right), up: f(up), sunL: sL };
    }

    // ------------------------------------------------------------------ camera and cell setup
    const state = { cam: { az: 180, pitch: 30 }, lstCache: {} };
    function lstFor(sc) {
      if (sc.lstDeg == null) sc.lstDeg = (sc.lst === 'dusk') ? solveDusk(sc) : sc.lst;
      return sc.lstDeg;
    }
    function aimScene(sc) {
      lstFor(sc);
      if (sc.az != null) { state.cam.az = sc.az; state.cam.pitch = sc.pitch; return; }
      const A = astro(sc, 0); let v = sc.aim === 'moon' ? A.moonH : A.sunH;
      if (sc.aim === 'sun') { // look at the sunset point, a little to the side so the crescent is in frame
        const sx = A.sunH, mh = A.moonH; v = G.norm([sx[0] + mh[0] * 0.9, 0, sx[2] + mh[2] * 0.9]);
      }
      const az = Math.atan2(v[0], -v[2]) / D2R, el = Math.asin(Math.max(-1, Math.min(1, v[1]))) / D2R;
      state.cam.az = ((az % 360) + 360) % 360; state.cam.pitch = Math.max(-2, Math.min(80, el + (sc.aimEl || 0)));
    }
    function setCamUniforms(w, h) {
      const az = state.cam.az * D2R, p = state.cam.pitch * D2R, sc = scene();
      const F = [Math.sin(az) * Math.cos(p), Math.sin(p), -Math.cos(az) * Math.cos(p)], R = [Math.cos(az), 0, Math.sin(az)], Up = [-Math.sin(az) * Math.sin(p), Math.cos(p), Math.cos(az) * Math.sin(p)];
      U.uCamF.value.set(F[0], F[1], F[2]); U.uCamR.value.set(R[0], R[1], R[2]); U.uCamU.value.set(Up[0], Up[1], Up[2]);
      const short = Math.min(w, h), fov = (sc.fov * ZOOM[S.zoom]) * D2R;
      U.uPx.value = 2 * Math.tan(fov / 2) / short; U.uRes.value.set(w, h); U.uHorizonY.value = h / 2 - Math.tan(p) / U.uPx.value;
      U.uSizeScale.value = Math.max(0.85, Math.min(1.6, Math.sqrt(short / 560)));
    }
    const cellEls = []; let cellsInfo = [];

    function applyVariant(v) {
      const gaze = S.mode === 'gaze', eyeF = gaze ? 1 : 0.30, k = gaze ? 0.6 : 0.0;
      U.uLim.value = v.lim + (gaze ? 0 : -0.7); U.uSat.value = gaze ? v.sat : 1.0; U.uStarGain.value = v.starGain; U.uStarSize.value = v.starSize;
      U.uBandGain.value = v.band * eyeF; U.uBandSat.value = gaze ? v.bandSat : 0.35; U.uChroma.value = gaze ? v.chroma : 0.6; U.uBandTint.value.set(v.tint[0], v.tint[1], v.tint[2]);
      U.uAirGain.value = v.air; U.uHaze.value = v.haze; U.uVeilL0.value = v.veil; U.uPhotoK.value = k;
      TU.uPhotoK.value = k; TU.uExp.value = 1.0;
    }
    function applyScene(sc, A) {
      const Ks = sc.K || 1; U.uK.value.set(0.15 * Ks, 0.19 * Ks, 0.26 * Ks); U.uTwk.value = sc.twk != null ? sc.twk : 1.3;
      U.uHorizon.value = sc.dip ? -sc.dip * D2R : 0; U.uEnv.value = sc.env; U.uWater.value = sc.water || 0.5;
      const m = A.M; const t = [m[0], m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8]];
      U.uC2H.value.set(t[0], t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8]);
      const H2G = G.mulMM(G.A_EQ2GAL, G.transp(m)); U.uH2G.value.set(H2G[0], H2G[1], H2G[2], H2G[3], H2G[4], H2G[5], H2G[6], H2G[7], H2G[8]);
      U.uSunH.value.set(A.sunH[0], A.sunH[1], A.sunH[2]); U.uSunAlt.value = Math.asin(A.sunH[1]); U.uEclPoleH.value.set(A.eclPoleH[0], A.eclPoleH[1], A.eclPoleH[2]);
      U.uMoonH.value.set(A.moonH[0], A.moonH[1], A.moonH[2]); U.uMoonF.value = A.F; U.uMoonOn.value = 1;
      // moonlit ground: 0.55 power compresses full:quarter from 11:1 to about 3.6:1 so that the world stays readable (exaggeration)
      const alt = Math.max(A.moonH[1], 0), mE = Math.pow(A.F, 0.55) * Math.pow(alt, 0.8) * (A.moonH[1] > -0.05 ? 1 : 0);
      const phys = [0.62 * 0.020 * mE, 0.74 * 0.020 * mE, 1.0 * 0.020 * mE];
      const floorV = S.mode === 'eye' ? 0.0075 : 0.0;
      U.uGroundL.value.set(Math.max(phys[0], floorV * 0.62) + 0.0004, Math.max(phys[1], floorV * 0.74) + 0.0006, Math.max(phys[2], floorV) + 0.0012);
      // foreground shape
      const fg = S.fg != null ? S.fg : sc.fg;
      U.uFg.value = fg; const ridgeSummit = sc.env === 1;
      U.uVolAz.value = (state.cam.az + (ridgeSummit ? 38 : 24)) * D2R * 1.0;
      U.uVolAz.value = Math.atan2(Math.sin(U.uVolAz.value), Math.cos(U.uVolAz.value));
      U.uRidgeBase.value = ridgeSummit ? -0.045 : 0.0; U.uRidgeAmp.value = ridgeSummit ? 0.9 : 1.0; U.uTrees.value = sc.env >= 1 ? 0.0 : 1.0;
    }
    function setMoonUniforms(A, mirror) {
      const sc = scene(), v = VARIANTS.find(x => x.id === currentVariantId);
      const rA = 0.25 * D2R * v.moonX, rL = 0.033 * D2R * 2;
      const mb = moonBasis(A, A.moonH, mirror), mm = moonA.material.uniforms;
      mm.uMDir.value.set(...mb.dir); mm.uMR.value.set(...mb.right); mm.uMU.value.set(...mb.up); mm.uSunL.value.set(...mb.sunL); mm.uMRad.value = Math.tan(rA);
      mm.uEarth.value = 0.08 * Math.pow(A.planetPhase, 1.3);
      const X = airmass(Math.asin(Math.max(A.moonH[1], 0.0)));
      const tr = [Math.exp(-U.uK.value.x * X), Math.exp(-U.uK.value.y * X), Math.exp(-U.uK.value.z * X)];
      mm.uMtrans.value.set(Math.min(1, tr[0] * 1.15), tr[1], tr[2]); moonA.visible = A.moonH[1] > -0.06 || mirror < 0;
      const lb = moonBasis(A, A.letH, mirror), ml = moonB.material.uniforms;
      ml.uMDir.value.set(...lb.dir); ml.uMR.value.set(...lb.right); ml.uMU.value.set(...lb.up); ml.uSunL.value.set(...lb.sunL); ml.uMRad.value = Math.tan(rL); ml.uEarth.value = 0.02;
      const X2 = airmass(Math.asin(Math.max(A.letH[1], 0.0))); ml.uMtrans.value.set(Math.exp(-U.uK.value.x * X2), Math.exp(-U.uK.value.y * X2), Math.exp(-U.uK.value.z * X2));
      moonB.visible = S.moons >= 2 && (A.letH[1] > -0.04 || mirror < 0);
      U.uMoonOn.value = 1;
    }
    let currentVariantId = 'A';

    // draw one cell: sky (and mirror) into HDR targets, foreground, tonemap to the canvas viewport
    function drawCell(variantId, rect, extra) {
      const v = VARIANTS.find(x => x.id === variantId); currentVariantId = variantId;
      const sc = scene(); lstFor(sc);
      const pw = Math.max(8, Math.round(rect.w * PR)), ph = Math.max(8, Math.round(rect.h * PR));
      const T = S.t, A = astro(sc, T);
      applyVariant(v); applyScene(sc, A); setCamUniforms(pw, ph);
      U.uTime.value = performance.now() / 1000 + S.t;
      // planets
      A.planets.forEach(function (p, i) { pDir[i * 3] = p.c[0]; pDir[i * 3 + 1] = p.c[1]; pDir[i * 3 + 2] = p.c[2]; });
      plGeo.attributes.aDir.needsUpdate = true;
      const rtA = getRT('A', pw, ph);
      if (sc.env === 2) {
        const rtB = getRT('B', pw, ph);
        U.uMirror.value = -1; setMoonUniforms(A, -1); fgMesh.visible = false;
        renderer.setRenderTarget(rtB); renderer.clear(); renderer.render(skyScene, cam);
        U.uSkyMir.value = rtB.texture;
      }
      U.uMirror.value = 1; setMoonUniforms(A, 1); fgMesh.visible = true;
      renderer.setRenderTarget(rtA); renderer.clear(); renderer.render(skyScene, cam); renderer.render(fgScene, cam);
      renderer.setRenderTarget(null);
      TU.tHDR.value = rtA.texture;
      const H = renderer.domElement.clientHeight;
      renderer.setViewport(rect.x, H - rect.y - rect.h, rect.w, rect.h); renderer.setScissor(rect.x, H - rect.y - rect.h, rect.w, rect.h); renderer.setScissorTest(true);
      renderer.render(toneScene, cam);
      if (extra && extra.inset) drawInset(A, rect, extra.inset);
      renderer.setScissorTest(false);
      return A;
    }
    function drawInset(A, rect, o) {
      const d = o.d, x = o.cx != null ? o.cx - d / 2 : rect.x + rect.w - d - 10, y = o.cy != null ? o.cy - d / 2 : rect.y + rect.h - d - 10, H = renderer.domElement.clientHeight;
      const sc = scene(); const mb = moonBasis(A, A.moonH, 1);
      const body = S.body;
      const sunL = body === 2 ? moonBasis(A, A.letH, 1).sunL : mb.sunL;
      IU.uTier.value = o.tier; IU.uBody.value = body; IU.uTime.value = performance.now() / 1000 * 0.4 + S.t * 0.2; IU.uSunL.value.set(sunL[0], sunL[1], sunL[2]);
      IU.uEarth.value = 0.08 * Math.pow(A.planetPhase, 1.3);
      renderer.setViewport(x, H - y - d, d, d); renderer.setScissor(x, H - y - d, d, d); renderer.setScissorTest(true);
      renderer.render(insetScene, cam);
    }

    // ------------------------------------------------------------------ the page: layout, cells, controls
    const stage = $('stage'), cellsBox = $('cells');
    VARIANTS.forEach(function (v) {
      const d = document.createElement('div'); d.className = 'cell'; d.dataset.v = v.id;
      d.innerHTML = '<div class="cap"><b><i>' + v.id + '</i>' + v.name + '</b><span>' + v.blurb + '</span></div><button class="star" aria-label="Star variant ' + v.id + '" aria-pressed="false">&#9734;</button>';
      d.addEventListener('click', function (e) { if (e.target.closest('.star')) return; if (S.view === 'compare') { S.variant = v.id; setView('single'); } else if (S.view === 'single') { setView('compare'); } });
      d.querySelector('.star').addEventListener('click', function () { togglePick(v.id); });
      cellsBox.appendChild(d); cellEls.push(d);
    });
    function chips(groupId, items, get, set) {
      const g = $(groupId); items.forEach(function (it) { const b = document.createElement('button'); b.textContent = it.label; b.dataset.k = it.k; b.setAttribute('aria-pressed', 'false'); b.addEventListener('click', function () { set(it.k); syncChips(); render(); }); g.appendChild(b); });
      g._get = get;
    }
    function syncChips() {
      ['g-scene', 'g-view', 'g-var', 'g-mode', 'g-moons', 'g-fg', 'g-fov', 'g-eye', 'g-body'].forEach(function (id) { const g = $(id); [].forEach.call(g.querySelectorAll('button'), b => b.setAttribute('aria-pressed', String(String(g._get()) === b.dataset.k))); });
    }
    chips('g-scene', SCENES.map(s => ({ k: s.id, label: s.name })), () => S.scene, k => { S.scene = k; S.elong = null; S.t = 0; $('t').value = 0; initScene(); });
    chips('g-view', [{ k: 'compare', label: 'Compare 4' }, { k: 'single', label: 'Single' }, { k: 'tiers', label: 'Eye tiers' }], () => S.view, k => setView(k));
    chips('g-var', VARIANTS.map(v => ({ k: v.id, label: v.id })), () => S.variant, k => { S.variant = k; if (S.view === 'compare') S.view = 'single'; layout(); });
    chips('g-mode', [{ k: 'eye', label: 'Eye-true (play)' }, { k: 'gaze', label: 'Stargaze (photo 60%)' }], () => S.mode, k => { S.mode = k; });
    chips('g-moons', [{ k: '1', label: '1 moon' }, { k: '2', label: '2 moons' }], () => S.moons, k => { S.moons = +k; });
    chips('g-fg', [{ k: '0', label: 'None' }, { k: '1', label: 'Island' }, { k: '2', label: 'Starter' }, { k: '3', label: 'Both' }], () => (S.fg != null ? S.fg : scene().fg), k => { S.fg = +k; });
    chips('g-fov', [{ k: 'wide', label: 'Wide' }, { k: 'mid', label: 'Mid' }, { k: 'close', label: 'Close' }], () => S.zoom, k => { S.zoom = k; });
    chips('g-eye', TIERS.map((t, i) => ({ k: String(i), label: t })), () => S.tier, k => { S.tier = +k; });
    chips('g-body', [{ k: '0', label: 'Ringed giant' }, { k: '1', label: 'Moon' }, { k: '2', label: 'Moonlet' }], () => S.body, k => { S.body = +k; });
    function setView(v) { S.view = v; layout(); }
    function layout() {
      stage.classList.toggle('single', S.view === 'single');
      cellEls.forEach(function (c) { const id = c.dataset.v; c.classList.toggle('on', S.view === 'single' ? id === S.variant : true); });
      cellEls.forEach(function (c, i) {
        const cap = c.querySelector('.cap b'); const v = VARIANTS[i];
        cap.innerHTML = S.view === 'tiers' ? '<i>' + (i + 1) + '</i>' + TIERS[i] + ' eye' : '<i>' + v.id + '</i>' + v.name;
        c.querySelector('.cap span').style.display = S.view === 'tiers' ? 'none' : '';
        c.querySelector('.star').style.display = S.view === 'tiers' ? 'none' : '';
      });
      updatePicks(); syncChips(); if (rendered) render();
    }
    function togglePick(id) { if (S.picks[S.scene] === id) delete S.picks[S.scene]; else S.picks[S.scene] = id; try { localStorage.setItem('nl_picks', JSON.stringify(S.picks)); } catch (e) { } updatePicks(); }
    function updatePicks() {
      cellEls.forEach(function (c) { const on = S.picks[S.scene] === c.dataset.v && S.view !== 'tiers'; c.classList.toggle('starred', on); const b = c.querySelector('.star'); b.setAttribute('aria-pressed', String(on)); b.innerHTML = on ? '&#9733;' : '&#9734;'; });
      const parts = SCENES.filter(s => S.picks[s.id]).map(s => s.name + ': ' + S.picks[s.id]); $('choices').value = parts.join(' · ');
    }
    $('copy').addEventListener('click', function () {
      const txt = JSON.stringify({ picks: S.picks, settings: { mode: S.mode, moons: S.moons, fg: S.fg, zoom: S.zoom, tier: S.tier } });
      try { navigator.clipboard.writeText(txt); } catch (e) { } $('choices').value = txt; $('choices').select();
    });
    $('t').addEventListener('input', e => { S.t = +e.target.value; render(); });
    $('run').addEventListener('click', e => { S.run = !S.run; e.target.setAttribute('aria-pressed', String(S.run)); if (S.run) loop(); });
    $('phase').addEventListener('input', e => { S.elong = +e.target.value; render(); });
    $('reset').addEventListener('click', () => { S.elong = null; S.t = 0; $('t').value = 0; initScene(); });
    $('az').addEventListener('input', e => { state.cam.az = +e.target.value; render(); });
    $('pitch').addEventListener('input', e => { state.cam.pitch = +e.target.value; render(); });
    $('names-btn').addEventListener('click', e => { S.names = !S.names; e.target.setAttribute('aria-pressed', String(S.names)); render(); });
    // drag to look around
    let drag = null;
    stage.addEventListener('pointerdown', e => { if (e.target.closest('.star')) return; drag = { x: e.clientX, y: e.clientY, az: state.cam.az, p: state.cam.pitch, moved: false }; });
    window.addEventListener('pointermove', e => {
      if (!drag) return; const dx = e.clientX - drag.x, dy = e.clientY - drag.y; if (Math.abs(dx) + Math.abs(dy) > 6) drag.moved = true;
      if (!drag.moved) return; const dpp = scene().fov * ZOOM[S.zoom] / Math.min(stage.clientWidth, stage.clientHeight);
      state.cam.az = ((drag.az - dx * dpp) % 360 + 360) % 360; state.cam.pitch = Math.max(-5, Math.min(85, drag.p + dy * dpp)); $('az').value = state.cam.az; $('pitch').value = state.cam.pitch; render();
    });
    window.addEventListener('pointerup', () => { if (drag && drag.moved) { stage._suppress = true; setTimeout(() => stage._suppress = false, 50); } drag = null; });
    stage.addEventListener('click', e => { if (stage._suppress) { e.stopPropagation(); e.preventDefault(); } }, true);

    function initScene() {
      const sc = scene(); lstFor(sc); aimScene(sc);
      $('az').value = Math.round(state.cam.az); $('pitch').value = Math.round(state.cam.pitch); $('phase').value = Math.round(sc.elong);
      updatePicks(); syncChips(); render();
    }
    let rendered = false;
    function render() {
      const W = stage.clientWidth, H = stage.clientHeight, dpr = PR;
      if (renderer.domElement.width !== Math.round(W * dpr) || renderer.domElement.height !== Math.round(H * dpr)) renderer.setSize(W, H, false);
      renderer.setViewport(0, 0, W, H); renderer.setScissorTest(false); renderer.setRenderTarget(null); renderer.setClearColor(0x05070d, 1); renderer.clear();
      const sb = stage.getBoundingClientRect(); let A = null;
      const infoCells = [];
      cellEls.forEach(function (c, i) {
        if (c.style.display === 'none' || getComputedStyle(c).display === 'none') return;
        const b = c.getBoundingClientRect(), rect = { x: b.left - sb.left, y: b.top - sb.top, w: b.width, h: b.height }; if (rect.w < 4) return;
        if (S.view === 'tiers') {
          const d = Math.min(rect.w, rect.h) * 0.86;
          renderer.setViewport(rect.x, H - rect.y - rect.h, rect.w, rect.h); renderer.setScissor(rect.x, H - rect.y - rect.h, rect.w, rect.h); renderer.setScissorTest(true); renderer.setClearColor(0x05070d, 1); renderer.clear();
          A = A || astro(scene(), S.t); U.uMirror.value = 1; IU.uSeed.value = 3;
          drawInsetOnly(A, rect, d, i);
          return;
        }
        const id = VARIANTS[i].id;
        const insetD = Math.round(Math.min(rect.w, rect.h) * (S.view === 'single' ? 0.36 : 0.0));
        A = drawCell(id, rect, S.view === 'single' ? { inset: { d: insetD, tier: S.tier } } : null);
        infoCells.push(rect);
      });
      renderer.setScissorTest(false);
      drawNames(infoCells);
      updateInfo(A || astro(scene(), S.t));
      if (!rendered) { rendered = true; $('loading').style.display = 'none'; window.__ready = true; }
      window.__rendered = (window.__rendered || 0) + 1;
    }
    function drawInsetOnly(A, rect, d, tier) {
      const H = renderer.domElement.clientHeight;
      IU.uTier.value = tier; IU.uBody.value = S.body; const sunL = (S.body === 2 ? moonBasis(A, A.letH, 1) : moonBasis(A, A.moonH, 1)).sunL; IU.uSunL.value.set(sunL[0], sunL[1], sunL[2]);
      IU.uTime.value = performance.now() / 1000 * 0.4 + S.t * 0.2; IU.uEarth.value = 0.08 * Math.pow(A.planetPhase, 1.3);
      const cx = rect.x + rect.w / 2, cy = rect.y + rect.h / 2 + 4, x = cx - d / 2, y = cy - d / 2;
      renderer.setViewport(x, H - y - d, d, d); renderer.setScissor(x, H - y - d, d, d); renderer.render(insetScene, cam);
    }
    // names overlay: project the named stars, planets and moons with the same camera
    const nctx = $('names').getContext('2d');
    function drawNames(rects) {
      const c = $('names'), W = stage.clientWidth, H = stage.clientHeight; if (c.width !== W * 2) { c.width = W * 2; c.height = H * 2; } nctx.setTransform(2, 0, 0, 2, 0, 0); nctx.clearRect(0, 0, W, H);
      if (!S.names || S.view === 'tiers') return;
      const sc = scene(), A = astro(sc, S.t), az = state.cam.az * D2R, p = state.cam.pitch * D2R;
      const F = [Math.sin(az) * Math.cos(p), Math.sin(p), -Math.cos(az) * Math.cos(p)], R = [Math.cos(az), 0, Math.sin(az)], Up = [-Math.sin(az) * Math.sin(p), Math.cos(p), Math.cos(az) * Math.sin(p)];
      nctx.font = '11px system-ui'; nctx.fillStyle = 'rgba(255,235,190,.92)'; nctx.strokeStyle = 'rgba(0,0,0,.7)'; nctx.lineWidth = 3;
      const first = rects[0]; if (!first) return;
      const short = Math.min(first.w, first.h), tanh = Math.tan(sc.fov * ZOOM[S.zoom] * D2R / 2), k = short / 2 / tanh;
      const items = named.map(n => ({ n: n.n, h: G.mulMV(A.M, n.v) })).concat(A.planets.map((pp, i) => ({ n: PL[i].n, h: pp.h })).filter(x => !/hidden/.test(x.n)), [{ n: 'Moon', h: A.moonH }]);
      rects.forEach(function (rc) {
        items.forEach(function (it) {
          const h = it.h; if (h[1] < 0.0) return; const cz = G.dot(h, F); if (cz < 0.05) return;
          const x = rc.x + rc.w / 2 + G.dot(h, R) / cz * k, y = rc.y + rc.h / 2 - G.dot(h, Up) / cz * k; if (x < rc.x || x > rc.x + rc.w || y < rc.y || y > rc.y + rc.h) return;
          nctx.strokeText(it.n, x + 7, y - 5); nctx.fillText(it.n, x + 7, y - 5);
        });
      });
    }
    const f1 = v => v.toFixed(1);
    function updateInfo(A) {
      const sc = scene(), v = VARIANTS.find(x => x.id === S.variant), alt = Math.asin(A.moonH[1]) / D2R, sun = Math.asin(A.sunH[1]) / D2R;
      let h = '<table><tr><th>Moment</th><td>' + sc.name + ': ' + sc.groundNote + '</td></tr><tr><th>Sun</th><td>' + f1(sun) + '° altitude</td></tr>';
      h += '<tr><th>Moon</th><td>elongation ' + f1(A.elongDeg) + '° · lit ' + Math.round(A.illum * 100) + '% · flux ' + (A.F * 100).toFixed(1) + '% of full · altitude ' + f1(alt) + '°</td></tr>';
      h += '<tr><th>Variant ' + v.id + '</th><td>' + v.blurb + '</td></tr>';
      h += '<tr><th>Numbers</th><td>star limit mag ' + v.lim + ' · band ×' + v.band + ' · saturation ×' + v.sat + ' · moon ×' + v.moonX + ' · airglow ×' + v.air + ' · ' + (S.mode === 'gaze' ? 'stargaze: photo look 60%' : 'eye-true: band at 30%, colour muted, limit −0.7') + '</td></tr></table>';
      $('info').innerHTML = h;
    }
    // ------------------------------------------------------------------ loop and public API
    let last = 0, looping = false;
    function loop() {
      if (looping) return; looping = true;
      (function f(ts) { if (!S.run) { looping = false; return; } const dt = last ? Math.min((ts - last) / 1000, 0.1) : 0; last = ts; S.t += dt; if (S.t > 600) S.t = -600; $('t').value = S.t; render(); requestAnimationFrame(f); })(0);
    }
    window.addEventListener('resize', () => render());
    window.NLab = {
      S, SCENES, VARIANTS, TIERS, state, render, logs, named,
      set: function (o) {
        let sceneChanged = false;
        Object.keys(o).forEach(function (k) { if (k === 'scene' && o[k] !== S.scene) { S.scene = o[k]; sceneChanged = true; } else if (k === 'az') state.cam.az = o[k]; else if (k === 'pitch') state.cam.pitch = o[k]; else S[k] = o[k]; });
        if (sceneChanged) { S.elong = null; S.t = o.t != null ? o.t : 0; initScene(); const sc = scene(); if (o.az != null) state.cam.az = o.az; if (o.pitch != null) state.cam.pitch = o.pitch; }
        layout(); render();
      },
      aimAt: function (what, dEl) { const A = astro(scene(), S.t), v = what === 'moon' ? A.moonH : what === 'letmoon' ? A.letH : A.sunH; state.cam.az = ((Math.atan2(v[0], -v[2]) / D2R) + 360) % 360; state.cam.pitch = Math.asin(v[1]) / D2R + (dEl || 0); render(); },
      dbg: () => { const A = astro(scene(), S.t); return { mb: moonBasis(A, A.moonH, 1), sunH: A.sunH, moonH: A.moonH, pole: A.poleH }; },
      setTime: t => { S.t = t; render(); },
      glInfo: () => ({ webgl2: renderer.capabilities.isWebGL2, maxPoint: renderer.capabilities.maxPointSize || 0 })
    };
    layout(); initScene(); render();
    if (S.run) loop();
  }
  // first frame must not block on layout: bake after the "Baking" text paints
  requestAnimationFrame(() => setTimeout(boot, 30));
})();
