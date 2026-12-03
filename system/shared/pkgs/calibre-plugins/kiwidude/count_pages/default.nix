{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "count_pages";
  version = "1.15.3";
  hash = "sha256-s7QkCX2WvnTamDdBHNMl6b0Uju82TVhvG0t9majvli0=";
  file = ./default.nix;
  zipName = "Count Pages.zip";
  meta = {
    description = "This plugin will determine a number of pages and/or words in a book and store the result in custom column(s). ";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/count_pages";
  };
}
