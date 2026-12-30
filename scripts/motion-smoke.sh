#!/bin/sh
# 动效浏览器冒烟测试（需要已安装 agent-browser，且示例站运行在 BASE）。
# 用法：sh scripts/motion-smoke.sh [http://127.0.0.1:8080]
set -eu

BASE="${1:-http://127.0.0.1:8080}"

fail() { echo "motion-smoke FAIL: $1" >&2; exit 1; }

agent-browser open "$BASE/motion" >/tmp/cjxt-motion-smoke-open.log 2>&1
sleep 3

# 1) Tooltip enter / leave 过渡类
agent-browser eval "(() => { const t=document.querySelector('.el-tooltip-trigger'); const r=t.getBoundingClientRect(); t.dispatchEvent(new MouseEvent('mouseenter',{clientX:r.left+2,clientY:r.top+2,bubbles:true})); return 'ok'; })()" >/dev/null
sleep 0.05
agent-browser eval "(() => { const p=document.querySelector('.el-popper.is-dark'); return !!p && p.className.includes('el-fade-in-enter-active'); })()" | grep -q true || fail 'tooltip enter transition missing'
agent-browser eval "(() => { const t=document.querySelector('.el-tooltip-trigger'); const r=t.getBoundingClientRect(); t.dispatchEvent(new MouseEvent('mouseleave',{clientX:r.left+2,clientY:r.top+2,bubbles:true})); return 'ok'; })()" >/dev/null
sleep 0.25
agent-browser eval "(() => { const p=document.querySelector('.el-popper.is-dark'); return !!p && p.className.includes('el-fade-in-leave-active'); })()" | grep -q true || fail 'tooltip leave transition missing'

# 2) Dialog 打开 -> 关闭，检查 leave 节点
agent-browser eval "(() => { const b=[...document.querySelectorAll('.el-button')].find(x=>x.textContent.includes('打开 Dialog')); ui.send({type:'action', name:b.getAttribute('data-action-click'), params:{}, sessionId:ui.sessionId}); return 'ok'; })()" >/dev/null
sleep 0.35
agent-browser eval "!!document.querySelector('.el-dialog')" | grep -q true || fail 'dialog did not open'
agent-browser eval "(() => { const b=document.querySelector('.el-dialog__headerbtn'); ui.send({type:'action', name:b.getAttribute('data-action-click'), params:{}, sessionId:ui.sessionId}); return 'ok'; })()" >/dev/null
sleep 0.05
agent-browser eval "!!document.querySelector('.el-overlay-root.el-fade-in-leave-active')" | grep -q true || fail 'dialog leave transition missing'
sleep 0.4
agent-browser eval "!document.querySelector('.el-overlay-root')" | grep -q true || fail 'dialog leave node not removed'

# 3) Message 条目标记
agent-browser eval "(() => { const b=[...document.querySelectorAll('.el-button')].find(x=>x.textContent.trim()==='Message'); ui.send({type:'action', name:b.getAttribute('data-action-click'), params:{}, sessionId:ui.sessionId}); return 'ok'; })()" >/dev/null
sleep 0.3
agent-browser eval "(() => { const m=document.querySelector('.el-message'); return !!m && m.getAttribute('data-cjxt-leave') === 'fade'; })()" | grep -q true || fail 'message leave marker missing'


# 4) Popconfirm enter
agent-browser eval "(() => { const t=document.querySelector('.el-popconfirm-trigger'); t.click(); return 'ok'; })()" >/dev/null
sleep 0.05
agent-browser eval "(() => { const p=[...document.querySelectorAll('.el-popper')].find(x=>x.querySelector('.el-popconfirm')); return !!p && p.className.includes('el-fade-in-enter-active'); })()" | grep -q true || fail 'popconfirm enter transition missing'

# 5) Dropdown is-open transition
agent-browser eval "(() => { const b=[...document.querySelectorAll('.el-dropdown__trigger')].find(x=>x.textContent.includes('打开 Dropdown')); ui.send({type:'action', name:b.getAttribute('data-action-click'), params:{}, sessionId:ui.sessionId}); return 'ok'; })()" >/dev/null
sleep 0.3
agent-browser eval "!!document.querySelector('.el-dropdown__popper.is-open')" | grep -q true || fail 'dropdown is-open missing'

# 6) Notification leave marker
agent-browser eval "(() => { const b=[...document.querySelectorAll('.el-button')].find(x=>x.textContent.trim()==='Notification'); ui.send({type:'action', name:b.getAttribute('data-action-click'), params:{}, sessionId:ui.sessionId}); return 'ok'; })()" >/dev/null
sleep 0.3
agent-browser eval "(() => { const n=document.querySelector('.el-notification'); return !!n && n.getAttribute('data-cjxt-leave') === 'fade'; })()" | grep -q true || fail 'notification leave marker missing'


# 7) prefers-reduced-motion: reduce 时直接到终态
agent-browser set media light reduced-motion >/dev/null 2>&1
sleep 0.2
agent-browser eval "new Promise((resolve) => { const t=document.querySelector('.el-tooltip-trigger'); const r=t.getBoundingClientRect(); t.dispatchEvent(new MouseEvent('mouseenter',{clientX:r.left+2,clientY:r.top+2,bubbles:true})); setTimeout(() => { const p=document.querySelector('.el-popper.is-dark'); resolve(!!p && p.style.display === 'block' && !p.className.includes('el-fade-in-enter-active')); }, 50); })" | grep -q true || fail 'reduced-motion tooltip still animating'
agent-browser set media light >/dev/null 2>&1

echo "motion-smoke PASS"
