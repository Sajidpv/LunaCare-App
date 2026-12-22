/* Adds the Content-Security-Policy to every page and writes the offline file list. */
import { createHash } from 'node:crypto';
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join, relative, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const out = fileURLToPath(new URL('../out', import.meta.url));

const files = (await readdir(out, { recursive: true, withFileTypes: true }))
  .filter((e) => e.isFile())
  .map((e) => join(e.parentPath, e.name))
  .sort();

for (const file of files.filter((f) => f.endsWith('.html'))) {
  const html = await readFile(file, 'utf8');
  const hashes = new Set();
  for (const [, attributes, body] of html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/g)) {
    if (!/\ssrc=/.test(attributes)) {
      hashes.add(`'sha256-${createHash('sha256').update(body).digest('base64')}'`);
    }
  }
  const policy = [
    "default-src 'self'",
    `script-src 'self' ${[...hashes].join(' ')}`,
    "style-src 'self' 'unsafe-inline'",
    "img-src 'self' data: blob:",
    "connect-src 'self'",
    "object-src 'none'",
    "base-uri 'none'",
    "form-action 'none'",
  ].join('; ');
  const charset = '<meta charSet="utf-8"/>';
  if (!html.includes(charset)) throw new Error(`No charset tag in ${file}`);
  await writeFile(file, html.replace(charset, `${charset}<meta http-equiv="Content-Security-Policy" content="${policy}"/>`));
}

const urls = [];
const version = createHash('sha256');
for (const file of files) {
  const url = `/${relative(out, file).split(sep).join('/')}`;
  if (url === '/sw.js') continue;
  urls.push(url);
  version.update(url).update(await readFile(file));
}
const worker = join(out, 'sw.js');
const source = await readFile(worker, 'utf8');
version.update(source);
await writeFile(
  worker,
  source.replace("'__VERSION__'", `'${version.digest('hex').slice(0, 16)}'`).replace('__FILES__;', `${JSON.stringify(urls)};`),
);
console.log(`postbuild: CSP added, ${urls.length} files listed for offline use`);
