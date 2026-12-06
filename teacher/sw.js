/* Teacher Desk offline support: the app opens without internet and updates itself when a new version is published */
const V='td-2.9.0',CORE=['./','index.html','manifest.webmanifest','icons/icon-192.png','icons/icon-512.png','office/index.html','office/email.html'];
self.addEventListener('install',e=>{e.waitUntil(caches.open(V).then(c=>c.addAll(CORE)).then(()=>self.skipWaiting()))});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x!==V&&x.startsWith('td-')).map(x=>caches.delete(x)))).then(()=>self.clients.claim()))});
self.addEventListener('fetch',e=>{const r=e.request,u=new URL(r.url);if(r.method!=='GET'||u.origin!==location.origin)return;
  const page=r.mode==='navigate'||/\/(index\.html)?$/.test(u.pathname)||u.pathname.endsWith('version.json');
  if(page){e.respondWith(fetch(r).then(res=>{if(res.ok&&!u.pathname.endsWith('version.json')){const cp=res.clone();caches.open(V).then(c=>c.put(r.mode==='navigate'?'index.html':r,cp))}return res}).catch(()=>caches.match(r).then(x=>x||caches.match('index.html'))));return}
  e.respondWith(caches.match(r).then(hit=>hit||fetch(r).then(res=>{if(res.ok){const cp=res.clone();caches.open(V).then(c=>c.put(r,cp))}return res})))});
