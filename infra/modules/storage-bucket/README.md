# Module: storage-bucket

**Version:** 1.0.0 (git tag `infra/modules/storage-bucket/v1.0.0`)

**Insecure on purpose.** This first version recreates the client's KYC bucket exactly as
it was found (incident 2, AB#21): anonymous blob reads, account keys enabled, no
lifecycle rule, no private endpoint. It exists to produce the "before" evidence and is
replaced by v2.0.0 in the next pull request. Do not use it for real data.
