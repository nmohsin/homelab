# Updating the ProtonVPN Config

When you download a new WireGuard config from ProtonVPN, apply these edits first:

1. **Remove the `DNS` line** entirely (breaks Tailscale DNS)
2. **Remove the IPv6 address** from the `Address` line (keep only IPv4 — Gluetun doesn't support IPv6 interface addresses)
3. **Uncomment the IPv6 endpoint** (needed for connectivity)
4. **Ensure `AllowedIPs` excludes `100.64.0.0/10`** (Tailscale CGNAT range — including it breaks Tailscale)

Then encrypt and commit from the Mac:

```bash
cp /path/to/edited/protonvpn.conf secrets/protonvpn.conf
sops --encrypt --in-place secrets/protonvpn.conf
git add secrets/protonvpn.conf
git commit -m "Update encrypted ProtonVPN config"
git push
```

The change goes live at the next morning auto-upgrade. A VPN change stops downloads if it's wrong, so it's better to deploy it right away while you can check it, on moyfii:

```bash
sudo nixos-rebuild switch --refresh --flake 'github:nmohsin/homelab#homelab'
sudo docker logs gluetun --tail 50   # look for a healthy tunnel and a forwarded port
```

Switching to a different VPN provider changes the egress ASN, which needs a new MyAnonaMouse session for Mousehole.
