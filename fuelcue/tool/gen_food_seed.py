#!/usr/bin/env python3
"""Generate the built-in foods seed migration from the app's food list.

    python3 tool/gen_food_seed.py            # (re)write the migration
    python3 tool/gen_food_seed.py --check    # exit 1 if it is out of date

assets/baon/builtin_foods.json is the single source of truth: the app seeds
its on-phone database from it, and this script turns the same file into
supabase/migrations/0002_seed_builtin_foods.sql. Generating the SQL, instead
of maintaining it by hand, is what keeps the two from drifting apart; --check
is what CI runs to prove they have not.

The output is deterministic (no timestamps, no ordering surprises), so the
same JSON always produces byte-for-byte the same file.

Field mapping (anything else in the JSON, such as "key", has no column and is
ignored):

    id          -> id                 portion     -> portion_label
    name        -> name               portion_tl  -> portion_label_tl
    name_tl     -> name_tl            carbs_g, sodium_mg, fluid_ml, is_drink

Every value is validated against the same limits the database enforces
(supabase/migrations/0001_init.sql, table `foods`), so a bad entry fails here,
with the name of the food, rather than half-way through a migration.

Python 3 standard library only.

Exit status: 0 ok, 1 the committed SQL is out of date (--check), 2 bad input.
"""

from __future__ import annotations

import argparse
import difflib
import json
import re
import sys
from decimal import Decimal, InvalidOperation
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent
DEFAULT_JSON = PROJECT / "assets" / "baon" / "builtin_foods.json"
DEFAULT_SQL = PROJECT / "supabase" / "migrations" / "0002_seed_builtin_foods.sql"

UUID_RE = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")
# Built-in ids live in a reserved range. The database refuses to let a user
# create a food there (constraint foods_builtin_id_reserved), which is what
# guarantees a future built-in can always be inserted.
BUILTIN_ID_PREFIX = "f00d0000-"
# The database's "no markup, no control characters" rule: [<>[:cntrl:]].
UNSAFE_RE = re.compile(r"[<>\x00-\x1f\x7f-\x9f]")


class SeedError(Exception):
    """The JSON cannot be turned into a valid seed."""


def sql_string(value: str | None) -> str:
    """Return `value` as a SQL string literal.

    A single quote is doubled, as the SQL standard requires. A backslash is
    only special when `standard_conforming_strings` is off, so a value that
    contains one is written in the E'' form, where the escaping is the same
    whatever that setting is.
    """
    if value is None:
        return "null"
    if "\x00" in value:
        raise SeedError("a NUL character cannot be stored in a text column")
    if "\\" in value:
        return "E'" + value.replace("\\", "\\\\").replace("'", "''") + "'"
    return "'" + value.replace("'", "''") + "'"


def sql_number(value: Decimal) -> str:
    """Plain decimal notation: 23, 23.5 — never 2.3E+1."""
    text = format(value.normalize(), "f")
    return "0" if text in ("-0", "") else text


def _text(food: dict, field: str, label: str, limit: int, required: bool) -> str | None:
    value = food.get(field)
    if value is None:
        if required:
            raise SeedError(f"{label}: \"{field}\" is required")
        return None
    if not isinstance(value, str):
        raise SeedError(f"{label}: \"{field}\" must be a string")
    if value != value.strip():
        raise SeedError(f"{label}: \"{field}\" has leading or trailing whitespace")
    if not 1 <= len(value) <= limit:
        raise SeedError(f"{label}: \"{field}\" must be 1 to {limit} characters, got {len(value)}")
    if UNSAFE_RE.search(value):
        raise SeedError(f"{label}: \"{field}\" contains '<', '>' or a control character")
    return value


def _integer(food: dict, field: str, label: str, low: int, high: int) -> int:
    value = food.get(field, 0)
    # bool is a subclass of int in Python; `true` is not a number of milligrams.
    if isinstance(value, bool) or not isinstance(value, int):
        raise SeedError(f"{label}: \"{field}\" must be a whole number")
    if not low <= value <= high:
        raise SeedError(f"{label}: \"{field}\" must be between {low} and {high}, got {value}")
    return value


