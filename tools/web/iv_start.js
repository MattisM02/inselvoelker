// Start des Web-Exports: Ladebild, Shader-Vorrat, Engine. Eigene Datei statt <script> in tools/web/shell.html:
// Die Inhaltsrichtlinie (CSP) der Seite erlaubt nur Skripte vom eigenen Server, keine eingebetteten.
// Die Werte des Exports ($GODOT_CONFIG, $GODOT_THREADS_ENABLED) stehen als reine Daten in <script id="iv-godot">
// (type="application/json", wird nie ausgeführt).
'use strict';
const IV_GODOT = JSON.parse(document.getElementById('iv-godot').textContent);
const GODOT_CONFIG = IV_GODOT.config;
const GODOT_THREADS_ENABLED = IV_GODOT.threads;

// Leinwand nur innerhalb der Safe-Area (iv_seite.css, #canvas). Mit der Vorgabe des Exports („Adaptive“) würde Godot
// die Leinwand selbst auf das ganze Fenster ziehen, auch unter Notch und Home-Indicator. Darum „None“ (0): Godot
// übernimmt, was hier steht, und rechnet bei jeder Änderung neu. Gleiche Rechnung wie Godot (CSS-Größe mal
// devicePixelRatio, abgerundet): Ohne Safe-Area ist das Bild Pixel für Pixel wie vorher.
GODOT_CONFIG.canvasResizePolicy = 0;
(function () {
	const canvas = document.getElementById('canvas');
	function groesse() {
		const r = canvas.getBoundingClientRect();
		const dpr = window.devicePixelRatio || 1;
		const w = Math.max(1, Math.floor(r.width * dpr));
		const h = Math.max(1, Math.floor(r.height * dpr));
		if (canvas.width !== w || canvas.height !== h) {
			canvas.width = w;
			canvas.height = h;
		}
	}
	groesse();
	if (typeof ResizeObserver !== 'undefined') {
		new ResizeObserver(groesse).observe(canvas);
	}
	// Drehen, Browser-Zoom (devicePixelRatio ändert sich, die CSS-Größe nicht immer) und Vollbild.
	window.addEventListener('resize', groesse);
	window.addEventListener('orientationchange', groesse);
	document.addEventListener('fullscreenchange', groesse);
}());

const engine = new Engine(GODOT_CONFIG);

