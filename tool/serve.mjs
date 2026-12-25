/*
 * Serves build/web on 127.0.0.1 the way web/.htaccess and web/_redirects ask a host to:
 * known addresses give the app, others its page with a true 404 or 403, with the headers.
 * Usage: node tool/serve.mjs [port] [folder]
 */
import { readFile, stat } from 'node:fs/promises';
import { createServer } from 'node:http';
import { gzipSync } from 'node:zlib';
import { extname, join, normalize, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = fileURLToPath(new URL('..', import.meta.url));
export const built = join(here, 'build/web');
const types = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.wasm': 'application/wasm',
  '.txt': 'text/plain', '.json': 'application/json', '.webmanifest': 'application/manifest+json', '.svg': 'image/svg+xml',
  '.png': 'image/png', '.woff2': 'font/woff2', '.ttf': 'font/ttf',
};

const zipped = new Map();

/** `root()` may change between requests, to act as a new release on the same address. */
export function serve(port = 4180, root = () => built) {
  const server = createServer(async (req, res) => {
    const dir = root();
    const path = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    let headers = {};
    let routes = new Map();
    try {
      for (const line of (await readFile(join(dir, '_headers'), 'utf8')).split('\n')) {
        const m = /^ {2}([\w-]+): (.*)$/.exec(line);
        // Over plain http on this computer that one header would lock the browser out.
        if (m && m[1] !== 'Strict-Transport-Security') headers[m[1]] = m[2];
      }
      for (const line of (await readFile(join(dir, '_redirects'), 'utf8')).split('\n')) {
        const [from, to, code] = line.split(/\s+/);
        if (from?.startsWith('/')) routes.set(from, [to, Number(code)]);
      }
    } catch { /* The Next.js build has neither. */ }
    const send = async (file, code = 200) => {
      const body = await readFile(file);
      const zip = /gzip/.test(req.headers['accept-encoding'] ?? '') && !file.endsWith('.png');
      const sent = zip ? (zipped.get(file + body.length) ?? gzipSync(body)) : body;
      if (zip) zipped.set(file + body.length, sent);
      res.writeHead(code, { 'content-type': types[extname(file)] ?? 'application/octet-stream', ...(zip ? { 'content-encoding': 'gzip' } : {}), ...headers });
      res.end(sent);
    };
    try {
      const file = normalize(join(dir, path));
      if (file !== dir && !file.startsWith(dir + sep)) throw new Error('outside');
      const rule = routes.get(path);
      if (rule) return await send(join(dir, rule[0]), rule[1]);
      if (/\/\.(?!well-known)/.test(path)) return await send(join(dir, '403.html'), 403);
      return await send((await stat(file)).isDirectory() ? join(file, 'index.html') : file);
    } catch {
      await send(join(dir, '404.html'), 404).catch(() => res.writeHead(404).end('Not found'));
    }
  });
  return new Promise((ok) => server.listen(port, '127.0.0.1', () => ok(server)));
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const port = Number(process.argv[2] ?? 4180);
  await serve(port, () => process.argv[3] ?? built);
  console.log(`http://127.0.0.1:${port}`);
}
