# Lab PKI

Offline only: encrypted disk image (AES-256) in cloud storage; image and key passwords in the password manager. Never on the laptop or in Git

## Edge server certificate (F07)

`scripts/issue-server-cert.sh` issues a 90-day leaf certificate for `localhost`,
`sterlingline.local` and `127.0.0.1` from the Issuing CA. It asks for the Issuing CA key
password. The certificate (bundled with the intermediate) and its unencrypted key are
written to `~/sterlingline-pki/server.crt` and `server.key`, outside the repository, and
mounted into nginx as Compose secrets. Renew before expiry with the same script, then
`docker compose up -d --force-recreate web`.

To trust the chain on this Mac (browser padlock, curl, testssl.sh):

```
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain lab/pki/root_ca.crt
```
