// Keeps the whole game on the device, so that it starts without internet.
// tools/build_web.py replaces the next line with all files and their fingerprints.
const FILES = {};
const CACHE = 'pandora';
const BIG = /\.bin$/;

// The fingerprint is part of the key: unchanged files survive an update and are not loaded again.
const keyOf = (name) => new URL(`${name}?v=${FILES[name]}`, self.registration.scope).href;

// Some hosts redirect index.html to the folder. Browsers refuse such an answer for a page.
const plain = (response) => (response.redirected ? new Response(response.body, { headers: response.headers }) : response);

async function store(cache, name) {
	if (await cache.match(keyOf(name), { ignoreVary: true })) {
		return;
	}
	const response = await fetch(keyOf(name), { cache: 'no-cache' });
	if (!response.ok) {
		throw new Error(`${name}: ${response.status}`);
	}
	await cache.put(keyOf(name), plain(response));
}

self.addEventListener('install', (event) => {
	event.waitUntil((async () => {
		const cache = await caches.open(CACHE);
		// On the first visit the page itself loads the big files right away, see below.
		// An update must be complete before it may replace the version that works.
		const update = self.registration.active !== null;
		for (const name of Object.keys(FILES)) {
			if (update || !BIG.test(name)) {
				await store(cache, name);
			}
		}
		if (!update) {
			await self.skipWaiting();
		}
	})());
});

self.addEventListener('activate', (event) => {
	event.waitUntil((async () => {
		const cache = await caches.open(CACHE);
		const wanted = new Set(Object.keys(FILES).map(keyOf));
		for (const request of await cache.keys()) {
			if (!wanted.has(request.url)) {
				await cache.delete(request);
			}
		}
		await self.clients.claim();
	})());
});

self.addEventListener('message', (event) => {
	if (event.data === 'take over') {
		self.skipWaiting();
	}
});

async function answer(name, event) {
	const cache = await caches.open(CACHE);
	const known = await cache.match(keyOf(name), { ignoreVary: true });
	if (known) {
		return known;
	}
	const response = plain(await fetch(keyOf(name)));
	if (response.ok) {
		event.waitUntil(cache.put(keyOf(name), response.clone()).catch(console.error));
	}
	return response;
}

self.addEventListener('fetch', (event) => {
	const url = new URL(event.request.url);
	if (event.request.method !== 'GET' || !url.href.startsWith(self.registration.scope)) {
		return;
	}
	const name = url.pathname.slice(new URL(self.registration.scope).pathname.length) || 'index.html';
	if (Object.hasOwn(FILES, name)) {
		event.respondWith(answer(name, event));
	}
});
