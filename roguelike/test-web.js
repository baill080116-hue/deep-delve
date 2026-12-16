// Headless-browser smoke test for the exported Godot web build.
// Launches nothing itself: expects Chrome (or any CDP endpoint) already running.
// Usage: node test-web.js <cdpPort> <pageUrl> <waitMs>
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
  const port = process.argv[2] || '9444';
  const url = process.argv[3] || 'http://127.0.0.1:8765/index.html';
  const waitMs = Number(process.argv[4] || 25000);

  const targets = await getJSON(`http://127.0.0.1:${port}/json/list`);
  const page = targets.find((t) => t.type === 'page');
  if (!page) { console.log(JSON.stringify({ error: 'no page target' })); process.exit(1); }

  const ws = new WebSocket(page.webSocketDebuggerUrl);
  let id = 0;
  const pending = new Map();
  const consoleErrors = [];
  const exceptions = [];
  const logs = [];

  const send = (method, params) => new Promise((resolve) => {
    const mid = ++id;
    pending.set(mid, resolve);
    ws.send(JSON.stringify({ id: mid, method, params: params || {} }));
  });

  ws.onmessage = (ev) => {
    const msg = JSON.parse(ev.data);
    if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg); pending.delete(msg.id); return; }
    if (msg.method === 'Runtime.consoleAPICalled') {
      const text = (msg.params.args || []).map((a) => a.value ?? a.description ?? '').join(' ');
      if (msg.params.type === 'error') consoleErrors.push(text);
      else logs.push(text);
    }
    if (msg.method === 'Runtime.exceptionThrown') {
      exceptions.push(msg.params.exceptionDetails.text + ' ' + (msg.params.exceptionDetails.exception?.description || ''));
    }
    if (msg.method === 'Log.entryAdded' && msg.params.entry.level === 'error') {
      consoleErrors.push('LOG: ' + msg.params.entry.text);
    }
  };

  await new Promise((r) => (ws.onopen = r));
  await send('Runtime.enable');
  await send('Log.enable');
  await send('Page.enable');
  await send('Page.navigate', { url });

  await new Promise((r) => setTimeout(r, waitMs));

  const evalExpr = async (expr) => {
    const r = await send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true });
    if (r.result?.exceptionDetails) return 'EVAL ERROR: ' + r.result.exceptionDetails.text;
    return r.result?.result?.value;
  };

  const result = {
    url: await evalExpr('location.href'),
    title: await evalExpr('document.title'),
    canvas: await evalExpr('(() => { const c = document.querySelector("canvas"); return c ? { w: c.width, h: c.height, connected: c.isConnected } : null; })()'),
    statusOverlay: await evalExpr('(() => { const s = document.getElementById("status"); return s ? { present: true, visibility: getComputedStyle(s).visibility, notice: (document.getElementById("status-notice")||{}).innerText || "" } : { present: false }; })()'),
    bodyText: await evalExpr('document.body ? document.body.innerText.slice(0, 400) : ""'),
    webgl2: await evalExpr('(() => { try { const c = document.createElement("canvas"); return !!c.getContext("webgl2"); } catch (e) { return false; } })()'),
    consoleErrors: consoleErrors.slice(0, 12),
    exceptions: exceptions.slice(0, 8),
    logTail: logs.slice(-6),
  };
  ws.close();
  console.log(JSON.stringify(result, null, 2));
})();