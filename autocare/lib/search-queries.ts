import { Prisma, type PrismaClient } from '@prisma/client';
import { FOLD_FROM, FOLD_TO, nameKey, plateKey, readQuery } from './search';

/**
 * Looking customers and vehicles up in the database, by the rules in
 * lib/search.ts. The one place those rules are written as SQL.
 *
 * Every value is a parameter, and text is looked for with `strpos`, so nothing
 * typed in a search box can act as a pattern or as SQL. The lists are a shop's
 * own customers — a few thousand rows — which PostgreSQL reads in milliseconds.
 */

type Db = PrismaClient;

const foldedName = Prisma.sql`lower(translate("fullName", ${FOLD_FROM}, ${FOLD_TO}))`;
const foldedPlate = Prisma.sql`regexp_replace(upper("plateNumber"), '[^A-Z0-9]', '', 'g')`;
const localPhone = Prisma.sql`
  regexp_replace(
    regexp_replace(
      regexp_replace(coalesce("phone", ''), '[^0-9]', '', 'g'),
      '^(?:63)?(9[0-9]{9})$', '0\\1'),
    '^63([0-9]{8,10})$', '0\\1')`;

/**
 * The customers whose name or phone matches, and the vehicles whose plate does.
 * Each page joins them up its own way: a plate finds a customer on the
 * customers page, but on the jobs page only the jobs of that car.
 */
export async function findByText(
  db: Db,
  query: string,
): Promise<{ customerIds: string[]; vehicleIds: string[] }> {
  const { words, plate, phone } = readQuery(query);
  if (words.length === 0) return { customerIds: [], vehicleIds: [] };

  const byName = Prisma.join(
    words.map((word) => Prisma.sql`strpos(${foldedName}, ${word}) > 0`),
    ' AND ',
  );
  const byPhone = phone ? Prisma.sql`strpos(${localPhone}, ${phone}) > 0` : Prisma.sql`FALSE`;

  const [customers, vehicles] = await Promise.all([
    db.$queryRaw<{ id: string }[]>`
      SELECT "id" FROM "Customer" WHERE (${byName}) OR ${byPhone}`,
    plate
      ? db.$queryRaw<{ id: string }[]>`
          SELECT "id" FROM "Vehicle" WHERE strpos(${foldedPlate}, ${plate}) > 0`
      : Promise.resolve([]),
  ]);
  return { customerIds: customers.map((c) => c.id), vehicleIds: vehicles.map((v) => v.id) };
}

/** Whose car already has this plate, however it was typed. The oldest first. */
export async function findPlate(
  db: Db,
  plateNumber: string,
  exceptVehicleId?: string,
): Promise<{ id: string; plateNumber: string; customerId: string; owner: string }[]> {
  const plate = plateKey(plateNumber);
  if (!plate) return [];
  return db.$queryRaw`
    SELECT v."id", v."plateNumber", v."customerId", c."fullName" AS "owner"
    FROM "Vehicle" v
    JOIN "Customer" c ON c."id" = v."customerId"
    WHERE ${foldedPlate} = ${plate} AND v."id" <> ${exceptVehicleId ?? ''}
    ORDER BY v."createdAt", v."id"
    LIMIT 5`;
}

/** Customers already recorded under this same name. */
export async function findSameName(
  db: Db,
  fullName: string,
  exceptCustomerId?: string,
): Promise<{ id: string; fullName: string; phone: string | null }[]> {
  const wanted = nameKey(fullName);
  // The longest word narrows it down in the database, with the punctuation
  // `nameKey` ignores taken out there too (an empty third argument deletes).
  // The names themselves are compared here, by the rule the browser uses.
  const word = wanted.split(' ').sort((a, b) => b.length - a.length)[0];
  if (!word) return [];
  const candidates = await db.$queryRaw<{ id: string; fullName: string; phone: string | null }[]>`
    SELECT "id", "fullName", "phone" FROM "Customer"
    WHERE strpos(translate(${foldedName}, ${`.,'’"-()/`}, ''), ${word}) > 0
      AND "id" <> ${exceptCustomerId ?? ''}
    ORDER BY "createdAt", "id"`;
  return candidates.filter((c) => nameKey(c.fullName) === wanted).slice(0, 5);
}
