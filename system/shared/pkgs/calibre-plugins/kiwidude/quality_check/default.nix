{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "quality_check";
  version = "1.15.3";
  hash = "sha256-9cOlfMoYf5gQMwipMv+1NLDUPvQDXMqQwmTUnTh2xeY=";
  file = ./default.nix;
  zipName = "Quality Check.zip";
  meta = {
    description = "This plugin is intended to help you identify covers or book metadata that may need editing in your library that the normal calibre search criteria cannot identify, or is more conveniently accessible.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/quality_check";
  };
}
