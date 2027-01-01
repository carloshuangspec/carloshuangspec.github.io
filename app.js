(() => {
  'use strict';
  const el = byId;
  const frames = el('frames');
  let photos = [];
  let shown = [];
  let picks = new Set();
  const pickHistory = [];
  let filter = 'all';
  let target;
  let viewing;
  let batch = 0;
  let request;
  let loading = false;
  let sample = true;

  function draw(image, width, height, x = 0, sourceWidth = image.width) {
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    const ctx = canvas.getContext('2d');
    ctx.fillStyle = '#808080';
    ctx.fillRect(0, 0, width, height);
    ctx.drawImage(image, x, 0, sourceWidth, image.height, 0, 0, width, height);
    return canvas;
  }

  // A fixed sampling grid keeps metrics comparable across different source resolutions.
  function measure(image) {
    const side = 192;
    const pixels = draw(image, side, side).getContext('2d').getImageData(0, 0, side, side).data;
    const gray = new Float32Array(side * side);
    const grid = new Float32Array(144);
    const color = [0, 0, 0];
    let sum = 0, clipped = 0, detail = 0;
    for (let i = 0; i < gray.length; i++) {
      const offset = i * 4;
      const value = pixels[offset] * .299 + pixels[offset + 1] * .587 + pixels[offset + 2] * .114;
      gray[i] = value;
      sum += value;
      if (value < 6 || value > 249) clipped++;
      const cell = Math.floor(i / (side * 16)) * 12 + Math.floor(i % side / 16);
      grid[cell] += value / 256;
      for (let channel = 0; channel < 3; channel++) color[channel] += pixels[offset + channel] / gray.length;
    }
    for (let y = 1; y < side - 1; y++) {
      for (let x = 1; x < side - 1; x++) {
        const i = y * side + x;
        const edge = 4 * gray[i] - gray[i - 1] - gray[i + 1] - gray[i - side] - gray[i + side];
        detail += Math.min(Math.abs(edge), 100);
      }
    }
    const brightness = Math.round(sum / gray.length);
    const clipping = Math.round(clipped / gray.length * 100);
    const sharpness = Math.round(100 * (1 - Math.exp(-detail / ((side - 2) ** 2 * 12))));
    const exposure = Math.max(0, 100 - Math.abs(brightness - 128) * .65 - clipping * 1.4);
    const score = Math.round(sharpness * .7 + exposure * .3);
    const light = brightness < 65 ? '偏暗' : brightness > 194 ? '偏亮' : '亮度适中';
    const review = score < 50 || brightness < 65 || brightness > 194 || clipping > 15 || sharpness < 25;
    return {brightness, clipping, sharpness, light, score, grid, color, review};
  }

  function distance(a, b) {
    const delta = (values, other) => values.reduce((total, v, i) => total + Math.abs(v - other[i]), 0) / values.length;
    return delta(a.grid, b.grid) * .75 + delta(a.color, b.color) * .25;
  }

  async function analyze(file, index) {
    if (file.size > 48 * 1024 * 1024 || !/^image\/(jpeg|png|webp|avif|hei[cf])$/i.test(file.type)) {
      throw new Error('unsupported');
    }
    const image = await createImageBitmap(file);
    try {
      const {width, height} = image;
      const ratio = Math.min(1, 800 / Math.max(width, height));
      const thumb = draw(image, Math.max(1, Math.round(width * ratio)), Math.max(1, Math.round(height * ratio)));
      const metrics = measure(thumb);
      const blob = await new Promise(resolve => thumb.toBlob(resolve, 'image/jpeg', .88));
      return {index, name: file.name, file, width, height, ...metrics, url: URL.createObjectURL(blob)};
    } finally {
      image.close();
    }
  }

  async function examples() {
    const image = new Image();
    image.src = 'burst.webp';
    await image.decode();
    const width = Math.floor(image.width / 3);
    return Promise.all([0, 1, 2].map(async index => {
      const canvas = draw(image, width, image.height, index * width, width);
      const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/jpeg', .96));
      return new File([blob], 'frame-00' + (index + 1) + '.jpg', {type:'image/jpeg'});
    }));
  }

  function message(text) {
    el('progress').textContent = text;
    el('progress').hidden = !text;
  }

  function release(list) {
    for (const photo of list) URL.revokeObjectURL(photo.url);
  }

  async function load(files) {
    if (files && (!files.length || files.length > 100)) {
      message('每批请导入 1–100 张照片，当前选择已保留。');
      return;
    }
    const version = ++batch;
    loading = true;
    el('model').disabled = el('export').disabled = true;
    frames.inert = true;
    const next = [];
    const demo = !files;
    try {
      if (demo) files = await examples();
      let index = 0;
      for (const file of files) {
        if (version !== batch) break;
        message('正在本机分析 ' + (index + 1) + ' / ' + files.length);
        try {
          next.push(await analyze(file, index));
        } catch { /* A single unreadable image must not discard the batch. */ }
        index++;
      }
      if (version !== batch) return release(next);
      if (!next.length) throw new Error('empty');
      release(photos);
      photos = next;
      const peak = Math.max(...photos.map(p => p.sharpness));
      for (const photo of photos) photo.review ||= photo.sharpness < peak * .85;
      sample = demo;
      target = undefined;
      filter = 'all';
      el('query').value = '';
      el('sort').value = 'order';
      pickHistory.length = 0;
      picks = new Set([best()]);
      const skipped = files.length - next.length;
      message(skipped ? '已跳过 ' + skipped + ' 个无法解码或超过 48 MB 的文件。' : '');
      render();
    } catch {
      if (version === batch) message(demo ? '样片加载失败，仍可导入自己的照片。' : '无法读取本批图片。请使用 48 MB 以内的 JPEG、PNG 或 WebP。');
    } finally {
      if (version === batch) {
        loading = false;
        frames.inert = false;
        el('model').disabled = loading || !shown.length;
        el('export').disabled = loading || !picks.size;
      }
    }
  }

  function rank(a,b) {
    return b.score - a.score || b.sharpness - a.sharpness || a.index - b.index;
  }

  function best() {
    return photos.reduce((a,b) => rank(a,b) > 0 ? b : a);
  }

  function button(label, css, action) {
    const node = document.createElement('button');
    node.className = css;
    node.textContent = label;
    node.onclick = action;
    return node;
  }

  function similar(photo) {
    target = photo;
    el('sort').value = 'similar';
    filter = 'all';
    el('query').value = '';
    render();
  }

  function rememberPicks() {
    pickHistory.push(new Set(picks));
    if (pickHistory.length > 30) pickHistory.shift();
  }

  function label(photo) {
    return '第 ' + (photo.index + 1) + ' 张';
  }

  function toggle(photo) {
    rememberPicks();
    if (picks.has(photo)) picks.delete(photo);
    else picks.add(photo);
    render();
  }

  function card(photo, winner) {
    const item = document.createElement('article');
    const picked = picks.has(photo);
    item.className = 'print' + (picked ? ' chosen' : '');
    const open = button('', 'picture', () => {
      playlist = shown.slice();
      viewing = photo;
      showPhoto();
      el('viewer').showModal();
    });
    open.setAttribute('aria-label', '放大' + label(photo));
    const img = new Image();
    img.src = photo.url;
    img.alt = label(photo);
    img.loading = 'lazy';
    open.append(img);
    const stamp = document.createElement('span');
    stamp.className = 'stampNo';
    stamp.textContent = String(photo.index + 1).padStart(2,'0');
    open.append(stamp);
    if (photo === winner || photo.review) {
      const badge = document.createElement('span');
      badge.className = photo === winner ? 'award' : 'flag';
      badge.textContent = photo === winner ? (photo.review ? '最高分 · 待复核' : '★  本组推荐') : '待复核';
      open.append(badge);
    }
    const check = button(picked ? '✓' : '', 'tick', () => {
      toggle(photo);
      el('pick' + photo.index)?.focus({preventScroll:true});
    });
    check.id = 'pick' + photo.index;
    check.setAttribute('aria-pressed', String(picked));
    check.setAttribute('aria-label', '选中' + label(photo));
    const info = document.createElement('div');
    info.className = 'photoInfo';
    const name = document.createElement('strong');
    name.textContent = label(photo);
    const score = document.createElement('b');
    score.textContent = photo.score + ' 分';
    const description = document.createElement('span');
    description.textContent = '细节 ' + photo.sharpness + '  ·  ' + photo.light;
    if (target) {
      description.textContent = photo === target ? '相似搜索参考图' : '画面距离 ' + distance(target, photo).toFixed(1);
    }
    const keep = button('只留这张', 'keep', () => {
      rememberPicks();
      picks = new Set([photo]);
      render();
      el('pick' + photo.index)?.focus({preventScroll:true});
    });
    keep.disabled = picked && picks.size === 1;
    keep.textContent = keep.disabled ? '✓ 已选' : '只留这张';
    keep.setAttribute('aria-label', keep.textContent + ' · ' + label(photo));
    info.append(name, score, description);
    if (!sample) info.append(button('找相似', 'match', () => similar(photo)));
    if (sample || photos.length === shown.length) info.append(keep);
    item.append(open, check, info);
    return item;
  }

  function render() {
    if (!photos.length) return;
    const words = el('query').value.trim().toLowerCase().split(/\s+/);
    const winner = best();
    shown = photos.filter(p => {
      if (filter === 'selected' && !picks.has(p)) return false;
      if (filter === 'review' && !p.review) return false;
      const shape = p.width > p.height ? '横图' : p.width === p.height ? '方图' : '竖图';
      const tags = [p.name, shape, p.light, p.review ? '待复核' : '', p === winner ? '推荐' : ''].join(' ').toLowerCase();
      return words.every(word => tags.includes(word));
    });
    if (target) shown.sort((a,b) => distance(a,target) - distance(b,target) || Number(b === target) - Number(a === target));
    else if (el('sort').value === 'best') shown.sort(rank);
    frames.classList.toggle('imported', !sample);
    frames.replaceChildren(...shown.map(p => card(p,winner)));
    const counts = {all:photos.length, selected:picks.size, review:photos.filter(p => p.review).length};
    for (const tab of document.querySelectorAll('[data-filter]')) {
      tab.setAttribute('aria-pressed', String(tab.dataset.filter === filter));
      tab.querySelector('span').textContent = counts[tab.dataset.filter];
    }
    el('empty').hidden = shown.length > 0;
    el('finder').hidden = el('similar').hidden = sample;
    el('undo').hidden = pickHistory.length === 0;
    el('summary').textContent = sample ? '三张合成样片。点照片放大，点「只留这张」换一张，勾右上角可多选。' :
      '本组 ' + photos.length + ' 张 · 当前显示 ' + shown.length + ' 张 · 导入新照片将替换本组。';
    el('storage').textContent = sample ? '先按清晰度和曝光推荐一张。选哪张都不会删除照片。' : '照片留在本机，按编号显示。替换或刷新前请导出。';
    el('purge').hidden = sample;
    el('choice').textContent = '已选 ' + picks.size + ' 张';
    el('counter').textContent = picks.size ? '✓' : '–';
    el('why').textContent = target ? '与 ' + label(target) + ' 越接近，距离越小' :
      (picks.size ? '推荐' + label(winner) + ' · ' + winner.score + ' 分' + (winner.review ? ' · 请复核' : '') : '勾选照片后就能导出');
    el('export').disabled = loading || !picks.size;
    el('model').disabled = loading || !shown.length;
    el('similar').disabled = !picks.size;
  }

  function showPhoto() {
    const img = el('large');
    if (img.src) URL.revokeObjectURL(img.src);
    img.src = URL.createObjectURL(viewing.file);
    el('photoName').textContent = label(viewing);
    el('togglePhoto').textContent = picks.has(viewing) ? '✓ 已选 · 取消' : '选中这张';
    el('metrics').textContent = [viewing.width + ' × ' + viewing.height, '细节 ' + viewing.sharpness,
      '亮度 ' + viewing.brightness + '/255', '黑白剪切 ' + viewing.clipping + '%'].join('    ·    ');
  }

  let playlist = [];
  function step(delta) {
    viewing = playlist[(playlist.indexOf(viewing) + delta + playlist.length) % playlist.length];
    showPhoto();
  }
  el('viewer').onclose = () => {
    URL.revokeObjectURL(el('large').src);
    el('large').removeAttribute('src');
    el('photoName').textContent = el('metrics').textContent = '';
    viewing = null;
    playlist = [];
  };
  el('togglePhoto').onclick = () => { toggle(viewing); showPhoto(); };
  el('prevPhoto').onclick = () => step(-1);
  el('nextPhoto').onclick = () => step(1);
  el('viewer').onkeydown = e => {
    if (e.repeat && e.code === 'Space') return e.preventDefault();
    if (e.key === 'ArrowRight') step(1);
    if (e.key === 'ArrowLeft') step(-1);
    if (e.code === 'Space') {
      e.preventDefault();
      el('togglePhoto').click();
    }
  };
  for (const b of document.querySelectorAll('[data-close]')) b.onclick = () => b.closest('dialog').close();
  for (const b of document.querySelectorAll('[data-filter]')) b.onclick = () => { filter = b.dataset.filter; render(); };
  el('sort').onchange = () => {
    target = el('sort').value === 'similar' ? [...picks].at(-1) || shown[0] || photos[0] : null;
    render();
  };
  el('query').oninput = render;
  el('similar').onclick = () => similar([...picks].at(-1));
  el('clearFilter').onclick = () => { filter = 'all'; el('query').value = ''; render(); };
  el('undo').onclick = () => {
    if (!pickHistory.length) return;
    picks = pickHistory.pop();
    render();
  };
  el('reset').onclick = () => {
    if (!photos.length) return;
    if (picks.size !== 1 || !picks.has(best())) rememberPicks();
    picks = new Set([best()]);
    target = null;
    el('sort').value = 'order';
    el('clearFilter').click();
  };
  el('purge').onclick = () => {
    release(photos);
    photos = [];
    shown = [];
    target = null;
    picks.clear();
    pickHistory.length = 0;
    el('undo').hidden = true;
    frames.replaceChildren();
    el('choice').textContent = el('why').textContent = el('summary').textContent = '';
    shortlist = [];
    el('query').value = '';
    el('purge').hidden = el('empty').hidden = true;
    el('export').disabled = el('model').disabled = el('similar').disabled = true;
    load(null);
  };
  el('importPhotos').onclick = () => el('files').click();
  el('files').onchange = () => {
    const files = Array.from(el('files').files);
    el('files').value = '';
    if (files.length) load(files);
  };
  window.addEventListener('dragover', event => {
    event.preventDefault();
    if (!el('burst').hidden && !document.querySelector('dialog[open]')) frames.classList.add('dragging');
  });
  window.addEventListener('dragleave', event => { if (!event.relatedTarget) frames.classList.remove('dragging'); });
  window.addEventListener('drop', event => {
    event.preventDefault();
    frames.classList.remove('dragging');
    if (!el('burst').hidden && !document.querySelector('dialog[open]')) load(Array.from(event.dataTransfer.files));
  });

  function selection() {
    return photos.filter(p => picks.has(p));
  }
  el('export').onclick = () => {
    const indices = selection().map(photo => photo.index + 1);
    el('saveNote').textContent = '以下编号按最初导入的顺序排列。';
    el('pickText').textContent = '保留第 ' + indices.join('、') + ' 张，共 ' + indices.length + ' 张（按导入顺序）。';
    el('copyStatus').textContent = '';
    el('privateExport').open = false;
    el('savePanel').showModal();
  };
  el('copyPicks').onclick = () => copyText(el('pickText').textContent, el('pickText'), el('copyStatus'));
  el('savePanel').onclose = () => {
    el('pickText').textContent = el('copyStatus').textContent = '';
  };
  el('report').onclick = () => {
    const list = selection().map(photo => ({index:photo.index + 1, rating:5}));
    saveFile('framepick-picks.json', JSON.stringify(list, null, 2), 'application/json');
  };
  el('fullReport').onclick = () => {
    const data = selection().map(({index, name, width, height, score, sharpness, brightness, clipping}) =>
      ({index:index + 1, name, width, height, score, sharpness, brightness, clipping, rating:5}));
    saveFile('framepick.json', JSON.stringify(data,null,2), 'application/json');
  };
  const rating = '<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"><rdf:Description rdf:about="" xmlns:xmp="http://ns.adobe.com/xap/1.0/" xmp:Rating="5"/></rdf:RDF></x:xmpmeta>';
  async function download(original) {
    const list = selection();
    const total = list.reduce((sum,p) => sum + p.file.size, 0);
    if (original && total > 256 * 1024 * 1024) {
      el('saveNote').textContent = '原图超过 256 MB，请分批选取或导出清单。';
      return;
    }
    const names = new Set();
    const files = list.map(p => {
      const base = p.name.replace(/[\\/:*?"<>|\x00-\x1F]/g,'_').replace(/^\.+/,'_');
      const name = original ? base : base.replace(/\.[^.]+$/, '') + '.xmp';
      let unique = name, suffix = 1;
      while (names.has(unique.toLowerCase())) unique = (++suffix) + '-' + name;
      names.add(unique.toLowerCase());
      return {name:unique, data:original ? p.file : new Blob([sample ? sampleFrames[p.index].xml : rating], {type:'application/rdf+xml'})};
    });
    if (files.length === 1) return saveFile(files[0].name,files[0].data,files[0].data.type);
    const trigger = original ? el('originals') : el('xmp');
    trigger.disabled = true;
    try {
      saveFile(original ? 'framepick-photos.zip' : 'framepick-xmp.zip', await pack(files), 'application/zip');
    } catch {
      el('saveNote').textContent = '打包失败，请减少张数后重试。';
    } finally { trigger.disabled = false; }
  }
  el('xmp').onclick = () => download(false);
  el('originals').onclick = () => download(true);

  let shortlist = [];
  el('model').onclick = () => {
    if (!shown.length) return;
    shortlist = [...shown].sort(rank).slice(0,12);
    const metrics = shortlist.map(({index, sharpness, brightness, clipping}) => ({id:index + 1, sharpness, brightness, clipping}));
    el('payload').textContent = JSON.stringify(metrics,null,2);
    el('answer').textContent = '';
    el('api').showModal();
  };
  el('api').onclose = () => {
    request?.abort();
    request = null;
    el('apiKey').value = '';
    el('payload').textContent = '';
    el('answer').textContent = '';
    el('ask').disabled = false;
    shortlist = [];
  };
  el('endpoint').oninput = () => { el('apiKey').value = ''; };
  window.addEventListener('pagehide', () => {
    el('apiKey').value = '';
    request?.abort();
  });
  el('ask').onclick = async () => {
    const feedback = el('answer');
    const model = el('modelID').value.trim();
    let url;
    try {
      url = safeEndpoint(el('endpoint').value,true);
      if (!url.pathname.endsWith('/chat/completions') || !model) throw new Error();
    } catch {
      feedback.textContent = '请填写模型和以 /chat/completions 结尾的 HTTPS 地址，本机可用 HTTP。';
      return;
    }
    const local = ['localhost','127.0.0.1'].includes(url.hostname);
    const key = el('apiKey').value.trim();
    if (!local && !key) {
      feedback.textContent = '请填写服务商的临时密钥。';
      return;
    }
    el('apiKey').value = '';
    el('ask').disabled = true;
    const active = new AbortController();
    request = active;
    const timer = setTimeout(() => active.abort(), 25000);
    feedback.textContent = '正在请求 ' + url.host + '…';
    try {
      const res = await fetch(url, {
        method:'POST', signal:active.signal, mode:'cors', cache:'no-store', credentials:'omit', redirect:'error',
        headers:{'Content-Type':'application/json', ...(key ? {Authorization:'Bearer ' + key} : {})},
        body:JSON.stringify({model, messages:[
          {role:'system',content:'Choose a frame using only these metrics. Prefer high sharpness (0-100), brightness near 128 (0-255), low clipping (%). Return only JSON {"id":integer,"reason":"简短中文理由"}. Do not infer image contents.'},
          {role:'user',content:el('payload').textContent}
        ]})
      });
      if (request !== active) return;
      if (!res.ok) {
        feedback.textContent = '服务返回 HTTP ' + res.status + '，请检查地址、模型、授权和额度。';
        return;
      }
      const data = await res.json();
      if (request !== active) return;
      const result = JSON.parse(data.choices[0].message.content);
      if (!shortlist.some(p => p.index + 1 === result.id) || typeof result.reason !== 'string') throw new Error();
      feedback.textContent = '建议第 ' + result.id + ' 张 · ' + result.reason.slice(0,180);
    } catch {
      if (request === active) feedback.textContent = active.signal.aborted ? '复核超时。' : '服务不可用、跨域受限或回复格式不符。可继续本地选片。';
    } finally {
      clearTimeout(timer);
      if (request === active) el('ask').disabled = false;
    }
  };
  el('model').disabled = el('export').disabled = el('similar').disabled = true;
  load(null);
})();
