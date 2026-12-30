const frames = sampleFrames;
const rounds = sampleRounds;
const byId = id => document.getElementById(id);
const tabs = Array.from(document.querySelectorAll('[data-tab]'));
let current = 0;
function display(index) {
  current = index;
  tabs.forEach((tab, i) => {
    tab.setAttribute('aria-pressed', String(i === index));
    byId(tab.dataset.tab).hidden = i !== index;
  });
  byId('next').textContent = tabs[(index + 1) % tabs.length].textContent + '  →';
  window.scrollTo(0, 0);
}
tabs.forEach((tab, index) => tab.onclick = () => { location.hash = tab.dataset.tab; display(index); });
byId('next').onclick = () => tabs[(current + 1) % tabs.length].click();

const best = frames.findIndex(frame => frame.rating >= 4);
let selected = best;
const frameButtons = frames.map((frame, index) => {
  const button = document.createElement('button');
  const label = ['备选','推荐','待复核'][index];
  const description = ['侧身望向海面','转身微笑','转身时被发丝遮挡'][index];
  button.className = 'frame';
  button.style.setProperty('--pos', index * 50 + '%');
  button.innerHTML = '<span class="shot" role="img" aria-label="' + description + '"><span class="stamp">' +
    frame.time + '</span><span class="picked">✓ 已选</span></span>' +
    '<span class="cap"><b>0' + (index + 1) + ' · ' + label + '</b><span>建议 ' + frame.rating + ' 星</span></span>' +
    '<span class="caption">' + frame.reason + '</span>';
  button.onclick = () => pick(index);
  byId('frames').append(button);
  return button;
});
function pick(index) {
  selected = index;
  frameButtons.forEach((button,i) => button.setAttribute('aria-pressed', String(i === index)));
  byId('choice').textContent = (selected === best ? '推荐保留' : '手动保留') + ' 0' + (index+1) + '　·　' + frames[index].style;
  byId('why').textContent = ['保留侧脸的瞬间。按你的选择写入 5 星与调色参数。',
    '这帧在合格候选中综合得分最高，写入 5 星与调色参数。',
    '已覆盖人脸质量提示。按你的选择写入 5 星与调色参数。'][index];
  byId('reset').disabled = selected === best;
}
byId('reset').onclick = () => pick(best);
function saveFile(filename, data, type) {
  const url = URL.createObjectURL(new Blob([data], { type }));
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  document.body.append(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 2000);
}
byId('xmp').onclick = () => saveFile('frame-00' + (selected+1) + '.xmp', frames[selected].xml, 'application/rdf+xml');
pick(best);

const output = byId('exportSize');
const source = byId('srcSize');
const missing = byId('missing');
const presets = document.querySelectorAll('[data-size]');
function decision(out, src) {
  if (out >= 1400) return ['保留当前导出', '短边已达到 1,400 像素的目标。'];
  if (src === null) return ['先查找源图', '仅凭导出尺寸还不能判断是否丢失了细节。'];
  if (src > out + 80) return ['复查高分辨率源图', '源图短边多出 ' + (src - out) + ' 像素。先确认画面一致，再从原文件重新导出。'];
  if (out < 1000) return ['考虑重新生成', '导出图短边不足 1,000 像素，现有源图也没有足够的分辨率余量。'];
  return ['保留原生尺寸', '现有源图没有足够的额外细节，无需为了达到门槛再次放大。'];
}
function compare() {
  source.disabled = missing.checked;
  const valid = output.validity.valid && (missing.checked || source.validity.valid);
  const out = output.valueAsNumber;
  const src = missing.checked ? null : source.valueAsNumber;
  const result = valid ? decision(out, src) : ['检查输入', '短边必须是 1 到 99,999 之间的整数。'];
  byId('verdict').textContent = result[0];
  byId('reason').textContent = result[1];
  presets.forEach(button => button.setAttribute('aria-pressed', String(button.dataset.size === out + ',' + src)));
  const scale = valid ? Math.max(1400, out, src||0) : 1;
  byId('barOut').style.width = valid ? 100*out/scale+'%' : '0%';
  byId('barSrc').style.width = valid ? 100*(src||0)/scale+'%' : '0%';
  byId('outLabel').textContent = valid ? out+' px' : '—';
  byId('srcLabel').textContent = valid && src ? src+' px' : '—';
}
presets.forEach(button => button.onclick = () => {
  [output.value,source.value] = button.dataset.size.split(',');
  missing.checked = false;
  compare();
});
[output, source, missing].forEach(input => input.oninput = compare);
compare();

