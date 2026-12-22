// Loads the game and connects it with browser and tablet. The game calls `pandora` from scripts/web.gd.
'use strict';

const $ = (id) => document.getElementById(id);
const standalone = () => matchMedia('(display-mode: fullscreen), (display-mode: standalone)').matches || navigator.standalone === true;

const pandora = {
	onBack: null,
	onHide: null,
	prompt: null,
	canInstall: () => pandora.prompt !== null && !standalone(),
	install() {
		const prompt = pandora.prompt;
		pandora.prompt = null;
		prompt?.prompt().catch(console.error);
	},
	canFillScreen: () => document.fullscreenEnabled === true && !standalone(),
	fillScreen() {
		const change = document.fullscreenElement
			? document.exitFullscreen()
			: document.documentElement.requestFullscreen({ navigationUI: 'hide' }).then(() => screen.orientation?.lock?.('landscape'));
		// Computers cannot lock the orientation, which is fine.
		change?.catch(() => {});
	},
	leave() {},
};
window.pandora = pandora;

addEventListener('beforeinstallprompt', (event) => {
	event.preventDefault();
	pandora.prompt = event;
});
addEventListener('appinstalled', () => { pandora.prompt = null; });
addEventListener('contextmenu', (event) => event.preventDefault());

// The back gesture would close the game in the middle of a wave. One extra history entry catches it.
// Browsers skip entries that were added without a touch, so the next touch adds it again if needed.
let caught = false;
function catchBack() {
	if (!caught && pandora.onBack) {
		history.pushState(null, '');
		caught = true;
	}
}
addEventListener('pointerdown', catchBack, true);
addEventListener('popstate', () => {
	caught = false;
	let leave = false;
	pandora.leave = () => { leave = true; };
	pandora.onBack?.();
	// On the title the entry stays away, so the next gesture closes the game.
	if (!leave) {
		catchBack();
	}
});

// Sound stops while another app is in front. The engine creates its own AudioContext, so note it down.
const sounds = [];
if (window.AudioContext) {
	window.AudioContext = class extends window.AudioContext {
		constructor(...options) {
			super(...options);
			sounds.push(this);
		}
	};
}

let wakeLock = null;
async function stayAwake() {
	try {
		wakeLock = await navigator.wakeLock?.request('screen');
	} catch {
		wakeLock = null; // Low battery, for example.
	}
}

document.addEventListener('visibilitychange', () => {
	if (document.hidden) {
		pandora.onHide?.();
		sounds.forEach((sound) => sound.suspend());
	} else {
		sounds.forEach((sound) => sound.resume());
		stayAwake();
	}
});

function fail(error) {
	console.error(error);
	$('progress').hidden = true;
	$('again').hidden = false;
	$('again').onclick = () => location.reload();
	$('text').textContent = navigator.onLine === false
		? 'Keine Verbindung. Beim ersten Start braucht das Spiel einmal Internet.'
		: `Das Spiel konnte nicht starten.\n${error?.message ?? error}`;
}

// The worker keeps all files on the device. It should be in charge before the big files load,
// so that they are stored on the first visit already. The game also runs without it.
async function prepareWorker() {
	if (!('serviceWorker' in navigator)) {
		return;
	}
	const wait = (ms) => new Promise((resolve) => { setTimeout(resolve, ms); });
	const change = new Promise((resolve) => { navigator.serviceWorker.addEventListener('controllerchange', resolve, { once: true }); });
	const known = navigator.serviceWorker.controller !== null;
	const registration = await navigator.serviceWorker.register('worker.js', { updateViaCache: 'none' });
	if (known && registration.waiting) {
		// A new version was loaded completely during the last visit.
		registration.waiting.postMessage('take over');
		await Promise.race([change, wait(4000)]);
		location.reload();
		await wait(10000);
	} else if (!known) {
		await Promise.race([change, wait(4000)]);
	}
	navigator.storage?.persist?.().catch(() => {});
}

// Big files come in compressed parts, because many hosts limit the size of a file.
async function loadParts(entry, onBytes) {
	const chunks = [];
	for (const part of entry.parts) {
		const response = await fetch(part);
		if (!response.ok) {
			throw new Error(`${part}: ${response.status}`);
		}
		const reader = response.body.getReader();
		for (;;) {
			const { done, value } = await reader.read();
			if (done) {
				break;
			}
			chunks.push(value);
			onBytes(value.length);
		}
	}
	const whole = new Blob(chunks);
	return entry.gzip ? new Response(whole.stream().pipeThrough(new DecompressionStream('gzip'))) : new Response(whole);
}

async function start(config, threads) {
	try {
		const missing = Engine.getMissingFeatures({ threads });
		if (missing.length > 0) {
			throw new Error(`Diesem Browser fehlt: ${missing.join(', ')}`);
		}
		await prepareWorker().catch(console.error);
		const files = window.PANDORA_FILES;
		const total = files.wasm.bytes + files.pack.bytes;
		let loaded = 0;
		const onBytes = (count) => {
			loaded += count;
			$('progress').value = loaded / total;
			$('text').textContent = loaded < total
				? `Spiel wird geladen: ${Math.round(loaded / 1e6)} von ${Math.round(total / 1e6)} MB`
				: 'Der Olymp erwacht';
		};
		const [wasm, pack] = await Promise.all([loadParts(files.wasm, onBytes), loadParts(files.pack, onBytes)]);
		const packBytes = await pack.arrayBuffer();
		const wasmUrl = URL.createObjectURL(new Blob([await wasm.arrayBuffer()], { type: 'application/wasm' }));
		// The engine insists on fetching "<name>.wasm" itself, so the name leads to the assembled file.
		const realFetch = window.fetch;
		window.fetch = (what, options) => realFetch(what === `${config.executable}.wasm` ? wasmUrl : what, options);
		const engine = new Engine({ ...config, serviceWorker: '', canvas: $('canvas') });
		await engine.init(config.executable);
		window.fetch = realFetch;
		URL.revokeObjectURL(wasmUrl);
		await engine.preloadFile(packBytes, `${config.executable}.pck`);
		await engine.start({ args: ['--main-pack', `${config.executable}.pck`] });
		$('status').remove();
		stayAwake();
	} catch (error) {
		fail(error);
	}
}
