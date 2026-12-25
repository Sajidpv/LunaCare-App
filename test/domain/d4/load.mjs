// Lets Node import the web app's TypeScript, which leaves out the extensions. Read only.
import { register } from 'node:module';

register('data:text/javascript,' + encodeURIComponent(`
export async function resolve(spec, ctx, next) {
  if (spec.startsWith('@/')) return next('file:///home/claude/period-app/src/' + spec.slice(2) + '.ts', ctx);
  if ((spec.startsWith('.') || spec.startsWith('file:')) && !/\\.(ts|mjs|js|json)$/.test(spec)) return next(spec + '.ts', ctx);
  return next(spec, ctx);
}`));

export const lib = (f) => import(`/home/claude/period-app/src/lib/${f}.ts`);
export const words = (f) => import(`/home/claude/period-app/src/i18n/${f}.ts`);
