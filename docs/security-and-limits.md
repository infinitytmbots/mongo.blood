---
title: Security and limits
description: "Security advice for the Blood MongoDB client, and what it does not support yet: TLS 1.2, X.509, GridFS and more."
nav_order: 8
---

# Security and limits

## Security

- **Use TLS.** With `tls=true`, the certificate and host name are always checked, and nothing falls back to plain text. A mistake such as `tls=yes` is an error.
- **Require the stronger login** with `authMechanism=SCRAM-SHA-256`. Without it, a server may choose SHA-1.
- **Build filters from typed values**, so text from a user stays text. Never pass a user's JSON into a filter, update, pipeline or `run_command`. It can contain operators.
- **Keep server errors private.** They can contain data from your documents. `Config` and login errors don't contain passwords.
- **Think before you compress.** With TLS, compressing secrets next to text an attacker chooses can leak them through the message size. Compression is off by default, and logins are never compressed.

Report vulnerabilities [privately](https://github.com/infinitytmbots/mongo.blood/security/advisories/new).

## What Blood can't do yet

- **TLS 1.2.** Blood speaks TLS 1.3 only.
- **Logins with certificates (X.509).** Blood's TLS can't send a client certificate.
- **Client-side field level encryption.** Other drivers use a C library from MongoDB for it.
- **Kerberos logins.** They depend on system libraries written in C.

## What isn't built yet

- Transactions on sharded clusters, GridFS, load balancers, proxies, Unix sockets and `maxStalenessSeconds`
- Logins with LDAP, AWS or OIDC
- Events for monitoring and logging. MongoDB logs slow commands itself, with your `appName`.

## Good to know

- Tested with MongoDB 7.0 on standalone servers and replica sets. Servers older than 4.2 are refused. MongoDB Atlas, sharded clusters and other versions haven't been tested.
- Servers are checked while you use the client, not in the background, so the first operation after a failure can take longer.
- `mongodb+srv://` doesn't work on Windows.
- Passwords for SCRAM-SHA-256 must be printable ASCII.
