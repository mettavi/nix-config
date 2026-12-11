{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "quality_check";
  version = "1.15.1";
  hash = "sha256-QRInCtjKMOAfddnVFfN9UsrfQtsncqeQ6qRirfv9SRo=";
  file = ./default.nix;
  zipName = "Quality Check.zip";
  meta = {
    description = "This plugin is intended to help you identify covers or book metadata that may need editing in your library that the normal calibre search criteria cannot identify, or is more conveniently accessible.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/quality_check";
  };
}
