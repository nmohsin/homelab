# Adding a New Encrypted Secret

1. Place the plaintext file in `secrets/`
2. Encrypt it: `sops --encrypt --in-place secrets/<filename>`
3. Add a `sops.secrets.<name>` entry (with `sopsFile` and permissions) in the module that uses it
4. Reference the decrypted path (`config.sops.secrets.<name>.path`) in the consuming module
5. Commit the encrypted file (never commit plaintext secrets)
