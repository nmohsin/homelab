_: {
  # Decrypt secrets using the machine's SSH host key — no user interaction needed at boot.
  # Each secret is declared with sops.secrets.<name> in the module that uses it.
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
}
