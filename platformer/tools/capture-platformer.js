// Capture title screen + gameplay screenshot of the platformer web build via CDP.
// Usage: node capture-platformer.js <cdpPort> <pageUrl> <outPrefix> [waitMs]
const http = require('http');
const fs = require('fs');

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
  const port = process.argv[2] || '9447';
  const url = process.argv[3] || 'http://127.0.0.1:8766/index.html';
  const prefix = process.argv[4] || 'shot';
  const waitMs = Number(process.argv[5] || 30000);

  const targets = await getJSON(`http://127.0.0.1:${port}/json/list`);
  const page = targets.find((t) => t.type === 'page');
  const ws = new WebSocket(page.webSocketDebuggerUrl);
  let id = 0;
  const pending = new Map();
  const errors = [];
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
    if (msg.method === 'Runtime.consoleAPICalled' && msg.params.type === 'error') {
      errors.push((msg.params.args || []).map((a) => a.value ?? a.description ?? '').join(' '));
    }
    if (msg.method === 'Runtime.exceptionThrown') exceptions.push(msg.params.exceptionDetails.text);
    if (msg.method === 'Log.entryAdded' && msg.params.entry.level === 'error') errors.push('LOG: ' + msg.params.entry.text);
    if (msg.method === 'Runtime.consoleAPICalled') logs.push((msg.params.args || []).map((a) => a.value ?? '').join(' '));
  };
  await new Promise((r) => (ws.onopen = r));
  await send('Runtime.enable');
  await send('Log.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: 960, height: 640, deviceScaleFactor: 1, mobile: false });
  await send('Page.enable');
  await send('Page.navigate', { url });
  await new Promise((r) => setTimeout(r, waitMs));

  const shot = async (name) => {
    const s = await send('Page.captureScreenshot', { format: 'png' });
    fs.writeFileSync(`${prefix}-${name}.png`, Buffer.from(s.result.data, 'base64'));
  };

  await shot('title');

  const key = async (type, k, code, vk) => {
    await send('Input.dispatchKeyEvent', {
      type, key: k, code, windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk,
      text: type === 'keyDown' ? (k === ' ' ? ' ' : undefined) : undefined,
    });
  };

  // Click canvas to focus + start game (main.gd supports click to start)
  await send('Input.dispatchMouseEvent', { type: 'mousePressed', x: 480, y: 320, button: 'left', buttons: 1, clickCount: 1 });
  await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x: 480, y: 320, button: 'left', buttons: 0, clickCount: 1 });
  await new Promise((r) => setTimeout(r, 2500));
  await shot('start');

  // Walk right and jump a few times
  await key('keyDown', 'ArrowRight', 'ArrowRight', 39);
  await new Promise((r) => setTimeout(r, 1100));
  for (let i = 0; i < 3; i++) {
    await key('keyDown', ' ', 'Space', 32);
    await new Promise((r) => setTimeout(r, 200));
    await key('keyUp', ' ', 'Space', 32);
    await new Promise((r) => setTimeout(r, 520));
  }
  await key('keyUp', 'ArrowRight', 'ArrowRight', 39);
  await new Promise((r) => setTimeout(r, 700));
  await shot('play');

  const evalExpr = async (expr) => {
    const r = await send('Runtime.evaluate', { expression: expr, returnByValue: true });
    return r.result?.result?.value;
  };
  const info = {
    title: await evalExpr('document.title'),
    canvas: await evalExpr('(() => { const c = document.querySelector("canvas"); return c ? [c.width, c.height] : null; })()'),
    activeElement: await evalExpr('document.activeElement ? document.activeElement.tagName : null'),
    errors: errors.slice(0, 10),
    exceptions: exceptions.slice(0, 5),
    logTail: logs.slice(-5),
  };
  console.log(JSON.stringify(info, null, 2));
  ws.close();
})();