---
title: Security and limits
description: "MongoDB versions tested with Blood, TLS and login requirements, and unsupported driver features."
nav_order: 8
---

# Security and limits

CI tests MongoDB 7.0, 8.0, 8.3 and 9.0: replica sets with injected failures, compression and failover, a standalone server with TLS and SCRAM, and MongoDB's shared driver tests. The wire version check rejects servers older than 4.2. A MongoDB 8.0 cluster on Atlas's shared tier passed the same tests of the whole client by hand, apart from what that tier refuses. Failover on Atlas and sharded deployments remain unverified.

Atlas's smaller tiers refuse some operations that other servers allow, such as `$where`. They also refuse variables from `let` in updates, with the code 8000.

## Security

### Connections and logins

`mongodb://` uses plain text by default. Set `tls=true` to enable TLS. `mongodb+srv://` enables it by default. The driver checks the certificate and host name and never falls back to plain text. Invalid values for `tls`, `ssl` or `tlsCAFile` fail the connection.

Blood 0.0.30 supports TLS 1.3 only. The runtime's TLS and cryptography are unaudited. Use a test deployment.

Set `authMechanism=SCRAM-SHA-256` to require that mechanism. Otherwise negotiation can select SCRAM-SHA-1. Empty, repeated or invalid mechanism settings fail. SCRAM-SHA-256 passwords must be printable ASCII because the driver lacks Unicode SASLprep.

Compression defaults to off. The driver never compresses logins. Compressing secrets alongside user-controlled data can reveal information through message sizes even with TLS.

### Filters and errors

Extract typed values from incoming requests and build filters yourself. A user-supplied document can introduce operators into a filter, update or pipeline, or override options. Only pass trusted commands to `run_command`.

`Config` hides credentials and login refusals omit the server's message. Other errors can contain document data such as a duplicate key value. Keep raw errors out of user responses and public logs.

[Report a vulnerability privately](https://github.com/infinitytmbots/mongo.blood/security/advisories/new).

## Unsupported features

- TLS 1.2, X.509 client certificates, client-side field level encryption and Kerberos, LDAP, AWS or OIDC authentication
- Transactions on sharded clusters, GridFS, load balancers, proxies, Unix sockets and `maxStalenessSeconds`
- Driver monitoring and logging events. Set `appName` to identify the client in MongoDB's slow command logs.

## Server discovery and timeouts

The driver checks servers during operations. The first operation after a failure can take longer while it discovers the new primary. `mongodb+srv://` reads name servers from `/etc/resolv.conf` and does not work on Windows.

An [operation deadline](connect.html#options) covers server selection, pool checkout, network I/O, retries and all batches of a single write. A cursor uses a separate deadline for each batch. Synchronous system DNS, local computation and application callbacks can run past the deadline.
