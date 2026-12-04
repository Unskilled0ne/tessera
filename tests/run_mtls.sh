#!/usr/bin/env bash
# tessera mutual-TLS proof: a service that demands a client certificate must
# admit ONLY a certificate signed by its trusted CA. Three identities are tried:
#   - a client cert signed by the trusted CA  -> 200 (admitted)
#   - no client cert at all                    -> rejected (not 200)
#   - a client cert signed by a rogue CA       -> rejected (not 200)
#
# Certs are generated fresh; the client runs on the compose network (no host
# port), so the proof is deterministic and never collides with the host.
set -uo pipefail

cd "$(dirname "$0")/.." || exit 1
COMPOSE=(docker compose)
CURL_IMG=curlimages/curl:8.11.1
OPENSSL_IMG=debian:12-slim

cleanup() { "${COMPOSE[@]}" down -v --remove-orphans >/dev/null 2>&1 || true; }
trap cleanup EXIT

echo "== generating PKI (trusted CA, server, valid client, rogue client) =="
docker run --rm -v "$PWD":/w -w /w "$OPENSSL_IMG" \
  sh -c "apt-get -qq update >/dev/null 2>&1 && apt-get -qq install -y openssl >/dev/null 2>&1 && bash pki/gen.sh"

echo "== starting the mTLS service =="
"${COMPOSE[@]}" up -d >/dev/null 2>&1
NET=$(docker inspect -f '{{range $k,$v := .NetworkSettings.Networks}}{{$k}}{{end}}' \
      "$("${COMPOSE[@]}" ps -q mtls)")
[[ -n "$NET" ]] || { echo "FAIL: no compose network"; exit 1; }

req() {  # curl args -> prints http code (000 if the TLS layer refused)
  docker run --rm --network "$NET" -v "$PWD/pki/out":/c:ro "$CURL_IMG" \
    -s -o /dev/null -w '%{http_code}' "$@" || echo "000"
}

echo "== waiting for the service to answer TLS =="
up=0
for _ in $(seq 1 30); do
  c=$(req --cacert /c/ca.crt --cert /c/client.crt --key /c/client.key https://mtls:8443/)
  [[ "$c" == "200" ]] && { up=1; break; }
  sleep 2
done
[[ "$up" == 1 ]] || { echo "FAIL: service never admitted the valid client"; "${COMPOSE[@]}" logs mtls | tail -15; exit 1; }

PASS=0; FAIL=0
check() {  # <name> <expect-200|expect-reject> <code>
  local name="$1" mode="$2" code="$3"
  if [[ "$mode" == "expect-200" && "$code" == "200" ]]; then echo "  PASS: $name admitted (200)"; PASS=$((PASS+1))
  elif [[ "$mode" == "expect-reject" && "$code" != "200" ]]; then echo "  PASS: $name rejected ($code)"; PASS=$((PASS+1))
  else echo "  FAIL: $name got $code (mode $mode)"; FAIL=$((FAIL+1)); fi
}

echo
echo "== identity checks =="
check "valid client cert"      expect-200    "$(req --cacert /c/ca.crt --cert /c/client.crt --key /c/client.key https://mtls:8443/)"
check "no client cert"         expect-reject "$(req --cacert /c/ca.crt https://mtls:8443/)"
check "rogue-CA client cert"   expect-reject "$(req --cacert /c/ca.crt --cert /c/rogue.crt --key /c/rogue.key https://mtls:8443/)"

echo
echo "=============================================="
echo " tessera mTLS: ${PASS} passed, ${FAIL} failed"
echo "=============================================="
[[ "$FAIL" -eq 0 ]]
