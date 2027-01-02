# Roadmap

What the driver still lacks, in the order it is planned. The numbers are tests of [MongoDB's specifications](specs/README.md) on MongoDB 8.0. Version 0.4.0 passes 1,640 of 2,060 (79.6%), skips 396 and deliberately differs in 24. Another 20 rows of the compatibility table have no test runner yet.

Plans can change. Each release also updates the documentation, the [skill](skills/mongo-blood/SKILL.md) and the tests, and turns on the specification tests of what it adds.

## 0.5: see what it does, and keep it steady

- Events for commands, connections and servers, for logs, metrics and tracing. This also lets 35 connection pool and 23 command monitoring test files run.
- A minimum pool size and a limit on connections being opened at once.
- Server checks in the background, so that the first operation after a failover doesn't wait for them.
- Timeouts that follow the client-side operations timeout specification. `timeout_ms` exists, but none of its 28 test files run.

## 0.6: Atlas and sharded clusters

- Transactions on sharded clusters, and sharded clusters in CI.
- `maxStalenessSeconds` (32 test files), `srvMaxHosts`, `srvServiceName` and DNS checks for new routers.
- The overload labels of MongoDB 9 and their retries.
- Bulk writes across collections, with MongoDB 8's `bulkWrite` command (58 skipped tests).

## 0.7: files and more logins

- GridFS (40 skipped tests, and 9 test files of its own).
- AWS and OIDC logins.
- The Stable API, and search index management.

## Waiting for Blood

- X.509 logins: Blood's TLS client can't send a certificate.
- TLS 1.2: Blood supports only 1.3.
- Production use: Blood's TLS and cryptography are unaudited.

## Not planned

The deprecated `count` and `mapReduce` helpers, the `rawData` option, which is for MongoDB's own teams, SOCKS5 proxies, load balancers, Kerberos, and client-side field level encryption.
