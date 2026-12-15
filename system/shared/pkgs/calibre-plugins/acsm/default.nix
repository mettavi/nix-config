{
  stdenvNoCC,
  fetchFromGitHub,
  lib,
  pkgs,
  zip,
}:
stdenvNoCC.mkDerivation {
  pname = "acsm-calibre-plugin";
  # Upstream's tags are stale (0.0.16), so track the latest commit instead
  # (--version=branch). The version base comes from PLUGIN_VERSION_TUPLE in the
  # plugin's code and is appended with `-unstable-<commit date>`. updateScript
  # keeps this, rev and hash in sync.
  version = "0.1.1-unstable-2026-12-14";

  src = fetchFromGitHub {
    owner = "Leseratte10";
    repo = "acsm-calibre-plugin";
    rev = "b4441b5c7a03f4499254c7c87acef811cd066820";
    hash = "sha256-aMhF9Q7ZyykTnLI3rLhAn+shMNK585uu4hmZtNHjJ88=";
  };

  nativeBuildInputs = [
    zip
  ];

  buildPhase = ''
    runHook preBuild
    bash ./bundle_calibre_plugin.sh
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -D --mode=0644 --target-directory=$out calibre-plugin.zip
    runHook postInstall
  '';

  passthru = {
    pluginZip = "calibre-plugin.zip";
    updateScript = pkgs.writeShellScript "update-acsm" ''
      set -euo pipefail
      file=${toString ./default.nix}

      ${lib.getExe pkgs.nix-update} \
        --file ${toString ../../../../../update.nix} \
        --version=branch \
        "$UPDATE_NIX_ATTR_PATH"

      rev=$(${lib.getExe pkgs.gnused} -nE 's/^[[:space:]]*rev = "([0-9a-f]{40})";.*/\1/p' "$file")
      tuple=$(${lib.getExe pkgs.curl} -fsSL \
          "https://raw.githubusercontent.com/Leseratte10/acsm-calibre-plugin/$rev/calibre-plugin/__init__.py" \
        | ${lib.getExe pkgs.gnused} -nE 's/^PLUGIN_VERSION_TUPLE = \(([0-9]+), ([0-9]+), ([0-9]+)\).*/\1.\2.\3/p')

      if [ -z "$tuple" ]; then
        echo "could not read PLUGIN_VERSION_TUPLE" >&2
        exit 1
      fi
      ${lib.getExe pkgs.gnused} -i -E "s/version = \"[0-9.]+-unstable-/version = \"$tuple-unstable-/" "$file"
    '';
  };

  meta = {
    description = "Calibre plugin for ACSM->EPUB and ACSM->PDF conversion without Adobe Digital Editions";
    homepage = "https://github.com/Leseratte10/acsm-calibre-plugin";
    platforms = with lib.platforms; linux ++ darwin ++ windows;
    license = lib.licenses.gpl3Only;
  };
}
