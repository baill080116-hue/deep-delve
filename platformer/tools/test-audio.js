// Verify the deployed platformer starts its audio pipeline (AudioContext running)
// and that gameplay still boots without errors.
// Usage: node test-audio.js <cdpPort> <pageUrl> [waitMs]
const http = require('http');

function getJSON(url) {
  return new Promise((resolve, reject) => {
    http.get(url, (res) => {
      let d = '';
      res.on('data', (c) => (d += c));
      res.on('end', () => { try { resolve(JSON.parse(d)); } catch (e) { reject(e); } });
    }).on('error', reject);
  });
}

(async () => {
  const port = process.argv[2] || '9451';
  const url = process.argv[3] || 'https://baill080116-hue.github.io/deep-delve/platformer/';
  const waitMs = Number(process.argv[4] || 45000);

  const targets = await getJSON(`http://127.0.0.1:${port}/json/list`);
  const page = targets.find((t) => t.type === 'page');
  const ws = new WebSocket(page.webSocketDebuggerUrl);
  let id = 0;
  const pending = new Map();
  const errors = [];
  const send = (method, params) => new Promise((resolve) => {
    const mid = ++id;
    pending.set(mid, resolve);
    ws.send(JSON.stringify({ id: mid, method, params: params || {} }));
  });
  ws.onmessage = (ev) => {
    const msg = JSON.parse(ev.data);
    if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg); pending.delete(msg.id); return; }
    if (msg.method === 'Runtime.consoleAPICalled' && msg.params.type === 'error') {
      errors.push((msg.params.args || []).map((a) => a.value ?? a.description ?? '').join(' '));
    }
    if (msg.method === 'Runtime.exceptionThrown') errors.push('EXC: ' + msg.params.exceptionDetails.text);
    if (msg.method === 'Log.entryAdded' && msg.params.entry.level === 'error') errors.push('LOG: ' + msg.params.entry.text);
  };
  await new Promise((r) => (ws.onopen = r));

  // Instrument AudioContext BEFORE the page loads.
  await send('Page.addScriptToEvaluateOnNewDocument', {
    source: `
      window.__audio = [];
      (function () {
        const Orig = window.AudioContext || window.webkitAudioContext;
        if (!Orig) { window.__audioMissing = true; return; }
        const Wrapped = function (...args) {
          const ctx = new Orig(...args);
          window.__audio.push(ctx);
          return ctx;
        };
        Wrapped.prototype = Orig.prototype;
        window.AudioContext = Wrapped;
        window.webkitAudioContext = Wrapped;
      })();
    `,
  });

  await send('Runtime.enable');
  await send('Log.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: 960, height: 640, deviceScaleFactor: 1, mobile: false });
  await send('Page.enable');
  await send('Page.navigate', { url });
  await new Promise((r) => setTimeout(r, waitMs));

  // Click to start (user gesture unlocks audio)
  await send('Input.dispatchMouseEvent', { type: 'mousePressed', x: 480, y: 320, button: 'left', buttons: 1, clickCount: 1 });
  await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x: 480, y: 320, button: 'left', buttons: 0, clickCount: 1 });
  await new Promise((r) => setTimeout(r, 4000));

  const evalExpr = async (expr) => {
    const r = await send('Runtime.evaluate', { expression: expr, returnByValue: true });
    if (r.result?.exceptionDetails) return 'EVAL ERROR: ' + r.result.exceptionDetails.text;
    return r.result?.result?.value;
  };

  const info = {
    audioContexts: await evalExpr('window.__audio ? window.__audio.length : -1'),
    audioStates: await evalExpr('window.__audio ? window.__audio.map(c => c.state) : []'),
    audioMissing: await evalExpr('!!window.__audioMissing'),
    sampleRates: await evalExpr('window.__audio ? window.__audio.map(c => c.sampleRate) : []'),
    title: await evalExpr('document.title'),
    errors: errors.slice(0, 8),
  };
  console.log(JSON.stringify(info, null, 2));
  ws.close();
})();