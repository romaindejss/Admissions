const V='admissions-v17';const FILES=['./','index.html','manifest.json','icon-180.png','icon-192.png','icon-512.png','fiche-fe.html','fiche-fe-emploi.html'];
self.addEventListener('install',e=>{e.waitUntil(caches.open(V).then(c=>c.addAll(FILES)).then(()=>self.skipWaiting()))});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x!==V).map(x=>caches.delete(x)))).then(()=>self.clients.claim()))});
/* uniquement les fichiers de l'appli : jamais les requêtes vers le serveur de données (pas de données de candidats dans le cache) */
self.addEventListener('fetch',e=>{const u=new URL(e.request.url);if(e.request.method!=='GET'||u.origin!==self.location.origin)return;
/* la fiche s'ouvre avec ?cle=… : une seule copie en cache, quel que soit le candidat */
const k=u.search?u.origin+u.pathname:e.request;/* toujours demander la dernière version en ligne (sinon le navigateur peut garder l'ancienne 10 min) */
e.respondWith(fetch(new Request(e.request.url,{cache:'no-cache'})).then(r=>{const c=r.clone();caches.open(V).then(x=>x.put(k,c));return r}).catch(()=>caches.match(e.request,{ignoreSearch:true}).then(m=>m||caches.match('index.html'))))});
