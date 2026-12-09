# Secure-Online-Marketplace-Database
Your team will design and implement the database security architecture for a fictional online marketplace.

Use a new Neon project, All code has been tested on PostgreSQL 18 which is currently the default for projects.


## Architecture
The marketplace uses a two-tier architecture. The SQL client sends requests directly to the PostgreSQL database hosted on Neon. PostgreSQL stores the marketplace data and uses roles to control what each user can do. Row-level security controls which records each user can access. For example, buyers can view their own orders, and sellers can update their own listings.

## Setup

Create a fresh Neon project. Open the SQL Editor for `neondb` as `neondb_owner`.
Run the full contents of `sql/database_setup.sql` once.
It creates the tables and roles, loads the sample data, and sets up security and auditing.

## Run the demo



Expect listings 100 and 102. Buyer One orders two notebooks for 2,400 cents total.
The demo rolls back its changes.

## Run the tests

Run the 12 numbered files in tests in order as neondb_owner
Each file switches to its test role and rolls back its changes

In the Neon SQL Editor, run one file at a time.


Tests     Expected result
01–03   A seller edits their listing. A buyer places an order. A seller reads their order item. Each test finds one matching row.
04–06   The buyer sees two messages. The support agent sees one assigned case. The auditor sees one audit event.
07–08   A seller cannot change another seller’s listing. A buyer cannot see another buyer’s order. Both counts are zero.
09      The buyer cannot change a row policy. Expect permission error code 42501.
10–11   An unassigned case and another buyer’s messages stay hidden. Both counts are zero.
12      The auditor cannot delete an audit event. Expect permission error code 42501.