const routeName = {primary:'主路',backup:'备路'};
const buttons = rounds.map((round,index) => {
  const button = document.createElement('button');
  const timeout = round.primary_rc_1 === '28';
  button.innerHTML = '<span>第 ' + round.round + ' 轮</span><span class="' +
    (timeout ? 'warn' : 'ok') + '">' + (timeout ? '超时' : '正常') +
    '</span><b>' + routeName[round.download_route] + '</b>';
  button.onclick = () => inspectRound(index);
  byId('timeline').append(button);
  return button;
});
function inspectRound(index) {
  const r = rounds[index];
  const n = Number(r.round);
  const state = routeName[r.active];
  buttons.forEach((button,i) => button.setAttribute('aria-pressed', String(i===index)));
  byId('round').textContent = '第 ' + n + ' 轮 · 主路探测 HTTP ' + r.primary_http_1 + ' / ' + r.primary_http_2;
  byId('path').textContent = '默认' + state + '，本次走' + routeName[r.download_route];
  let reason = '两条路径均正常，使用默认主路。';
  if (n===3 || n===4) reason = '主路连续 ' + (n-2) + ' 轮超时。新下载立即改走备路，默认设置暂时保留。';
  if (n===5 || n===6) reason = '已达到连续三轮失败的阈值，默认路径切到备路。';
  if (n===7 || n===8) reason = '主路恢复了 ' + (n-6) + ' 轮。继续观察，避免短暂恢复引起反复切换。';
  if (n===9) reason = '主路连续三轮探测成功，重新设为默认路径。';
  byId('explain').textContent = reason;
  byId('transfer').textContent = 'HTTP ' + r.http + '  ·  ' + Number(r.bytes).toLocaleString('en-US') + ' B  ·  ' + r.seconds + ' s';
}
inspectRound(2);


// Interactive explanation. No provider calls or recipient information.
const scenarios = document.querySelectorAll('[data-mode]');
let mode = 'dual';
let playback;
function renderDelivery(step) {
  const unknown = mode === 'uncertain';
  const partial = mode === 'partial';
  const events = [
    ['两个入口同时启动', '定时任务和外部触发器，都尝试领取同一天的发送资格。', 'ok'],
    unknown
      ? ['无法确认当天的标签', '写入冲突，读回超时。当前任务停止，等待人工核对。', 'warn']
      : ['只有一个任务拿到资格', '先创建日期标签的任务继续，另一个确认标签已存在后退出。', 'ok'],
    unknown
      ? ['跳过内容生成', '没有确认发送资格，天气和文案接口都不调用。', 'skip']
      : ['只生成一份内容', '合并两地天气、日期计数和 AI 英文短笺，固定同一份消息。', 'ok'],
    unknown
      ? ['本任务未发送', '先确认另一个任务有没有发出消息。', 'skip']
      : partial
        ? ['第一端已受理，第二端失败', '保留第一端回执，记录第二端失败，不自动重发整批。', 'warn']
        : ['两端分别受理', '同一份消息分别提交给两个收件人，记录每次接口结果。', 'ok']
  ];
  const list = byId('events');
  list.replaceChildren();
  events.forEach(([title, text, state], index) => {
    const item = document.createElement('li');
    item.dataset.state = index < step ? state : 'pending';
    const mark = document.createElement('span');
    mark.className = 'mark';
    mark.textContent = index >= step ? index+1 : {ok:'✓',warn:'!',skip:'–'}[state];
    const message = document.createElement('div');
    const name = document.createElement('b');
    name.textContent = title;
    const description = document.createElement('p');
    description.textContent = text;
    message.append(name,description);
    item.append(mark,message);
    list.append(item);
  });
  const complete = step === 4;
  const waiting = !complete || unknown;
  const a = byId('aStatus'), b = byId('bStatus');
  const empty = complete ? '未提交' : '等待中';
  a.textContent = '收件人 A · ' + (waiting ? empty : '已受理');
  b.textContent = '收件人 B · ' + (waiting ? empty : partial ? '失败' : '已受理');
  a.className = waiting ? '' : 'ok';
  b.className = waiting ? '' : partial ? 'warn' : 'ok';
  document.querySelector('.weather').style.opacity = step < 3 || unknown ? '.42' : '1';
  byId('runResult').textContent = complete
    ? (unknown ? '本任务停止 · 0 次提交' : partial ? '部分成功 · 需核对' : '生成 1 次 · 受理 2 次')
    : '模拟中 · ' + step + ' / 4';
  byId('play').textContent = complete ? '重播流程 ↻' : '显示结果 →';
}
function showScenario(value) {
  clearInterval(playback);
  playback = null;
  mode = value;
  scenarios.forEach(btn => btn.setAttribute('aria-pressed',String(btn.dataset.mode === mode)));
  renderDelivery(4);
}
scenarios.forEach(btn => btn.onclick = () => showScenario(btn.dataset.mode));
byId('play').onclick = () => {
  if (playback || matchMedia('(prefers-reduced-motion: reduce)').matches) {
    showScenario(mode);
    return;
  }
  let step = 1;
  renderDelivery(step);
  playback = setInterval(() => {
    step += 1;
    if (step === 4) showScenario(mode);
    else renderDelivery(step);
  }, 850);
};
showScenario('dual');
function followHash() {
  const index = tabs.findIndex(tab => tab.dataset.tab === location.hash.slice(1));
  display(Math.max(0,index));
}
window.addEventListener('hashchange',followHash);
followHash();
