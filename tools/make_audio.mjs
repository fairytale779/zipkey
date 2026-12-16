// 게임 소리를 코드로 만듦 (외부 음원 없음): node tools/make_audio.mjs → audio/sfx/*.wav, audio/bgm/*.wav
// 진짜 음원으로 바꿀 때는 같은 이름의 파일을 덮어쓰고, 재생 설정은 data/audio.json 에서 고침.
import fs from "node:fs";

let seed = 7;
const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 2 ** 31 - 1; };
const TAU = Math.PI * 2;
const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
const hz = (m) => 440 * 2 ** ((m - 69) / 12);
const midi = (s) => {
  const [, l, a, o] = s.match(/^([A-G])([#b]?)(\d)$/);
  return { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 }[l] + (a === "#" ? 1 : a === "b" ? -1 : 0) + (Number(o) + 1) * 12;
};

function write(path, buf, sr, peak) {
  let mean = 0, max = 0;
  for (const v of buf) mean += v / buf.length;
  for (const v of buf) max = Math.max(max, Math.abs(v - mean));
  if (!(max > 0)) throw new Error("빈 소리: " + path);
  const out = Buffer.alloc(44 + buf.length * 2);
  out.write("RIFF", 0); out.writeUInt32LE(36 + buf.length * 2, 4); out.write("WAVEfmt ", 8);
  out.writeUInt32LE(16, 16); out.writeUInt16LE(1, 20); out.writeUInt16LE(1, 22);
  out.writeUInt32LE(sr, 24); out.writeUInt32LE(sr * 2, 28); out.writeUInt16LE(2, 32); out.writeUInt16LE(16, 34);
  out.write("data", 36); out.writeUInt32LE(buf.length * 2, 40);
  buf.forEach((v, i) => out.writeInt16LE(Math.round(((v - mean) / max) * peak * 32767), 44 + i * 2));
  fs.writeFileSync(path, out);
  console.log(path, (buf.length / sr).toFixed(2) + "s");
}

// ---------- 효과음 ----------
const SR = 32000;
const blank = (sec) => new Float64Array(Math.ceil(sec * SR));
/** 배음 합성. f(t): 높이, amp(t): 크기, spec(k, f, t): k번째 배음 세기 */
function tone(buf, at, dur, f, amp, spec = (k) => (k === 1 ? 1 : 0), harm = 1) {
  let ph = 0;
  for (let i = 0; i < dur * SR; i++) {
    const t = i / SR, f0 = f(t), j = Math.floor(at * SR) + i;
    if (j >= buf.length) break;
    ph += (TAU * f0) / SR;
    let v = 0;
    for (let k = 1; k <= harm && k * f0 < SR * 0.45; k++) v += Math.sin(ph * k) * spec(k, k * f0, t);
    buf[j] += v * amp(t) * Math.min(1, t / 0.003, (dur - t) / 0.006);
  }
}
/** 대역 통과 잡음 */
function noise(buf, at, dur, fc, q, amp) {
  let lo = 0, bd = 0;
  for (let i = 0; i < dur * SR; i++) {
    const t = i / SR, j = Math.floor(at * SR) + i;
    if (j >= buf.length) break;
    const g = 2 * Math.sin((Math.PI * Math.min(fc(t), SR / 6.5)) / SR);
    lo += g * bd; bd += g * (rnd() - lo - bd / q);
    buf[j] += bd * amp(t) * Math.min(1, t / 0.003, (dur - t) / 0.006);
  }
}
const dec = (r, a = 1) => (t) => a * Math.exp(-t * r);
const soft = (k) => [0, 1, 0.25, 0.12, 0.04][k] ?? 0;
const notes = (buf, list, rate = 7, a = 1) => list.forEach(([at, n, d = 0.4]) => tone(buf, at, d, () => hz(midi(n)), dec(rate, a), soft, 4));
const gauss = (f, c, w) => Math.exp(-(((f - c) / w) ** 2));
const seg = (pts) => (t) => {
  for (let i = 1; i < pts.length; i++) if (t <= pts[i][0]) {
    const [a, x] = pts[i - 1], [b, y] = pts[i], u = (t - a) / (b - a);
    return x + (y - x) * (u * u * (3 - 2 * u));
  }
  return pts.at(-1)[1];
};
/** 야옹: 높이가 올랐다 내려가고 입 모양(포먼트)이 이→아→오로 움직임 */
function meow(dur, base, up, end) {
  const b = blank(dur + 0.03);
  const p = seg([[0, base], [dur * 0.35, up], [dur, end]]);
  const f1 = seg([[0, 420], [dur * 0.4, 1050], [dur, 560]]), f2 = seg([[0, 2500], [dur * 0.45, 1750], [dur, 1000]]);
  tone(b, 0, dur, (t) => p(t) * (1 + 0.012 * Math.sin(TAU * 6.5 * t)), seg([[0, 0], [dur * 0.18, 0.8], [dur * 0.5, 1], [dur, 0]]),
    (k, f, t) => (0.9 * gauss(f, f1(t), 420) + 0.55 * gauss(f, f2(t), 520) + 0.12 * gauss(f, 3600, 900) + 0.04) / Math.sqrt(k), 14);
  noise(b, 0, dur, () => 2600, 1.2, seg([[0, 0.02], [dur * 0.5, 0.035], [dur, 0]]));
  return b;
}
const S = {
  tap: () => { const b = blank(0.07); tone(b, 0, 0.06, (t) => 620 + 900 * Math.exp(-t * 90), dec(60), soft, 3); return b; },
  confirm: () => { const b = blank(0.22); notes(b, [[0, "E5", 0.12], [0.06, "A5", 0.16]], 18); return b; },
  page: () => { const b = blank(0.06); tone(b, 0, 0.05, () => 440, dec(70), soft, 3); noise(b, 0, 0.04, () => 2400, 1, dec(90, 0.25)); return b; },
  meow1: () => meow(0.55, 480, 720, 430),
  meow2: () => meow(0.38, 560, 820, 600),
  meow3: () => meow(0.75, 430, 640, 360),
  purr: () => {
    const b = blank(2.2);
    for (const [at, d, r, a] of [[0, 1.05, 25, 1], [1.1, 1.05, 22, 0.8]]) {
      const env = seg([[0, 0], [0.2, a], [d - 0.25, a], [d, 0]]);
      const pulse = (t) => env(t) * (0.12 + Math.max(0, Math.sin(TAU * r * t)) ** 4);
      noise(b, at, d, () => 210, 1.2, (t) => pulse(t) * 1.4);
      noise(b, at, d, () => 620, 1, (t) => pulse(t) * 0.5);
      tone(b, at, d, () => r * 5, (t) => pulse(t) * 0.35, soft, 4);
    }
    return b;
  },
  coin: () => { const b = blank(0.45); notes(b, [[0, "B5", 0.08], [0.07, "E6", 0.36]], 9); return b; },
  pickup: () => { const b = blank(0.2); tone(b, 0, 0.18, (t) => 420 + 2600 * t, dec(14), soft, 4); return b; },
  drop: () => { const b = blank(0.22); tone(b, 0, 0.2, (t) => 520 * Math.exp(-t * 6), dec(16), soft, 4); noise(b, 0.09, 0.08, () => 500, 1, dec(45, 0.6)); return b; },
  rustle: () => { const b = blank(0.34); for (const at of [0, 0.09, 0.2]) noise(b, at, 0.11, (t) => 1900 + 9000 * t, 0.9, dec(26)); return b; },
  empty: () => { const b = blank(0.2); tone(b, 0, 0.18, (t) => 190 * Math.exp(-t * 3), dec(20), soft, 3); return b; },
  sniff: () => { const b = blank(0.62); for (const at of [0, 0.17, 0.34]) noise(b, at, 0.13, (t) => 1500 + 9000 * t, 1.6, seg([[0, 0], [0.08, 1], [0.13, 0]])); return b; },
  bark: () => {
    const b = blank(0.62);
    for (const at of [0, 0.28]) {
      tone(b, at, 0.2, (t) => 330 * Math.exp(-t * 4) + 60 * Math.exp(-t * 40), seg([[0, 0.2], [0.03, 1], [0.2, 0]]), (k, f) => (gauss(f, 700, 450) + 0.4 * gauss(f, 1500, 500) + 0.2) / Math.sqrt(k), 12);
      noise(b, at, 0.16, () => 1100, 0.8, dec(18, 0.5));
    }
    return b;
  },
  hide: () => { const b = blank(0.26); noise(b, 0, 0.24, (t) => 3200 - 10000 * t, 1.3, seg([[0, 0], [0.06, 1], [0.24, 0]])); return b; },
  step: () => { const b = blank(0.46); [0, 0.1, 0.2, 0.3].forEach((at, i) => tone(b, at, 0.09, (t) => (i % 2 ? 300 : 250) * Math.exp(-t * 8), dec(42), soft, 3)); return b; },
  hop: () => { const b = blank(0.2); tone(b, 0, 0.18, seg([[0, 320], [0.08, 640], [0.18, 520]]), dec(13), soft, 3); return b; },
  scratch: () => { const b = blank(0.55); for (let i = 0; i < 4; i++) noise(b, i * 0.12, 0.1, (t) => 2600 + (i % 2 ? -8000 : 8000) * t, 2, dec(20)); return b; },
  switch: () => { const b = blank(0.12); tone(b, 0, 0.03, () => 1500, dec(110), soft, 3); tone(b, 0.05, 0.05, () => 900, dec(80), soft, 3); return b; },
  place: () => { const b = blank(0.2); tone(b, 0, 0.16, (t) => 300 * Math.exp(-t * 5) + 80, dec(22), soft, 4); tone(b, 0.05, 0.12, () => 780, dec(35, 0.4), soft, 3); return b; },
  door: () => {
    const b = blank(0.75);
    tone(b, 0, 0.1, () => 1250, dec(45, 0.4), soft, 3); tone(b, 0.1, 0.1, () => 1050, dec(45, 0.4), soft, 3);
    noise(b, 0.42, 0.16, () => 260, 1, dec(22, 1.6)); tone(b, 0.42, 0.22, (t) => 120 * Math.exp(-t * 4), dec(16), soft, 3);
    return b;
  },
  good: () => { const b = blank(0.5); notes(b, [[0, "C5", 0.2], [0.08, "E5", 0.2], [0.16, "G5", 0.32]], 9); return b; },
  bad: () => { const b = blank(0.42); notes(b, [[0, "E4", 0.2], [0.13, "Eb4", 0.28]], 9); return b; },
  buy: () => { const b = blank(0.6); notes(b, [[0, "G5", 0.1], [0.08, "B5", 0.1], [0.16, "D6", 0.42]], 8); noise(b, 0, 0.06, () => 3200, 2, dec(50, 0.4)); return b; },
  quest: () => { const b = blank(1.1); notes(b, [[0, "G4", 0.2], [0.1, "C5", 0.2], [0.2, "E5", 0.2], [0.3, "G5", 0.25], [0.44, "E5", 0.2], [0.54, "C6", 0.55], [0.54, "E5", 0.55]], 5.5); return b; },
  fail: () => { const b = blank(0.95); notes(b, [[0, "G4", 0.25], [0.2, "F4", 0.25], [0.4, "D4", 0.5]], 5); return b; },
  morning: () => { const b = blank(1.2); for (const at of [0, 0.16, 0.6, 0.74, 0.88]) tone(b, at, 0.11, (t) => 2300 + 900 * Math.sin(TAU * 11 * t + 1), seg([[0, 0], [0.03, 1], [0.11, 0]])); return b; },
  settle: () => { const b = blank(1.2); notes(b, [[0, "F4", 0.7], [0.02, "C5", 0.7], [0.25, "A4", 0.7], [0.45, "F5", 0.75]], 3.6); return b; },
  sleep: () => { const b = blank(1.5); notes(b, [[0, "C5", 0.5], [0.28, "A4", 0.5], [0.56, "F4", 0.5], [0.84, "C4", 0.65]], 4); return b; },
  fanfare: () => {
    const b = blank(2.6);
    notes(b, [[0, "C5", 0.2], [0.14, "C5", 0.2], [0.28, "C5", 0.2], [0.42, "E5", 0.4], [0.7, "D5", 0.3], [0.86, "E5", 0.3], [1.02, "G5", 1.5], [1.02, "E5", 1.5], [1.02, "C5", 1.5], [1.02, "C4", 1.5]], 2.6);
    return b;
  },
};

// ---------- 배경음악 (끝과 처음이 이어지게 꼬리를 앞으로 감음) ----------
const BR = 22050;
const CH = { C: "C E G", Am: "A C E", F: "F A C", G: "G B D", Dm: "D F A", Em: "E G B", D: "D F# A", Bm: "B D F#", Bb: "Bb D F", Gm: "G Bb D", E: "E G# B" };
const INST = {
  box: { h: [1, 0.12, 0.28, 0.05], rate: 3.2, att: 0.004 },
  lead: { h: [1, 0.06, 0.22, 0.02, 0.07], rate: 1.8, att: 0.012 },
  pluck: { h: [1, 0.35, 0.12, 0.05], rate: 7, att: 0.004 },
  pad: { h: [1, 0.15, 0.05], rate: 0.6, att: 0.09 },
  bass: { h: [1, 0.3, 0.12], rate: 2.4, att: 0.008 },
};
function song({ bpm, beats, chords, melody, lead, style }) {
  const spb = 60 / bpm, n = Math.round(chords.length * beats * spb * BR), buf = new Float64Array(n);
  const note = (beat, len, m, ins, vol) => {
    const I = INST[ins], f = hz(m), start = Math.round(beat * spb * BR), hold = len * spb, L = Math.ceil((hold + 0.25) * BR);
    for (let i = 0; i < L; i++) {
      const t = i / BR;
      let e = Math.min(1, t / I.att) * Math.exp(-t * I.rate);
      if (t > hold) e *= 1 - (t - hold) / 0.25;
      let v = 0;
      I.h.forEach((a, k) => { if (f * (k + 1) < BR * 0.45) v += a * Math.sin(TAU * f * (k + 1) * t); });
      buf[(start + i) % n] += v * e * vol;
    }
  };
  const drum = (beat, kind, vol) => {
    const start = Math.round(beat * spb * BR);
    let last = 0;
    for (let i = 0; i < BR * 0.14; i++) {
      const t = i / BR, w = rnd(), hp = w - last; last = w;
      const v = kind === "kick" ? Math.sin(TAU * (48 * t + 5 * (1 - Math.exp(-t * 35)))) * Math.exp(-t * 24)
        : kind === "snare" ? (w * 0.5 + Math.sin(TAU * 190 * t) * 0.4) * Math.exp(-t * 30) : hp * 0.4 * Math.exp(-t * 75);
      buf[(start + i) % n] += v * vol * Math.min(1, (0.14 - t) / 0.01);
    }
  };
  melody.forEach((bar, b) => {
    let at = b * beats;
    for (const tok of bar.trim().split(/\s+/)) {
      const [p, d] = tok.split(":"), len = Number(d);
      if (p !== "r") {
        note(at, len * 0.92, midi(p), lead, 0.34);
        note(at + 0.75, len * 0.6, midi(p), lead, 0.07); // 메아리
      }
      at += len;
    }
    if (Math.abs(at - (b + 1) * beats) > 1e-6) throw new Error(`박자가 안 맞음: ${b + 1}마디 "${bar}" = ${at - b * beats}`);
  });
  chords.forEach((c, b) => {
    const at = b * beats, tones = CH[c].split(" ");
    const root = midi(tones[0] + "2") + (midi(tones[0] + "2") < 41 ? 12 : 0);
    const mid = tones.map((x) => { let m = midi(x + "4"); while (m > 67) m -= 12; while (m < 55) m += 12; return m; }).sort((x, y) => x - y);
    style({ at, note, drum, root, mid, b });
  });
  return buf;
}
const B = {
  home: () => song({
    bpm: 88, beats: 4, lead: "box",
    chords: "C Am F G C Am Dm G F G Em Am Dm G C C".split(" "),
    melody: ["E5:1 G5:1 C5:.5 D5:.5 E5:1", "C5:1 A4:1 r:.5 A4:.5 C5:1", "A4:.5 C5:.5 F5:1 E5:1 C5:1", "D5:2 r:1 G4:1",
      "E5:1 G5:1 C5:.5 D5:.5 E5:1", "A5:1 G5:.5 E5:.5 C5:2", "F5:1 E5:.5 D5:.5 A4:1 D5:1", "B4:2 r:2",
      "A5:1.5 G5:.5 F5:1 A5:1", "G5:1.5 F5:.5 D5:2", "G5:1 E5:1 B4:1 E5:1", "C5:2 r:1 E5:1",
      "F5:1 A5:1 G5:.5 F5:.5 E5:.5 D5:.5", "B4:1 D5:1 G5:1 F5:1", "E5:1.5 D5:.5 C5:2", "r:4"],
    style: ({ at, note, drum, root, mid, b }) => {
      note(at, 1.8, root, "bass", 0.26); note(at + 2, 1.8, root + 7, "bass", 0.2);
      [0, 1, 2, 1, 0, 1, 2, 1].forEach((k, i) => note(at + i * 0.5, 0.5, mid[k], "pluck", 0.1));
      mid.forEach((m) => note(at, 3.8, m, "pad", 0.04));
      if (b % 2) drum(at + 3, "hat", 0.1);
    },
  }),
  town: () => song({
    bpm: 112, beats: 4, lead: "lead",
    chords: "G Em C D G Em C D C D Bm Em Am D G G".split(" "),
    melody: ["D5:.5 B4:.5 D5:.5 G5:1 F#5:.5 E5:.5 D5:.5", "E5:.5 D5:.5 B4:1 r:.5 G4:.5 B4:1", "C5:.5 E5:.5 G5:1 E5:.5 D5:.5 C5:1", "A4:1 D5:1 r:2",
      "D5:.5 B4:.5 D5:.5 G5:1 F#5:.5 E5:.5 D5:.5", "E5:.5 G5:.5 B5:1 A5:.5 G5:.5 E5:1", "E5:.5 D5:.5 C5:.5 E5:.5 D5:1 C5:1", "D5:1.5 A4:.5 D5:1 r:1",
      "G5:1 E5:.5 G5:.5 A5:1 G5:1", "F#5:1 D5:.5 F#5:.5 A5:2", "B5:.5 A5:.5 F#5:1 D5:1 F#5:1", "G5:1.5 F#5:.5 E5:2",
      "C5:.5 E5:.5 A5:1 G5:.5 E5:.5 C5:1", "D5:.5 F#5:.5 A5:1 F#5:.5 E5:.5 D5:1", "G5:1 D5:.5 B4:.5 G4:1 B4:1", "G4:1 r:1 D5:.5 E5:.5 F#5:1"],
    style: ({ at, note, drum, root, mid }) => {
      note(at, 0.8, root, "bass", 0.28); note(at + 2, 0.8, root + 7, "bass", 0.24);
      for (const o of [1, 3]) mid.forEach((m) => note(at + o, 0.35, m, "pluck", 0.1));
      drum(at, "kick", 0.22); drum(at + 2, "kick", 0.16);
      for (let i = 0; i < 8; i++) drum(at + i * 0.5, "hat", i % 2 ? 0.14 : 0.07);
    },
  }),
  night: () => song({
    bpm: 78, beats: 3, lead: "box",
    chords: "F Dm Bb C F Dm Gm C Bb C Am Dm Gm C F F".split(" "),
    melody: ["A4:1 C5:1 F5:1", "E5:1 D5:2", "D5:1 F5:1 Bb5:1", "A5:1 G5:2", "A5:1 F5:1 C5:1", "D5:3", "Bb4:1 D5:1 G5:1", "E5:3",
      "F5:1.5 D5:.5 Bb4:1", "E5:1.5 C5:.5 G4:1", "C5:1 E5:1 A5:1", "F5:3", "G5:1 F5:1 D5:1", "C5:1 E5:1 G5:1", "F5:3", "r:3"],
    style: ({ at, note, root, mid }) => {
      note(at, 2.8, root, "bass", 0.2);
      note(at + 1, 1, mid[1], "pluck", 0.08); note(at + 2, 1, mid[2], "pluck", 0.08);
      mid.forEach((m) => note(at, 2.9, m, "pad", 0.06));
    },
  }),
  play: () => song({
    bpm: 138, beats: 4, lead: "lead",
    chords: "C F G C C F G C Am F C G Am F G G".split(" "),
    melody: ["G5:.5 E5:.5 C5:.5 E5:.5 G5:1 G5:1", "A5:.5 F5:.5 C5:.5 F5:.5 A5:1 A5:1", "B5:.5 G5:.5 D5:.5 G5:.5 B5:1 A5:.5 B5:.5", "C6:1 G5:1 E5:1 r:1",
      "G5:.5 E5:.5 C5:.5 E5:.5 G5:1 G5:1", "A5:.5 F5:.5 C5:.5 F5:.5 A5:1 A5:1", "G5:.5 A5:.5 B5:.5 G5:.5 D5:1 G5:1", "C6:1 C6:1 C6:1 r:1",
      "A5:1 E5:.5 A5:.5 C6:1 B5:.5 A5:.5", "F5:1 C5:.5 F5:.5 A5:2", "G5:1 E5:.5 G5:.5 C6:1 G5:1", "B5:1 G5:1 D5:2",
      "A5:1 E5:.5 A5:.5 C6:1 D6:.5 C6:.5", "A5:1 F5:1 C5:1 F5:1", "G5:.5 G5:.5 A5:.5 A5:.5 B5:.5 B5:.5 C6:.5 D6:.5", "B5:1 G5:1 r:2"],
    style: ({ at, note, drum, root, mid }) => {
      for (let i = 0; i < 4; i++) { note(at + i, 0.45, root + (i % 2 ? 7 : 0), "bass", 0.26); mid.forEach((m) => note(at + i + 0.5, 0.25, m, "pluck", 0.09)); }
      drum(at, "kick", 0.28); drum(at + 2, "kick", 0.28); drum(at + 1, "snare", 0.16); drum(at + 3, "snare", 0.16);
      for (let i = 0; i < 8; i++) drum(at + i * 0.5, "hat", 0.1);
    },
  }),
  delivery: () => song({
    bpm: 152, beats: 4, lead: "lead",
    chords: "Am Am F G Am Am F E F G Am Am F G E E".split(" "),
    melody: ["A4:.5 C5:.5 E5:.5 A5:1 G5:.5 E5:1", "A5:.5 G5:.5 E5:.5 C5:.5 D5:.5 E5:.5 C5:1", "F5:.5 A5:.5 C6:1 A5:.5 F5:.5 C5:1", "G5:.5 D5:.5 G5:.5 B5:1 A5:.5 G5:1",
      "A4:.5 C5:.5 E5:.5 A5:1 G5:.5 E5:1", "A5:.5 G5:.5 E5:.5 C5:.5 D5:.5 E5:.5 C5:1", "A5:.5 F5:.5 C5:.5 F5:.5 A5:1 C6:1", "B5:1 G#5:1 E5:2",
      "C6:1.5 A5:.5 F5:2", "B5:1.5 G5:.5 D5:2", "C6:.5 B5:.5 A5:.5 E5:.5 A5:2", "E5:.5 A5:.5 B5:.5 C6:.5 B5:1 A5:1",
      "C6:1.5 A5:.5 F5:2", "D6:1.5 B5:.5 G5:2", "G#5:.5 B5:.5 E6:1 D6:.5 B5:.5 G#5:1", "E5:1 r:1 E5:.5 G#5:.5 B5:1"],
    style: ({ at, note, drum, root, mid }) => {
      for (let i = 0; i < 8; i++) { note(at + i * 0.5, 0.35, root + (i % 4 === 3 ? 12 : 0), "bass", 0.24); drum(at + i * 0.5, "hat", i % 2 ? 0.15 : 0.08); }
      for (const o of [0.5, 1.5, 2.5, 3.5]) mid.forEach((m) => note(at + o, 0.2, m, "pluck", 0.08));
      drum(at, "kick", 0.3); drum(at + 2, "kick", 0.3); drum(at + 1, "snare", 0.18); drum(at + 3, "snare", 0.18);
    },
  }),
  /** 빗소리: 잔잔한 잡음 + 물방울. 앞뒤를 겹쳐 이음매를 없앰 */
  rain: () => {
    const n = BR * 8, f = BR, raw = new Float64Array(n + f);
    let a = 0, l = 0;
    for (let i = 0; i < raw.length; i++) { const w = rnd(); a += 0.35 * (w - a); l += 0.02 * (w - l); raw[i] = (a - l) * 0.5; }
    const b = raw.slice(0, n);
    for (let i = 0; i < f; i++) { const u = i / f; b[i] = raw[i] * Math.sqrt(u) + raw[n + i] * Math.sqrt(1 - u); }
    for (let d = 0; d < 90; d++) {
      const s = Math.floor(((rnd() + 1) / 2) * n), fr = 900 + (rnd() + 1) * 900, v = 0.05 + 0.06 * (rnd() + 1);
      for (let i = 0; i < BR * 0.05; i++) { const t = i / BR; b[(s + i) % n] += Math.sin(TAU * (fr + 6000 * t) * t) * Math.exp(-t * 90) * Math.min(1, t / 0.002) * v; }
    }
    return b;
  },
};

fs.mkdirSync("audio/sfx", { recursive: true });
fs.mkdirSync("audio/bgm", { recursive: true });
for (const [k, f] of Object.entries(S)) write(`audio/sfx/${k}.wav`, f(), SR, 0.8);
for (const [k, f] of Object.entries(B)) write(`audio/bgm/${k}.wav`, f(), BR, 0.8);
