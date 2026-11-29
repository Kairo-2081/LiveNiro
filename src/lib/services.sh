# shellcheck shell=bash
# Backing services for web apps: databases and caches started in Docker, with the connection
# settings exported under the names frameworks read (DATABASE_URL, SPRING_DATASOURCE_*, Laravel's
# DB_*, REDIS_URL, MONGODB_URI …). Every service uses the same throwaway credentials:
#   user liveniro, password liveniro, database liveniro.

LN_SERVICES_STARTED=()

# services_detect : services the project needs, from its docker-compose file or its dependencies.
services_detect() {
  local found=() f deps=""
  # Images in a compose file (services the app itself doesn't build).
  for f in docker-compose.yml docker-compose.yaml compose.yml compose.yaml; do
    [ -f "$f" ] || continue
    grep -qE 'image:\s*["'"'"']?(postgres|postgis|timescale)' "$f" && found+=(postgres)
    grep -qE 'image:\s*["'"'"']?mysql' "$f" && found+=(mysql)
    grep -qE 'image:\s*["'"'"']?mariadb' "$f" && found+=(mariadb)
    grep -qE 'image:\s*["'"'"']?mongo' "$f" && found+=(mongodb)
    grep -qE 'image:\s*["'"'"']?(redis|valkey)' "$f" && found+=(redis)
  done
  # Database drivers in the dependency files.
  for f in package.json requirements.txt pyproject.toml Pipfile pom.xml build.gradle build.gradle.kts composer.json Gemfile go.mod Cargo.toml; do
    [ -f "$f" ] && deps+="$(cat "$f")"$'\n'
  done
  if [ -f prisma/schema.prisma ]; then deps+="prisma-provider-$(grep -oE 'provider\s*=\s*"[a-z]+"' prisma/schema.prisma | tail -1)"$'\n'; fi
  grep -qiE '"pg"|psycopg|asyncpg|org\.postgresql|postgresql|jackc/pgx|lib/pq|sqlx.*postgres|tokio-postgres|"postgres"|provider\s*=\s*"postgresql"' <<<"$deps" && found+=(postgres)
  grep -qiE '"mysql2?"|mysqlclient|pymysql|mysql-connector|go-sql-driver/mysql|provider\s*=\s*"mysql"' <<<"$deps" && found+=(mysql)
  grep -qiE '"mongoose"|"mongodb"|pymongo|motor|mongodb-driver|spring-boot-starter-data-mongodb|mongo-driver' <<<"$deps" && found+=(mongodb)
  grep -qiE '"redis"|"ioredis"|(^|[^a-z])redis([^a-z]|$)|spring-boot-starter-data-redis|go-redis' <<<"$deps" && found+=(redis)
  local uniq
  uniq="$(printf '%s\n' "${found[@]}" | awk 'NF && !seen[$0]++')"
  # mysql and mariadb are interchangeable for an app: keep one.
  if grep -qx mariadb <<<"$uniq"; then uniq="$(grep -vx mysql <<<"$uniq")"; fi
  printf '%s\n' "$uniq"
}

# services_start <names, comma or space separated; each may carry an image tag: postgres:15>
services_start() {
  local spec name tag
  has_cmd docker || { warn "Docker isn't available, so the services ($1) can't be started."; return 0; }
  for spec in ${1//,/ }; do
    name="${spec%%:*}"; tag=""; [[ "$spec" == *:* ]] && tag="${spec#*:}"
    case "$name" in
      postgres|postgresql) service_postgres "${tag:-16}" ;;
      mysql)               service_mysql "mysql" "${tag:-8.4}" ;;
      mariadb)             service_mysql "mariadb" "${tag:-11}" ;;
      mongo|mongodb)       service_mongodb "${tag:-7}" ;;
      redis)               service_redis "${tag:-7}" ;;
      none|"")             ;;
      *) warn "Unknown service '$name' (supported: postgres, mysql, mariadb, mongodb, redis)" ;;
    esac
  done
}

# service_wait <container> <seconds> <command run inside it that succeeds when it's ready>
service_wait() {
  local c="$1" t="$2"; shift 2
  for _ in $(seq 1 "$t"); do
    if docker exec "$c" "$@" >/dev/null 2>&1; then return 0; fi
    sleep 1
  done
  docker logs --tail 20 "$c" >&2 || true
  die "Service $c did not become ready within ${t}s."
}

service_run() {
  local c="$1"; shift
  docker rm -f "$c" >/dev/null 2>&1 || true
  retry_network docker pull -q "${@: -1}" >/dev/null
  docker run -d --name "$c" "$@" >/dev/null
  LN_SERVICES_STARTED+=("$c")
}

