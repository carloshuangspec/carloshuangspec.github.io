// Local portrait workbench. Measurements refer only to the two generated sheets.
(() => {
  const studio = byId('studio');
  const canvas = byId('portrait');
  const view = canvas.getContext('2d', {alpha: false});
  const size = canvas.width;
  const still = document.createElement('canvas');
  still.width = still.height = size;
  const edit = still.getContext('2d', {willReadFrequently: true});
  const pilots = new Map();
  const scenes = ['落日沙丘', '冷光舱室', '霓虹夜色', '银盐黑白'];
  const dials = ['eyes', 'jaw', 'smile'];
  const moves = ['push', 'pull', 'slide'];
  const status = byId('studioStatus');
  const scrub = byId('playhead');
  const preview = byId('preview');
  const exportButton = byId('renderClip');
  const controls = studio.querySelectorAll('button, input');
  const canRecord = !!(window.MediaRecorder && canvas.captureStream);
  const seconds = 4;
  let recipe = {version: 1, pilot: 'a', look: 0, eyes: 0, jaw: 0, smile: 0, move: 'push'};
  let original, adjusted;
  let compareOriginal = false;
  let timer = 0;
  let recording;
  let ready = false;

  function validRecipe(value) {
    if (!value || typeof value !== 'object' || Array.isArray(value)) return false;
    return Object.keys(value).length === 7 && value.version === 1 &&
      ['a', 'b'].includes(value.pilot) && moves.includes(value.move) &&
      Number.isInteger(value.look) && value.look >= 0 && value.look < scenes.length &&
      dials.every(key => Number.isInteger(value[key]) && Math.abs(value[key]) <= 100);
  }

  // Sample the unchanged source on every edit so successive slider moves never
  // accumulate interpolation errors. Each local influence falls to zero at its edge.
  function shapePortrait() {
    const {eyes, jaw, smile, pilot, look} = recipe;
    if (!(eyes || jaw || smile)) return original;
    const output = new ImageData(new Uint8ClampedArray(original.data), size, size);
    const pixels = original.data;
    const dest = output.data;
    const [cx, eyeY, gap, mouthY] = pilot === 'a'
      ? [look === 0 ? 331 : 334, 227, 59, 362]
      : [315, 213, 66, 348];
    function falloff(x, y) {
      const weight = Math.max(0, 1 - x*x - y*y);
      return weight * weight;
    }
    for (let y = 130; y < 490; y++) {
      for (let x = 95; x < 540; x++) {
        const dx = x - cx;
        const ex = dx - Math.sign(dx) * gap;
        const eye = eyes * 0.0029 * falloff(ex / 59, (y - eyeY) / 44);
        const cheek = jaw * 0.00145 * falloff((Math.abs(dx) - 113) / 104, (y - 352) / 133);
        const lip = smile * 0.145 * falloff((Math.abs(dx) - 46) / 56, (y - mouthY) / 54);
        if (!eye && !cheek && !lip) continue;
        const sx = x - eye * ex - cheek * dx;
        const sy = y - eye * (y - eyeY) + lip;
        const ix = Math.floor(sx), iy = Math.floor(sy);
        const u = sx - ix, v = sy - iy;
        const top = 4 * (iy * size + ix), bottom = top + 4 * size;
        const target = 4 * (y * size + x);
        for (let c = 0; c < 3; c++) {
          const a = pixels[top+c] * (1-u) + pixels[top+4+c] * u;
          const b = pixels[bottom+c] * (1-u) + pixels[bottom+4+c] * u;
          dest[target+c] = a * (1-v) + b * v;
        }
      }
    }
    return output;
  }

  function draw(time) {
    const t = (1 - Math.cos(Math.PI * time / seconds)) / 2;
    const slide = recipe.move === 'slide';
    const zoom = slide ? 1.17 : 1 + 0.24 * (recipe.move === 'push' ? t : 1-t);
    const side = size / zoom;
    const x = (size-side) * (slide ? t : 0.5);
    const y = (size-side) * 0.38;
    view.drawImage(still, x, y, side, side, 0, 0, size, size);
    scrub.value = time;
    byId('filmTime').textContent = time.toFixed(2) + ' / 4 s';
  }

  function stop() {
    cancelAnimationFrame(timer);
    timer = 0;
    preview.textContent = '▶';
    preview.setAttribute('aria-label', '播放预览');
  }

  function play() {
    const start = performance.now();
    const from = Number(scrub.value) >= seconds ? 0 : Number(scrub.value);
    preview.textContent = 'Ⅱ';
    preview.setAttribute('aria-label', '暂停预览');
    function tick(now) {
      const t = Math.min(seconds, from + Math.max(0, now - start) / 1000);
      draw(t);
      if (t < seconds) timer = requestAnimationFrame(tick);
      else {
        stop();
        if (recording) recording.recorder.stop();
      }
    }
    tick(start);
  }

  function displayStill() {
    edit.putImageData(compareOriginal ? original : adjusted, 0, 0);
    byId('original').setAttribute('aria-pressed', String(compareOriginal));
    byId('original').textContent = compareOriginal ? '看调整' : '看原图';
    draw(Number(scrub.value));
  }

  function applyChanges() {
    stop();
    compareOriginal = false;
    for (const key of dials) {
      byId(key).value = recipe[key];
      studio.querySelector('output[for="' + key + '"]').value = recipe[key] > 0 ? '+' + recipe[key] : recipe[key];
    }
    adjusted = shapePortrait();
    displayStill();
  }

  function selectShot() {
    const {pilot, look} = recipe;
    const sheet = pilots.get(pilot);
    // Leave a narrow inset around each quadrant to exclude adjacent frames.
    const tile = sheet.naturalWidth / 2;
    edit.drawImage(sheet, (look%2)*tile+2, Math.floor(look/2)*tile+2,
      tile-4, tile-4, 0, 0, size, size);
    original = edit.getImageData(0, 0, size, size);
    byId('looks').style.setProperty('--sheet', 'url("pilot-' + pilot + '.webp")');
    byId('take').textContent = pilot.toUpperCase() + '0' + (look+1) + ' · ' + scenes[look];
    canvas.setAttribute('aria-label', '虚构角色 ' + pilot.toUpperCase() + ' · ' + scenes[look]);
    for (const key of ['pilot', 'look', 'move']) {
      studio.querySelectorAll('[data-' + key + ']').forEach(button => {
        button.setAttribute('aria-pressed', String(button.dataset[key] === String(recipe[key])));
      });
    }
    scrub.value = 0;
    applyChanges();
  }

  function enableControls(enabled) {
    controls.forEach(control => control.disabled = !enabled);
    if (!canRecord) exportButton.hidden = true;
  }

  async function loadSheets() {
    if (ready || studio.hidden) return;
    ready = true;
    status.textContent = '正在读取两组样片…';
    try {
      await Promise.all(['a', 'b'].map(async pilot => {
        const image = new Image();
        image.src = 'pilot-' + pilot + '.webp';
        await image.decode();
        pilots.set(pilot, image);
      }));
      selectShot();
      enableControls(true);
      status.textContent = canRecord ? '' : '此浏览器可预览和交换配方，暂不支持录制短片。';
    } catch {
      ready = false;
      status.textContent = '样片读取失败，请重新打开影像工坊。';
    }
  }

  function abortClip() {
    stop();
    if (!recording) return;
    recording.cancelled = true;
    if (recording.recorder.state !== 'inactive') recording.recorder.stop();
  }

  function renderClip() {
    stop();
    compareOriginal = false;
    scrub.value = 0;
    displayStill();
    let stream;
    try {
      stream = canvas.captureStream(30);
      const type = ['video/webm;codecs=vp9', 'video/webm', 'video/mp4'].find(t => MediaRecorder.isTypeSupported(t));
      const recorder = new MediaRecorder(stream, type ? {mimeType:type} : {});
      const chunks = [];
      const job = {recorder, cancelled: false};
      recording = job;
      recorder.ondataavailable = event => {
        if (event.data.size) chunks.push(event.data);
      };
      recorder.onerror = abortClip;
      recorder.onstop = () => {
        stream.getTracks().forEach(track => track.stop());
        recording = null;
        enableControls(true);
        if (job.cancelled || !chunks.length) {
          status.textContent = '录制已中断。请保持页面可见再导出。';
          return;
        }
        const mime = chunks[0].type || recorder.mimeType;
        const extension = mime.includes('mp4') ? 'mp4' : 'webm';
        saveFile('atelier-' + recipe.pilot + (recipe.look+1) + '.' + extension, new Blob(chunks, {type:mime}), mime);
        status.textContent = '短片已生成 · ' + extension.toUpperCase() + ' · 624 × 624';
      };
      recorder.start();
      enableControls(false);
      status.textContent = '正在本地录制，请保持此页面可见…';
      play();
    } catch {
      if (stream) stream.getTracks().forEach(track => track.stop());
      recording = null;
      enableControls(true);
      status.textContent = '浏览器无法录制。仍可预览或导出配方。';
    }
  }

  scenes.forEach((name, index) => {
    const button = document.createElement('button');
    button.textContent = name;
    button.dataset.look = index;
    button.style.setProperty('--x', index % 2 ? '99.7%' : '0.3%');
    button.style.setProperty('--y', index < 2 ? '7%' : '92%');
    byId('looks').append(button);
  });
  enableControls(false);
  for (const key of ['pilot','look','move']) {
    studio.querySelectorAll('[data-' + key + ']').forEach(button => {
      button.onclick = () => {
        recipe[key] = key === 'look' ? Number(button.dataset.look) : button.dataset[key];
        status.textContent = '';
        selectShot();
        if (key === 'move') play();
      };
    });
  }
  for (const key of dials) {
    byId(key).oninput = event => {
      recipe[key] = Number(event.target.value);
      status.textContent = '';
      applyChanges();
    };
  }
  byId('neutral').onclick = () => {
    dials.forEach(key => recipe[key] = 0);
    applyChanges();
  };
  byId('original').onclick = () => {
    stop();
    compareOriginal = !compareOriginal;
    displayStill();
  };
  scrub.oninput = () => { stop(); draw(Number(scrub.value)); };
  preview.onclick = () => timer ? stop() : play();
  exportButton.onclick = renderClip;
  // Standalone prompt variants for re-use, not private generation logs.
  byId('prompts').onclick = () => {
    const character = recipe.pilot === 'a'
      ? '30-year-old East Asian woman with a dark, short bob'
      : '33-year-old Black man with close-cropped hair and subtle stubble';
    const concept = 'Square cinematic head-and-shoulders portrait of a fictional space pilot, a ' +
      character + '. Ivory flight suit with burnt orange collar. Centered, front-facing, both eyes open, ' +
      'natural skin texture, relaxed expression. No helmet, text or logos. ';
    const lighting = [
      'Orange desert at sunset, warm golden rim light.',
      'Space station corridor with cyan strip lights and cool reflections.',
      'Night city bokeh with vivid magenta and cobalt lighting.',
      'Soft daylight against a pale grey sky, monochrome film grain.'
    ];
    const prompts = lighting.map((light, i) => scenes[i] + '\n' + concept + light);
    saveFile('pilot-' + recipe.pilot + '-prompts.txt', prompts.join('\n\n'), 'text/plain;charset=utf-8');
  };
  byId('saveRecipe').onclick = () => saveFile('atelier-v1.json', JSON.stringify(recipe, null, 2), 'application/json');
  byId('loadRecipe').onclick = () => byId('recipeFile').click();
  byId('recipeFile').onchange = async event => {
    const file = event.target.files[0];
    if (!file) return;
    event.target.value = '';
    try {
      if (file.size > 4096) throw new Error();
      const data = JSON.parse(await file.text());
      if (!validRecipe(data) || recording) throw new Error();
      recipe = data;
      selectShot();
      status.textContent = '已恢复镜头设置。点播放预览。';
    } catch {
      status.textContent = '请选择本页导出的有效 v1 配方（不超过 4 KB）。';
    }
  };
  document.addEventListener('portfoliochange', () => studio.hidden ? abortClip() : loadSheets());
  document.addEventListener('visibilitychange', () => { if (document.hidden) abortClip(); });
  loadSheets();
})();
