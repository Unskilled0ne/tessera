#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p out && cd out
subj() { echo "/C=GR/O=tessera/CN=$1"; }
# Trusted CA
openssl req -x509 -newkey rsa:2048 -nodes -keyout ca.key -out ca.crt -days 3650 -subj "$(subj tessera-ca)" >/dev/null 2>&1
# Server cert signed by CA
openssl req -newkey rsa:2048 -nodes -keyout server.key -out server.csr -subj "$(subj localhost)" >/dev/null 2>&1
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial -out server.crt -days 825 \
  -extfile <(printf "subjectAltName=DNS:localhost,DNS:mtls") >/dev/null 2>&1
# Valid client cert signed by CA
openssl req -newkey rsa:2048 -nodes -keyout client.key -out client.csr -subj "$(subj alice)" >/dev/null 2>&1
openssl x509 -req -in client.csr -CA ca.crt -CAkey ca.key -CAcreateserial -out client.crt -days 825 >/dev/null 2>&1
# UNTRUSTED client cert signed by a rogue CA
openssl req -x509 -newkey rsa:2048 -nodes -keyout rogue-ca.key -out rogue-ca.crt -days 3650 -subj "$(subj rogue-ca)" >/dev/null 2>&1
openssl req -newkey rsa:2048 -nodes -keyout rogue.key -out rogue.csr -subj "$(subj mallory)" >/dev/null 2>&1
openssl x509 -req -in rogue.csr -CA rogue-ca.crt -CAkey rogue-ca.key -CAcreateserial -out rogue.crt -days 825 >/dev/null 2>&1
echo "certs generated"; ls *.crt
chmod 644 *.key
