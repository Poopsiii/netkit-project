#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
url=https://deb.debian.org/debian/pool/non-free/n/netperf/netperf_2.7.0-0.1_amd64.deb
curl -fsSL --retry 3 "$url" -o "$tmp/netperf.deb"
echo "c20d6afd858945a6e7b35b560d6764192fe35fa0a00e7d78b7bb0ac62df761b2  $tmp/netperf.deb" | sha256sum -c -
dpkg-deb -x "$tmp/netperf.deb" "$tmp/pkg"
k=(sudo k3s kubectl)
"${k[@]}" create namespace e3-netperf --dry-run=client -o yaml | "${k[@]}" apply -f -
"${k[@]}" -n e3-netperf create configmap netperf-270-amd64 \
    --from-file="$tmp/pkg/usr/bin/netperf" --from-file="$tmp/pkg/usr/bin/netserver" \
    --dry-run=client -o yaml | "${k[@]}" apply --server-side --field-manager=e3-netperf -f -
