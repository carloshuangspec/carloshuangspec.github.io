const byId = id => document.getElementById(id);
const tabs = Array.from(document.querySelectorAll('[data-tab]'));
let current = 0;
function display(index) {
  current = index;
  document.title = tabs[index].textContent + " · Carlos";
  tabs.forEach((tab, i) => {
    tab.setAttribute('aria-pressed', String(i === index));
    byId(tab.dataset.tab).hidden = i !== index;
  });
  byId('next').textContent = tabs[(index + 1) % tabs.length].textContent + '  →';
  window.scrollTo(0, 0);
}
tabs.forEach(tab => tab.onclick = () => { location.hash = tab.dataset.tab; });
byId('next').onclick = () => tabs[(current + 1) % tabs.length].click();

async function copyText(text, region, status) {
  const before = region.textContent;
  try {
    await navigator.clipboard.writeText(text);
    if (region.textContent === before) status.textContent = '已复制，可以粘贴到微信。';
  } catch {
    if (region.textContent !== before || !region.getClientRects().length) return;
    const range = document.createRange();
    range.selectNodeContents(region);
    const selection = window.getSelection();
    selection.removeAllRanges();
    selection.addRange(range);
    status.textContent = '已选中文字，请手动复制。';
  }
}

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
      : ['只生成一份内容', '汇总天气和 AI 简报，两次提交共用同一份内容。', 'ok'],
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
  if (index < 0 && location.hash) history.replaceState(null, '', '#burst');
  display(Math.max(0,index));
}
window.addEventListener('hashchange',followHash);
followHash();
