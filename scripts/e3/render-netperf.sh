#!/usr/bin/env bash
set -euo pipefail
if [[ $# != 4 ]]; then
    echo 'Usage: render-netperf.sh pod|hostNetwork same-node|cross-node CLIENT_NODE AGENT_NODE' >&2
    exit 2
fi
case $1 in pod) host=false;; hostNetwork) host=true;; *) exit 2;; esac
client=$3
agent=$4
for node in "$client" "$agent"; do
    [[ $node =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]] || exit 2
done
case $2 in
    same-node) server=$client;;
    cross-node) [[ $client != "$agent" ]] || exit 2; server=$agent;;
    *) exit 2;;
esac
root=$(cd "$(dirname "$0")/../.." && pwd)
sed -e "s/CLIENT_NODE/\"$client\"/g" -e "s/SERVER_NODE/\"$server\"/g" \
    -e "s/HOST_NETWORK/$host/g" "$root/configs/e3/netperf-pods.yaml.in"
