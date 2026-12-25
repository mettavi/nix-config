# Local QEMU VPS Bootstrap Guide (`nixos-anywhere` + `disko` + `sops-nix`)

Use this workflow to test a new NixOS VPS configuration locally in QEMU before deploying to a live cloud server.

---

## 1. Prepare Temporary Host & Secrets Entries

1. **Create the host directory:**
   ```zsh
   mkdir -p hosts/test-vps
   cp hosts/<existing-vps>/disko-config.nix hosts/test-vps/
   cp hosts/<existing-vps>/configuration.nix hosts/test-vps/
   ```
2. **Verify `disko-config.nix` device path:**
   - If QEMU uses `if=virtio`, set `device = "/dev/vda";` (or use `ide-hd` in QEMU if your config uses `"/dev/sda"`).
3. **Adjust `hosts/test-vps/configuration.nix` for local testing:**
   - Comment out `mettavi.system.profiles.vps` (so static public IPs don't break QEMU DHCP) and ensure `networking.useDHCP = true;`.
   - Comment out live external services (`pangolin`, `pocketId`, `newt`, etc.) that would collide with production tunnels or fail ACME challenges behind NAT.
   - Set `mettavi.system.userConfig.timotheos.hasPassword = false;` (enables passwordless `wheel` `sudo` and skips needing a per-host password secret).
4. **Register `test-vps` in `hosts.nix`:**
   - Add `test-vps-init` to `initHosts` (which sets `PermitRootLogin = "prohibit-password"` and `authorizedKeys` for `root` and `timotheos`).
   - Add `test-vps` to `nixosHosts`.
5. **Generate a temporary `sops-nix` host age key:**
   ```zsh
   temp=\$(mktemp -d)
   install -d -m 700 "\$temp/var/lib/sops-nix"
   nix-shell -p age --run "age-keygen -o \$temp/var/lib/sops-nix/key.txt"
   chmod 600 "\$temp/var/lib/sops-nix/key.txt"
   nix-shell -p age --run "age-keygen -y \$temp/var/lib/sops-nix/key.txt"
   ```
   - Add the printed public key to `.sops.yaml` under a temporary `test-vps` anchor and run `sops updatekeys <secrets-file>.yaml`.

---

## 2. Create Disk & Boot NixOS Minimal ISO in QEMU

1. **Create a 20 GB virtual disk:**
   ```zsh
   nix-shell -p qemu --run "qemu-img create -f qcow2 /tmp/test-vps.qcow2 20G"
   ```
2. **Boot QEMU from any recent NixOS minimal ISO:**
   - _Note:_ Omit `-drive if=pflash,...OVMF` if your `disko-config.nix` uses BIOS/MBR GRUB (like Hostinger VPS); include OVMF only for UEFI configs.
   ```zsh
   nix-shell -p qemu --run '
     qemu-system-x86_64 \
       -enable-kvm -m 4096 -smp 2 \
       -drive file=/tmp/test-vps.qcow2,format=qcow2,if=virtio \
       -cdrom /path/to/nixos-minimal.iso -boot d \
       -netdev user,id=net0,hostfwd=tcp:127.0.0.1:2222-:22 \
       -device virtio-net-pci,netdev=net0
   '
   ```
3. **In the booted QEMU console window:**
   ```bash
   sudo passwd root
   ```

---

## 3. Run Stage 1 (`nixos-anywhere`)

From the root of your `nix-config` repository on your laptop:

```zsh
nix run github:nix-community/nixos-anywhere -- \
  --ssh-port 2222 \
  --ssh-option "IdentityFile=\$HOME/.ssh/timotheos-oona_ed25519.pub" \
  --generate-hardware-config nixos-generate-config ./hosts/test-vps/hardware-configuration.nix \
  --extra-files "\$temp" \
  --flake .#test-vps-init \
  root@127.0.0.1

git add ./hosts/test-vps/hardware-configuration.nix
```

- _(Tip: Pass `-i ~/.ssh/timotheos-oona_ed25519.pub` whenever Home Manager sets `IdentitiesOnly yes` with Bitwarden's SSH agent.)_

---

## 4. Reboot into Disk & Run Stage 2 (`nixos-rebuild switch`)

1. **Close QEMU (`Ctrl+C` in its terminal) and boot directly from `/tmp/test-vps.qcow2` (without `-cdrom`):**
   ```zsh
   nix-shell -p qemu --run '
     qemu-system-x86_64 \
       -enable-kvm -m 4096 -smp 2 \
       -drive file=/tmp/test-vps.qcow2,format=qcow2,if=virtio \
       -netdev user,id=net0,hostfwd=tcp:127.0.0.1:2222-:22 \
       -device virtio-net-pci,netdev=net0
   '
   ```
2. **Deploy the full NixOS configuration (Stage 2):**
   ```zsh
   NIX_SSHOPTS="-i ~/.ssh/timotheos-oona_ed25519.pub -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null" \
     nixos-rebuild switch --flake .#test-vps --target-host root@127.0.0.1
   ```
3. **For any subsequent switches after Stage 2 locks down `PermitRootLogin = "no"`:**
   ```zsh
   NIX_SSHOPTS="-i ~/.ssh/timotheos-oona_ed25519.pub -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null" \
     nixos-rebuild switch --flake .#test-vps --target-host timotheos@127.0.0.1 --sudo
   ```

---

## 5. Verify Inside the VM

SSH in as `timotheos`:

```zsh
ssh -i ~/.ssh/timotheos-oona_ed25519.pub -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null timotheos@127.0.0.1
```

Run these checks:

```bash
# 1. Confirm Btrfs subvolumes mounted properly
findmnt -t btrfs

# 2. Confirm No_COW (+C) applied to swap/database subvolumes
nix-shell -p e2fsprogs --run "lsattr -d /.swapvol /var/lib/postgresql"

# 3. Confirm system & Home Manager SOPS secrets decrypted
sudo ls -la /run/secrets/users/timotheos
ls -la ~/.config/sops/age/keys.txt

# 4. Confirm Home Manager & swap activated cleanly
systemctl status home-manager-timotheos.service
swapon --show
```

---

## 6. Clean Up Temporary Artifacts

1. **Shut down QEMU and delete temp files on your laptop:**
   ```zsh
   # Inside VM:
   sudo poweroff

   # On laptop:
   rm -rf /tmp/test-vps.qcow2 "\$temp"
   ```
2. **Remove `test-vps` from your repository:**
   - Delete `./hosts/test-vps/`.
   - Remove `test-vps-init` and `test-vps` from `hosts.nix`.
   - Remove the `test-vps` key from `.sops.yaml` and run `sops updatekeys <secrets-file>.yaml`.

---

## Real VPS Shortcut (`bootstrap-host` Flake App)

Once verified locally, deploy a real VPS end-to-end with your packaged script:

```zsh
nix run .#bootstrap-host -- <hostname> <ip-address> [ssh-port] [admin-user] [ssh-pubkey]
```
