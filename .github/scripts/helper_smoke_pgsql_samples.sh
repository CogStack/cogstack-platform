#!/bin/sh
set -eu

# Both workflows stream this script into the database container with the matrix value.
expected=${1:?Expected a sample ingest flag (0 or 1)}
case "$expected" in
    0) database=$POSTGRES_DB ;;
    1) database=$POSTGRES_SAMPLES_DB_NAME ;;
    *) echo "Invalid sample ingest flag: $expected" >&2; exit 1 ;;
esac

if [ "$POSTGRES_SAMPLES_INGEST" != "$expected" ]; then
    echo "Expected POSTGRES_SAMPLES_INGEST=$expected, got $POSTGRES_SAMPLES_INGEST." >&2
    exit 1
fi

# The Kubernetes Service can take a moment to route to the ready pod.
for _ in 1 2 3 4 5; do
    PGPASSWORD="$POSTGRES_PASSWORD" pg_isready -q -h "${PGHOST:-127.0.0.1}" -U "$POSTGRES_INGEST_USER" -d "$database" && break
    sleep 1
done

sample_mode_ok=$(PGPASSWORD="$POSTGRES_PASSWORD" psql -XwAt -h "${PGHOST:-127.0.0.1}" \
    -U "$POSTGRES_INGEST_USER" -d "$database" -v ON_ERROR_STOP=1 \
    -v load_samples="$expected" -v sample_db="$POSTGRES_SAMPLES_DB_NAME" <<'SQL'
\if :load_samples
SELECT EXISTS (SELECT 1 FROM public.medical_reports_text)
   AND EXISTS (SELECT 1 FROM public.encounters_pdf_img_small);
\else
SELECT NOT EXISTS (SELECT FROM pg_database WHERE datname = :'sample_db');
\endif
SQL
)

if [ "$sample_mode_ok" != t ]; then
    echo "Expected sample data to match POSTGRES_SAMPLES_INGEST=$expected." >&2
    exit 1
fi

if [ -n "${POSTGRES_TLS:-}" ] && PGSSLMODE=disable PGPASSWORD="$POSTGRES_PASSWORD" \
    psql -Xw -h "${PGHOST:-127.0.0.1}" -U "$POSTGRES_INGEST_USER" -d "$database" -c 'SELECT 1' >/dev/null 2>&1; then
    echo 'PostgreSQL accepted a plaintext connection with TLS enabled.' >&2
    exit 1
fi
