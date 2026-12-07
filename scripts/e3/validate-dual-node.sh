#!/usr/bin/env bash
set -euo pipefail
mode=${1:?Usage: bash validate-dual-node.sh veth\|netkit}
case "$mode" in veth|netkit) ;; *) exit 2;; esac
k() { sudo k3s kubectl "$@"; }
ns=netkit-e3
k -n "$ns" wait --for=condition=Ready pod "$mode-client" "$mode-local" "$mode-remote" --timeout=180s
k -n "$ns" get pods -o wide
for node in netkit-ubuntu-c netkit-agent-c; do
  pod=$(k -n kube-system get pods -l k8s-app=cilium --field-selector "spec.nodeName=$node" -o jsonpath='{.items[0].metadata.name}')
  status=$(k -n kube-system exec "$pod" -c cilium-agent -- cilium-dbg status)
  printf '%s\n' "$status"
  grep -Eq "Device Mode:[[:space:]]+$mode([[:space:]]|$)" <<< "$status"
done
check() {
  local src=$1 dst=$2 ip response
  ip=$(k -n "$ns" get pod "$dst" -o jsonpath='{.status.podIP}')
  echo "=== $src -> $dst ($ip) ==="
  k -n "$ns" exec "$src" -- ping -c 5 -W 2 "$ip"
  response=$(k -n "$ns" exec "$src" -- wget -T 5 -qO- "http://$ip:8080")
  printf '%s\n' "$response"
  [[ "$response" == "$dst" ]]
}
check "$mode-client" "$mode-local"
check "$mode-client" "$mode-remote"
check "$mode-remote" "$mode-client"
echo 'Connectivity and configured device mode checks passed. Verify kernel link types separately.'
