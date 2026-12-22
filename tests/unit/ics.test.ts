import { describe, expect, it } from 'vitest';
import { buildIcs, escapeText, expectedPeriodEvent, foldLine, medicineEvents } from '@/lib/ics';
import { sample } from './helpers';

const now = new Date('2026-12-22T10:00:00.000Z');
const octets = (s: string) => new TextEncoder().encode(s).length;
const unfold = (s: string) => s.replace(/\r\n /g, '');

describe('ics', () => {
  it('folds Malayalam at 75 octets without splitting characters', () => {
    const line = `SUMMARY:${'തിങ്കൾ ഓർമ്മ '.repeat(20)}`;
    const parts = foldLine(line).split('\r\n');
    expect(parts.length).toBeGreaterThan(1);
    for (const part of parts) {
      expect(octets(part)).toBeLessThanOrEqual(75);
      expect(part).not.toContain('\uFFFD');
    }
    expect(unfold(foldLine(line))).toBe(line);
  });

  it('escapes text', () => {
    expect(escapeText('a,b;c\\d\ne')).toBe('a\\,b\\;c\\\\d\\ne');
  });

  it('writes an all-day event with an exclusive end and alarm', () => {
    const event = expectedPeriodEvent('p1', { from: '2026-12-28', to: '2026-12-31' }, 'Thinkal reminder');
    const text = buildIcs([event], now);
    expect(text).toContain('UID:expected-p1@thinkal\r\n');
    expect(text).toContain('DTSTART;VALUE=DATE:20261228\r\n');
    expect(text).toContain('DTEND;VALUE=DATE:20270101\r\n');
    expect(text).toContain('DTSTAMP:20261222T100000Z\r\n');
    expect(text).toContain('TRIGGER:-P2D\r\n');
    expect(text.replace(/\r\n/g, '')).not.toContain('\n');
  });

  it('writes daily floating-time medicine events', () => {
    const text = buildIcs(medicineEvents(sample().items[0], '2026-12-22', 'Thinkal reminder'), now);
    expect(text).toContain('DTSTART:20261222T090000\r\n');
    expect(text).toContain('RRULE:FREQ=DAILY\r\n');
  });

  it('keeps UIDs stable and raises SEQUENCE', () => {
    const event = expectedPeriodEvent('p1', { from: '2026-12-28', to: '2026-12-31' }, 't');
    const read = (s: string, key: string) => new RegExp(`${key}:(.*)\r\n`).exec(s)![1];
    const a = buildIcs([event], now);
    const b = buildIcs([event], new Date(now.getTime() + 60_000));
    expect(read(a, 'UID')).toBe(read(b, 'UID'));
    expect(Number(read(b, 'SEQUENCE'))).toBeGreaterThan(Number(read(a, 'SEQUENCE')));
  });
});
