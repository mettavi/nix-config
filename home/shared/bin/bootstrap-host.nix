# scripts/bootstrap-host.nix
# nix run .#bootstrap-host -- my-vps 203.0.113.10 # Standard VPS on port 22
# nix run .#bootstrap-host -- my-vps 127.0.0.1 2222 # Custom SSH port
# nix run .#bootstrap-host -- my-vps 203.0.113.10 22 timotheos ~/.ssh/timotheos-oona_ed25519.pub # Different admin user or SSH key
{ pkgs }:

pkgs.writeShellApplication {
  name = "bootstrap-host";

  runtimeInputs = with pkgs; [
    age
    coreutils
    nixos-rebuild
    openssh
    sops
  ];

  text = ''
    if [ "$#" -lt 2 ]; then
      echo "Usage: bootstrap-host <hostname> <target-ip-or-host> [ssh-port] [admin-user] [ssh-pubkey-path]"
      echo "Example: bootstrap-host my-vps 203.0.113.10 22 timotheos ~/.ssh/timotheos-oona_ed25519.pub"
      exit 1
    fi

    HOST="$1"
    TARGET="$2"
    PORT="''${3:-22}"
    ADMIN_USER="''${4:-timotheos}"
    SSH_PUBKEY="''${5:-$HOME/.ssh/timotheos-oona_ed25519.pub}"

    if [ ! -f "flake.nix" ] || [ ! -d "hosts/$HOST" ]; then
      echo "Error: Run this from the root of your nix-config repo with hosts/$HOST present."
      exit 1
    fi

    SSH_OPTS=(
      -i "$SSH_PUBKEY"
      -p "$PORT"
      -o StrictHostKeyChecking=no
      -o UserKnownHostsFile=/dev/null
    )

    temp="$(mktemp -d)"
    cleanup() {
      rm -rf "$temp"
    }
    trap cleanup EXIT

    echo "==> [1/4] Generating host age key for sops-nix..."
    install -d -m 700 "$temp/var/lib/sops-nix"
    age-keygen -o "$temp/var/lib/sops-nix/key.txt"
    chmod 600 "$temp/var/lib/sops-nix/key.txt"

    PUB_AGE_KEY="$(age-keygen -y "$temp/var/lib/sops-nix/key.txt")"
    echo ""
    echo "========================================================================"
    echo "ACTION REQUIRED:"
    echo "1. Add this public age key to .sops.yaml for '$HOST':"
    echo "   $PUB_AGE_KEY"
    echo "2. Re-encrypt your secrets (e.g., sops updatekeys <secret-file.yaml>)"
    echo "3. Ensure '$HOST-init' and '$HOST' are defined in hosts.nix"
    echo "========================================================================"
    read -r -p "Press Enter once .sops.yaml and secrets are updated (or Ctrl+C to abort)..."

    echo "==> [2/4] Running Stage 1 (nixos-anywhere -> .#''${HOST}-init)..."
    nix run github:nix-community/nixos-anywhere -- \
      --ssh-port "$PORT" \
      --ssh-option "IdentityFile=$SSH_PUBKEY" \
      --generate-hardware-config nixos-generate-config "./hosts/$HOST/hardware-configuration.nix" \
      --extra-files "$temp" \
      --flake ".#''${HOST}-init" \
      "root@$TARGET"

    git add "./hosts/$HOST/hardware-configuration.nix"

    echo "==> [3/4] Waiting for $HOST ($TARGET:$PORT) to reboot into Stage 1..."
    until ssh "''${SSH_OPTS[@]}" -o ConnectTimeout=5 "root@$TARGET" true 2>/dev/null; do
      sleep 3
    done

    echo "==> [4/4] Running Stage 2 (nixos-rebuild switch -> .#$HOST)..."
    NIX_SSHOPTS="''${SSH_OPTS[*]}" \
      nixos-rebuild switch \
      --flake ".#$HOST" \
      --target-host "root@$TARGET"

    echo ""
    echo "Done! '$HOST' is bootstrapped and locked down (subsequent deploys use '$ADMIN_USER@$TARGET --sudo')."
  '';
}
