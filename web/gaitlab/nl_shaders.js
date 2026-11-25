'use strict';
// Night lab shaders (GLSL, written for three's ShaderMaterial). Pipeline: HDR scene -> tonemap. No external hosts.
(function (G) {
  const COMMON = `
precision highp float;
const float PI = 3.14159265;
uniform vec2 uRes; uniform float uPx;
uniform vec3 uCamF, uCamR, uCamU;
uniform mat3 uC2H, uH2G;
uniform float uMirror, uTime;
uniform vec3 uSunH; uniform float uSunAlt;
uniform vec3 uMoonH; uniform float uMoonF, uMoonOn;
uniform vec3 uEclPoleH;
uniform vec3 uK; uniform float uHaze, uHorizon;
uniform float uBandGain, uBandSat, uChroma, uAirGain, uPhotoK;
uniform vec3 uBandTint;
uniform sampler2D uMW;

float h11(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float h31(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float vn(vec3 p) {
  vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
  float a = mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y);
  float b = mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y);
  return mix(a, b, f.z);
}
float fbm(vec3 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { s += a * vn(p); p = p * 2.03 + 7.1; a *= 0.5; } return s; }

// Kasten-Young air mass; extinction coefficients per air mass differ by channel (blue is eaten first), scaled for 1.6 bar air (F4)
float airmass(float el) { float e = max(el, 0.0); return 1.0 / (sin(e) + 0.50572 * pow(degrees(e) + 6.07995, -1.6364)); }
vec3 transm(float el) { return exp(-uK * airmass(el)); }

// Moonlit sky (Krisciunas-Schaefer shape: Rayleigh + Mie lobe) and twilight (copper toward the sun, belt of Venus and earth shadow opposite)
vec3 skyScatter(vec3 w) {
  float el = asin(clamp(w.y, -1.0, 1.0)), ael = max(el, 0.0);
  vec3 col = vec3(0.0);
  if (uMoonOn > 0.5) {
    float rho = acos(clamp(dot(w, uMoonH), -1.0, 1.0)), rd = degrees(rho);
    float ms = 0.229 * (1.06 + cos(rho) * cos(rho)) + pow(10.0, 0.15 - rd / 40.0);
    float malt = asin(clamp(uMoonH.y, -1.0, 1.0));
    float vis = smoothstep(-0.18, 0.04, malt);
    vec3 mt = transm(max(malt, 0.0));
    float low = 1.0 + 0.5 * exp(-ael * 4.0);
    col += uMoonF * ms * 0.085 * vis * low * mt.g * vec3(0.62, 0.76, 1.0);
    col += uMoonF * 0.10 * exp(-rd / 1.2) * vis * mt * vec3(0.95, 0.97, 1.0);
  }
  float hs = degrees(min(uSunAlt, 0.0));
  float tw = exp(clamp(hs, -30.0, 0.0) * 0.36) * 2.0 * step(hs, -0.05);
  float twd = exp(clamp(hs, -30.0, 0.0) * 0.24) * 0.9 * step(hs, -0.05);
  if (twd > 1e-4) {
    vec3 tc = vec3(0.0);
    vec2 sA = normalize(uSunH.xz + 1e-5), wA = normalize(w.xz + 1e-5);
    float caz = dot(sA, wA);
    float sunAng = acos(clamp(dot(w, uSunH), -1.0, 1.0));
    float toward = pow(clamp(0.5 + 0.5 * caz, 0.0, 1.0), 2.4);
    float ve = exp(-ael / (0.07 + 0.20 * toward));
    vec3 hot = mix(vec3(1.0, 0.30, 0.07), vec3(1.0, 0.66, 0.32), exp(-sunAng * 2.4));
    tc += tw * 1.15 * toward * ve * hot * uHaze;
    tc += tw * 0.18 * exp(-sunAng * 1.3) * vec3(0.95, 0.50, 0.28);
    tc += twd * 0.55 * vec3(0.04, 0.12, 0.45) * (0.45 + 0.55 * exp(-ael * 0.8));
    float anti = clamp(-caz, 0.0, 1.0);
    float edge = 0.80 * max(-uSunAlt, 0.0) + 0.02;
    float inSh = (1.0 - smoothstep(edge - 0.03, edge + 0.03, el));
    float belt = exp(-pow((el - edge - 0.05) / 0.10, 2.0)) * anti * anti;
    tc += twd * 0.18 * belt * vec3(0.92, 0.46, 0.52);
    tc *= mix(vec3(1.0), vec3(0.62, 0.68, 0.92), inSh * anti);
    col += tc;
  }
  col += uHaze * vec3(0.0020, 0.0031, 0.0056) * exp(-ael * 5.0);       // milky horizon of thick air (F17)
  return col;
}

vec3 airglow(vec3 w) {
  if (w.y < 0.0) return vec3(0.0);
  float s = w.y, rv = 0.9859;                                          // emitting layer at ~90 km: van Rhijn enhancement near the horizon
  float vr = 1.0 / sqrt(1.0 - rv * rv * (1.0 - s * s));
  float el = asin(s); vec3 T = transm(el);
  float az = atan(w.x, -w.z);
  float bands = 0.60 + 0.40 * sin(el * 38.0 + 3.0 * vn(vec3(az * 2.5, el * 4.0, uTime * 0.01)));
  float gpatch = 0.65 + 0.7 * fbm(vec3(az * 1.7, el * 5.0, uTime * 0.004));
  vec3 g = vec3(0.10, 1.0, 0.26) * 0.00055 * pow(vr, 1.7) * bands * gpatch * T;     // [OI] 557.7 nm green
  vec3 r = vec3(1.0, 0.10, 0.05) * 0.00018 * pow(vr, 0.8) * (0.5 + 0.5 * gpatch) * T; // [OI] 630 nm red, higher and fainter
  return (g + r) * uAirGain * mix(0.45, 1.0, uPhotoK);
}

vec3 zodiacal(vec3 w) {
  float elong = acos(clamp(dot(w, uSunH), -1.0, 1.0));
  float eb = asin(clamp(dot(w, uEclPoleH), -1.0, 1.0));
  float z = (0.050 * exp(-elong * 1.9) + 0.0035) * exp(-pow(eb / (0.13 + 0.12 * elong), 2.0));
  float anti = acos(clamp(dot(w, -uSunH), -1.0, 1.0));
  float gg = 0.0030 * exp(-pow(anti / 0.17, 2.0)) * exp(-pow(eb / 0.20, 2.0));        // gegenschein
  return vec3(1.0, 0.88, 0.70) * (z + gg) * 0.55;
}

vec3 galaxy(vec3 w) {
  vec3 g = uH2G * w;
  float l = atan(g.y, g.x), b = asin(clamp(g.z, -1.0, 1.0));
  vec3 c = texture2D(uMW, vec2(l / (2.0 * PI) + 0.5, b / PI + 0.5)).rgb;
  c = c * c * 4.0;
  float grain = 0.80 + 0.40 * vn(g * 210.0) * (0.6 + 0.4 * vn(g * 530.0));
  float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
  vec3 chroma = c / max(lum, 1e-5);
  chroma = pow(chroma, vec3(uChroma));
  chroma = mix(vec3(1.0), chroma, uBandSat);
  return lum * chroma * uBandTint * uBandGain * grain * 0.07;
}

vec3 skyBG(vec3 w) {
  float el = asin(clamp(w.y, -1.0, 1.0));
  vec3 T = transm(el);
  vec3 col = vec3(0.00085, 0.0013, 0.0029) * (0.6 + 0.8 * exp(-max(el, 0.0) * 3.0));
  col += skyScatter(w);
  col += airglow(w);
  col += (galaxy(w) + zodiacal(w)) * T;
  return col;
}
`;

  const TRI_VS = `
varying vec2 vUv;
void main() { vUv = position.xy * 0.5 + 0.5; gl_Position = vec4(position.xy, 0.0, 1.0); }`;

  const BG_FS = COMMON + `
void main() {
  vec2 pc = gl_FragCoord.xy - 0.5 * uRes;
  vec3 d = normalize(uCamF + (uCamR * pc.x + uCamU * pc.y) * uPx);
  d.y *= uMirror;
  gl_FragColor = vec4(skyBG(d), 1.0);
}`;

  const STAR_VS = COMMON + `
attribute vec3 aDir; attribute vec4 aData; attribute vec3 aCol;
uniform float uLim, uSat, uStarGain, uStarSize, uSizeScale, uTwk, uVeilL0, uVeilP, uPlanetFlag;
varying vec3 vCol; varying float vSig, vHalo, vSize;
void main() {
  vec3 w = uC2H * aDir;
  float m = aData.x, kind = aData.w;
  vec3 wv = vec3(w.x, w.y * uMirror, w.z);
  float cz = dot(wv, uCamF);
  float el = asin(clamp(w.y, -1.0, 1.0));
  float X = airmass(el);
  float lim = uLim + (aData.z - 0.5) * 0.7;
  float vis = (kind < 0.5) ? 1.0 - smoothstep(lim - 0.9, lim, m) : 1.0;
  bool hide = (cz < 0.02) || (el < uHorizon) || (vis < 0.003);
  vec3 T = exp(-uK * X);
  float tw = (kind < 0.5) ? clamp(uTwk * 0.030 * pow(X, 1.35), 0.0, 0.8) : 0.0;
  float f1 = 4.0 + 5.0 * fract(aData.y * 7.3), f2 = 7.0 + 6.0 * fract(aData.y * 3.1);
  float flick = 1.0 + tw * (0.65 * sin(uTime * f1 + aData.y * 80.0) + 0.45 * sin(uTime * f2 + aData.y * 31.0));
  float Lbg = dot(skyScatter(w), vec3(0.3, 0.59, 0.11)) + 0.0012;
  float vis2 = 1.0 / (1.0 + pow(Lbg / uVeilL0, uVeilP));
  float peak = pow(10.0, -0.4 * (m - 1.0) * 0.33);
  float pk = min(peak, kind < 0.5 ? 2.2 : 3.2) * uStarGain;
  float sigma = (0.70 + 0.80 * clamp((3.2 - m) / 5.0, 0.0, 1.0)) * uSizeScale * uStarSize * (kind > 0.5 ? 1.25 : 1.0);
  vec3 col = aCol; float lm = dot(col, vec3(0.2126, 0.7152, 0.0722));
  col = max(vec3(lm) + (col - vec3(lm)) * (kind > 0.5 ? 1.0 : uSat), vec3(0.0));
  vCol = col * T * pk * flick * vis * vis2;
  vSig = sigma;
  vHalo = clamp((2.0 - m) / 3.6, 0.0, 1.0) * 0.07;
  float ext = vHalo > 0.004 ? 3.0 * 3.2 * sigma : 3.0 * sigma;
  vSize = 2.0 * ceil(ext) + 2.0;
  gl_PointSize = hide ? 0.0 : vSize;
  vec2 sc = vec2(dot(wv, uCamR), dot(wv, uCamU)) / max(cz, 0.02) / uPx;
  gl_Position = hide ? vec4(2.0, 2.0, 2.0, 1.0) : vec4(sc / (0.5 * uRes), 0.0, 1.0);
}`;
  const STAR_FS = `
precision highp float;
varying vec3 vCol; varying float vSig, vHalo, vSize;
void main() {
  vec2 p = (gl_PointCoord - 0.5) * vSize; float r2 = dot(p, p);
  float core = exp(-r2 / (2.0 * vSig * vSig));
  float halo = vHalo * exp(-r2 / (2.0 * 10.2 * vSig * vSig));
  gl_FragColor = vec4(vCol * (core + halo), 1.0);
}`;

  const MOON_VS = COMMON + `
attribute vec2 aCorner;
uniform vec3 uMDir, uMR, uMU; uniform float uMRad;
varying vec2 vQ; varying float vEdge, vScale;
void main() {
  float rTrue = uMRad / uPx, rEff = max(rTrue, 1.15), ext = rEff + 2.0;
  vec3 wv = uMDir;
  float cz = dot(wv, uCamF);
  vec2 cpx = vec2(dot(wv, uCamR), dot(wv, uCamU)) / max(cz, 0.02) / uPx + aCorner * ext;
  vec3 od = (uCamR * (aCorner.x * ext) + uCamU * (aCorner.y * ext)) * uPx;
  vQ = vec2(dot(od, uMR), dot(od, uMU)) / uMRad;
  vQ = (rTrue < 1.15) ? aCorner * ext / rEff : vQ;
  vEdge = 1.0 / rEff; vScale = (rTrue < 1.15) ? (rTrue / rEff) * (rTrue / rEff) : 1.0;
  bool hide = cz < 0.02;
  gl_Position = hide ? vec4(2.0, 2.0, 2.0, 1.0) : vec4(cpx / (0.5 * uRes), 0.0, 1.0);
}`;
  const MOON_FS = `
precision highp float;
uniform sampler2D uMoonTex; uniform vec3 uSunL; uniform float uShape, uMoonGain, uEarth, uAlb, uHas, uLowT;
uniform vec3 uMtrans;
varying vec2 vQ; varying float vEdge, vScale;
void main() {
  vec2 q = vQ;
  float r;
  if (uShape > 0.5) { q = vec2(q.x * 0.82, q.y * 1.22 + 0.12 * sin(q.x * 3.0 + 1.0)); r = length(q) * (1.0 - 0.14 * sin(atan(q.y, q.x) * 3.0 + 1.0) - 0.08 * sin(atan(q.y, q.x) * 5.0)); }
  else r = length(q);
  float cov = smoothstep(1.0 + vEdge, 1.0 - vEdge, r);
  if (cov <= 0.0) discard;
  vec3 n = vec3(q, sqrt(max(1.0 - r * r, 0.0)));
  float mu0 = dot(n, uSunL), mu = max(n.z, 0.001);
  float lit = smoothstep(-0.015, 0.05, mu0);
  float LS = max(mu0, 0.0) / (max(mu0, 0.0) + mu) * lit;                // Lommel-Seeliger: a full moon is a flat disc, not a shaded ball
  float alb = uAlb;
  if (uHas > 0.5) alb *= texture2D(uMoonTex, vec2(q.x * 0.5 + 0.5, q.y * 0.5 + 0.5)).r / 0.78;
  else alb *= 0.7 + 0.5 * fract(sin(dot(floor(q * 3.0), vec2(12.9, 78.2))) * 43758.5);
  vec3 sunc = vec3(1.0, 0.975, 0.92);
  vec3 col = sunc * LS * 2.0 * alb * uMoonGain;
  col += vec3(0.62, 0.78, 1.0) * uEarth * alb * mu * (1.0 - lit * 0.9);  // earthshine from the cloudy home planet on the dark limb
  col *= uMtrans;                                                         // reddened low in the sky
  gl_FragColor = vec4(col * vScale, cov);
}`;

  // Foreground: horizon ground / cloud sea / still lake, island ridges, starter creature and hill
  const FG_FS = COMMON + `
uniform float uEnv, uFg, uAz, uVolAz, uRidgeBase, uRidgeAmp, uCreature, uWater, uCloud;
uniform vec3 uGroundL;
uniform sampler2D uSkyMir;
uniform float uMoonF2, uTrees, uHorizonY;

float n1(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h11(i), h11(i + 1.0), f); }
float fbm1(float x) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { s += a * n1(x); x = x * 2.07 + 3.1; a *= 0.5; } return s; }
float angd(float a, float b) { float d = a - b; return atan(sin(d), cos(d)); }
float ridge0(float az) {
  float da = angd(az, uVolAz);
  float cone = 0.215 * pow(max(1.0 - abs(da) / 0.66, 0.0), 1.55);
  float crater = -0.012 * exp(-pow(da / 0.04, 2.0));
  float sh = 0.045 * exp(-pow((da + 0.62) / 0.33, 2.0)) + 0.032 * exp(-pow((da - 0.74) / 0.30, 2.0));
  return uRidgeBase + uRidgeAmp * (0.012 + cone + crater + sh + 0.020 * (fbm1(az * 9.0 + 4.0) - 0.5) * (0.4 + cone * 9.0));
}
float ridge1(float az) { return uRidgeBase * 0.5 + 0.004 + 0.040 * fbm1(az * 5.0 + 11.0) + 0.016 * fbm1(az * 23.0) - 0.012; }
float ridge2(float az) {
  float x = az * 46.0; float c = floor(x), f = fract(x);
  float hgt = 0.4 + 0.6 * h11(c * 3.7);
  float tree = max(0.0, 1.0 - abs(f - 0.5) * 2.0 * (1.0 + 1.2 * h11(c * 1.3))) * hgt * 0.040 * step(0.35, h11(c * 9.1));
  return 0.0015 + 0.022 * fbm1(az * 3.0 + 40.0) + tree * uTrees;
}
vec3 groundTone(float k, vec3 hz) { return uGroundL * k + hz * 0.0 ; }

vec4 landLayers(vec3 d, vec3 hz) {
  float el = asin(clamp(d.y, -1.0, 1.0)), az = atan(d.x, -d.z);
  vec4 o = vec4(0.0);
  bool isl = (uFg > 0.5 && uFg < 1.5) || uFg > 2.5;
  if (isl) {
    float r0 = ridge0(az), r1 = ridge1(az), r2 = ridge2(az);
    if (el < r0) { o = vec4(hz * 0.30 + uGroundL * 0.55, 1.0); o.rgb += uGroundL * 1.4 * smoothstep(0.014, 0.0, r0 - el); }
    if (uEnv < 1.5 && el < r1) { o = vec4(hz * 0.12 + uGroundL * 0.30, 1.0); o.rgb += uGroundL * 0.9 * smoothstep(0.010, 0.0, r1 - el); }
    if (uEnv < 1.5 && el < r2) { o = vec4(hz * 0.04 + uGroundL * 0.14, 1.0); o.rgb += uGroundL * 0.5 * smoothstep(0.006, 0.0, r2 - el); }
  } else if (uFg > 1.5) {
    float r1 = ridge1(az) * 0.6 - 0.004;
    if (el < r1) { o = vec4(hz * 0.10 + uGroundL * 0.25, 1.0); }
  }
  return o;
}

float sdCap(vec2 p, vec2 a, vec2 b, float r) { vec2 pa = p - a, ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0); return length(pa - ba * h) - r; }
float sdEll(vec2 p, vec2 c, vec2 r) { return (length((p - c) / r) - 1.0) * min(r.x, r.y); }
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
float creature(vec2 u) {
  float d = sdEll(u, vec2(0.20, 0.105), vec2(0.17, 0.085));
  d = smin(d, sdEll(u, vec2(0.31, 0.12), vec2(0.09, 0.078)), 0.05);
  d = smin(d, sdCap(u, vec2(0.10, 0.14), vec2(0.055, 0.265), 0.040), 0.05);
  d = smin(d, sdEll(u, vec2(0.050, 0.292), vec2(0.056, 0.038)), 0.04);
  d = smin(d, sdCap(u, vec2(0.045, 0.325), vec2(0.015, 0.405), 0.008), 0.02);       // two eye stalks, raised to the sky
  d = smin(d, sdCap(u, vec2(0.065, 0.325), vec2(0.095, 0.400), 0.008), 0.02);
  d = min(d, length(u - vec2(0.012, 0.412)) - 0.017);
  d = min(d, length(u - vec2(0.098, 0.407)) - 0.017);
  d = smin(d, sdCap(u, vec2(0.12, 0.06), vec2(0.11, -0.01), 0.022), 0.03);
  d = smin(d, sdCap(u, vec2(0.21, 0.04), vec2(0.215, -0.01), 0.022), 0.03);
  d = smin(d, sdCap(u, vec2(0.30, 0.06), vec2(0.315, -0.01), 0.022), 0.03);
  d = smin(d, sdCap(u, vec2(0.36, 0.07), vec2(0.385, -0.01), 0.020), 0.03);
  d = smin(d, sdCap(u, vec2(0.38, 0.13), vec2(0.46, 0.17), 0.020), 0.04);
  d = smin(d, sdCap(u, vec2(0.46, 0.17), vec2(0.50, 0.26), 0.012), 0.04);
  d = min(d, length(u - vec2(0.505, 0.275)) - 0.020);
  for (int i = 0; i < 5; i++) { float fi = float(i); vec2 a = vec2(0.13 + 0.055 * fi, 0.185 - 0.01 * fi); d = smin(d, sdCap(u, a, a + vec2(-0.012, 0.045 - 0.004 * fi), 0.006), 0.02); }
  return d;
}
float hillY(float x) { return 0.038 + 0.062 * exp(-pow((x - 0.30) / 0.36, 2.0)) + 0.010 * sin(x * 9.0 + 1.0); }

vec3 cloudSea(vec3 d, vec3 hz) {
  float s = max(uHorizon - d.y, 0.0004);
  vec2 P = d.xz * (0.9 / s);
  float t = uTime * 0.01;
  float n = fbm(vec3(P * 0.28 + vec2(t, 0.0), 1.7)) * 0.8 + 0.2 * vn(vec3(P * 1.5, 3.1));
  float det = smoothstep(0.01, 0.16, s);
  n = mix(0.52, n, det);
  float c = smoothstep(0.30, 0.68, n);
  float n2 = fbm(vec3(P * 0.28 + vec2(t, 0.0) + uMoonH.xz * 0.15, 1.7)) * 0.8 + 0.2 * vn(vec3(P * 1.5 + uMoonH.xz * 0.3, 3.1));
  n2 = mix(0.52, n2, det);
  float shade = clamp(0.55 + (n2 - n) * 6.0, 0.0, 1.0);
  vec3 lit = uGroundL * 14.0 * (0.25 + 1.0 * shade) * (0.25 + 0.95 * c);
  lit += vec3(0.0030, 0.0046, 0.0085) * (0.35 + 1.0 * c) * (0.6 + 0.8 * shade);
  float haze = max(exp(-s * 22.0), 1.0 - smoothstep(0.003, 0.03, s));
  return mix(lit, lit * 1.2 + hz * 0.5 + vec3(0.0025, 0.0035, 0.006), haze * 0.7);
}

vec3 water(vec3 d, vec3 hz) {
  float cosT = clamp(-d.y, 0.002, 1.0);
  vec2 P = d.xz / cosT * 1.4;
  float t = uTime * 0.12;
  vec2 o = vec2(vn(vec3(P * 1.1, t)), vn(vec3(P * 1.1 + 5.2, t * 1.1))) - 0.5;
  o += 0.4 * (vec2(vn(vec3(P * 4.0, t * 2.0)), vn(vec3(P * 4.0 + 2.2, t * 2.2))) - 0.5);
  vec2 duv = o * vec2(0.25, 0.9) * uWater * (0.25 + cosT);
  vec2 uv = clamp(gl_FragCoord.xy / uRes + duv * vec2(uRes.y / uRes.x, 1.0), 0.002, 0.998);
  vec3 refl = texture2D(uSkyMir, uv).rgb;
  vec3 rd = normalize(vec3(d.x, -d.y + o.y * 0.02 * uWater, d.z));
  vec4 land = landLayers(rd, hz);
  refl = mix(refl, land.rgb, land.a);
  float F = 0.02 + 0.98 * pow(1.0 - cosT, 5.0);
  F = mix(F, 0.50 + 0.40 * (1.0 - cosT), 0.9 * uPhotoK / 0.6);   // stargaze: long-exposure mirror water (exaggerated)
  vec3 sub = vec3(0.0006, 0.0010, 0.0019) + uGroundL * 0.12;
  vec3 col = sub * (1.0 - F) + refl * F;
  if (uMoonOn > 0.5 && uMoonH.y > -0.05) {                              // glitter path: Cox-Munk slope statistics on a nearly calm lake
    vec3 v = -d, hv = normalize(v + uMoonH);
    float tn = sqrt(max(1.0 - hv.y * hv.y, 0.0)) / max(hv.y, 0.02);
    float sig = 0.06 + 0.2 * uWater;
    float P0 = exp(-tn * tn / (2.0 * sig * sig));
    float sp = 0.45 + 1.1 * pow(vn(vec3(P * 38.0, t * 3.0)), 3.0);
    col += vec3(0.95, 0.97, 1.0) * P0 * sp * uMoonF * 0.55 * F * smoothstep(-0.05, 0.1, uMoonH.y);
  }
  return col;
}

void main() {
  vec2 pc = gl_FragCoord.xy - 0.5 * uRes;
  vec3 d = normalize(uCamF + (uCamR * pc.x + uCamU * pc.y) * uPx);
  float el = asin(clamp(d.y, -1.0, 1.0));
  vec3 hz = skyScatter(normalize(vec3(d.x, 0.03, d.z))) + vec3(0.0009, 0.0013, 0.0029);
  vec4 o = vec4(0.0);
  if (el < uHorizon) {
    vec3 c;
    if (uEnv < 0.5) c = mix(hz * 0.10 + uGroundL * 0.10, uGroundL * 0.05, smoothstep(0.0, -0.25, el));
    else if (uEnv < 1.5) c = cloudSea(d, hz);
    else c = water(d, hz);
    o = vec4(c, 1.0);
  } else {
    o = landLayers(d, hz);
  }
  // screen-space foreground: the starter creature on its hill, or a rock outcrop on the summit
  vec2 sc = gl_FragCoord.xy / uRes.y; float asp = uRes.x / uRes.y;
  if (uFg > 1.5) {
    float S = 0.52 * uCreature;
    float x0 = 0.04 * asp + 0.02;
    float baseY = uEnv < 0.5 ? clamp(uHorizonY / uRes.y - 0.035, 0.0, 0.45) : 0.0;
    float hy = baseY + (hillY((sc.x - x0) / S + 0.02) - 0.038) * S + 0.038 * S;
    float ground = sc.y - hy;
    float aa = 1.6 / uRes.y;
    vec2 u = (sc - vec2(x0, hy * 0.98 + 0.004)) / S;
    float cd = creature(u);
    float m = max(1.0 - smoothstep(-aa, aa, ground), 1.0 - smoothstep(-aa / S, aa / S, cd));
    vec3 fgc = uGroundL * 0.10 + vec3(0.00015, 0.0002, 0.00035);
    float rim = smoothstep(0.016 / S, 0.0, -cd) * step(cd, 0.0) + smoothstep(0.012, 0.0, -ground) * step(ground, 0.0);
    fgc += (uGroundL * 0.8 + vec3(hz.g) * vec3(0.7, 0.9, 1.1) * 0.16) * rim;
    o = mix(o, vec4(fgc, 1.0), m);
  }
  if (uEnv > 0.5 && uEnv < 1.5 && uFg > 0.5) {                          // summit rock at the lower right
    float x = sc.x / asp;
    float ry = 0.05 + 0.20 * smoothstep(0.62, 1.0, x) * (0.8 + 0.5 * fbm1(x * 14.0)) + 0.03 * fbm1(x * 30.0 + 3.0);
    float m = 1.0 - smoothstep(-1.5 / uRes.y, 1.5 / uRes.y, sc.y - ry);
    vec3 rc = uGroundL * 0.35 + vec3(0.0001, 0.00013, 0.0002);
    rc += uGroundL * 2.0 * smoothstep(0.012, 0.0, ry - sc.y);
    o = mix(o, vec4(rc, 1.0), m);
  }
  gl_FragColor = o;
}`;

  const TONE_FS = `
precision highp float;
uniform sampler2D tHDR; uniform float uExp, uPhotoK;
varying vec2 vUv;
vec3 aces(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }
float h31(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
void main() {
  vec3 c = texture2D(tHDR, vUv).rgb * uExp;
  c = aces(c);
  float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
  c = mix(vec3(l), c, 1.0 + 0.12 * uPhotoK);
  c *= mix(vec3(1.0), vec3(0.95, 0.99, 1.06), uPhotoK * (1.0 - l));
  c = pow(c, vec3(1.0 / 2.2));
  c += (h31(vec3(gl_FragCoord.xy, 1.0)) - 0.5) / 255.0;
  gl_FragColor = vec4(c, 1.0);
}`;

  // The eye inset: what each eye tier resolves on the ringed giant, the moon or the moonlet
  const INSET_FS = `
precision highp float;
uniform float uTier, uBody, uTime, uSeed; uniform vec3 uSunL; uniform float uEarth;
uniform sampler2D uMoonTex; uniform float uAlpha;
varying vec2 vUv;
float h11(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
float ringTau(float rr, float detail) {
  float c = 0.10 * smoothstep(1.24, 1.30, rr) * smoothstep(1.55, 1.50, rr);
  float b = 0.88 * smoothstep(1.50, 1.56, rr) * smoothstep(1.97, 1.92, rr) * (0.78 + 0.22 * sin(rr * 120.0 * detail + 2.0));
  float a = 0.62 * smoothstep(2.02, 2.06, rr) * smoothstep(2.28, 2.24, rr) * (0.85 + 0.15 * sin(rr * 210.0 * detail));
  float gapC = 1.0 - detail * 0.95 * smoothstep(0.05, 0.0, abs(rr - 1.99) - 0.0);
  float encke = 1.0 - detail * 0.9 * smoothstep(0.012, 0.0, abs(rr - 2.215));
  return (c + b + a * encke) * mix(1.0, gapC, step(1.5, detail * 2.0 + 1.0)) * mix(0.82, 1.0, detail);
}
vec3 planetView(vec2 p, float tier) {
  vec3 bg = vec3(0.0016, 0.0022, 0.0042);
  if (tier < 0.5) {
    float r2 = dot(p, p);
    return bg + vec3(1.0, 0.86, 0.60) * (exp(-r2 * 900.0) * 1.8 + 0.020 / (0.02 + r2 * 60.0));
  }
  float R = tier < 1.5 ? 0.115 : tier < 2.5 ? 0.255 : 0.34;
  float see = tier < 1.5 ? 0.04 : tier < 2.5 ? 0.010 : 0.0035;
  float detail = clamp((R / see) * 0.045 - 0.12, 0.0, 1.0);
  float sB = 0.40, cB = sqrt(1.0 - sB * sB);
  vec3 L = normalize(vec3(-0.75, 0.30, 0.58));
  float r = length(p);
  vec3 col = bg;
  // background stars of the field
  vec2 sp = floor(p * 38.0); col += vec3(0.9, 0.95, 1.0) * step(0.965, h21(sp + 3.0)) * exp(-dot(fract(p * 38.0) - 0.5, fract(p * 38.0) - 0.5) * 70.0) * 0.5 * (0.4 + 0.6 * h21(sp));
  // ring plane: normal (0,cosB,sinB). A pixel's ring point has z = -py*cot(B)
  float z = -p.y * cB / sB;
  vec3 Q = vec3(p, z);
  float rr = length(Q) / R;
  float tau = ringTau(rr, detail);
  float ringIn = step(1.2, rr) * step(rr, 2.3);
  // planet shadow on the ring (sun behind the planet from the ring point's view)
  float along = dot(Q, L); vec3 perp = Q - L * along;
  float shadow = (along < 0.0) ? smoothstep(R * 1.0, R * 1.0 - max(see, 0.004) * 2.0, length(perp)) : 0.0;
  vec3 ringCol = mix(vec3(0.62, 0.52, 0.40), vec3(0.93, 0.85, 0.70), smoothstep(1.5, 1.8, rr)) * (1.0 - 0.92 * shadow) * 0.85;
  float behind = (z < 0.0 && r < R) ? 0.0 : 1.0;        // ring behind the planet is hidden by it
  float frontRing = (z > 0.0) ? 1.0 : 0.0;
  float ringA = tau * ringIn * behind;
  // planet
  float disc = smoothstep(R + see, R - see, r);
  vec3 n = vec3(p / R, sqrt(max(1.0 - (r / R) * (r / R), 0.0)));
  float lat = n.y;
  float turb = vn2(vec2(n.x * 6.0, lat * 14.0) + uSeed) - 0.5;
  float band = 0.5 + 0.5 * sin(lat * 15.0 + turb * 3.0 * detail + 0.6 * sin(lat * 33.0));
  vec3 pc = mix(vec3(0.74, 0.58, 0.40), vec3(0.96, 0.84, 0.62), band * (0.35 + 0.65 * detail) + 0.3 * (1.0 - detail));
  pc *= 0.55 + 0.45 * pow(n.z, 0.45);                    // limb darkening
  float diff = clamp(dot(n, L), 0.0, 1.0);
  // ring shadow on the globe
  vec3 Ps = n * R; float tt = -(Ps.y * cB + Ps.z * sB) / max(L.y * cB + L.z * sB, 0.02) ;
  vec3 Qs = Ps + L * tt; float rs = length(Qs) / R;
  float rsh = (tt > 0.0 ? ringTau(rs, detail) * step(1.2, rs) * step(rs, 2.3) : 0.0);
  vec3 body = pc * (0.02 + 1.05 * smoothstep(-0.02, 0.15, dot(n, L)) * diff) * (1.0 - 0.85 * rsh);
  col = mix(col, ringCol * 0.9, ringA * (1.0 - frontRing * disc * 0.0) * (1.0 - disc * (1.0 - frontRing)));
  col = mix(col, body, disc);
  col = mix(col, ringCol * 0.9, ringA * frontRing * disc);
  // the giant's moons, drawn in the ring plane (distances compressed to fit the lens)
  for (int i = 0; i < 4; i++) {
    float fi = float(i);
    if (tier < 1.5 && i > 1) continue;
    if (tier < 2.5 && i > 3) continue;
    float a = uTime * (0.10 + 0.07 * fi) + fi * 1.9 + 0.8;
    float orb = (0.50 + 0.14 * fi) * (tier < 1.5 ? 0.62 : 1.0);
    vec2 mp = vec2(cos(a) * orb, sin(a) * orb * sB);
    float mz = sin(a) * orb * cB;
    float hidden = (mz < 0.0 && length(mp) < R) ? 0.0 : 1.0;
    float sz = tier < 1.5 ? 0.010 : 0.014;
    col += vec3(0.95, 0.95, 1.0) * exp(-dot(p - mp, p - mp) / (sz * sz)) * 0.9 * hidden;
  }
  if (tier > 2.5) {  // storm spot and a moon shadow crossing the globe
    float sp2 = exp(-dot((n.xy - vec2(-0.25, -0.30)) * vec2(2.2, 4.0), (n.xy - vec2(-0.25, -0.30)) * vec2(2.2, 4.0)) * 5.0);
    col = mix(col, col * vec3(1.0, 0.62, 0.5), sp2 * disc * 0.7);
  }
  return col;
}
vec3 moonView(vec2 p, float tier, float shape) {
  vec3 bg = vec3(0.0014, 0.0020, 0.0038);
  float R = tier < 0.5 ? 0.09 : tier < 1.5 ? 0.24 : tier < 2.5 ? 0.55 : 0.88;
  if (shape > 0.5) R = tier < 0.5 ? 0.0 : tier < 1.5 ? 0.03 : tier < 2.5 ? 0.20 : 0.52;
  vec2 q = p / max(R, 0.001);
  vec3 col = bg;
  vec2 sp = floor(p * 38.0); col += vec3(0.9, 0.95, 1.0) * step(0.965, h21(sp + 3.0)) * exp(-dot(fract(p * 38.0) - 0.5, fract(p * 38.0) - 0.5) * 70.0) * 0.5 * (0.4 + 0.6 * h21(sp));
  if (shape > 0.5 && tier < 0.5) { return col + vec3(1.0, 0.95, 0.85) * exp(-dot(p, p) * 3000.0) * 1.4; }
  float r = length(q);
  if (shape > 0.5) { q = vec2(q.x * 0.82, q.y * 1.22 + 0.12 * sin(q.x * 3.0 + 1.0)); float a = atan(q.y, q.x); r = length(q) * (1.0 - 0.14 * sin(a * 3.0 + 1.0) - 0.08 * sin(a * 5.0)); }
  float aa = max(fwidth(r) * 1.2, 0.004);
  float disc = smoothstep(1.0 + aa, 1.0 - aa, r);
  vec3 n = vec3(q, sqrt(max(1.0 - r * r, 0.0)));
  float mu0 = dot(n, uSunL), mu = max(n.z, 0.001);
  float lit = smoothstep(-0.015, 0.05, mu0);
  float LS = max(mu0, 0.0) / (max(mu0, 0.0) + mu) * lit;
  float bias = tier < 0.5 ? 3.0 : tier < 1.5 ? 2.0 : tier < 2.5 ? 0.5 : -0.5;
  vec2 tq = clamp(q, -0.985, 0.985);
  float alb = shape > 0.5 ? 0.14 * (0.75 + 0.5 * vn2(q * 3.5 + uSeed) - 0.35 * smoothstep(0.35, 0.75, vn2(q * 6.0 + 4.0))) : texture2D(uMoonTex, tq * 0.5 + 0.5, bias).r;
  if (shape < 0.5) { alb = alb / 0.78 * 0.78; }
  vec3 mc = vec3(1.0, 0.975, 0.92) * LS * 2.0 * alb * 0.55 + vec3(0.62, 0.78, 1.0) * uEarth * alb * mu * 0.8 * (1.0 - lit * 0.9);
  return mix(col, mc, disc);
}
void main() {
  vec2 p = (vUv - 0.5) * 2.0; float r = length(p);
  if (r > 1.0) discard;
  vec3 c = uBody < 0.5 ? planetView(p, uTier) : moonView(p, uTier, uBody > 1.5 ? 1.0 : 0.0);
  // lens: a faint edge shade and a thin rim
  c *= 1.0 - 0.35 * smoothstep(0.6, 1.0, r);
  vec3 rim = vec3(0.45, 0.55, 0.9) * 0.30 * smoothstep(0.012, 0.0, abs(r - 0.985));
  c = c + rim;
  c = c / (1.0 + c * 0.0);
  // local tonemap, since the inset is drawn after the main tonemap
  vec3 x = c * 1.4; x = clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
  gl_FragColor = vec4(pow(x, vec3(1.0 / 2.2)), uAlpha * smoothstep(1.0, 0.985, r));
}`;

  G.NLSH = { COMMON, TRI_VS, BG_FS, STAR_VS, STAR_FS, MOON_VS, MOON_FS, FG_FS, TONE_FS, INSET_FS };
})(window);
