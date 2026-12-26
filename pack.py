# Makes the web build small enough to share: the engine is stored compressed and unpacked in the page.
# Usage (from the project folder, after the Web export):  python pack.py <output folder> [<export folder, default build/web>]
import gzip, json, os, re, shutil, sys
from pathlib import Path

TITLE = 'Pofuduk'
THEME_COLOR = '#78c2f5'


def instrument_baseline():
    """Insert the same clock and hooks into a clean baseline working copy."""
    source = Path(__file__).resolve().parent
    target = Path.cwd()
    if source == target:
        sys.exit('Run this option from a separate baseline working copy.')
    begin = '# --- Boot timing '
    end = '# --- End boot timing '
    game = (source / 'scripts/game.gd').read_text(encoding='utf-8')
    clock = game[game.index(begin):game.index(end)].rstrip()
    hooks = {
        'scripts/game.gd': [
            ('func _ready() -> void:\n', 'func _ready() -> void:\n\tboot_begin()\n'),
            ('\n\n\nfunc set_paused(paused: bool)', '\n\tboot_started_play()\n\n\n' + clock
             + '\n\n\nfunc set_paused(paused: bool)'),
        ],
        'scripts/main.gd': [
            ('func _ready() -> void:\n', 'func _ready() -> void:\n'
             '\tvar title := not Game.skip_title and not Game.in_hub\n\tGame.boot_main_start(title)\n'),
            ('\t\trig.play_intro(level)\n', '\t\trig.play_intro(level)\n\tGame.boot_main_end(title)\n'),
        ],
        'scripts/hud.gd': [
            ('func _go_to_village() -> void:\n\tif not _leaving:\n\t\t_leaving = true\n',
             'func _go_to_village() -> void:\n\tif not _leaving:\n\t\t_leaving = true\n\t\tGame.boot_pressed()\n'),
        ],
        'scripts/perf.gd': [
            ('\twarmed.emit()\n', '\tGame.boot_warmed()\n\twarmed.emit()\n'),
        ],
    }
    files = {}
    for name, replacements in hooks.items():
        file = target / name
        original = file.read_bytes().decode('utf-8')
        contents = original.replace('\r\n', '\n')
        for before, after in replacements:
            if contents.count(before) != 1 or 'func boot_begin()' in original:
                sys.exit(f'{name} does not match the clean baseline.')
            contents = contents.replace(before, after, 1)
        files[file] = contents.replace('\n', '\r\n') if '\r\n' in original else contents
    for file, contents in files.items():
        file.write_bytes(contents.encode('utf-8'))


if sys.argv[1:] == ['--instrument-baseline']:
    instrument_baseline()
    sys.exit()

baseline_shell = '--baseline-shell' in sys.argv[1:]
if baseline_shell:
    sys.argv.remove('--baseline-shell')
out = sys.argv[1]
W = sys.argv[2].rstrip('/\\') + '/' if len(sys.argv) > 2 else 'build/web/'

# iPhone Safari memory: the engine copies the whole sound before every playback (godot issue 116750,
# fix not merged yet: godot PR 118271). An AudioBuffer may be shared by any number of source nodes and
# nothing writes into it after it is filled, so the packed copy plays the one that exists.
# Checked before anything is written: an engine update must not drop the fix without a word.
AUDIO_COPY = 'getAudioBuffer(){return this._duplicateAudioBuffer()}'
AUDIO_SHARE = 'getAudioBuffer(){return this._audioBuffer}'
with open(W + 'index.js', encoding='utf-8', newline='') as f:
    engine_js = f.read()
found = engine_js.count(AUDIO_COPY)
if found != 1:
    sys.exit(f'pack.py: expected exactly one "{AUDIO_COPY}" in {W}index.js, found {found}. '
             'The engine changed: check whether the sound memory fix is still needed, then update pack.py.')

os.makedirs(out, exist_ok=True)
with open(W + 'index.wasm', 'rb') as f:
    open(out + '/engine.bin', 'wb').write(gzip.compress(f.read(), 9, mtime=0))
with open(out + '/index.js', 'w', encoding='utf-8', newline='') as f:
    f.write(engine_js.replace(AUDIO_COPY, AUDIO_SHARE))
