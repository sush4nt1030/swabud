// Generate the SWABUD Android (Trusted Web Activity) project from the live web manifest.
// node gen-twa.js <bubblewrap-core-dir> <out-dir>
const path = require('path');
const [coreDir, outDir] = process.argv.slice(2);
const { TwaManifest, TwaGenerator, ConsoleLog } = require(path.resolve(coreDir));
(async () => {
  const j = (await TwaManifest.fromWebManifest('https://www.swabud.tech/site.webmanifest')).toJson();
  Object.assign(j, {
    packageId: 'tech.swabud.app',
    host: 'www.swabud.tech',
    name: 'SWABUD',
    launcherName: 'SWABUD',
    startUrl: '/?source=app',
    themeColor: '#050816', themeColorDark: '#050816', navigationColor: '#050816', navigationColorDark: '#050816', navigationDividerColor: '#050816', navigationDividerColorDark: '#050816', backgroundColor: '#050816',
    orientation: 'portrait',
    enableNotifications: false,
    fallbackType: 'customtabs',
    splashScreenFadeOutDuration: 300,
    appVersionCode: 1,
    appVersionName: '1.0.0', appVersion: '1.0.0',
    signingKey: { path: './swabud-upload.keystore', alias: 'swabud-upload' },
    generatorApp: 'bubblewrap-core',
  });
  const m = new TwaManifest(j);
  await m.saveToFile(path.join(outDir, 'twa-manifest.json'));
  await new TwaGenerator().createTwaProject(outDir, m, new ConsoleLog('gen'));
  console.log(JSON.stringify(m.toJson(), null, 1));
})().catch(e => { console.error('FAILED', e); process.exit(1); });
