// Optional macOS integration check. Launched by FileTests with a temporary loopback store.
const {chromium} = require('playwright-core');
const assert = require('node:assert/strict');
const fs = require('node:fs');
(async () => {
  const browser = await chromium.launch({channel:'chrome',headless:true});
  try {
    const page = await browser.newPage({httpCredentials:{username:'admin',password:'admin'}});
    page.setDefaultTimeout(6000);
    page.on('pageerror', error => console.error(error.message));
    await page.goto(process.env.HOMEPAD_FIXTURE_URL);
    await page.locator('[data-tab="files"]').click();
    await page.fill('#fileCode',process.env.HOMEPAD_FIXTURE_CODE);
    await page.click('#unlockFiles button');
    await page.waitForSelector('#browser');
    page.once('dialog', d => d.accept('Browser'));
    await page.click('[data-act="mkdir"]');
    await page.getByText('Browser',{exact:true}).click();
    await page.waitForSelector('#fCrumbs a:nth-of-type(2)');
    const buffer = Buffer.alloc(1024*1024+9,77);
    const name = 'Résumé & + #.txt';
    await page.setInputFiles('#fPick',{name,mimeType:'text/plain',buffer});
    const [download] = await Promise.all([page.waitForEvent('download'),page.getByText(name).click()]);
    assert.equal(download.suggestedFilename(), name);
    assert.deepEqual(fs.readFileSync(await download.path()),buffer);
    page.once('dialog', d => d.accept('renamed.txt'));
    await page.click('[data-act="rename"]');
    await page.getByText('renamed.txt').waitFor();
    page.once('dialog', d => d.dismiss());
    await page.click('[data-act="delete"]');
    await page.getByText('renamed.txt').waitFor();
    page.once('dialog', d => d.accept());
    await page.click('[data-act="delete"]');
    await page.getByText('This folder is empty.').waitFor();
    await page.click('[data-act="lock"]');
    assert.ok(await page.locator('#unlockFiles').isVisible());
    console.log('Browser file round trip passed');
  } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exitCode=1});