for name in ('index.pck', 'index.audio.worklet.js', 'index.audio.position.worklet.js'):
    shutil.copy(W + name, out + '/' + name)

# Optional home-screen icons if icon_512.png sits next to pack.py.
script_dir = os.path.dirname(os.path.abspath(__file__))
icon_src = os.path.join(script_dir, 'icon_512.png')
manifest_icons = []
icon_links = ''
if os.path.isfile(icon_src):
    icon_512_out = os.path.join(out, 'icon-512.png')
    icon_192_out = os.path.join(out, 'icon-192.png')
    shutil.copy(icon_src, icon_512_out)
    try:
        from PIL import Image
        resample = getattr(Image, 'Resampling', Image).LANCZOS
        with Image.open(icon_src) as img:
            img.resize((192, 192), resample).save(icon_192_out, format='PNG')
    except Exception:
        shutil.copy(icon_src, icon_192_out)
    manifest_icons = [
        {'src': 'icon-192.png', 'sizes': '192x192', 'type': 'image/png'},
        {'src': 'icon-512.png', 'sizes': '512x512', 'type': 'image/png'},
    ]
    icon_links = '\n<link rel="apple-touch-icon" href="icon-512.png">'

manifest = {
    'name': TITLE,
    'short_name': TITLE,
    'start_url': './index.html',
    'display': 'fullscreen',
    'orientation': 'landscape',
    'background_color': THEME_COLOR,
    'theme_color': THEME_COLOR,
    'icons': manifest_icons,
}
with open(os.path.join(out, 'manifest.webmanifest'), 'w', encoding='utf-8') as f:
    json.dump(manifest, f, ensure_ascii=False, indent=2)

s = open(W + 'index.html', encoding='utf-8').read()
s = re.sub(r'<title>.*?</title>',
           f'<title>{TITLE}</title>\n<meta name="claude:search" content="A 3D platformer for phones. Pick an animal, '
           'run and jump across floating meadow, snow, mushroom forest and desert ruin islands, free caged friends, beat the boss, earn stars, buy hats and stroll through the village. '
           'Touch stick and three buttons; play in landscape.">',
           s, count=1, flags=re.S)
s = re.sub(r'<link[^>]*icon[^>]*>', '', s)
s = s.replace('</head>',
              '<link rel="manifest" href="manifest.webmanifest">\n'
              f'<meta name="theme-color" content="{THEME_COLOR}">\n'
              '<meta name="apple-mobile-web-app-capable" content="yes">\n'
              '<meta name="mobile-web-app-capable" content="yes">\n'
              '<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">'
              f'{icon_links}\n</head>', 1)
