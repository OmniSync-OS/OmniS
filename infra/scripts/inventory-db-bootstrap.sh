#!/bin/bash
# Runs on the private SSM access node (via qa-ops.ps1 -Action BootstrapInventoryDb).
# Creates the limited inventory_app MariaDB user and stores its credentials in the
# service secret. Passwords never leave AWS and are never printed.
# Required environment: MASTER_SECRET_ARN, DB_HOST, SERVICE_SECRET_ID, AWS_REGION.
set -euo pipefail
umask 077
work=$(mktemp -d /dev/shm/inventory-db.XXXXXX)
trap 'rm -rf "$work"' EXIT

dnf install -y -q mariadb105 > /dev/null
curl -fsS -o "$work/ca.pem" https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem
echo "90a6f1a7978a1b1b096dca6c57511ca48d3b8cf052f8e704baf358f34ea2f21b  $work/ca.pem" | sha256sum -c --quiet -

aws secretsmanager get-secret-value --region "$AWS_REGION" --secret-id "$MASTER_SECRET_ARN" \
  --query SecretString --output text > "$work/master.json"
python3 - "$work" <<'PY'
import json, secrets, sys
work = sys.argv[1]
master = json.load(open(f"{work}/master.json"))
app_password = secrets.token_hex(32)
open(f"{work}/client.cnf", "w").write(
    "[client]\nuser=%s\npassword=\"%s\"\n" % (master["username"], master["password"]))
open(f"{work}/app.txt", "w").write(app_password)
open(f"{work}/grants.sql", "w").write(
    "CREATE USER IF NOT EXISTS 'inventory_app'@'%%' IDENTIFIED BY '%s' REQUIRE SSL;\n"
    "ALTER USER 'inventory_app'@'%%' IDENTIFIED BY '%s' REQUIRE SSL;\n"
    "GRANT ALL PRIVILEGES ON inventory_db.* TO 'inventory_app'@'%%';\n" % (app_password, app_password))
PY

mariadb --defaults-extra-file="$work/client.cnf" --host="$DB_HOST" --port=3306 \
  --ssl-ca="$work/ca.pem" --ssl-verify-server-cert < "$work/grants.sql"

# A brand-new secret has no value yet.
if ! aws secretsmanager get-secret-value --region "$AWS_REGION" --secret-id "$SERVICE_SECRET_ID" \
  --query SecretString --output text > "$work/service.json" 2> /dev/null; then
  echo "{}" > "$work/service.json"
fi
python3 - "$work" <<'PY'
import json, os, sys
work = sys.argv[1]
secret = json.load(open(f"{work}/service.json"))
secret.update({
    "DB_HOST": os.environ["DB_HOST"], "DB_PORT": "3306",
    "DB_USERNAME": "inventory_app", "DB_PASSWORD": open(f"{work}/app.txt").read(),
})
json.dump(secret, open(f"{work}/service.json", "w"))
PY
aws secretsmanager put-secret-value --region "$AWS_REGION" --secret-id "$SERVICE_SECRET_ID" \
  --secret-string "file://$work/service.json" --query VersionId --output text > /dev/null
echo "inventory_app ready and stored in $SERVICE_SECRET_ID"
