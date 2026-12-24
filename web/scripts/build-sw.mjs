import { readFile, readdir, writeFile } from 'node:fs/promises';
import { createHash } from 'node:crypto';
import path from 'node:path';
const base = process.env.BASE_PATH || '/';
const manifest = JSON.parse(await readFile('dist/manifest.webmanifest', 'utf8'));
manifest.start_url = base;
manifest.scope = base;
manifest.icons[0].src = `${base}icon.png`;
await writeFile('dist/manifest.webmanifest', JSON.stringify(manifest, null, 2));
const files = await readdir('dist', { recursive: true });
const assets = [];
const hash = createHash('sha256');
for (const file of files.sort()) {
  if (path.extname(file) && file !== 'sw.js') {
    const bytes = await readFile(path.join('dist', file));
    hash.update(bytes);
    assets.push(base + file.replaceAll('\\', '/'));
  }
}
const version = hash.digest('hex').slice(0, 16);
await writeFile(
  'dist/sw.js',
  `const CACHE='driverledger-${version}';const BASE=${JSON.stringify(base)};const ASSETS=${JSON.stringify([...new Set([base, ...assets])])};
self.addEventListener('install',event=>event.waitUntil((async()=>{const cache=await caches.open(CACHE);for(const url of ASSETS){const response=await fetch(url,{cache:'reload',credentials:'same-origin'});if(!response.ok||response.redirected)throw new Error('App shell unavailable');await cache.put(url,response)}})()));
self.addEventListener('activate',event=>event.waitUntil((async()=>{for(const key of await caches.keys())if(key.startsWith('driverledger-')&&key!==CACHE)await caches.delete(key);await self.clients.claim()})()));
self.addEventListener('message',event=>{if(event.data==='SKIP_WAITING')self.skipWaiting()});
self.addEventListener('fetch',event=>{const request=event.request,url=new URL(request.url);if(request.method!=='GET'||url.origin!==self.location.origin||!url.pathname.startsWith(BASE))return;
// Keep HTML and hashed assets from the same installed release. A newly deployed
// index must not overwrite this release's shell before its worker is activated.
if(request.mode==='navigate'){event.respondWith(caches.open(CACHE).then(cache=>cache.match(BASE,{ignoreVary:true})).then(response=>response||fetch(request)));return}
// All entries are public, immutable app assets. Ignore server Vary: Origin so
// precached same-origin fetches also satisfy CORS-mode module/style requests.
if(ASSETS.includes(url.pathname))event.respondWith(caches.open(CACHE).then(cache=>cache.match(url.pathname,{ignoreVary:true})).then(response=>response||fetch(request)));});
`,
);
