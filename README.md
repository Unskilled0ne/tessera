# tessera

An nginx service with mutual TLS. Only clients with a certificate from the trusted CA get in.

| Client | Certificate | Result |
|---|---|---|
| `alice` | Signed by the trusted CA | 200 |
| Anonymous | None | 403 |
| `mallory` | Signed by another CA | 400 |

## Run

Requires Docker with Compose.

```bash
bash tests/run_mtls.sh
```

- [`pki/gen.sh`](pki/gen.sh) creates new CAs and certificates with OpenSSL.
- [`server/nginx.conf`](server/nginx.conf) holds the access policy.
- [`tests/run_mtls.sh`](tests/run_mtls.sh) checks the three cases.

## Limits

- Certificate revocation and expiry are not tested.
- It covers one service and one CA, without intermediate certificates.
- The keys are generated for the test and are not secrets.

## License

[MIT](LICENSE)
