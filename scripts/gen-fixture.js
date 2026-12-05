// 生成用于单元测试的加密存档与预期 rks（不依赖游戏本体）。
// 用法：node scripts/gen-fixture.js
const fs = require('fs');
const crypto = require('crypto');

const db = JSON.parse(fs.readFileSync('assets/data/songdata.json', 'utf8'));
const songs = Object.values(db.songs);

const key = Buffer.from([
  98, 127, 241, 148, 33, 133, 224, 17, 200, 21, 232, 30, 99, 155, 154, 0, 0,
  28, 118, 107, 130, 108, 41, 189, 150, 87, 133, 137, 241, 154, 111, 214,
]);
const iv = Buffer.from([
  190, 86, 22, 127, 131, 218, 59, 239, 239, 248, 24, 97, 165, 197, 243, 205,
]);

function encrypt(text) {
  const p = Buffer.from(text, 'utf8');
  const pad = 16 - (p.length % 16);
  const padded = Buffer.concat([p, Buffer.alloc(pad, pad)]);
  const c = crypto.createCipheriv('aes-256-cbc', key, iv);
  c.setAutoPadding(false);
  return Buffer.concat([c.update(padded), c.final()]).toString('base64');
}
const urlEncode = (b64) => b64.replace(/\+/g, '%2B').replace(/\//g, '%2F').replace(/=/g, '%3D');

const withIn = songs
  .filter((s) => s.constants.IN != null)
  .sort((a, b) => a.constants.IN - b.constants.IN);
const picks = [];
for (let i = 0; i < withIn.length && picks.length < 40; i += Math.floor(withIn.length / 40)) {
  picks.push(withIn[i]);
}

const records = [];
let idx = 0;
for (const song of picks.slice(0, 33)) {
  const levels = ['HD', 'IN'];
  if (song.constants.AT != null) levels.push('AT');
  const diff = levels[idx % levels.length];
  const constant = song.constants[diff];
  if (constant == null) continue;
  let acc, score;
  if (idx % 11 === 0) {
    acc = 100;
    score = 1000000;
  } else if (idx % 13 === 0) {
    acc = 65.0;
    score = 600000;
  } else {
    acc = 70 + ((idx * 7) % 300) / 10;
    score = Math.round(acc * 10000 + (idx % 5) * 1234);
  }
  if (score > 1000000) score = 1000000;
  records.push({ id: song.id, diff, acc: Math.round(acc * 10000) / 10000, score, fc: acc >= 99 ? 1 : 0 });
  idx++;
}

const lines = ['<?xml version="1.0" encoding="utf-8"?>', '<map>'];
lines.push(`  <string name="${urlEncode(encrypt('playerID'))}">${urlEncode(encrypt('test-player-0001'))}</string>`);
for (const record of records) {
  const k = `${record.id}.0.Record.${record.diff}`;
  const v = JSON.stringify({ s: record.score, a: record.acc, c: record.fc });
  lines.push(`  <string name="${urlEncode(encrypt(k))}">${urlEncode(encrypt(v))}</string>`);
}
lines.push('</map>');
fs.writeFileSync('test/fixtures/full_save.xml', lines.join('\n'));
console.log('records:', records.length);

function rksOf(acc, constant) {
  return acc < 70 ? 0 : Math.pow((acc - 55) / 45, 2) * constant;
}
const ranked = [];
for (const record of records) {
  const song = db.songs[record.id];
  const constant = song.constants[record.diff];
  if (constant == null) continue;
  ranked.push({ id: record.id, diff: record.diff, acc: record.acc, rks: rksOf(record.acc, constant) });
}
ranked.sort((a, b) => b.rks - a.rks);
const top27 = ranked.slice(0, 27);
const phi3 = ranked.filter((x) => x.acc >= 100).slice(0, 3);
const total =
  top27.reduce((sum, x) => sum + x.rks, 0) + phi3.reduce((sum, x) => sum + x.rks, 0);
const expected = {
  rks: total / 30,
  phi3: phi3.length,
  top27: top27.length,
  count: ranked.length,
  topRks: ranked.slice(0, 5).map((x) => ({ id: x.id, diff: x.diff, rks: Math.round(x.rks * 1e6) / 1e6 })),
};
fs.writeFileSync('test/fixtures/expected.json', JSON.stringify(expected, null, 1));
console.log('expected rks:', expected.rks);
