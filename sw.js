/* SWABUD app service worker (made by _source/build.py, do not edit by hand) */
var VER = "202701021525", CACHE = "swabud-" + VER, PAGES = "swabud-pages", CORE = ["/offline.html", "/assets/css/style.css?v=202701021525", "/assets/js/main.js?v=202701021525", "/assets/js/config.js?v=202701021525", "/assets/js/theme.js?v=202701021525", "/assets/js/auth.js?v=202701021525", "/assets/js/member.js?v=202701021525", "/assets/js/live.js?v=202701021525", "/assets/js/nepali-date.js?v=202701021525", "/assets/img/logo-wordmark-white.svg", "/assets/img/logo-wordmark.svg", "/assets/img/icon-192.png"];
self.addEventListener("install", function (e) {
  e.waitUntil(caches.open(CACHE).then(function (c) { return Promise.all(CORE.map(function (u) { return c.add(u).catch(function () {}); })); }).then(function () { return self.skipWaiting(); }));
});
self.addEventListener("activate", function (e) {
  e.waitUntil(caches.keys().then(function (keys) {
    return Promise.all(keys.filter(function (k) { return k !== CACHE && k !== PAGES; }).map(function (k) { return caches.delete(k); }));
  }).then(function () { return self.clients.claim(); }));
});
function trim(cache, max) {
  cache.keys().then(function (keys) { if (keys.length > max) cache.delete(keys[0]).then(function () { trim(cache, max); }); });
}
self.addEventListener("fetch", function (e) {
  var r = e.request, u = new URL(r.url);
  if (r.method !== "GET" || u.origin !== location.origin) return;
  if (r.mode === "navigate") {
    e.respondWith(fetch(r).then(function (res) {
      if (res.ok) { var copy = res.clone(); caches.open(PAGES).then(function (c) { c.put(r, copy); trim(c, 40); }); }
      return res;
    }).catch(function () {
      return caches.match(r, { ignoreSearch: true }).then(function (hit) { return hit || caches.match("/offline.html"); });
    }));
    return;
  }
  if (u.pathname.indexOf("/assets/") === 0 && !/\.json$/.test(u.pathname)) {
    e.respondWith(caches.open(CACHE).then(function (c) {
      return c.match(r).then(function (hit) {
        var net = fetch(r).then(function (res) { if (res.ok) c.put(r, res.clone()); return res; }).catch(function () { return hit; });
        return hit || net;
      });
    }));
  }
});
