/**
 * How the app looks people and cars up.
 *
 * People do not type a name the way it was first written down. "Peñaflor" is
 * typed "penaflor", "Benjamin Cruz" is "cruz ben", plate "NBC 1234" is
 * "nbc1234", and +63 917 is 0917. The search used to want an exact piece of the
 * text, and it did not look at plates at all when recording a job — so a
 * customer who was there was "not found", and was added again.
 *
 * Everything here is pure. The same table of letters is used in the browser
 * and inside the database (lib/search-queries.ts), so both always agree.
 */

/** Plain letters, and every marked letter that is looked up as each. */
const MARKED: Record<string, string> = {
  a: 'ÁÀÂÄÃÅĀáàâäãåā',
  e: 'ÉÈÊËĒéèêëē',
  i: 'ÍÌÎÏĪíìîïī',
  o: 'ÓÒÔÖÕŌóòôöõō',
  u: 'ÚÙÛÜŪúùûüū',
  n: 'Ññ',
  c: 'Çç',
  y: 'Ýýÿ',
};

/** The two halves of the table as `translate()` in PostgreSQL wants them. */
export const FOLD_FROM = Object.values(MARKED).join('');
export const FOLD_TO = Object.entries(MARKED)
  .map(([plain, marked]) => plain.repeat(marked.length))
  .join('');

const FOLD = new Map(Array.from(FOLD_FROM, (letter, i) => [letter, FOLD_TO[i]!]));

/** "  Ma. Concepción  PEÑAFLOR " → "ma. concepcion penaflor" */
export function fold(text: string): string {
  return Array.from(text.normalize('NFC'), (letter) => FOLD.get(letter) ?? letter)
    .join('')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim();
}

/** The words of a search, each of which has to be found. */
export function searchWords(query: string): string[] {
  return fold(query).split(' ').filter(Boolean);
}

/** A name to compare with another: "Ma. Cruz" and "ma cruz" are the same. */
export function nameKey(name: string): string {
  return fold(name)
    .replace(/[^\p{L}\p{N} ]/gu, '')
    .replace(/\s+/g, ' ')
    .trim();
}

/** A plate without its spaces and dashes: "nbc-1234" → "NBC1234". */
export function plateKey(plate: string): string {
  return plate
    .normalize('NFKC')
    .toUpperCase()
    .replace(/[^A-Z0-9]/g, '');
}

/**
 * A phone number as it is dialled here: "+63 917 123 4567", "639171234567" and
 * "9171234567" are all "09171234567".
 */
export function phoneKey(phone: string): string {
  const digits = phone.normalize('NFKC').replace(/\D/g, '');
  const local = digits.replace(/^(?:63)?(9\d{9})$/, '0$1').replace(/^63(\d{8,10})$/, '0$1');
  // Part of a number, being typed: "+63 917".
  return local === digits && phone.trim().startsWith('+63') ? `0${digits.slice(2)}` : local;
}

/**
 * A phone number written so that a spreadsheet leaves it alone. Excel reads
 * "09171234567" as a number and drops the first 0; with spaces it stays text.
 */
export function phoneForSheet(phone: string | null | undefined): string {
  const local = phoneKey(phone ?? '');
  if (!/^0\d{8,10}$/.test(local)) return phone ?? '';
  return `${local.slice(0, -7)} ${local.slice(-7, -4)} ${local.slice(-4)}`;
}

/**
 * A search box's text, ready to be looked up as each of the things it could be.
 * `plate` and `phone` are empty when the text cannot be one: two letters of a
 * plate, three digits of a number, so that a single "a" does not match plates.
 */
export function readQuery(query: string): { words: string[]; plate: string; phone: string } {
  const plate = plateKey(query);
  const phone = /^[\d\s()+.-]+$/.test(query.trim()) ? phoneKey(query) : '';
  return {
    words: searchWords(query),
    plate: plate.length >= 2 ? plate : '',
    phone: phone.length >= 3 ? phone : '',
  };
}

/** Does this customer answer to what was typed — by name, phone or plate? */
export function customerMatches(
  customer: { fullName: string; phone: string | null; vehicles: { plateNumber: string }[] },
  query: string,
): boolean {
  const { words, plate, phone } = readQuery(query);
  if (words.length === 0) return true;

  const name = fold(customer.fullName);
  if (words.every((word) => name.includes(word))) return true;
  if (plate && customer.vehicles.some((v) => plateKey(v.plateNumber).includes(plate))) return true;
  return Boolean(phone && customer.phone && phoneKey(customer.phone).includes(phone));
}
