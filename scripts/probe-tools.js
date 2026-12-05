const repos = [
  'TeamFlos/phira',
  'kclg-YSJ/rpe-next',
  'Zcytolx/sim-phi',
  'PhiZone/player',
  'Ivan-1F/phichain',
  'yt6983138/PhigrosLibraryCSharp',
  'BL-BlueLighting/PhigrosLibrary-CSharp',
  'zwtwz/PhigrosChartTransformer',
  'BigCamper68/PhiStudio',
  'TeamZincs/kipphi-apparatus',
  '187J3X1-114514/PhiChartRender',
  'Anslate/Phi_Chart_Transform',
  'chiyuki0325/sim-phi-electron',
  'qaqFei/phispler',
];

async function getJson(url) {
  const r = await fetch(url, { headers: { 'User-Agent': 'phigros-toolbox', Accept: 'application/vnd.github+json' } });
  if (!r.ok) return null;
  return r.json();
}

async function main() {
  const out = [];
  for (const repo of repos) {
    const info = await getJson(`https://api.github.com/repos/${repo}`);
    if (!info) {
      out.push({ repo, ok: false });
      continue;
    }
    const release = await getJson(`https://api.github.com/repos/${repo}/releases/latest`);
    out.push({
      repo,
      ok: true,
      description: (info.description || '').slice(0, 90),
      stars: info.stargazers_count,
      archived: info.archived,
      license: info.license ? info.license.spdx_id : null,
      latestTag: release ? release.tag_name : null,
      releaseAssets: release ? release.assets.filter((a) => /\.(exe|zip|apk|tar\.gz|dmg|msi)$/i.test(a.name)).map((a) => a.name).slice(0, 6) : [],
    });
  }
  console.log(JSON.stringify(out, null, 1));
}

main().catch((e) => console.log('ERR', e.message));
