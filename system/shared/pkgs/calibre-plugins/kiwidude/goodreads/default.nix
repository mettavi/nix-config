{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "goodreads";
  version = "1.8.5";
  hash = "sha256-slvZzF0YZG/U830tvZ7dAXiI/nIy8t1ucpU7cSMrnqo=";
  file = ./default.nix;
  zipName = "Goodreads.zip";
  meta = {
    description = "This plugin allows Calibre to read book information from goodreads.com when you choose to download/fetch metadata.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/goodreads";
  };
}
