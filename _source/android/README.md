# SWABUD Android app (Google Play)

The Play Store app is a Trusted Web Activity: a thin Android shell that opens
https://www.swabud.tech full screen in Chrome. Pages, listings and design all come
from the website, so publishing the site updates the app. A new app build is only
needed to change the icon, name, colours, package settings or the target Android version.

- Package: `tech.swabud.app`
- Settings: `twa-manifest.json` (generated from `/site.webmanifest` by `gen-twa.js`)
- Digital Asset Links: `build.py` writes `/.well-known/assetlinks.json` from `ANDROID_APP`.
  It must list the SHA-256 of the **upload key** (for test installs) and of Google's
  **app signing key** (Play Console > Test and release > App integrity). Without the
  second one, the copy installed from Play shows a browser address bar.
- `_config.yml` tells GitHub Pages' Jekyll to publish the `.well-known` folder.

## Rebuild

1. Android command-line tools from dl.google.com; then
   `sdkmanager "platforms;android-36" "build-tools;36.0.0" "platform-tools"`. JDK 17 or 21.
2. `npm install @bubblewrap/core` in a scratch folder, then
   `node gen-twa.js <that folder>/node_modules/@bubblewrap/core <out-dir>`.
   Raise `appVersionCode` (and `appVersionName`) in `gen-twa.js` for every upload.
3. In `<out-dir>`: `./gradlew bundleRelease assembleRelease`. If repo1.maven.org answers
   429, point Gradle at Google's Maven Central mirror
   (`https://maven-central.storage-download.googleapis.com/maven2/`) with an init script.
4. Sign with the upload key: `jarsigner` for the `.aab`; `zipalign` then `apksigner` for the `.apk`.

The upload key (`swabud-upload.keystore`) and its password are kept by the SWABUD
owner, never in this repository. If the key is lost, ask for an upload key reset in
Play Console (App integrity > Request upload key reset).
