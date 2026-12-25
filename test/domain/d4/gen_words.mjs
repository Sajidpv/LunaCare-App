// Which keys of the merged word files came from which file of the web app, for words_test.dart.
//   node --experimental-strip-types test/domain/d4/gen_words.mjs
import { writeFileSync } from 'node:fs';
import { words } from './load.mjs';

const out = {};
for (const file of ['contra', 'mode', 'cup', 'prod', 'ux', 'guide', 'chart', 'preg', 'weeks', 'care']) {
  out[file] = {};
  for (const lang of ['en', 'ml']) out[file][lang] = Object.values(await words(`${lang}-${file}`)).flatMap((d) => Object.keys(d));
}
writeFileSync(new URL('word_keys.json', import.meta.url), JSON.stringify(out));
for (const [file, d] of Object.entries(out)) console.log(file, d.en.length, d.ml.length);
