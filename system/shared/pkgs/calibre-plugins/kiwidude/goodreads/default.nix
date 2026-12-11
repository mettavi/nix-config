{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "goodreads";
  version = "1.10.0";
  hash = "sha256-MP/Arcc1WLO/bkO14QRlBd3TI9cqYtW1r9fxqdeofmA=";
  file = ./default.nix;
  zipName = "Goodreads.zip";
  meta = {
    description = "This plugin allows Calibre to read book information from goodreads.com when you choose to download/fetch metadata.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/goodreads";
  };
}
