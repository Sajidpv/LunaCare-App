import type { AppData } from './types';

export const SCHEMA_VERSION = 1;

type Migration = (data: AppData) => AppData;

/** migrate[n] turns schema n into n + 1. Pure; shared by the database and import. */
export const migrations: Record<number, Migration> = {};

export function migrate(data: AppData, from: number, to = SCHEMA_VERSION, table = migrations): AppData {
  let result = data;
  for (let v = from; v < to; v++) {
    const step = table[v];
    if (!step) throw new Error(`No migration from schema ${v}`);
    result = step(result);
  }
  return result;
}
