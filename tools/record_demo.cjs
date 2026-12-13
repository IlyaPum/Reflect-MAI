// Usage: node tools/record_demo.cjs /path/to/photo.jpg /path/to/output.mp4
// Serve the repository root first: python -m http.server 8765
const { execFileSync } = require('node:child_process');
const { existsSync, mkdirSync, mkdtempSync, rmSync, symlinkSync } = require('node:fs');
const { tmpdir } = require('node:os');
const path = require('node:path');
const playwrightHome = path.join(tmpdir(), 'reflect-playwright');
const videoEncoder = path.join(playwrightHome, 'ffmpeg-1011', 'ffmpeg-linux');
if (!process.env.PLAYWRIGHT_BROWSERS_PATH && existsSync('/usr/bin/ffmpeg')) {
  mkdirSync(path.dirname(videoEncoder), { recursive: true });
  if (!existsSync(videoEncoder)) symlinkSync('/usr/bin/ffmpeg', videoEncoder);
  process.env.PLAYWRIGHT_BROWSERS_PATH = playwrightHome;
}
const { chromium } = require('playwright');

const imagePath = process.argv[2];
const outputPath = process.argv[3];
if (!imagePath || !outputPath) {
  console.error('Usage: node tools/record_demo.cjs photo.jpg output.mp4');
  process.exit(2);
}

(async () => {
  const temp = mkdtempSync(path.join(tmpdir(), 'reflect-video-'));
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM || '/usr/bin/chromium',
    headless: true,
    args: ['--no-sandbox'],
  });
  const context = await browser.newContext({
    viewport: { width: 393, height: 852 },
    deviceScaleFactor: 1,
    recordVideo: { dir: temp, size: { width: 393, height: 852 } },
  });
  const page = await context.newPage();
  await page.goto(process.env.DEMO_URL || 'http://127.0.0.1:8765/docs/demo/');
  await page.waitForTimeout(1600);
  await page.locator('#open-map').click();
  await page.waitForTimeout(2200);
  await page.locator('#photo-action').click();
  await page.waitForTimeout(1800);
  await page.locator('#photo-input').setInputFiles(imagePath);
  await page.waitForFunction(() => document.getElementById('map-title').textContent === 'Третий корпус МАИ');
  await page.waitForTimeout(2200);
  await context.close();
  const webmPath = await page.video().path();
  execFileSync('ffmpeg', ['-y', '-i', webmPath, '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', outputPath], { stdio: 'ignore' });
  await browser.close();
  rmSync(temp, { recursive: true, force: true });
  console.log(outputPath);
})().catch(error => { console.error(error); process.exit(1); });
