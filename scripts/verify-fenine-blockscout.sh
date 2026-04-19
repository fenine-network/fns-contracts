#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEPLOY_DIR="$ROOT_DIR/deployments/fenine"
RPC_URL="${RPC_URL:-https://rpc.fene.app}"
CHAIN_ID="${CHAIN_ID:-920}"
VERIFIER_URL="${VERIFIER_URL:-https://explorer.fene.app/api/}"

TMP_FILE="$(mktemp)"
trap 'rm -f "$TMP_FILE"' EXIT

node - <<'NODE' > "$TMP_FILE"
const fs = require('fs');
const path = require('path');
const dir = path.join(process.cwd(), 'deployments/fenine');
const files = fs.readdirSync(dir).filter((f) => f.endsWith('.json') && f !== 'deployments.json' && f !== '.migrations.json').sort();
for (const file of files) {
  const json = JSON.parse(fs.readFileSync(path.join(dir, file), 'utf8'));
  const meta = json.metadata ? JSON.parse(json.metadata) : null;
  if (!json.address || !meta?.compiler?.version) continue;
  const source = (json.sourceName || json.inputSourceName || '').replace(/^project\//, '');
  const contract = json.contractName || path.basename(file, '.json');
  const compiler = `v${meta.compiler.version}`;
  const runs = String(meta.settings?.optimizer?.runs ?? 0);
  const args = json.argsData && json.argsData !== '0x' ? json.argsData : '';
  console.log([contract, json.address, source, compiler, runs, args].join('\t'));
}
NODE

while IFS=$'\t' read -r contract address source compiler runs args; do
  echo "==> Verifying ${contract} (${address})"
  cmd=(forge verify-contract
    --rpc-url "$RPC_URL"
    --verifier blockscout
    --chain "$CHAIN_ID"
    --verifier-url "$VERIFIER_URL"
    --compiler-version "$compiler"
    --num-of-optimizations "$runs"
    "$address"
    "${source}:${contract}")

  if [[ -n "$args" ]]; then
    cmd+=(--constructor-args "$args")
  fi

  FOUNDRY_PROFILE=verify "${cmd[@]}" || true
  echo
done < "$TMP_FILE"
