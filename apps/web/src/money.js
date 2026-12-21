const cad = new Intl.NumberFormat('en-CA', { style: 'currency', currency: 'CAD' });

export const formatMoney = (value) => cad.format(value);

/** Returns the amount as a number, or null when it is not a valid positive sum. */
export function parseAmount(text) {
  return /^\d{1,9}(\.\d{1,2})?$/.test(text.trim()) && Number(text) > 0 ? Number(text) : null;
}