def _carbs(food: dict, label: str) -> Decimal:
    value = food.get("carbs_g")
    if isinstance(value, bool) or not isinstance(value, (int, Decimal)):
        raise SeedError(f"{label}: \"carbs_g\" is required and must be a number")
    try:
        number = Decimal(value)
    except InvalidOperation as exc:  # pragma: no cover - json already parsed it
        raise SeedError(f"{label}: \"carbs_g\" is not a number") from exc
    if not number.is_finite() or not Decimal(0) <= number <= Decimal(200):
        raise SeedError(f"{label}: \"carbs_g\" must be between 0 and 200, got {value}")
    # The column is numeric(5,1). More precision would be rounded silently by
    # the database, and the app and the server would then disagree.
    if number != number.quantize(Decimal("0.1")):
        raise SeedError(f"{label}: \"carbs_g\" may have at most one decimal place, got {value}")
    return number


def load_foods(json_path: Path) -> tuple[int | None, list[dict]]:
    """Read and validate the JSON. Returns (version, rows ready for SQL)."""
    try:
        with json_path.open(encoding="utf-8") as handle:
            # Decimal, not float: 0.1 must stay 0.1 all the way into the SQL.
            data = json.load(handle, parse_float=Decimal)
    except FileNotFoundError as exc:
        raise SeedError(f"{json_path}: file not found") from exc
    except (json.JSONDecodeError, UnicodeDecodeError) as exc:
        raise SeedError(f"{json_path}: not valid UTF-8 JSON ({exc})") from exc

    if not isinstance(data, dict) or not isinstance(data.get("foods"), list):
        raise SeedError(f"{json_path}: expected an object with a \"foods\" list")
    if not data["foods"]:
        raise SeedError(f"{json_path}: \"foods\" is empty")

    version = data.get("version")
    if version is not None and (isinstance(version, bool) or not isinstance(version, int)):
        raise SeedError(f"{json_path}: \"version\" must be a whole number")

    rows: list[dict] = []
    seen: set[str] = set()
    for index, food in enumerate(data["foods"], start=1):
        if not isinstance(food, dict):
            raise SeedError(f"food #{index}: expected an object")
        label = f"food #{index} ({food.get('key') or food.get('name') or '?'})"

        food_id = food.get("id")
        if not isinstance(food_id, str) or not UUID_RE.match(food_id):
            raise SeedError(f"{label}: \"id\" must be a lowercase UUID")
        if not food_id.startswith(BUILTIN_ID_PREFIX):
            raise SeedError(
                f"{label}: built-in ids must start with {BUILTIN_ID_PREFIX!r} "
                "(the range the database reserves for built-ins)"
            )
        if food_id in seen:
            raise SeedError(f"{label}: duplicate id {food_id}")
        seen.add(food_id)

        is_drink = food.get("is_drink", False)
        if not isinstance(is_drink, bool):
            raise SeedError(f"{label}: \"is_drink\" must be true or false")

        rows.append(
            {
                "id": food_id,
                "name": _text(food, "name", label, 60, required=True),
                "name_tl": _text(food, "name_tl", label, 60, required=False),
                "portion_label": _text(food, "portion", label, 40, required=True),
                "portion_label_tl": _text(food, "portion_tl", label, 40, required=False),
                "carbs_g": _carbs(food, label),
                "sodium_mg": _integer(food, "sodium_mg", label, 0, 5000),
                "fluid_ml": _integer(food, "fluid_ml", label, 0, 2000),
                "is_drink": is_drink,
            }
        )
    return version, rows


HEADER = """\
-- ============================================================================
--  FuelCue — migration 0002: built-in foods
-- ============================================================================
--  GENERATED FILE. DO NOT EDIT BY HAND.
--
--    source     assets/baon/builtin_foods.json ({version_note}{count} foods)
--    generator  tool/gen_food_seed.py
--
--  To change a food, edit the JSON and run `python3 tool/gen_food_seed.py`.
--  CI runs the same script with --check and fails if this file is stale.
--
--  Built-in foods are the rows of public.foods with user_id NULL: readable by
--  every signed-in rider, writable by nobody (see the policies in 0001). They
--  can only be created here, by the role that runs migrations, which bypasses
--  row level security.
--
--  Safe to run again. A food that is already present and unchanged is left
--  completely alone — not even synced_at moves, so phones do not re-download
--  it. A food whose values differ is updated with a fresh updated_at, which
--  is what lets it past the last-write-wins trigger and out to every phone.
--  A food removed from the JSON is NOT removed here; retire it with a
--  tombstone (deleted_at) in a migration of its own.
-- ============================================================================
"""

