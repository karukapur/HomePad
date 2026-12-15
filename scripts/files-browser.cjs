// Optional macOS integration check. Launched by FileTests with a temporary loopback store.
const {chromium} = require('playwright-core');
const assert = require('node:assert/strict');
const fs = require('node:fs');
(async () => {
  const browser = await chromium.launch({channel:'chrome',headless:true});
  try {
    const page = await browser.newPage({httpCredentials:{username:'admin',password:process.env.HOMEPAD_FIXTURE_PASSWORD}});
    page.setDefaultTimeout(6000);
    page.on('pageerror', error => console.error(error.message));
    await page.goto(process.env.HOMEPAD_FIXTURE_URL);
    if (!process.env.HP_DOWNLOAD_ONLY) {
      await page.click('[data-tab="catalogue"]');
      await page.getByText('Personal NAS',{exact:true}).waitFor();
      assert.equal(await page.locator('#modApps article:has(a)').count(),6);
      await page.selectOption('#catalogueFilter','Unsupported');
      await page.getByText('Jellyfin',{exact:true}).waitFor();
      assert.equal(await page.locator('#modApps a').count(),0);
      await page.selectOption('#catalogueFilter','supported');
      await page.fill('#catalogueSearch','python');
      await page.getByRole('link',{name:'Open MicroPython'}).click();
      await page.fill('#scriptCode',process.env.HOMEPAD_FIXTURE_CODE);
      await page.click('#scriptLogin button');
      await page.waitForSelector('#scriptError:has-text("Check")');
      await page.fill('#scriptCode',process.env.HOMEPAD_SCRIPT_CODE);
      await page.click('#scriptLogin button');
      await page.fill('#source', "print(status['model'], 6 * 7)");
      await page.click('#runScript');
      await page.waitForSelector('#scriptOutput:has-text("Test 42")',{timeout:12000});
      await page.selectOption('#language','command');
      await page.selectOption('#cadence','1');
      await page.click('#runScript');
      await page.waitForSelector('#scriptOutput:has-text("Dashboard up")');
      for (const width of [390,768,1440]) {
        await page.setViewportSize({width,height:900});
        assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth <= innerWidth), 'Scripts overflow at '+width);
      }
      await page.waitForSelector('#scriptHistory details:nth-child(2)',{timeout:70000});
      await page.click('#stopScript');
      await page.waitForSelector('#runScript');
      await page.click('#scriptLock');
    }
    await page.locator('[data-tab="files"]').click();
    await page.fill('#fileCode',process.env.HOMEPAD_FIXTURE_CODE);
    await page.click('#unlockFiles button');
    await page.waitForSelector('#browser');
    page.once('dialog', d => d.accept('Browser'));
    await page.click('[data-act="mkdir"]');
    await page.getByText('Browser',{exact:true}).click();
    await page.waitForSelector('#fCrumbs a:nth-of-type(2)');
    const buffer = Buffer.alloc(16*1024*1024+9,77);
    const name = 'Résumé & + #.txt';
    // Hold the post-upload directory refresh while the progress text contains the name.
    let release;
    const gate = new Promise(resolve => { release = resolve; });
    await page.route('**/api/files/list?*', async route => {
      await gate;
      await route.continue();
    }, {times:1});
    await page.setInputFiles('#fPick',{name,mimeType:'text/plain',buffer});
    const oldTarget = page.getByText(name);
    try {
      await oldTarget.waitFor();
      assert.equal(await oldTarget.getAttribute('id'),'fStatus');
      await oldTarget.click();
      console.log('Old download selector clicked upload progress before ticket creation');
    } finally { release(); }
    const file = page.locator('[data-act="download"]').filter({hasText:name});
    for (let i=0;i<3;i++) {
      const start = Date.now();
      const [download] = await Promise.all([page.waitForEvent('download'),file.click()]);
      assert.equal(download.suggestedFilename(), name);
      assert.deepEqual(fs.readFileSync(await download.path()),buffer);
      console.log('Download matched',buffer.length,'bytes in',Date.now()-start,'ms');
    }
    if (process.env.HP_DOWNLOAD_ONLY) return;
    page.once('dialog', d => d.accept('renamed.txt'));
    await page.click('[data-act="rename"]');
    await page.getByText('renamed.txt').waitFor();
    page.once('dialog', d => d.dismiss());
    await page.click('[data-act="delete"]');
    await page.getByText('renamed.txt').waitFor();
    page.once('dialog', d => d.accept());
    await page.click('[data-act="delete"]');
    await page.getByText('This folder is empty.').waitFor();
    // Two seconds of silent 8 kHz mono PCM, decoded by Chrome.
    const wav = Buffer.alloc(32044);
    wav.write('RIFF'); wav.writeUInt32LE(32036,4); wav.write('WAVEfmt ',8);
    wav.writeUInt32LE(16,16); wav.writeUInt16LE(1,20); wav.writeUInt16LE(1,22);
    wav.writeUInt32LE(8000,24); wav.writeUInt32LE(16000,28); wav.writeUInt16LE(2,32);
    wav.writeUInt16LE(16,34); wav.write('data',36); wav.writeUInt32LE(32000,40);
    await page.setInputFiles('#fPick',{name:'sample.wav',mimeType:'audio/wav',buffer:wav});
    await page.click('[data-act="play"]');
    await page.waitForFunction(()=>document.querySelector('#player audio')?.duration===2);
    await page.locator('#player audio').evaluate(async el=>{
      el.currentTime=1;
      await el.play();
    });
    await page.waitForFunction(()=>document.querySelector('#player audio').currentTime>1.1);
    await page.click('#closePlayer');
    assert.ok(await page.locator('#player').isHidden());
    if (process.env.HOMEPAD_TEST_MP4) {
      await page.setInputFiles('#fPick',{name:'sample.mp4',mimeType:'video/mp4',buffer:fs.readFileSync(process.env.HOMEPAD_TEST_MP4)});
      await page.getByRole('button',{name:'Play sample.mp4'}).click();
      await page.waitForFunction(()=>document.querySelector('#player video')?.videoWidth>0);
      await page.locator('#player video').evaluate(async el=>{ el.currentTime=1; await el.play(); });
      await page.waitForFunction(()=>document.querySelector('#player video').currentTime>1.1);
      await page.click('#closePlayer');
    }
    const folder = fs.mkdtempSync(require('node:path').join(require('node:os').tmpdir(),'hp-example-'));
    try {
      fs.mkdirSync(folder+'/assets');
      fs.writeFileSync(folder+'/index.html','<title>Hosted</title><script src="assets/app.js"></script>');
      fs.writeFileSync(folder+'/assets/app.js','document.title="Script loaded"');
      await page.click('[data-tab="deploys"]');
      await page.waitForSelector('#siteForm:not([inert]) #pickSite');
      await page.setInputFiles('#siteFolder',folder);
      await page.getByText(/Uploaded to HomePad Files/).waitFor();
      await page.fill('#siteName','browser-demo');
      await page.fill('#sitePort',String(8100+Math.floor(Math.random()*400)));
      await page.click('#publishSite');
      page.once('dialog', d => d.accept());
      await page.click('[data-operation="start"]');
      const url = await page.locator('#depList a').getAttribute('href');
      const site = await browser.newPage();
      await site.goto(url);
      await site.waitForFunction(()=>document.title==='Script loaded');
      await page.click('[data-operation="stop"]');
      await page.waitForSelector('[data-operation="start"]');
      await page.click('[data-tab="files"]');
    } finally { fs.rmSync(folder,{recursive:true}); }
    await page.click('[data-act="lock"]');
    assert.ok(await page.locator('#unlockFiles').isVisible());
    console.log('Browser file round trip passed');
    await checkPrivateServices(page);
  } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exitCode=1});

