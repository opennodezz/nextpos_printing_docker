#!/usr/bin/env bash
# ============================================================
# Reset and Recreate ERPNext/Frappe Site (with auto config)
# ============================================================

set -euo pipefail

# Load values from .env
SITE_NAME=$(grep SITE_NAME .env | cut -d= -f2)
SITE_DB_NAME=$(grep SITE_DB_NAME .env | cut -d= -f2)
MYSQL_ROOT_PASSWORD=$(grep MYSQL_ROOT_PASSWORD .env | cut -d= -f2)
FRAPPE_ADMIN_PASSWORD=$(grep FRAPPE_ADMIN_PASSWORD .env | cut -d= -f2)

BACKEND_CONTAINER="nextpos-image-builder-backend-1"
DB_CONTAINER="nextpos-image-builder-db-1"

echo "==========================================="
echo " Resetting Frappe Site: $SITE_NAME"
echo " Database: $SITE_DB_NAME"
echo "==========================================="

# Step 1. Remove old site folder
echo "Removing site folder if exists..."
docker exec -it $BACKEND_CONTAINER rm -rf /home/frappe/frappe-bench/sites/$SITE_NAME || true

# Step 2. Drop old database
echo "Dropping database if exists..."
docker exec -i $DB_CONTAINER mysql -u root -p${MYSQL_ROOT_PASSWORD} \
  -e "DROP DATABASE IF EXISTS ${SITE_DB_NAME};"

# Step 3. Recreate site
echo "Creating new site..."
docker exec -it $BACKEND_CONTAINER bench new-site $SITE_NAME \
  --db-name $SITE_DB_NAME \
  --mariadb-root-username root \
  --mariadb-root-password $MYSQL_ROOT_PASSWORD \
  --admin-password $FRAPPE_ADMIN_PASSWORD \
  --db-host db

# Step 4. Fix common_site_config.json
echo "Fixing common_site_config.json..."
docker exec -it $BACKEND_CONTAINER bash -c "
  bench set-config -g db_host db &&
  bench set-config -gp db_port 3306 &&
  bench set-config -g redis_cache redis://redis-cache:6379 &&
  bench set-config -g redis_queue redis://redis-queue:6379 &&
  bench set-config -g redis_socketio redis://redis-socketio:6379 &&
  bench set-config -gp socketio_port 9000
"

# Step 5. Run migrate
echo "Running bench migrate..."
docker exec -it $BACKEND_CONTAINER bench --site $SITE_NAME migrate

echo "==========================================="
echo " Site $SITE_NAME recreated and configured!"
echo "==========================================="