# Phone browsers: draw under the notch (the game keeps its own side margins), no text selection,
# no long-press menu, no rubber-band scrolling, and a hint to turn the phone in portrait.
s = s.replace('user-scalable=no, initial-scale=1.0', 'user-scalable=no, initial-scale=1.0, viewport-fit=cover')
s = s.replace('<style>', f'''<style>
html, body {{
	-webkit-user-select: none;
	user-select: none;
	-webkit-touch-callout: none;
	-webkit-tap-highlight-color: transparent;
	overscroll-behavior: none;
}}
/* Read by scripts/native.gd: the browser turns the notch and home indicator into padding here. */
#safe-probe {{
	position: fixed;
	left: 0;
	top: 0;
	width: 0;
	height: 0;
	visibility: hidden;
	pointer-events: none;
	padding: env(safe-area-inset-top, 0px) env(safe-area-inset-right, 0px) env(safe-area-inset-bottom, 0px) env(safe-area-inset-left, 0px);
}}
#turn {{
	display: none;
	position: fixed;
	inset: 0;
	z-index: 10;
	background: {THEME_COLOR};
	color: #fff;
	font: 700 26px system-ui, sans-serif;
	text-align: center;
	flex-direction: column;
	justify-content: center;
	align-items: center;
	gap: 24px;
	padding: 24px;
}}
#turn span {{ font-size: 64px; display: block; transform: rotate(90deg); }}
#turn button {{
	font: 700 18px system-ui, sans-serif;
	color: #fff;
	background: #3d6fd6;
	border: 3px solid #fff;
	border-radius: 14px;
	padding: 12px 22px;
}}
#a2hs-hint {{
	position: fixed;
	left: 50%;
	bottom: max(12px, env(safe-area-inset-bottom));
	transform: translateX(-50%);
	z-index: 9;
	max-width: calc(100vw - 32px);
	padding: 8px 14px;
	border-radius: 999px;
	background: rgba(15, 23, 42, 0.82);
	color: #fff;
	font: 600 13px/1.3 system-ui, -apple-system, sans-serif;
	text-align: center;
	box-shadow: 0 4px 14px rgba(0, 0, 0, 0.28);
	cursor: pointer;
	touch-action: manipulation;
	pointer-events: auto;
	opacity: 0;
	transition: opacity 0.25s ease;
}}
#a2hs-hint.show {{ opacity: 1; }}
@media (orientation: portrait) and (max-width: 700px) {{
	#turn:not(.off) {{ display: flex; }}
}}
''', 1)
s = s.replace('<canvas id="canvas">', '''<div id="turn"><span>&#128241;</span><b id="turn-text">Telefonu yan çevir</b>
<button type="button" onclick="document.getElementById('turn').classList.add('off')">Böyle oyna</button></div>
<script>
if (!/^tr\\b/i.test(navigator.language || '')) {
  document.documentElement.lang = 'en';
  document.getElementById('turn-text').textContent = 'Turn your phone sideways';
  document.querySelector('#turn button').textContent = 'Play like this';
}
</script>
<div id="safe-probe" aria-hidden="true"></div>
<canvas id="canvas">''', 1)
assert 'id="turn"' in s and 'id="safe-probe"' in s and 'viewport-fit=cover' in s and 'rel="manifest"' in s
s = re.sub(r'<img id="status-splash"[^>]*>',
           f'<p id="status-splash" style="color:#fff;font:700 44px system-ui">{TITLE}</p>', s)
s = s.replace('background-color: black', f'background-color: {THEME_COLOR}')
s = re.sub(r'(#status \{\s*background-color: )#[0-9a-f]+', rf'\1{THEME_COLOR}', s)
if not baseline_shell:
    notice = '<div id="status-notice"></div>'
    assert notice in s
    s = s.replace(notice, notice + '''
<div id="boot-load">
  <progress id="boot-progress" value="0" max="1" aria-label="Oyun yükleniyor…"></progress>
  <div id="boot-text" role="status">Oyun yükleniyor…</div>
</div>''', 1)
    s = s.replace('</style>', '''
#status-progress { display: none !important; }
#status-notice:not(:empty) ~ #boot-load { visibility: hidden; }
#boot-load {
	position: absolute;
	bottom: max(8%, env(safe-area-inset-bottom, 0px));
	left: 50%;
	transform: translateX(-50%);
	width: min(72vw, 380px);
	color: #10243b;
	font: 600 16px system-ui, sans-serif;
	text-align: center;
}
#boot-progress {
	display: block;
	width: 100%;
	height: 12px;
	accent-color: #174881;
}
#boot-text { margin-top: 10px; min-height: 1.5em; }
</style>''', 1)

