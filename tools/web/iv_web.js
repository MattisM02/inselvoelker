// Schnittstelle der Seite für das Spiel (scripts/platform/web_env.gd, web_musik.gd): window.ivWeb.
// Das Spiel ruft nur diese festen Funktionen über JavaScriptBridge.get_interface("ivWeb") auf und führt nie
// selbst JavaScript-Text aus (JavaScriptBridge.eval bräuchte in der Inhaltsrichtlinie 'unsafe-eval').
// Fehlt ivWeb (ältere Seite), läuft das Spiel still ohne diese Extras weiter.
'use strict';
(function () {
	// Privates Fenster: null = noch unbekannt, sonst true/false. Chrome/Edge geben dort weniger Speicherplatz
	// frei als der Skriptspeicher groß ist; Firefox kennt dort keine Service Worker; Safari verweigert das
	// Dateisystem der Seite.
	let privat = null;
	const web = {
		// Zahl für das Spiel: -1 = noch unbekannt, 1 = privat, 0 = normal.
		privatStand: function () {
			return privat === null ? -1 : (privat ? 1 : 0);
		},
		// Im Vollbild: Esc fürs Spiel festhalten (Keyboard Lock), am Handy das Querformat.
		sperren: function () {
			try {
				if (navigator.keyboard && navigator.keyboard.lock) {
					navigator.keyboard.lock(['Escape']).catch(function () {});
				}
			} catch (e) { /* Browser kann es nicht */ }
			try {
				if (screen.orientation && screen.orientation.lock) {
					screen.orientation.lock('landscape').catch(function () {});
				}
			} catch (e) { /* Browser kann es nicht */ }
		},
		freigeben: function () {
			try {
				if (navigator.keyboard && navigator.keyboard.unlock) {
					navigator.keyboard.unlock();
				}
			} catch (e) { /* Browser kann es nicht */ }
		},
		// Apple-Gerät (Mac, iPhone, iPad; iPadOS meldet sich als „Macintosh“, hat aber Touch-Punkte):
		// das Spiel zeigt dann ⏎ ⎋ ⌘ statt Enter/Esc/Strg.
		apple: function () {
			const p = (navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || '';
			// Groß/klein egal: Chrome/Edge am Mac melden „macOS“, Safari „MacIntel“.
			return /mac|iphone|ipad|ipod/i.test(p) || (/Macintosh/.test(navigator.userAgent) && navigator.maxTouchPoints > 1);
		},
		verdeckt: function () {
			return document.visibilityState === 'hidden';
		},
		// Ordner der Seite, z. B. https://beispiel.example/spiel/ für …/spiel/index.html?x=1.
		ordner: function () {
			const p = location.origin + location.pathname;
			return p.substring(0, p.lastIndexOf('/') + 1);
		},
		// Erstes Bild des Menüs: Ladebild weg (window.ivBereit setzt tools/web/iv_start.js).
		bereit: function () {
			if (typeof window.ivBereit === 'function') {
				window.ivBereit();
			}
		},
	};

	const fertig = function (v) {
		if (privat === null) {
			privat = v;
		}
	};
	try {
		if (navigator.storage && navigator.storage.persist) {
			navigator.storage.persist().catch(function () {});
		}
		if (/Firefox/.test(navigator.userAgent)) {
			fertig(navigator.serviceWorker === undefined);
		} else if (window.performance && performance.memory && navigator.storage && navigator.storage.estimate) {
			navigator.storage.estimate().then(function (e) {
				fertig(e.quota < performance.memory.jsHeapSizeLimit);
			}, function () { fertig(false); });
		} else if (navigator.storage && navigator.storage.getDirectory) {
			navigator.storage.getDirectory().then(function () { fertig(false); }, function () { fertig(true); });
		} else {
			fertig(false);
		}
	} catch (e) {
		fertig(false);
	}

	// Verstöße gegen die Inhaltsrichtlinie sichtbar machen (nur in der Konsole, nichts wird verschickt).
	document.addEventListener('securitypolicyviolation', function (e) {
		console.warn('CSP-Verstoss: ' + e.violatedDirective + ' ' + (e.blockedURI || '(eingebettet)'));
	});

	// Safari am iPad ignoriert user-scalable=no und zoomt die ganze Seite, wenn zwei Finger spreizen (das Spiel nutzt
	// Zwei-Finger-Gesten für die Kamera): Bild riesig, Ränder abgeschnitten, Tippen trifft daneben. Darum diese
	// Seitengesten abfangen; die Touch-Ereignisse selbst bekommt das Spiel weiter.
	['gesturestart', 'gesturechange', 'gestureend'].forEach(function (n) {
		document.addEventListener(n, function (e) { e.preventDefault(); }, { passive: false });
	});
	document.addEventListener('touchmove', function (e) {
		if (e.touches.length > 1 || (e.scale && e.scale !== 1)) {
			e.preventDefault();
		}
	}, { passive: false });
	document.addEventListener('dblclick', function (e) { e.preventDefault(); }, { passive: false });

	// Apple: ⌘. und ⌘⌫ sind im Spiel „Zurück“ (InputRouter.is_apple_back), weil die iPad-Tastaturen kein Esc haben.
	// Safari nutzt ⌘. sonst selbst (Laden abbrechen) und ⌘⌫ (zurückblättern); hier nur das Browser-Verhalten
	// abschalten, die Taste selbst bekommt das Spiel weiter (kein stopPropagation).
	window.addEventListener('keydown', function (e) {
		if (e.metaKey && !e.ctrlKey && !e.altKey && (e.key === '.' || e.code === 'Period' || e.key === 'Backspace') && web.apple()) {
			e.preventDefault();
		}
	}, { capture: true });

	Object.freeze(web);
	window.ivWeb = web;
}());
