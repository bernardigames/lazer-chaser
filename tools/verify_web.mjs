// Plays the exported browser build in headless Chrome and fails on any console
// warning, error, failed request or page exception, apart from Chrome's notice
// that sound waits for the first key or click.
//
//     npm install --global puppeteer
//     CHROME=$(which google-chrome-stable) NODE_PATH=$(npm root -g) node tools/verify_web.mjs [output folder] [--full]
//
// Serves build/web with python3 and always stops that server. Saves screenshots
// and report.json. DENSITY=2 imitates a high density screen, WEB_DIR serves
// another folder. --full also plays the whole minute, to the recap and a retry.
import { spawn } from 'node:child_process';
import { mkdirSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const puppeteer = createRequire(import.meta.url)('puppeteer');
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const full = process.argv.includes('--full');
const out = resolve(process.argv.slice(2).find((a) => !a.startsWith('--')) ?? join(root, 'build/web_verify'));
const port = 20000 + Math.floor(Math.random() * 20000);
const density = Number(process.env.DENSITY ?? 1);
const viewport = (width, height) => ({ width, height, deviceScaleFactor: density });
mkdirSync(out, { recursive: true });

const messages = [];
const checks = [];
const check = (name, passed, detail = '') => {
	checks.push({ name, passed: Boolean(passed), detail });
	console.log(`${passed ? 'PASS' : 'FAIL'}  ${name}${detail === '' ? '' : `  (${detail})`}`);
};
const sleep = (ms) => new Promise((done) => setTimeout(done, ms));

const server = spawn('python3', ['-m', 'http.server', String(port), '--bind', '127.0.0.1'], {
	cwd: process.env.WEB_DIR ?? join(root, 'build/web'), stdio: 'ignore',
});
let browser;
try {
	browser = await puppeteer.launch({
		headless: true,
		executablePath: process.env.CHROME || undefined,
		args: ['--no-sandbox', '--enable-gpu', '--ignore-gpu-blocklist', ...(process.env.CHROME_ARGS?.split(' ') ?? ['--use-angle=gl-egl'])],
		defaultViewport: viewport(1600, 900),
	});
	const page = await browser.newPage();
	page.on('console', (m) => messages.push({ type: m.type(), text: m.text() }));
	page.on('pageerror', (e) => messages.push({ type: 'pageerror', text: String(e) }));
	page.on('requestfailed', (r) => messages.push({ type: 'requestfailed', text: r.url() }));
	page.on('response', (r) => r.status() >= 400 && messages.push({ type: 'http', text: `${r.status()} ${r.url()}` }));
	await page.evaluateOnNewDocument(() => {
		window.audioContexts = [];
		const Real = window.AudioContext;
		window.AudioContext = class extends Real {
			constructor(...options) { super(...options); window.audioContexts.push(this); }
		};
		// Listen in on whatever reaches the speakers.
		const connect = AudioNode.prototype.connect;
		AudioNode.prototype.connect = function (target, ...rest) {
			if (target instanceof AudioDestinationNode) {
				window.meter ??= new AnalyserNode(target.context, { fftSize: 32768 });
				connect.call(this, window.meter);
			}
			return connect.call(this, target, ...rest);
		};
		window.loudness = () => {
			const samples = new Float32Array(window.meter?.fftSize ?? 1);
			window.meter?.getFloatTimeDomainData(samples);
			return Math.max(...samples.map(Math.abs));
		};
		window.fullscreenChanges = 0;
		document.addEventListener('fullscreenchange', () => { window.fullscreenChanges++; });
		window.frames = [];
		let last = 0;
		const tick = (now) => { if (last) window.frames.push(now - last); last = now; requestAnimationFrame(tick); };
		requestAnimationFrame(tick);
	});
	const shoot = (name) => page.screenshot({ path: join(out, `${name}.png`) });
	const audio = () => page.evaluate(() => window.audioContexts.map((c) => c.state).join());
	// Every change is counted, so a key press that switches twice fails as well.
	const fullscreen = () => page.evaluate(() => {
		const changes = window.fullscreenChanges;
		window.fullscreenChanges = 0;
		return `${document.fullscreenElement?.id ?? 'window'}, ${changes} changes`;
	});
	const checkFullscreen = async (screen) => {
		await fullscreen();
		const states = [];
		for (let i = 0; i < 2; i++) {
			await page.keyboard.press('KeyF', { delay: 60 });
			await sleep(500);
			states.push(await fullscreen());
			if (i === 0) { await shoot(`fullscreen_${screen}`); }
		}
		const focused = await page.evaluate(() => document.hasFocus() && document.activeElement?.id === 'canvas');
		check(`F enters and leaves fullscreen: ${screen}`, states.join(' > ') === 'canvas, 1 changes > window, 1 changes' && focused, states.join(' > '));
	};
	const frames = async (name) => {
		const all = await page.evaluate(() => window.frames.splice(0));
		const sorted = [...all].sort((a, b) => a - b);
		const text = `${all.length} frames, median ${sorted[all.length >> 1]?.toFixed(1)} ms, worst ${sorted.at(-1)?.toFixed(0)} ms, ${all.filter((f) => f > 50).length} over 50 ms`;
		console.log(`      frames ${name}: ${text}`);
		return text;
	};

	for (let tries = 0; tries < 40; tries++) {
		try { await fetch(`http://127.0.0.1:${port}/`); break; } catch { await sleep(100); }
	}
	const started = Date.now();
	await page.goto(`http://127.0.0.1:${port}/index.html`, { waitUntil: 'domcontentloaded' });
	await sleep(120);
	await shoot('00_loading');
	await page.waitForFunction(() => document.getElementById('status')?.hidden, { timeout: 60000 });
	const boot = Date.now() - started;
	await sleep(2500);
	await shoot('01_title');
	console.log(`      GPU: ${await page.evaluate(() => { const g = document.createElement('canvas').getContext('webgl2'); return g.getParameter(g.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL); })}`);
	check('boots to the title', true, `${boot} ms`);
	check('canvas has focus', await page.evaluate(() => document.activeElement?.id === 'canvas'));
	console.log(`      audio before input: ${await audio()}`);
	const boot_frames = await frames('boot and title');
	await checkFullscreen('title');
	for (const modifier of ['Control', 'Alt', 'Meta']) {
		await page.keyboard.down(modifier);
		await page.keyboard.press('KeyF');
		await page.keyboard.up(modifier);
	}
	await sleep(300);
	let state = await fullscreen();
	check('F with Ctrl, Alt or Meta is ignored', state === 'window, 0 changes', state);
	for (let i = 0; i < 6; i++) {
		await page.keyboard.down('KeyF');
		await sleep(100);
	}
	await page.keyboard.up('KeyF');
	state = await fullscreen();
	check('holding F switches once', state === 'canvas, 1 changes', state);
	await page.keyboard.press('KeyF');
	await sleep(300);

	await page.keyboard.press('Space', { delay: 60 });
	await sleep(400);
	check('Space unlocks audio', (await audio()) === 'running', await audio());
	await page.keyboard.down('KeyS');
	await sleep(700);
	await shoot('02_leap');
	await sleep(500);
	await page.keyboard.up('KeyS');
	await page.keyboard.down('ArrowRight');
	await sleep(1500);
	await page.keyboard.press('KeyE', { delay: 60 });
	await page.mouse.click(800, 450);
	await sleep(300);
	await shoot('03_play');
	await page.keyboard.up('ArrowRight');
	const loud = await page.evaluate(() => window.loudness());
	check('sound reaches the speakers', loud > 0.01 && loud <= 1, `peak ${loud.toFixed(3)}`);
	const run_frames = await frames('first seconds of play');
	await checkFullscreen('playing');
	const chasing = await page.evaluate(() => window.loudness());
	check('F does not pause', chasing > 0.01, `peak ${chasing.toFixed(3)}`);
	await page.keyboard.press('Escape', { delay: 60 });
	await sleep(500);
	await shoot('04_pause');
	await checkFullscreen('paused');
	const resting = await page.evaluate(() => window.loudness());
	check('F does not resume', resting < 0.01, `peak ${resting.toFixed(3)}`);
	await page.setViewport(viewport(1000, 1000));
	await sleep(500);
	const size = await page.evaluate(() => { const c = document.getElementById('canvas'); return `${c.width}x${c.height}`; });
	check('canvas follows the window', size === `${1000 * density}x${1000 * density}`, size);
	await shoot('05_resized');
	await page.setViewport(viewport(1600, 900));
	await sleep(300);
	await page.keyboard.press('Escape', { delay: 60 });
	await sleep(300);

	await sleep(900);
	// Mid-chase, switching tabs pauses and mutes. Coming back shows the pause card.
	const playing = await page.evaluate(() => window.loudness());
	check('Esc closes the pause card', playing > 0.01, `peak ${playing.toFixed(3)}`);
	const other = await browser.newPage();
	await other.bringToFront();
	await sleep(1500);
	const muted = await page.evaluate(() => window.loudness());
	check('hidden tab is silent', muted < 0.001, `peak ${muted.toFixed(4)}`);
	await other.close();
	await page.bringToFront();
	await sleep(500);
	await shoot('05_back_from_tab');
	await page.focus('#canvas');
	await page.keyboard.press('Escape', { delay: 60 });
	await sleep(300);

	let chase_frames = '';
	if (full) {
		await frames('pause');
		const keys = ['KeyA', 'ArrowUp', 'KeyD', 'ArrowDown'];
		const end = Date.now() + 57000;
		for (let i = 0; Date.now() < end; i++) {
			await page.keyboard.down(keys[i % 4]);
			await sleep(900);
			await page.keyboard.up(keys[i % 4]);
			if (i === 12 || i === 30) { await shoot(`06_chase_${i}`); }
		}
		chase_frames = await frames('chase');
		await sleep(5500);
		await shoot('07_recap');
		await checkFullscreen('recap');
		await page.keyboard.press('Space', { delay: 60 });
		await sleep(1500);
		await shoot('08_retry');
		// Only a finished run writes a best score, so this also proves it was played.
		const save = await page.evaluate(() => new Promise((done, fail) => {
			const open = indexedDB.open('/userfs');
			open.onerror = () => fail(open.error);
			open.onsuccess = () => {
				const files = open.result.transaction('FILE_DATA').objectStore('FILE_DATA').openCursor();
				files.onsuccess = () => {
					const file = files.result;
					if (!file) { done(''); } else if (String(file.key).endsWith('lazer_chaser_3d.cfg')) {
						done(new TextDecoder().decode(file.value.contents));
					} else { file.continue(); }
				};
			};
		}));
		const best = Number(/best=(\d+)/.exec(save)?.[1] ?? 0);
		check('a whole run finishes and its score is stored', best > 0, `best ${best}`);
	}

	// A fresh visit that starts with the mouse.
	await page.reload({ waitUntil: 'domcontentloaded' });
	await page.waitForFunction(() => document.getElementById('status')?.hidden, { timeout: 60000 });
	await sleep(1500);
	await page.mouse.click(900, 600);
	await sleep(1400);
	check('click unlocks audio', (await audio()) === 'running', await audio());
	await shoot('09_click_start');

	// Chrome prints this for any page that prepares sound before the first input.
	const expected = messages.filter((m) => m.type === 'warn' && m.text.startsWith('The AudioContext was not allowed to start.'));
	console.log(`      autoplay notices before the first input: ${expected.length}`);
	const noise = messages.filter((m) => !['log', 'info', 'debug'].includes(m.type) && !expected.includes(m));
	check('no other console warnings or errors', noise.length === 0, noise.map((m) => `${m.type}: ${m.text}`).join(' | '));
	writeFileSync(join(out, 'report.json'), JSON.stringify({ boot, boot_frames, run_frames, chase_frames, checks, messages }, null, '\t'));
} finally {
	await browser?.close();
	server.kill();
}
process.exit(checks.length > 0 && checks.every((c) => c.passed) ? 0 : 1);
