#!/usr/bin/env bash
# Builds the signed Typoer APK from ../Typoer-Android, writes public/latest.json, uploads the
# release to GitHub, pushes public/ and deploys it to typoer-packages.spidey.in. See README.md.
set -euo pipefail

version=${1:?usage: release.sh <version> [--dry-run]}
dry_run=${2:-}
url=https://typoer-packages.spidey.in
root=$(cd "$(dirname "$0")/.." && pwd)
app=${TYPOER_APP:-$root/../Typoer-Android}
files=$root/dist/$version
apk=Typoer-$version.apk

# The app's own version has to match, so the build and its name agree.
grep -q "versionName = \"$version\"" "$app/app/build.gradle.kts" \
  || { echo "versionName in $app/app/build.gradle.kts isn't $version" >&2; exit 1; }
[[ -f $app/keystore.properties ]] || { echo "no $app/keystore.properties: the APK would be unsigned" >&2; exit 1; }

(cd "$app" && ./gradlew -q assembleRelease)
mkdir -p "$files"
cp "$app/app/build/outputs/apk/release/app-release.apk" "$files/$apk"

public=$root/public
mkdir -p "$public"
cat > "$public/index.html" <<HTML
<!DOCTYPE html>
<meta http-equiv="refresh" content="0; url=https://www.spidey.in/typoer/">
<title>Typoer downloads</title>
<a href="https://www.spidey.in/typoer/">Typoer</a>
HTML

# What the website reads for the version, size, checksum and link.
python3 - "$version" "$files/$apk" "$url" > "$public/latest.json" <<'PY'
import hashlib, json, os, sys
version, path, url = sys.argv[1:]
name = os.path.basename(path)
with open(path, "rb") as f:
    sha256 = hashlib.sha256(f.read()).hexdigest()
print(json.dumps({"version": version, "apk": {
    "file": name, "url": f"{url}/download/{name}", "sha256": sha256,
    "size": f"{os.path.getsize(path) / 1e6:.1f} MB"}}, indent=2))
PY
cat > "$public/_headers" <<HDR
/latest.json
  Access-Control-Allow-Origin: *
  Cache-Control: public, max-age=300
HDR

if [[ $dry_run == --dry-run ]]; then
  echo "built $files and $public, nothing uploaded"
  exit 0
fi

(cd "$files" && sha256sum -- *.apk > SHA256SUMS)
cd "$root"
if gh release view "v$version" >/dev/null 2>&1; then
  gh release upload "v$version" "$files"/* --clobber
else
  gh release create "v$version" "$files"/* --title "Typoer $version" \
    --notes "Download and setup: https://www.spidey.in/typoer/"
fi
git add public
git commit -m "Release $version"
git push
npx -y wrangler@4 deploy
