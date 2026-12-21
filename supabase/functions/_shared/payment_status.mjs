// Midtrans Snap can report a failed attempt before the same merchant order
// eventually settles. Keep the inventory hold while the session may still be
// payable. Only a provider-explicit expire is terminal for this flow.
export function isTerminalNonpayable(status) {
  return String(status ?? '').trim().toLowerCase() === 'expire';
}

export function classifyObservation(status) {
  const normalized = String(status ?? '').trim().toLowerCase();
  if (normalized === 'settlement' || normalized === 'capture') return 'paid';
  if (normalized === 'expire') return 'expired';
  if (['deny', 'cancel', 'failure', 'pending'].includes(normalized)) return 'retryable';
  return 'unknown';
}