service_postgres() {
  info "Starting PostgreSQL $1"
  service_run liveniro-postgres -p 5432:5432 -e POSTGRES_USER=liveniro -e POSTGRES_PASSWORD=liveniro -e POSTGRES_DB=liveniro "postgres:$1"
  service_wait liveniro-postgres 60 pg_isready -U liveniro -d liveniro
  sleep 1   # pg_isready can succeed during the init restart; give it a moment
  service_wait liveniro-postgres 30 psql -U liveniro -d liveniro -c 'select 1'
  export DATABASE_URL="postgresql://liveniro:liveniro@localhost:5432/liveniro"
  export POSTGRES_HOST=localhost POSTGRES_PORT=5432 POSTGRES_USER=liveniro POSTGRES_PASSWORD=liveniro POSTGRES_DB=liveniro
  export PGHOST=localhost PGPORT=5432 PGUSER=liveniro PGPASSWORD=liveniro PGDATABASE=liveniro
  export DB_CONNECTION=pgsql DB_HOST=127.0.0.1 DB_PORT=5432 DB_DATABASE=liveniro DB_USERNAME=liveniro DB_PASSWORD=liveniro
  export SPRING_DATASOURCE_URL="jdbc:postgresql://localhost:5432/liveniro" SPRING_DATASOURCE_USERNAME=liveniro SPRING_DATASOURCE_PASSWORD=liveniro
}

service_mysql() {
  local img="$1" ver="$2"
  info "Starting $img $ver"
  service_run liveniro-mysql -p 3306:3306 -e MYSQL_ROOT_PASSWORD=liveniro -e MYSQL_USER=liveniro -e MYSQL_PASSWORD=liveniro \
    -e MYSQL_DATABASE=liveniro -e MARIADB_ROOT_PASSWORD=liveniro -e MARIADB_USER=liveniro -e MARIADB_PASSWORD=liveniro \
    -e MARIADB_DATABASE=liveniro "$img:$ver"
  if [ "$img" = mariadb ]; then
    service_wait liveniro-mysql 90 healthcheck.sh --connect --innodb_initialized
  else
    service_wait liveniro-mysql 90 mysql -uliveniro -pliveniro -h127.0.0.1 -e 'select 1' liveniro
  fi
  export DATABASE_URL="mysql://liveniro:liveniro@127.0.0.1:3306/liveniro"
  export MYSQL_HOST=127.0.0.1 MYSQL_PORT=3306 MYSQL_USER=liveniro MYSQL_PASSWORD=liveniro MYSQL_DATABASE=liveniro
  export DB_CONNECTION=mysql DB_HOST=127.0.0.1 DB_PORT=3306 DB_DATABASE=liveniro DB_USERNAME=liveniro DB_PASSWORD=liveniro
  export SPRING_DATASOURCE_URL="jdbc:mysql://127.0.0.1:3306/liveniro" SPRING_DATASOURCE_USERNAME=liveniro SPRING_DATASOURCE_PASSWORD=liveniro
}

service_mongodb() {
  info "Starting MongoDB $1"
  service_run liveniro-mongodb -p 27017:27017 "mongo:$1"
  service_wait liveniro-mongodb 60 mongosh --quiet --eval 'db.runCommand({ ping: 1 })'
  export MONGODB_URI="mongodb://localhost:27017/liveniro" MONGO_URI="mongodb://localhost:27017/liveniro" MONGO_URL="mongodb://localhost:27017/liveniro"
  export SPRING_DATA_MONGODB_URI="mongodb://localhost:27017/liveniro"
}

service_redis() {
  info "Starting Redis $1"
  service_run liveniro-redis -p 6379:6379 "redis:$1"
  service_wait liveniro-redis 30 redis-cli ping
  export REDIS_URL="redis://localhost:6379" REDIS_HOST=localhost REDIS_PORT=6379
  export SPRING_DATA_REDIS_HOST=localhost SPRING_DATA_REDIS_PORT=6379
}

services_stop() {
  local c
  for c in "${LN_SERVICES_STARTED[@]}"; do docker rm -f "$c" >/dev/null 2>&1 || true; done
  if [ -n "${LN_COMPOSE_DIR:-}" ]; then
    (cd "$LN_COMPOSE_DIR" && docker compose -p liveniro down -v --remove-orphans >/dev/null 2>&1) || true
  fi
}

# env_from_example : many web apps won't start without a .env; copy the example the repo provides.
# Values exported above for the services take precedence (frameworks read real env over .env).
env_from_example() {
  local f
  [ -f .env ] && return 0
  for f in .env.example .env.sample .env.dist .env.template .env.local.example; do
    if [ -f "$f" ]; then cp "$f" .env; info "Created .env from $f"; return 0; fi
  done
}
