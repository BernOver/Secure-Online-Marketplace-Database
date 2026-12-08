# Secure-Online-Marketplace-Database
Your team will design and implement the database security architecture for a fictional online marketplace.

Use a new Neon project, All code has been tested on PostgreSQL 18 which is currently the default for projects.

## SQL Editor
Create A new neon database
as neondb_owner 
1. Run 01_Create_Database.sql to create tables, roles apply the appropriate RBAC
2. Run 02_Sythetic_data to populate database with synthetic data
3. Run 03_security to set up auditing   

## Architecture
The marketplace uses a two-tier architecture. The SQL client sends requests directly to the PostgreSQL database hosted on Neon. PostgreSQL stores the marketplace data and uses roles to control what each user can do. Row-level security controls which records each user can access. For example, buyers can view their own orders, and sellers can update their own listings.
