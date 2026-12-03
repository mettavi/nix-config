{ callPackage, lib, ... }:
callPackage ../generic.nix { } {
  pname = "count_pages";
  version = "1.15.3";
  hash = lib.fakeHash;
  file = ./default.nix;
  zipName = "Count Pages.zip";
  meta = {
    description = "This plugin will determine a number of pages and/or words in a book and store the result in custom column(s).";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/count_pages";
  };
}
