/* App icons and splash pictures for Android and iOS, from the web app's icon.svg.
   Usage: node tool/gen_native_art.mjs /home/claude/period-app */
import { mkdir, readdir, readFile, writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const app = process.argv[2] ?? '/home/claude/period-app';
const sharp = createRequire(`${app}/package.json`)('sharp');
const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const icon = await readFile(join(app, 'public/icons/icon.svg'), 'utf8');
const inside = icon.slice(icon.indexOf('<g '), icon.indexOf('</svg>'));
/** The flower alone. `petal` and `middle` are its colours; `scale` its size in the square. */
const flower = (petal, middle, scale) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><g transform="translate(256 256) scale(${scale}) translate(-256 -256)">${inside.replace('#FFF0F5', petal).replace('#B0246B', middle)}</g></svg>`;
const png = async (svg, size, file, flat) => {
  await mkdir(dirname(join(root, file)), { recursive: true });
  let image = sharp(Buffer.from(svg), { density: 300 }).resize(size, size);
  if (flat) image = image.flatten({ background: '#B0246B' }).removeAlpha();
  await image.png().toFile(join(root, file));
};
const res = 'android/app/src/main/res';
for (const [name, k] of [['mdpi', 1], ['hdpi', 1.5], ['xhdpi', 2], ['xxhdpi', 3], ['xxxhdpi', 4]]) {
  await png(icon, 48 * k, `${res}/mipmap-${name}/ic_launcher.png`);
  // 108 dp, of which the middle 66 dp is always visible.
  await png(flower('#FFF0F5', '#B0246B', 0.75), 108 * k, `${res}/mipmap-${name}/ic_launcher_foreground.png`);
  // Android 12 shows the splash picture in a circle of two thirds of its size.
  await png(flower('#FFC4DC', '#B0246B', 0.75), 288 * k, `${res}/drawable-${name}/splash.png`);
  await png(flower('#FF9CC6', '#241019', 0.75), 288 * k, `${res}/drawable-night-${name}/splash.png`);
}
const set = 'ios/Runner/Assets.xcassets';
for (const f of await readdir(join(root, set, 'AppIcon.appiconset'))) {
  const m = /-([\d.]+)x[\d.]+@(\d)x\.png$/.exec(f);
  if (m) await png(icon, Math.round(m[1] * m[2]), `${set}/AppIcon.appiconset/${f}`, true);
}
const images = [];
for (const k of [1, 2, 3]) {
  const at = k === 1 ? '' : `@${k}x`;
  await png(flower('#FFC4DC', '#B0246B', 1), 192 * k, `${set}/LaunchImage.imageset/LaunchImage${at}.png`);
  await png(flower('#FF9CC6', '#241019', 1), 192 * k, `${set}/LaunchImage.imageset/LaunchImageDark${at}.png`);
  images.push({ idiom: 'universal', filename: `LaunchImage${at}.png`, scale: `${k}x` });
  images.push({ idiom: 'universal', filename: `LaunchImageDark${at}.png`, scale: `${k}x`, appearances: [{ appearance: 'luminosity', value: 'dark' }] });
}
const info = { version: 1, author: 'xcode' };
await writeFile(join(root, set, 'LaunchImage.imageset/Contents.json'), JSON.stringify({ images, info }, null, 2));
const colour = (hex) => ({ 'color-space': 'srgb', components: { red: `0x${hex.slice(0, 2)}`, green: `0x${hex.slice(2, 4)}`, blue: `0x${hex.slice(4)}`, alpha: '1.000' } });
await mkdir(join(root, set, 'LaunchBackground.colorset'), { recursive: true });
await writeFile(join(root, set, 'LaunchBackground.colorset/Contents.json'), JSON.stringify({
  colors: [{ idiom: 'universal', color: colour('FFF0F5') }, { idiom: 'universal', color: colour('241019'), appearances: [{ appearance: 'luminosity', value: 'dark' }] }], info,
}, null, 2));
