# tessera

**Mutual TLS, proven: the service admits only a client holding a certificate from its trusted CA.**

A *tessera* was a Roman token you presented to prove who you were. This one is a
client certificate. `tessera` stands up a service that demands mutual TLS and
proves the zero-trust property that matters: **a caller gets in only with a
certificate signed by the trusted CA — no certificate, or one from any other CA,
is turned away.**

```
client cert signed by the trusted CA   ─►  200  (admitted)
no client certificate                   ─►  rejected
client cert signed by a rogue CA        ─►  rejected
```

CI generates the PKI fresh, starts the service, and asserts all three outcomes
on every push.

## What it proves

| Caller | Certificate | Result |
|---|---|---|
| `alice` | signed by the trusted CA | **200** admitted |
| anonymous | none presented | **403** rejected (`$ssl_client_verify = NONE`) |
| `mallory` | signed by a rogue CA | **400** rejected (verification failed) |

The service is nginx with `ssl_verify_client optional` and an explicit deny on
anything but `SUCCESS`, so every outcome is a clean HTTP status rather than an
opaque TLS abort — the proof reads the policy, not a connection error.

## How it works

- [`pki/gen.sh`](pki/gen.sh) builds a trusted CA, a server certificate, a valid
  client certificate, and a **rogue CA + client certificate** representing an
  untrusted issuer — all with OpenSSL, fresh each run.
- [`docker-compose.yml`](docker-compose.yml) runs the mTLS nginx service (pinned
  by digest). **No host port is published**; the test client runs on the compose
  network and reaches the service by name, so the proof is deterministic and
  never collides with the host.
- [`tests/run_mtls.sh`](tests/run_mtls.sh) waits until the valid client is
  admitted, then asserts the two rejections.

```bash
bash tests/run_mtls.sh
```

Expected tail:

```
 tessera mTLS: 3 passed, 0 failed
```

## Layout

```
pki/gen.sh            OpenSSL PKI: trusted CA, server, valid client, rogue CA + client
server/nginx.conf     mTLS policy (ssl_verify_client optional + deny non-SUCCESS)
docker-compose.yml    the mTLS service, pinned by digest, on a private network
tests/run_mtls.sh     the three-way identity proof
.github/workflows/    CI: the mTLS proof + shellcheck
```

## Limits (what this does and does not prove)

- **It proves issuer trust and presence, not full PKI lifecycle.** The check is:
  only a certificate chaining to the trusted CA is admitted. It does **not**
  exercise revocation (CRL/OCSP), expiry handling, name-constraint or EKU
  policy, or certificate pinning — each a real layer a production mTLS deployment
  needs, and a natural extension here.
- **One CA, one hop.** It is a single service verifying a client, not a service
  mesh with rotating identities (SPIFFE/SVID) or intermediate chains.
- **All keys and CAs are generated locally for the test** and are not secrets;
  the rogue CA exists only to represent an untrusted issuer.

## License

MIT — see [LICENSE](LICENSE).
