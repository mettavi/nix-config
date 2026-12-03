{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "view_manager";
  version = "1.10.5";
  hash = "sha256-GDb7srYoICzDwQyCJNRYuqaI/Z3Kd6/vVcrc7B2+yZA=";
  file = ./default.nix;
  zipName = "View Manager.zip";
  meta = {
    description = "This plugin allows you to easily switch between different views of your library.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/view_manager";
  };
}
