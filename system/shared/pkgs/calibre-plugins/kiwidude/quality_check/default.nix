{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "quality_check";
  version = "1.14.8";
  hash = "sha256-OWd3gNmS+E6dnHJZPrXrG/reXl/30sEEcEWkjgXP08g=";
  file = ./default.nix;
  zipName = "Quality Check.zip";
  meta = {
    description = "This plugin is intended to help you identify covers or book metadata that may need editing in your library that the normal calibre search criteria cannot identify, or is more conveniently accessible.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/quality_check";
  };
}
