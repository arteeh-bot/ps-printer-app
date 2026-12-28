#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir scripts bin
cp "$root/Justfile" .
export HOME="$tmp" PATH="$tmp/bin:$PATH"

# Run the real container command locally with no network or retry delays.
cat > scripts/stage-fsdk-version.sh <<'SCRIPT'
#!/usr/bin/env bash
exit 0
SCRIPT
cat > bin/podman <<'SCRIPT'
#!/usr/bin/env bash
set -eu
while [[ "$1" != bash ]]; do shift; done
exec "$@"
SCRIPT
cat > bin/pip <<'SCRIPT'
#!/usr/bin/env bash
set -eu
attempt=$(( $(cat attempts) + 1 ))
echo "$attempt" > attempts
[[ "$attempt" -gt "$FAIL_TIMES" ]]
SCRIPT
cat > bin/buildstream-sbom <<'SCRIPT'
#!/usr/bin/env bash
touch generated
SCRIPT
cp scripts/stage-fsdk-version.sh bin/sleep
chmod +x scripts/stage-fsdk-version.sh bin/*
git init -q
git -c user.name=Test -c user.email=test@example.com commit -s -q --allow-empty -m 'Test revision'

echo 0 > attempts
FAIL_TIMES=1 just sbom
[[ $(cat attempts) == 2 && -f generated ]]

rm generated
echo 0 > attempts
if FAIL_TIMES=3 just sbom; then
    echo 'sbom should fail after three failed installs' >&2
    exit 1
fi
[[ $(cat attempts) == 3 && ! -e generated ]]
echo 'OK: sbom retry'