download_sizes = {
    name: os.path.getsize(os.path.join(out, name)) for name in ('engine.bin', 'index.pck')
}
i = s.index('<script src="index.js">')
s = s[:i] + '<script>\nwindow.pofudukDownloadSizes = ' + json.dumps(download_sizes) + ';</script>\n' + '''<script>
{
  const get = window.fetch.bind(window);
  const sizes = window.pofudukDownloadSizes;
  const received = { 'engine.bin': 0, 'index.pck': 0 };
  const completed = new Set();
  const bar = document.getElementById('boot-progress');
  const status = document.getElementById('boot-text');
  const turkish = /^tr\\b/i.test(navigator.language || '');
  const loading = turkish ? 'Oyun yükleniyor…' : 'Loading game…';
  const preparing = turkish ? 'Oyun hazırlanıyor…' : 'Preparing game…';
  if (bar && status) {
    bar.setAttribute('aria-label', loading);
    bar.max = sizes['engine.bin'] + sizes['index.pck'];
    status.textContent = loading;
  }

  function observe(response, name) {
    received[name] = 0;
    completed.delete(name);
    return response.body.pipeThrough(new TransformStream({
      transform(chunk, controller) {
        received[name] += chunk.byteLength;
        if (bar) bar.value = received['engine.bin'] + received['index.pck'];
        controller.enqueue(chunk);
      },
      flush() {
        completed.add(name);
        if (completed.size === 2) {
          window.pofudukDownloadEndMs = performance.now();
          if (bar && status) {
            bar.value = bar.max;
            status.textContent = preparing;
          }
        }
      }
    }));
  }

  window.fetch = async (url, options) => {
    const path = new URL(String(url.url ?? url), document.baseURI).pathname;
    if (path.endsWith('/index.wasm')) {
      const packed = await get('engine.bin', options);
      return packed.ok && packed.body
        ? new Response(observe(packed, 'engine.bin').pipeThrough(new DecompressionStream('gzip')),
          { headers: { 'Content-Type': 'application/wasm' } })
        : packed;
    }
    const response = await get(url, options);
    if (!path.endsWith('/index.pck') || !response.ok || !response.body) return response;
    return new Response(observe(response, 'index.pck'), {
      status: response.status, statusText: response.statusText, headers: response.headers
    });
  };
}
(function () {
  const gestureEvents = ['touchend', 'pointerup', 'keydown'];
  const audioContexts = [];
  const wrappedCtors = typeof WeakMap === 'function' ? new WeakMap() : null;

  function setPlaybackSession() {
    try {
      if (navigator.audioSession && navigator.audioSession.type !== 'playback') {
        navigator.audioSession.type = 'playback';
      }
    } catch (e) {}
  }

  function wrapAudioContext(name) {
    const Orig = window[name];
    if (typeof Orig !== 'function') return;
    if (wrappedCtors && wrappedCtors.has(Orig)) {
      window[name] = wrappedCtors.get(Orig);
      return;
    }
    if (typeof Proxy !== 'function' || typeof Reflect !== 'object' || !Reflect || typeof Reflect.construct !== 'function') return;
    let Wrapped;
    Wrapped = new Proxy(Orig, {
      construct(target, args, newTarget) {
        const ctx = Reflect.construct(target, args, newTarget === Wrapped ? target : newTarget);
        if (ctx && audioContexts.indexOf(ctx) === -1) audioContexts.push(ctx);
        return ctx;
      }
    });
    if (wrappedCtors) wrappedCtors.set(Orig, Wrapped);
    window[name] = Wrapped;
  }

  setPlaybackSession();
  try {
    wrapAudioContext('AudioContext');
    wrapAudioContext('webkitAudioContext');
  } catch (e) {}

  function isGameStarted() {
    return !document.getElementById('status');
  }

  function onGameReady(cb) {
    if (isGameStarted()) {
      cb();
      return;
    }
    if (typeof MutationObserver === 'function' && document.body) {
      const obs = new MutationObserver(() => {
        if (isGameStarted()) {
          obs.disconnect();
          cb();
        }
      });
      obs.observe(document.body, { childList: true, subtree: true });
    } else {
      const timer = setInterval(() => {
        if (isGameStarted()) {
          clearInterval(timer);
          cb();
        }
      }, 250);
    }
  }

  function resumeAudio() {
    if (!isGameStarted()) return;
    setPlaybackSession();
    for (let i = 0; i < audioContexts.length; i++) {
      const ctx = audioContexts[i];
      if (!ctx) continue;
      try {
        if (ctx.state !== 'running' && typeof ctx.resume === 'function') {
          const res = ctx.resume();
          if (res && typeof res.catch === 'function') res.catch(() => {});
        }
      } catch (e) {}
    }
  }

  function onFirstGameGesture() {
    if (!isGameStarted()) return;
    resumeAudio();
    for (let i = 0; i < gestureEvents.length; i++) {
      window.removeEventListener(gestureEvents[i], onFirstGameGesture, true);
    }
  }

  let wakeLock = null;
  let wakeLockStarted = false;
  let wakeLockPending = false;

  async function requestWakeLock() {
    if (!wakeLockStarted || wakeLock || wakeLockPending) return;
    if (document.visibilityState !== 'visible') return;
    if (!navigator.wakeLock || typeof navigator.wakeLock.request !== 'function') return;
    wakeLockPending = true;
    try {
      const sentinel = await navigator.wakeLock.request('screen');
      wakeLock = sentinel;
      if (sentinel && typeof sentinel.addEventListener === 'function') {
        sentinel.addEventListener('release', () => {
          if (wakeLock === sentinel) wakeLock = null;
        });
      }
      if (document.visibilityState !== 'visible' && sentinel && typeof sentinel.release === 'function') {
        const rel = sentinel.release();
        if (rel && typeof rel.catch === 'function') rel.catch(() => {});
      }
    } catch (e) {
      wakeLock = null;
    } finally {
      wakeLockPending = false;
    }
  }

  function onFirstWakeGesture() {
    wakeLockStarted = true;
    for (let i = 0; i < gestureEvents.length; i++) {
      window.removeEventListener(gestureEvents[i], onFirstWakeGesture, true);
    }
    requestWakeLock();
  }

  for (let i = 0; i < gestureEvents.length; i++) {
    window.addEventListener(gestureEvents[i], onFirstGameGesture, { capture: true, passive: true });
    window.addEventListener(gestureEvents[i], onFirstWakeGesture, { capture: true, passive: true });
  }

  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible') {
      resumeAudio();
      requestWakeLock();
    }
  });
  window.addEventListener('pageshow', resumeAudio);

  function maybeShowAddToHomeHint() {
    const ua = navigator.userAgent || '';
    const isIOS = /iPhone|iPad|iPod/i.test(ua) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
    const isSafari = /Safari/i.test(ua) && !/CriOS|FxiOS|EdgiOS|OPiOS|DuckDuckGo|FBAN|FBAV|Instagram/i.test(ua);
    if (!isIOS || !isSafari) return;
    let isStandalone = !!navigator.standalone;
    if (!isStandalone && typeof window.matchMedia === 'function') {
      try {
        isStandalone = window.matchMedia('(display-mode: standalone)').matches ||
          window.matchMedia('(display-mode: fullscreen)').matches;
      } catch (e) {}
    }
    if (isStandalone) return;

    const hintKey = 'pofuduk_a2hs_hint_shown';
    try {
      if (window.localStorage && window.localStorage.getItem(hintKey)) return;
    } catch (e) {}

    onGameReady(() => {
      try {
        if (window.localStorage && window.localStorage.getItem(hintKey)) return;
        if (window.localStorage) window.localStorage.setItem(hintKey, '1');
      } catch (e) {}
      if (!document.body) return;
      const hint = document.createElement('div');
      hint.id = 'a2hs-hint';
      hint.setAttribute('role', 'status');
      hint.setAttribute('aria-live', 'polite');
      hint.textContent = /^tr\\b/i.test(navigator.language || '') ? 'Tam ekran için: Paylaş → Ana Ekrana Ekle'
        : 'For full screen: Share → Add to Home Screen';
      let dismissed = false;
      let hideTimer = 0;
      const dismiss = (e) => {
        if (e && typeof e.stopPropagation === 'function') e.stopPropagation();
        if (dismissed) return;
        dismissed = true;
        if (hideTimer) clearTimeout(hideTimer);
        hint.classList.remove('show');
        setTimeout(() => {
          if (hint.parentNode) hint.parentNode.removeChild(hint);
        }, 260);
      };
      hint.addEventListener('pointerdown', dismiss);
      hint.addEventListener('touchend', dismiss);
      hint.addEventListener('click', dismiss);
      document.body.appendChild(hint);
      if (typeof requestAnimationFrame === 'function') {
        requestAnimationFrame(() => hint.classList.add('show'));
      } else {
        hint.classList.add('show');
      }
      hideTimer = setTimeout(() => dismiss(), 8000);
    });
  }

  maybeShowAddToHomeHint();
}());
</script>
''' + s[i:]
open(out + '/index.html', 'w', encoding='utf-8').write(s)