(function () {
	const lade = document.getElementById('lade');
	const balken = document.getElementById('lade-balken');
	const text = document.getElementById('lade-text');
	const deutsch = (navigator.language || 'de').toLowerCase().startsWith('de');
	const T = deutsch
		? { laden: 'Lädt …', start: 'Startet …', fehler: 'Das Spiel konnte nicht starten.', alt: 'Dieser Browser kann das Spiel nicht starten. Es fehlt:' }
		: { laden: 'Loading …', start: 'Starting …', fehler: 'The game could not start.', alt: 'This browser cannot run the game. Missing:' };
	if (!deutsch) {
		document.documentElement.lang = 'en';
	}

	// Fortschritt: Herunterladen (Anteil 0,55), Shader vorwärmen (0,35), Start des Spiels (Rest).
	const teil = { daten: 0, shader: 0, start: 0 };
	function zeige() {
		const p = teil.daten * 0.55 + teil.shader * 0.35 + teil.start * 0.1;
		balken.style.transform = 'scaleX(' + Math.max(0.02, Math.min(1, p)).toFixed(3) + ')';
		text.textContent = teil.daten >= 1 && teil.shader >= 1 ? T.start : T.laden;
	}

	let fertig = false;
	function weg() {
		if (fertig) {
			return;
		}
		fertig = true;
		lade.classList.add('weg');
		setTimeout(() => lade.remove(), 400);
	}
	// Das Spiel meldet sein erstes Bild (web_env.gd); bis dahin bleibt das Ladebild stehen.
	window.ivBereit = function () {
		weg();
		if (window.ivRestShader) {
			setTimeout(window.ivRestShader, 1500);
		}
	};

	function fehler(err) {
		console.error(err);
		const msg = err instanceof Error ? err.message : (typeof err === 'string' ? err : '');
		lade.classList.add('fehler');
		text.textContent = T.fehler + (msg ? ' ' + msg : '');
	}

	// Shader-Vorrat: Der erste Start stand sonst rund 35 s still, weil der Browser über 100 Shader-Programme
	// nacheinander übersetzt. Hier übersetzt er dieselben Programme vorab und gleichzeitig (ohne die Seite
	// anzuhalten); das Spiel findet sie danach fertig im Speicher des Browsers. Fehlt die Datei oder kann der
	// Browser das nicht, startet das Spiel wie bisher. Erzeugt von tools/web/shader_vorrat.mjs.
	async function vorwaermen() {
		const HOECHSTENS_MS = 25000;
		try {
			if (typeof DecompressionStream === 'undefined') {
				return;
			}
			const probe = document.createElement('canvas').getContext('webgl2');
			if (!probe || !probe.getExtension('KHR_parallel_shader_compile')) {
				return;
			}
			const res = await fetch('shader_vorrat.bin');
			if (!res.ok || !res.body) {
				return;
			}
			const d = await new Response(res.body.pipeThrough(new DecompressionStream('gzip'))).json();
			const gl = document.createElement('canvas').getContext('webgl2', d.attr || {});
			for (const n of d.erw || []) {
				gl.getExtension(n);
			}
			const ext = gl.getExtension('KHR_parallel_shader_compile');
			const baue = (p) => {
				const pr = gl.createProgram();
				for (const [k, typ] of [['v', gl.VERTEX_SHADER], ['f', gl.FRAGMENT_SHADER]]) {
					const s = gl.createShader(typ);
					gl.shaderSource(s, d.texte[p[k]]);
					gl.compileShader(s);
					gl.attachShader(pr, s);
				}
				for (const [i, n] of p.a) {
					gl.bindAttribLocation(pr, i, n);
				}
				if (p.t) {
					gl.transformFeedbackVaryings(pr, p.t, p.m ? gl.INTERLEAVED_ATTRIBS : gl.SEPARATE_ATTRIBS);
				}
				gl.linkProgram(pr);
				return pr;
			};
			const fertig_ist = (pr) => gl.getProgramParameter(pr, ext.COMPLETION_STATUS_KHR);
			// Erst nur, was das Menü braucht (d.menue Programme): darauf wartet der Start.
			const menue = Math.min(d.menue === undefined ? d.progs.length : d.menue, d.progs.length);
			const progs = d.progs.slice(0, menue).map(baue);
			const t0 = performance.now();
			await new Promise((ok) => {
				const tick = () => {
					const n = progs.filter(fertig_ist).length;
					teil.shader = progs.length ? n / progs.length : 1;
					zeige();
					if (n >= progs.length || performance.now() - t0 > HOECHSTENS_MS) {
						ok();
					} else {
						setTimeout(tick, 60);
					}
				};
				tick();
			});
			// Der Rest (Partie, Archipel, Sieg) in kleinen Portionen, während das Menü schon läuft: Der Start einer
			// Partie stand sonst noch einmal rund 10 s still.
			const rest = d.progs.slice(menue);
			const PORTION = 4;
			let laufend = [];
			const weiter = () => {
				laufend = laufend.filter((pr) => !fertig_ist(pr));
				while (laufend.length < PORTION && rest.length) {
					laufend.push(baue(rest.shift()));
				}
				if (laufend.length || rest.length) {
					setTimeout(weiter, 120);
				}
			};
			window.ivRestShader = weiter;
		} catch (e) {
			console.warn('Shader-Vorrat übersprungen:', e);
		}
	}

	const missing = Engine.getMissingFeatures({
		threads: GODOT_THREADS_ENABLED,
	});
	if (missing.length !== 0) {
		fehler(T.alt + ' ' + missing.join(', '));
		return;
	}

	// Nur beim lokalen Testen: Startargumente über die Adresse (?arg=--&arg=--qa-autoplay).
	const lokal = ['127.0.0.1', 'localhost'].includes(location.hostname);
	const args = lokal ? new URLSearchParams(location.search).getAll('arg') : [];

	zeige();
	const exe = GODOT_CONFIG.executable;
	const pack = GODOT_CONFIG.mainPack || (exe + '.pck');
	engine.config.update({
		'args': ['--main-pack', pack].concat(GODOT_CONFIG.args || [], args),
		'onProgress': function (current, total) {
			if (current > 0 && total > 0) {
				teil.daten = Math.min(1, current / total);
				zeige();
			}
		},
	});
	Promise.all([
		engine.init(exe),
		engine.preloadFile(pack, pack),
		vorwaermen().then(() => { teil.shader = 1; zeige(); }),
	]).then(() => {
		teil.daten = 1;
		zeige();
		return engine.start();
	}).then(() => {
		teil.start = 1;
		zeige();
		// Meldet sich das Spiel nicht (ältere Fassung, Fehler im ersten Bild), das Ladebild trotzdem wegnehmen.
		setTimeout(weg, 20000);
	}, fehler);
}());
