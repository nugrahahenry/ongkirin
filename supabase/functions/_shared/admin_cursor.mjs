import { isObject } from "./admin_read.mjs";

const encoder = new TextEncoder();
const decoder = new TextDecoder("utf-8", { fatal: true });

function encode(bytes) {
  return btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replace(/=+$/, "");
}

function decode(text) {
  return Uint8Array.from(atob(text.replaceAll("-", "+").replaceAll("_", "/")), (char) => char.charCodeAt(0));
}

export function importAdminCursorKey(secret) {
  const bytes = encoder.encode(secret ?? "");
  if (bytes.length < 32) return null;
  return crypto.subtle.importKey("raw", bytes, { name: "HMAC", hash: "SHA-256" }, false, ["sign", "verify"]);
}

function signedMessage(encoded, { claims, issuer }) {
  return encoder.encode(JSON.stringify([issuer, claims.subject, encoded]));
}

export async function readCursor(cursor, query, context, key) {
  const match = typeof cursor === "string" && cursor.length <= 11000
    ? cursor.match(/^([\w-]+)\.([\w-]{43})$/)
    : null;
  if (!match) return null;
  const [, encoded, mac] = match;
  try {
    const signature = decode(mac);
    if (encode(signature) !== mac ||
        !await crypto.subtle.verify("HMAC", key, signature, signedMessage(encoded, context))) return null;
    const value = JSON.parse(decoder.decode(decode(encoded)));
    if (!isObject(value)) return null;
    return Object.entries(query).every(([field, expected]) => value[field] === expected)
      ? value
      : null;
  } catch {
    return null;
  }
}

export async function writeCursor(value, context, key) {
  const encoded = encode(encoder.encode(JSON.stringify(value)));
  if (encoded.length + 44 > 11000) return null;
  const signature = await crypto.subtle.sign("HMAC", key, signedMessage(encoded, context));
  return encoded + "." + encode(new Uint8Array(signature));
}