// Use a synthetic image and service state. Never connect to a camera in this test.
async function checkPrivateServices(page) {
  const jpeg = await page.evaluate(() => {
    const canvas = document.createElement('canvas');
    canvas.width=640;
    canvas.height=480;
    return canvas.toDataURL('image/jpeg').split(',')[1];
  });
  await page.route('**/api/overview', route => route.fulfill({json:{
    status:{model:'Fixture',system:'Test',ips:['127.0.0.1'],metrics:{cores:4}},
    services:[],logs:[],catalogue:{secure:true,tunnel:true,camera:true,gguf:true}
  }}));
  await page.route('**/api/v1/camera', route => route.fulfill({json:{jpeg,faces:0}}));
  await page.emulateMedia({colorScheme:'dark'});
  await page.setViewportSize({width:347,height:659});
  await page.goto(process.env.HOMEPAD_FIXTURE_URL + '#private');
  await page.reload();
  await page.waitForSelector('#camCode');
  const toggle = page.locator('#themeToggle');
  assert.equal(await toggle.getAttribute('aria-label'),'Switch to light mode');
  await toggle.click();
  assert.equal(await toggle.getAttribute('aria-label'),'Switch to dark mode');
  await page.reload();
  assert.equal(await page.locator('html').getAttribute('data-skin'),'homedroid-light');
  await page.click('#navToggle');
  await page.selectOption('#theme','midnight');
  await page.click('#navClose');
  await toggle.click();
  await toggle.click();
  assert.equal(await page.locator('html').getAttribute('data-skin'),'midnight');
  await page.click('#camStart');
  assert.match(await page.textContent('#camFaces'),/16-character/);
  await page.fill('#camCode','1234567890123456');
  await page.click('#camStart');
  await page.waitForFunction(()=>document.querySelector('#camImage').naturalWidth===640);
  assert.equal(await page.textContent('#cameraBadge'),'Live');
  for (const width of [320,347,390,768,1024]) {
    await page.setViewportSize({width,height:659});
    const layout = await page.evaluate(()=>{
      const cards=[...document.querySelectorAll('.privateCards .card')].map(el=>el.getBoundingClientRect()).filter(r=>r.height);
      return {
        fits:document.documentElement.scrollWidth<=innerWidth,
        gap:Math.min(...cards.slice(1).map((r,i)=>r.top-cards[i].bottom)),
        visible:document.querySelector('#camImage').getBoundingClientRect().bottom<=innerHeight
      };
    });
    assert.ok(layout.fits && layout.visible && layout.gap>=15, JSON.stringify({width,layout}));
  }
  await page.click('#camStop');
  assert.equal(await page.inputValue('#camCode'),'');
  assert.equal(await page.locator('#camImage').getAttribute('src'),null);
  console.log('Private services layout, camera and theme passed');
}
