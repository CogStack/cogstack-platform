\set ON_ERROR_STOP on
\getenv ingest_user POSTGRES_INGEST_USER
\getenv ingest_password POSTGRES_INGEST_PASSWORD

BEGIN;
CREATE ROLE :"ingest_user" LOGIN PASSWORD :'ingest_password';
GRANT CONNECT ON DATABASE :"DBNAME" TO :"ingest_user";
GRANT USAGE ON SCHEMA public TO :"ingest_user";
GRANT SELECT ON ALL TABLES IN SCHEMA public TO :"ingest_user";
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO :"ingest_user";
COMMIT;
