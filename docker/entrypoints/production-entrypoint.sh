#!/bin/sh

set -e

# Let DATABASE_URL env take presedence over individual connection params.
# This is done to avoid printing the DATABASE_URL in the logs
$(docker/entrypoints/helpers/pg_database_url.rb)
PG_READY="pg_isready -h $POSTGRES_HOST -p $POSTGRES_PORT -U $POSTGRES_USERNAME"

echo "Waiting for postgres to become ready...."
until $PG_READY
do
  sleep 2;
done

# Rails wraps pending migrations in a Postgres advisory lock, so running this
# on every container (web and worker) on every deploy is safe even if both
# start at the same time: whichever gets the lock first runs them, the other
# just finds nothing pending.
echo "Running pending migrations...."
bundle exec rails db:migrate

exec "$@"
