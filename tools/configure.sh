#!/usr/bin/env bash
# usage: ADMIN_EMAIL=me@gmail.com PROJECT_ID=my-proj GH_REPO=user/repo bash tools/configure.sh
set -e
: "${ADMIN_EMAIL:?}" "${PROJECT_ID:?}" "${GH_REPO:?}"
cd "$(dirname "$0")/.."
for f in app_src/lib/config.dart firestore.rules site/*.html site/fbconfig.js worker/wrangler.toml; do
  [ -f "$f" ] && sed -i "s|__ADMIN_EMAIL__|$ADMIN_EMAIL|g;s|__PROJECT_ID__|$PROJECT_ID|g;s|__GH_REPO__|$GH_REPO|g" "$f"
done
echo done
