'use strict';

function safeEndpoint(value, allowLocal = false) {
  const url = new URL(value.trim());
  const loopback = ['localhost', '127.0.0.1'].includes(url.hostname);
  if (url.username || url.password || url.search || url.hash ||
      !(url.protocol === 'https:' || (allowLocal && loopback && url.protocol === 'http:'))) throw new Error('Address');
  return url;
}

// Store originals without recompression. CRC-32 is the ZIP file integrity field.
async function pack(files) {
  const table = new Uint32Array(256);
  for (let i = 0; i < 256; i++) {
    let n = i;
    for (let bit = 0; bit < 8; bit++) n = (n >>> 1) ^ ((n & 1) ? 0xedb88320 : 0);
    table[i] = n;
  }
  function header(...fields) {
    const bytes = new Uint8Array(fields.reduce((n,f) => n + (Array.isArray(f) ? 4 : 2), 0));
    const view = new DataView(bytes.buffer);
    let offset = 0;
    for (const field of fields) {
      if (Array.isArray(field)) {
        view.setUint32(offset, field[0], true);
        offset += 4;
      } else {
        view.setUint16(offset, field, true);
        offset += 2;
      }
    }
    return bytes;
  }
  const parts = [], directory = [];
  let offset = 0, size = 0;
  for (const {name,data} of files) {
    let crc = -1;
    for (const byte of new Uint8Array(await data.arrayBuffer())) crc = table[(crc ^ byte) & 255] ^ (crc >>> 8);
    const path = new TextEncoder().encode(name);
    const fields = [20,0x800,0,0,33,[~crc],[data.size],[data.size],path.length,0];
    const local = header([0x04034b50],...fields);
    const central = header([0x02014b50],20,...fields,0,0,0,[0],[offset]);
    parts.push(local,path,data);
    directory.push(central,path);
    offset += local.length + path.length + data.size;
    size += central.length + path.length;
    await new Promise(resolve => setTimeout(resolve,0));
  }
  return new Blob([...parts,...directory,header([0x06054b50],0,0,files.length,files.length,[size],[offset],0)]);
}

(() => {
  const el = byId;
  function brief() {
    const fields = {title:el('headline').value.trim(), body:el('message').value.trim(), note:el('signoff').value.trim()};
    for (const [key,value] of Object.entries(fields)) el(key+'Preview').textContent = value;
    el('downloadBrief').disabled = Object.values(fields).some(v => !v);
    el('briefStatus').textContent = el('downloadBrief').disabled ? '请填完三个字段。' : '';
    return fields;
  }
  for (const field of ['headline','message','signoff']) el(field).oninput = brief;
  brief();
  el('downloadBrief').onclick = () => {
    saveFile('brief.json', JSON.stringify(brief(),null,2), 'application/json');
    el('briefStatus').textContent = '已生成文件，未发送消息。';
  };

  let hasSource = false;
  for (const preset of document.querySelectorAll('[data-size]')) {
    preset.addEventListener('click', () => {
      hasSource = false;
      el('sizeInfo').textContent = '示例尺寸';
    });
  }
  for (const [id,dest] of [['exportInput','exportSize'],['sourceInput','srcSize']]) {
    el(id).onchange = async () => {
      const file = el(id).files[0];
      if (!file) return;
      el(id).value = '';
      try {
        const image = await createImageBitmap(file);
        el(dest).value = Math.min(image.width,image.height);
        if (dest === 'srcSize') {
          hasSource = true;
          el('missing').checked = false;
        } else if (!hasSource) {
          el('missing').checked = true;
        }
        el('sizeInfo').textContent = (dest === 'srcSize' ? '源图' : '导出图') + ' · ' + image.width + ' × ' + image.height;
        image.close();
        compare();
      } catch { el('sizeInfo').textContent = '无法读取该格式，请手动输入尺寸。'; }
    };
  }

  el('probe').onclick = async () => {
    const out = el('probeResult');
    let url;
    try { url = safeEndpoint(el('probeURL').value); }
    catch { out.textContent = '请输入不含参数和凭据的 HTTPS 检测地址。'; return; }
    el('probe').disabled = true;
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(),8000);
    try {
      out.textContent = '检测中…';
      const start = performance.now();
      const r = await fetch(url,{method:'HEAD',redirect:'error',credentials:'omit',cache:'no-store',signal:controller.signal});
      out.textContent = url.hostname + ' · HTTP ' + r.status + ' · ' + Math.round(performance.now()-start) + ' ms';
    } catch {
      out.textContent = controller.signal.aborted ? '超过 8 秒。' : '无法确认响应。可能离线、发生重定向或服务未开放跨域访问。';
    } finally {
      clearTimeout(timeout);
      el('probe').disabled = false;
    }
  };

  let installPrompt;
  let cached = false;
  function status() {
    el('offline').textContent = cached ? (navigator.onLine ? '离线就绪' : '离线使用中') : '离线包未就绪';
    el('offline').classList.toggle('ready',cached);
    el('installInfo').textContent = el('offline').textContent + ' · Framepick 1.0';
  }
  window.addEventListener('beforeinstallprompt', event => {
    event.preventDefault();
    installPrompt = event;
    el('nativeInstall').hidden = false;
  });
  el('install').onclick = () => { status(); el('installer').showModal(); };
  el('nativeInstall').onclick = async () => {
    if (installPrompt) await installPrompt.prompt();
    installPrompt = null;
    el('nativeInstall').hidden = true;
  };
  window.addEventListener('online',status);
  window.addEventListener('offline',status);
  async function prepare() {
    if (location.protocol === 'file:') {
      cached = true;
      el('install').textContent = '离线版';
      el('standalone').hidden = true;
      status();
      return;
    }
    try {
      if ('serviceWorker' in navigator) {
        await navigator.serviceWorker.register('./sw.js',{updateViaCache:'none'});
        await navigator.serviceWorker.ready;
        cached = Boolean(await caches.match(new URL('index.html',location.href)));
      }
    } catch { cached = false; }
    status();
  }
  prepare();
})();
