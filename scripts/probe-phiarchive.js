const fs = require('fs');

async function main() {
  const j = await (await fetch('https://pypi.org/pypi/phiarchive/json')).json();
  const version = j.info.version;
  const file = j.urls.find((u) => u.packagetype === 'bdist_wheel' && u.filename.includes('py3-none-any'));
  if (!file) {
    console.log('no wheel', version, j.urls.map((u) => u.filename));
    return;
  }
  const buf = Buffer.from(await (await fetch(file.url)).arrayBuffer());
  fs.writeFileSync('.toolchain/tmp/phiarchive.whl', buf);
  console.log('version:', version, 'saved:', buf.length);
}

main().catch((e) => console.log('ERR', e.message));