COLUMNS = (
    "name",
    "name_tl",
    "portion_label",
    "portion_label_tl",
    "carbs_g",
    "sodium_mg",
    "fluid_ml",
    "is_drink",
)


def render(version: int | None, rows: list[dict]) -> str:
    """Build the full text of the migration."""
    version_note = f"version {version}, " if version is not None else ""
    out = [HEADER.format(version_note=version_note, count=len(rows))]

    out.append("insert into public.foods as f")
    out.append("  (id, user_id, " + ", ".join(COLUMNS) + ", updated_at)")
    out.append("values")
    values = []
    for row in rows:
        values.append(
            "  ("
            + ", ".join(
                [
                    sql_string(row["id"]),
                    "null",
                    sql_string(row["name"]),
                    sql_string(row["name_tl"]),
                    sql_string(row["portion_label"]),
                    sql_string(row["portion_label_tl"]),
                    sql_number(row["carbs_g"]),
                    str(row["sodium_mg"]),
                    str(row["fluid_ml"]),
                    "true" if row["is_drink"] else "false",
                    "now()",
                ]
            )
            + ")"
        )
    out.append(",\n".join(values))

    out.append("on conflict (id) do update set")
    for column in COLUMNS:
        out.append(f"  {column} = excluded.{column},")
    out.append("  deleted_at = null,")
    out.append("  updated_at = excluded.updated_at")
    # `f.user_id is null`: never overwrite a row that belongs to a user. The
    # check below then fails loudly instead of the built-in going missing.
    out.append("where f.user_id is null")
    out.append("  and (" + ", ".join(f"f.{c}" for c in COLUMNS) + ", f.deleted_at)")
    out.append("      is distinct from")
    out.append(
        "      (" + ", ".join(f"excluded.{c}" for c in COLUMNS) + ", null::timestamptz);"
    )
    out.append("")

    out.append("-- Refuse to finish if the library is not exactly what the JSON says.")
    out.append("do $$")
    out.append("declare")
    out.append(f"  expected constant integer := {len(rows)};")
    out.append("  present integer;")
    out.append("begin")
    out.append("  select count(*) into present")
    out.append("  from public.foods")
    out.append("  where user_id is null")
    out.append("    and deleted_at is null")
    out.append("    and id in (")
    out.append(",\n".join(f"      {sql_string(row['id'])}" for row in rows))
    out.append("    );")
    out.append("  if present <> expected then")
    out.append(
        "    raise exception 'built-in foods: expected % rows, found %', expected, present;"
    )
    out.append("  end if;")
    out.append("end")
    out.append("$$;")
    return "\n".join(out) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Generate supabase/migrations/0002_seed_builtin_foods.sql "
        "from assets/baon/builtin_foods.json."
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="write nothing; exit 1 if the SQL file differs from what the JSON generates",
    )
    parser.add_argument("--json", type=Path, default=DEFAULT_JSON, help="input (default: %(default)s)")
    parser.add_argument("--out", type=Path, default=DEFAULT_SQL, help="output (default: %(default)s)")
    args = parser.parse_args(argv)

    try:
        version, rows = load_foods(args.json)
        expected = render(version, rows)
    except SeedError as error:
        print(f"gen_food_seed: {error}", file=sys.stderr)
        return 2

    if args.check:
        try:
            # Text mode, so a checkout with CRLF line endings still compares equal.
            actual = args.out.read_text(encoding="utf-8")
        except FileNotFoundError:
            print(f"gen_food_seed: {args.out} does not exist; run without --check", file=sys.stderr)
            return 1
        if actual == expected:
            print(f"gen_food_seed: {args.out.name} is up to date ({len(rows)} foods)")
            return 0
        diff = difflib.unified_diff(
            actual.splitlines(keepends=True),
            expected.splitlines(keepends=True),
            fromfile=f"{args.out.name} (committed)",
            tofile=f"{args.out.name} (from {args.json.name})",
        )
        sys.stderr.writelines(diff)
        print(
            f"\ngen_food_seed: {args.out.name} is out of date. "
            "Run `python3 tool/gen_food_seed.py` and commit the result.",
            file=sys.stderr,
        )
        return 1

    args.out.parent.mkdir(parents=True, exist_ok=True)
    with args.out.open("w", encoding="utf-8", newline="\n") as handle:
        handle.write(expected)
    print(f"gen_food_seed: wrote {args.out} ({len(rows)} foods)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
