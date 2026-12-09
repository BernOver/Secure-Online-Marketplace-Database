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

Use the same owner connection. Each script switches to the role it tests.
Run each file in the SQL Editor or use these commands.

```sh
psql -X -v ON_ERROR_STOP=1 -f tests/authorized.sql
psql -X -v ON_ERROR_STOP=1 -f tests/denied.sql
```

- Expect `PASS authorized`. This checks the catalog, checkout, seller fulfillment, case updates, and an admin audit event.
- Expect `PASS denied`. This checks hidden orders and payment references, blocked admin calls, blocked messages, invalid quantities, and case isolation.

Both tests roll back their changes. An unexpected result raises an error.
