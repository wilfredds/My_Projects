/**
 * Installing the app on a phone: the manifest and icons a browser fetches
 * (without anyone's login), that Chrome itself finds the app installable, that
 * each shop's install is its own app, and the card that tells the owner how.
 */
import { test, expect } from './fixtures';
import { t, db, loginAsOwner } from './helpers';
import { FRESH_PORT } from './env';

/** Width and height from a PNG's header. */
function pngSize(body: Buffer): [number, number] {
  expect(body.subarray(1, 4).toString('latin1')).toBe('PNG');
  return [body.readUInt32BE(16), body.readUInt32BE(20)];
}

// A real PNG (2×2) to stand in for an uploaded logo.
const LOGO =
  'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAFklEQVR4nGP8z8DwnwEJMCFzMAQwAADh9AT+GmEmLAAAAABJRU5ErkJggg==';

test('the manifest and icons are served without a login, in the shop’s name', async ({ request }) => {
  const shop = await db.shopSetting.findUniqueOrThrow({ where: { id: 'shop' } });

  const response = await request.get('/manifest.webmanifest', { maxRedirects: 0 });
  expect(response.status()).toBe(200);
  expect(response.headers()['content-type']).toContain('application/manifest+json');
  const manifest = await response.json();
  expect(manifest.name).toBe(shop.name);
  expect(manifest.display).toBe('standalone');
  expect(manifest.start_url).toBe('/dashboard');

  for (const icon of manifest.icons as { src: string; sizes: string }[]) {
    const image = await request.get(icon.src, { maxRedirects: 0 });
    expect(image.status(), icon.src).toBe(200);
    expect(image.headers()['content-type']).toBe('image/png');
    const [w, h] = pngSize(await image.body());
    expect(`${w}x${h}`).toBe(icon.sizes);
  }

  const apple = await request.get('/icons/apple.png');
  expect(pngSize(await apple.body())).toEqual([180, 180]);
  expect((await request.get('/icons/other.png')).status()).toBe(404);
});

test('Chrome finds the app installable from the login page', async ({ page, context }) => {
  await page.goto('/login');
  await expect(page.locator('link[rel="manifest"]')).toHaveAttribute('href', '/manifest.webmanifest');
  await expect(page.locator('link[rel="apple-touch-icon"]')).toHaveAttribute('href', /^\/icons\/apple\.png\?v=/);

  const cdp = await context.newCDPSession(page);
  const manifest = await cdp.send('Page.getAppManifest');
  expect(manifest.errors).toEqual([]);
  const { installabilityErrors } = await cdp.send('Page.getInstallabilityErrors');
  expect(installabilityErrors).toEqual([]);
});

test('a new logo gives the icons a new address, so installed apps pick it up', async ({ request }) => {
  const before = await db.shopSetting.findUniqueOrThrow({ where: { id: 'shop' } });
  const iconOf = async () => {
    const manifest = await (await request.get('/manifest.webmanifest')).json();
    return manifest.icons[0].src as string;
  };
  try {
    await db.shopSetting.update({ where: { id: 'shop' }, data: { logo: null } });
    const plain = await iconOf();
    const plainBytes = await (await request.get(plain)).body();

    await db.shopSetting.update({ where: { id: 'shop' }, data: { logo: LOGO } });
    const withLogo = await iconOf();
    expect(withLogo).not.toBe(plain);
    const logoBytes = await (await request.get(withLogo)).body();
    expect(pngSize(logoBytes)).toEqual([192, 192]);
    expect(logoBytes.equals(plainBytes)).toBe(false);
  } finally {
    await db.shopSetting.update({ where: { id: 'shop' }, data: { logo: before.logo } });
  }
});

test('another shop’s install is a different app', async ({ request }) => {
  const mine = await (await request.get('/manifest.webmanifest')).json();
  const theirs = await (await request.get(`http://127.0.0.1:${FRESH_PORT}/manifest.webmanifest`)).json();
  expect(theirs.name).not.toBe(mine.name);
  expect(theirs.icons[0].src).not.toBe(mine.icons[0].src);
  const icon = await request.get(`http://127.0.0.1:${FRESH_PORT}${theirs.icons[1].src}`);
  expect(pngSize(await icon.body())).toEqual([512, 512]);
});

test('My Account says how to put the app on the Home screen', async ({ page }) => {
  await loginAsOwner(page);
  await page.goto('/account');
  const card = page.getByTestId('install-card');
  await expect(card.getByRole('heading', { name: t.install.title })).toBeVisible();
  // Headless Chromium offers no install prompt, so the card gives the steps.
  await expect(card).toContainText(t.install.stepsOther);
});
