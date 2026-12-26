# ADR-0002: Private certificate authority design

| | |
|---|---|
| Status | Accepted |
| Date | 2026-12-25 |
| Deciders | Omajuwa Okotie (OO) |
| Work item | AB#3 |

## Context

The sponsor bank requires TLS everywhere and mTLS between services (SR-08). Internal services in the lab (mesh, Harbor, Keycloak, OpenBao, the LLM gateway) need certificates from a CA that SterlingLine controls; public CAs do not issue for internal names. How the CA is built decides how bad a key compromise would be.

## Decision

1. **Two tiers.** An offline root CA signs only intermediates. An online issuing (intermediate) CA signs every lab certificate, later through cert-manager.
2. **Algorithm: ECDSA P-256** for both. Widely supported by Kubernetes, Istio, browsers and cert-manager; smaller and faster than RSA at equal strength.
3. **Validity:** root 10 years, intermediate 3 years, leaf certificates 90 days or less (issued automatically, so short lifetimes cost nothing).
4. **The root key is offline:** copied to an encrypted USB drive and the password manager, then deleted from the laptop. It comes online only to sign a new intermediate.
5. **The intermediate key is encrypted** with a password now, and moves into OpenBao, used by cert-manager, in Phase 3.
6. **Tooling: smallstep `step` CLI** (v0.31.1) to create both CAs.

## Alternatives considered

- **Single-tier CA:** simpler, but if the one online key leaks, every certificate and the trust anchor itself must be replaced everywhere. Rejected.
- **RSA 4096:** stronger margin, but larger and slower, with no compatibility benefit here. Rejected for now.
- **Post-quantum algorithms (ML-DSA):** not yet supported across Kubernetes, Istio and cert-manager. Revisit when they are; the short leaf lifetimes make a later switch easier.
- **A managed CA service (for example Azure Key Vault certificates with a private CA):** the target for production in Azure; the lab mirrors its two-tier shape so the move is straightforward.

## Consequences

- A leaked intermediate is replaced by signing a new one with the root; the trust anchor in every client does not change.
- Using the root requires the offline key, which is slow on purpose. Each use is recorded in `lab/pki/README.md`.
- The intermediate key on the laptop is a risk until Phase 3 (encrypted, outside the repo, recorded in the risk register).
- Short leaf lifetimes depend on automation (cert-manager); manual certificates are not issued.
