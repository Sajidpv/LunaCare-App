/* Pure WebCrypto wrappers. Spec §5.2. */

export const PBKDF2_ITERATIONS = 600_000;

export interface Wrap { salt: string; iv: string; wrapped: string }
export interface Sealed { iv: string; ct: string }

const encoder = new TextEncoder();
const decoder = new TextDecoder();

export const cryptoAvailable = () => typeof globalThis.crypto?.subtle !== 'undefined';
const subtle = () => globalThis.crypto.subtle;
export const randomBytes = (n: number) => globalThis.crypto.getRandomValues(new Uint8Array(n));

export function toBase64(bytes: Uint8Array): string {
  let binary = '';
  for (let i = 0; i < bytes.length; i += 0x8000) {
    binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  }
  return btoa(binary);
}

export function fromBase64(text: string): Uint8Array<ArrayBuffer> {
  const binary = atob(text);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

export async function deriveKey(secret: string, salt: Uint8Array<ArrayBuffer>, iterations: number) {
  const base = await subtle().importKey('raw', encoder.encode(secret), 'PBKDF2', false, ['deriveKey']);
  return subtle().deriveKey(
    { name: 'PBKDF2', hash: 'SHA-256', salt, iterations },
    base,
    { name: 'AES-GCM', length: 256 },
    false,
    ['encrypt', 'decrypt'],
  );
}

export const generateDek = () => randomBytes(32);

export const importDek = (raw: Uint8Array<ArrayBuffer>) =>
  subtle().importKey('raw', raw, 'AES-GCM', false, ['encrypt', 'decrypt']);

export async function encryptText(key: CryptoKey, plain: string, aad: string): Promise<Sealed> {
  const iv = randomBytes(12);
  const ct = await subtle().encrypt(
    { name: 'AES-GCM', iv, additionalData: encoder.encode(aad) },
    key,
    encoder.encode(plain),
  );
  return { iv: toBase64(iv), ct: toBase64(new Uint8Array(ct)) };
}

/** Throws if the key, data or additional data do not match. */
export async function decryptText(key: CryptoKey, sealed: Sealed, aad: string): Promise<string> {
  const plain = await subtle().decrypt(
    { name: 'AES-GCM', iv: fromBase64(sealed.iv), additionalData: encoder.encode(aad) },
    key,
    fromBase64(sealed.ct),
  );
  return decoder.decode(plain);
}

export async function wrapDek(
  dek: Uint8Array<ArrayBuffer>,
  secret: string,
  iterations: number,
): Promise<Wrap> {
  const salt = randomBytes(16);
  const iv = randomBytes(12);
  const kek = await deriveKey(secret, salt, iterations);
  const wrapped = await subtle().encrypt({ name: 'AES-GCM', iv }, kek, dek);
  return { salt: toBase64(salt), iv: toBase64(iv), wrapped: toBase64(new Uint8Array(wrapped)) };
}

/** Returns null for a wrong secret: a successful unwrap is the PIN check. */
export async function unwrapDek(
  wrap: Wrap,
  secret: string,
  iterations: number,
): Promise<Uint8Array<ArrayBuffer> | null> {
  const kek = await deriveKey(secret, fromBase64(wrap.salt), iterations);
  try {
    const raw = await subtle().decrypt(
      { name: 'AES-GCM', iv: fromBase64(wrap.iv) },
      kek,
      fromBase64(wrap.wrapped),
    );
    return new Uint8Array(raw);
  } catch {
    return null;
  }
}

export const isValidPin = (pin: string) => /^\d{6}$/.test(pin);

const CROCKFORD = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/** 20 Crockford base32 characters (100 bits). 256 is a multiple of 32, so unbiased. */
export const generateRecoveryCode = () =>
  Array.from(randomBytes(20), (b) => CROCKFORD[b % 32]).join('');

export const formatRecoveryCode = (code: string) => code.match(/.{1,4}/g)?.join(' ') ?? '';

export const normalizeRecoveryCode = (input: string) =>
  input.toUpperCase().replace(/[\s-]/g, '').replace(/O/g, '0').replace(/[IL]/g, '1');

/** UI deterrent: after 5 failures wait 30 s, doubling to 15 minutes. */
export const retryDelayMs = (fails: number) =>
  fails < 5 ? 0 : Math.min(30_000 * 2 ** (fails - 5), 15 * 60_000);
