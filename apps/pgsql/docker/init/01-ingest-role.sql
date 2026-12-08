\set ON_ERROR_STOP on
\getenv ingest_user POSTGRES_INGEST_USER
\getenv ingest_password POSTGRES_PASSWORD

BEGIN;
CREATE ROLE :"ingest_user" LOGIN PASSWORD :'ingest_password';
ALTER DATABASE :"DBNAME" OWNER TO :"ingest_user";
-- Leave the bootstrap administrator available over the local Unix socket.
ALTER ROLE CURRENT_USER PASSWORD NULL;
COMMIT;
