#!/usr/bin/env bash
# One-time setup of the free analytics database (Cloudflare D1) and deploy of the Worker.
cd "$(dirname "$0")/../worker" || exit 1
NAME=velvora-analytics
npx wrangler d1 create "$NAME" 2>&1 | tee /tmp/d1.txt || true
ID=$(grep -oE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' /tmp/d1.txt | head -1)
if [ -z "$ID" ]; then
  npx wrangler d1 list --json > /tmp/d1list.json 2>/dev/null || true
  ID=$(python3 -c "import json;d=json.load(open('/tmp/d1list.json'));print(next((x.get('uuid','') for x in d if x.get('name')=='$NAME'),''))" 2>/dev/null)
fi
echo "D1 database id: $ID"
if [ -z "$ID" ]; then echo "Could not find the database id. Run 'npx wrangler d1 list' and add it by hand."; exit 1; fi
if ! grep -q 'binding = "DB"' wrangler.toml; then
  printf '\n[[d1_databases]]\nbinding = "DB"\ndatabase_name = "%s"\ndatabase_id = "%s"\n' "$NAME" "$ID" >> wrangler.toml
  echo "added the DB binding to wrangler.toml"
fi
npx wrangler d1 execute "$NAME" --remote --file=schema.sql
npx wrangler deploy
