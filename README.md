# Secure Online Marketplace Database

This project models a small online store. All sample records are fictional.

## Architecture

The project has two tiers. A SQL client connects directly to PostgreSQL.
Roles control which actions a user can take. Row-level security limits which rows they can see or change.

Buyers can place orders. Sellers can update their own listings and complete their own orders.
Support agents can update their assigned cases. Admins can change account status.
Auditors can read selected audit fields.

The public catalog shows published listings. The order total view adds up item prices and quantities.
Checkout saves the order, its items, and a synthetic payment reference together.
An admin account change also creates an audit event.

## Prerequisites

Use a fresh Neon project or a dedicated PostgreSQL 16 or later instance. The scripts were tested on PostgreSQL 16.2.
Use the database name `neondb`. Connect as its owner, `neondb_owner`.
The owner must be able to create roles. Use a fresh instance because role names apply across databases.

For local setup, run these commands as a PostgreSQL administrator in a fresh instance.
Skip this step if Neon has already created the role and database.

```sql
CREATE ROLE neondb_owner LOGIN CREATEROLE;
CREATE DATABASE neondb OWNER neondb_owner;
```

## Setup

Open the Neon SQL Editor as the owner. Run each file in order.

1. `sql/01_schema.sql` creates the roles, tables, constraints, indexes, and views.
2. `sql/02_seed.sql` adds two buyers, two sellers, and sample transactions.
3. `sql/03_security.sql` adds the login map, grants, row policies, and functions.

Run setup once. Stop if a file reports an error.

You can also use psql. Start in the repository folder.
Set your local connection settings first. See the field names in `.env.example`.
Use your local PostgreSQL authentication method. Keep credentials outside the repository.

```sh
psql -X -v ON_ERROR_STOP=1 -f sql/01_schema.sql
psql -X -v ON_ERROR_STOP=1 -f sql/02_seed.sql
psql -X -v ON_ERROR_STOP=1 -f sql/03_security.sql
```

## Run the demo

Run `demo/buyer.sql` in the SQL Editor or use this command.

```sh
psql -X -v ON_ERROR_STOP=1 -f demo/buyer.sql
```

Expect listings 100 and 102. Buyer One orders two notebooks for 2,400 cents total.
The demo rolls back its changes.

## Run the tests

Run the 12 numbered files in `tests/` in order as `neondb_owner`.
Each file switches to its test role and rolls back its changes.

In the Neon SQL Editor, run one file at a time. Look for `passed = true`.
With psql, run each file from the repository folder. Here is the first command.

```sh
psql -X -v ON_ERROR_STOP=1 -f tests/01_seller_one.sql
```

| Tests | Expected result |
| --- | --- |
| 01–03 | A seller edits their listing. A buyer places an order. A seller reads their order item. Each test finds one matching row. |
| 04–06 | The buyer sees two messages. The support agent sees one assigned case. The auditor sees one audit event. |
| 07–08 | A seller cannot change another seller’s listing. A buyer cannot see another buyer’s order. Both counts are zero. |
| 09 | The buyer cannot change a row policy. Expect permission error code `42501`. |
| 10–11 | An unassigned case and another buyer’s messages stay hidden. Both counts are zero. |
| 12 | The auditor cannot delete an audit event. Expect permission error code `42501`. |

Tests 09 and 12 catch the expected error. Each reports a pass when access is denied.
