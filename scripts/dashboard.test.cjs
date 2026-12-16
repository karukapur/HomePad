// Adapted 2026-12-13 from Homedroid dashboard-prefs.test.cjs, GPL-3.0
'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const html = fs.readFileSync('PadDock/Core/Dashboard/dashboard.html', 'utf8');
const cssOf = id => { const m = new RegExp(`(?:^|[\\n,]\\s*)(?::root, )?\\[data-skin="${id}"\\] \\{ ([^}]*)\\}`).exec(html.split('</style>')[0]); return m && Object.fromEntries([...m[1].matchAll(/(--)?([\w-]+): ([^;]+);/g)].map(x => [x[2], x[3].trim()])); };
test('all selectable themes include the required tokens', () => {
  const skins = JSON.parse(html.match(/const skin of (\[.*?\])/)[1].replaceAll("'",'"'));
  assert.equal(new Set(skins).size,15);
  for (const id of skins) {
    const s = {id};
    const t = cssOf(s.id); assert.ok(t, 'css for ' + s.id);
    for (const k of ['bg', 'surface', 'surface-2', 'line', 'line-2', 'text', 'text-2', 'muted', 'accent', 'on-accent', 'ok', 'warn', 'bad', 'on-danger', 'code', 'term-bg', 'term-fg', 'color-scheme']) assert.ok(t[k], `${s.id} --${k}`);
  }
});
test('dashboard scripts render and clear stale service state on disconnect', async () => {
  const nodes = {};
  const node = name => nodes[name] ??= {add(){},setAttribute(k,v){this[k]=v},getAttribute(k){return this[k]},removeAttribute(k){delete this[k]},replaceChildren(){this.innerHTML=''}};
  const context = vm.createContext({
    document:{querySelector:node,querySelectorAll:()=>[],documentElement:{dataset:{}},body:{classList:{toggle(){}}}},
    getComputedStyle:el=>({colorScheme:el.dataset.skin.endsWith('dark')?'dark':'light'}),
    localStorage:{getItem:()=>null,setItem(){}},matchMedia:()=>({matches:true}),Option:class {},window:{},
    location:{port:'8800'},AbortSignal,AbortController,TextDecoder,setTimeout(){},
    fetch:async()=>({ok:true,json:async()=>({status:{model:'iPad',system:'Test',ips:['10.1.1.1'],uptime:60,battery:null,thermal:'Fair',metrics:{cores:4}},services:[{name:'Dashboard',state:'running'}],logs:['Ready']})})
  });
  for (const [,script] of html.matchAll(/<script[^>]*>([\s\S]*?)<\/script>/g)) vm.runInContext(script, context);
  await new Promise(resolve=>setImmediate(resolve));
  assert.equal(node('#service').textContent,'Dashboard · running');
  assert.match(node('#stats').innerHTML,/Unavailable/);
  context.fetch=async()=>({ok:true,status:200,json:async()=>({entries:[
    {name:'<img src=x>',size:4,modified:0,dir:false},{name:'Pictures',dir:true,modified:0}
  ],readOnly:false,free:4096})});
  await vm.runInContext("loadFiles('')",context);
  assert.match(node('#fRows').innerHTML,/&lt;img src=x&gt;/);
  assert.ok(node('#fRows').innerHTML.indexOf('Pictures') < node('#fRows').innerHTML.indexOf('img src'));
  assert.match(node('#fRows').innerHTML,/data-act="delete"/);
  vm.runInContext("files.readOnly=true;drawFiles()",context);
  assert.doesNotMatch(node('#fRows').innerHTML,/data-act="delete"/);
  vm.runInContext("files.key='test'",context);
  node('#catalogueSearch').value = '';
  node('#catalogueFilter').value = 'all';
  vm.runInContext("catalogueState={files:'Read only',scripts:'Ready',sites:2,interval:1};drawCatalogue()",context);
  assert.match(node('#modApps').innerHTML,/2 running/);
  assert.match(node('#modApps').innerHTML,/Every 1 min/);
  for (const type of ['Emulated','Experimental','External integration','Unsupported']) {
    node('#catalogueFilter').value = type;
    vm.runInContext('drawCatalogue()', context);
    assert.match(node('#modApps').innerHTML,/Unavailable/);
    assert.doesNotMatch(node('#modApps').innerHTML,/<a /);
  }
  vm.runInContext("privateState({secure:true,database:'Read only'})",context);
  assert.equal(node('#dbTools').hidden,false);
  assert.equal(node('#dbWrites').disabled,true);
  vm.runInContext("privateState({secure:true,gguf:true,generate:true,database:'Read only'})",context);
  assert.equal(node('#ggTools').hidden,false);
  node('#ggCode').value='fixture';
  node('#ggPrompt').value='hello';
  const chunks = ['data: {"choices":[{"text":"<img', ' src=x>"}]}\n\ndata: [DONE]\n\n'];
  context.fetch=async()=>({ok:true,body:{getReader:()=>({read:async()=>chunks.length?
    {value:Buffer.from(chunks.shift())}:{done:true}})}});
  await node('#ggRun').onclick();
  assert.equal(node('#ggResult').textContent,'<img src=x>');
  node('#dbCode').value='fixture';
  context.fetch=async()=>({ok:false});
  await vm.runInContext('refresh()',context);
  assert.equal(node('#health').textContent,'Disconnected');
  assert.equal(node('#dbCode').value,'');
  assert.equal(node('#ggCode').value,'');
  assert.equal(node('#ggPrompt').value,'');
  assert.equal(node('#ggResult').textContent,'');
  assert.equal(node('#ggTools').hidden,true);
  assert.equal(node('#dbTools').hidden,true);
  assert.equal(node('#stats').innerHTML,'');
  assert.equal(node('#modApps').innerHTML,'');
  assert.equal(node('#fRows').innerHTML,'');
});
