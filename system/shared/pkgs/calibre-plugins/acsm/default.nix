{
  stdenvNoCC,
  fetchFromGitHub,
  lib,
  pkgs,
  zip,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "acsm-calibre-plugin";
  version = "0.1.1";

  src = fetchFromGitHub {
    owner = "Leseratte10";
    repo = "acsm-calibre-plugin";
    tag = "v${finalAttrs.version}";
    hash = "sha256-2Dw7CSFzrAG+GGnIlXRhDBqPiHC2SUnWy047PT1CMU4=";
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
    updateScript = pkgs.nix-update-script {
      extraArgs = [
        "--file"
        ../../../../../update.nix
      ];
    };
  };

  meta = {
    description = "Calibre plugin for ACSM->EPUB and ACSM->PDF conversion without Adobe Digital Editions";
    homepage = "https://github.com/Leseratte10/acsm-calibre-plugin";
    changelog = "https://github.com/Leseratte10/acsm-calibre-plugin/releases/tag/v${finalAttrs.version}";
    platforms = with lib.platforms; linux ++ darwin ++ windows;
    license = lib.licenses.gpl3Only;
  };
})
