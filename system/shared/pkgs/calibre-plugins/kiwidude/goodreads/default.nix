{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "goodreads";
  version = "1.10.1";
  hash = "sha256-a8Yw6WDmzFb604s2zj6IN/6Zw6eyZIMojLQ9BRNyjQ8=";
  file = ./default.nix;
  zipName = "Goodreads.zip";
  meta = {
    description = "This plugin allows Calibre to read book information from goodreads.com when you choose to download/fetch metadata.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/goodreads";
  };
}
