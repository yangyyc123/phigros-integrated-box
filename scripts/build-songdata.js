// 从 phi-plugin 的 info.csv 生成 assets/data/songdata.json。
// 用法：node scripts/build-songdata.js
const fs = require('fs');

const csvPath = 'scripts/data/songinfo-4.1.0.1.csv';
const outPath = 'assets/data/songdata.json';

const text = fs.readFileSync(csvPath, 'utf8');
const lines = text.split(/\r?\n/).filter((line) => line.trim().length > 0);
const header = lines[0].split('\t');
console.log('header:', header.join(' | '));

const songs = {};
let count = 0;
for (const line of lines.slice(1)) {
  const cols = line.split('\t');
  if (cols.length < 8) continue;
  const [id, song, composer, illustrator, ezc, hdc, inc, atc, ez, hd, inn, at] = cols;
  const num = (value) => (value && value.trim() !== '' ? parseFloat(value) : null);
  songs[id] = {
    id,
    name: song,
    composer,
    illustrator,
    charters: { EZ: ezc || null, HD: hdc || null, IN: inc || null, AT: atc || null },
    constants: { EZ: num(ez), HD: num(hd), IN: num(inn), AT: num(at) },
  };
  count++;
}

fs.writeFileSync(
  outPath,
  JSON.stringify({ version: '4.1.0.1', source: 'Catrong/phi-plugin info.csv', count, songs }, null, 1),
);
console.log('songs:', count, '->', outPath);
