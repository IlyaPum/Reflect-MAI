const CACHE='reflect-demo-v4';
const FILES=['./','index.html','style.css','app.js','manifest.webmanifest','assets/leaflet.js','assets/leaflet.css','assets/MursGothic-WideDark.ttf','assets/orb.webp','assets/demo-photo.webp','../../app/assets/mai/mai.webp'];
self.addEventListener('install',event=>event.waitUntil(caches.open(CACHE).then(cache=>cache.addAll(FILES)).then(()=>self.skipWaiting())));
self.addEventListener('activate',event=>event.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(key=>key!==CACHE).map(key=>caches.delete(key)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',event=>{if(event.request.method!=='GET')return;event.respondWith(caches.match(event.request).then(cached=>cached||fetch(event.request)))});
