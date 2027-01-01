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
  const inputs = {title: el('headline'), body: el('message'), note: el('signoff')};

  function preview() {
    const fields = {};
    for (const [name, input] of Object.entries(inputs)) {
      fields[name] = input.value.trim();
      el(name + 'Preview').textContent = fields[name] || '…';
    }
    const incomplete = Object.values(fields).some(value => !value);
    el('copyBrief').disabled = el('downloadBrief').disabled = incomplete;
    el('briefStatus').textContent = incomplete ? '请填完标题、正文和落款。' : '';
    return fields;
  }

  for (const input of Object.values(inputs)) input.oninput = preview;
  el('resetBrief').onclick = () => {
    for (const input of Object.values(inputs)) input.value = input.defaultValue;
    preview();
    el('briefStatus').textContent = '已换回虚构示例。剪贴板和下载过的文件不会改变。';
  };
  el('editBrief').onclick = () => {
    el('headline').focus();
    el('headline').select();
  };
  el('copyBrief').onclick = () => {
    const fields = preview();
    if (el('copyBrief').disabled) return;
    const text = [fields.title, fields.body, fields.note].join('\n\n');
    return copyText(text, document.querySelector('.card-body'), el('briefStatus'));
  };
  el('downloadBrief').onclick = () => {
    const fields = preview();
    if (el('downloadBrief').disabled) return;
    saveFile('brief.json', JSON.stringify(fields, null, 2), 'application/json');
    el('briefStatus').textContent = '已导出当前内容，未发送消息。';
  };
  preview();

  let installPrompt;
  let cached = false;
  function status() {
    el('offline').textContent = cached ? (navigator.onLine ? '离线就绪' : '离线使用中') : '离线包未就绪';
    el('offline').classList.toggle('ready',cached);
    el('installInfo').textContent = el('offline').textContent;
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
