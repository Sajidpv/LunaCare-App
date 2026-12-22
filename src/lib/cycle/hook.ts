/*
 * The method engine is downloaded only for people who have a method record, so the first
 * load stays small. `method.ts` puts itself here when it loads; the shell waits for it.
 */
export const engine: { m?: typeof import('./method') } = {};
