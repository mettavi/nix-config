{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "view_manager";
  version = "1.11.3";
  hash = "sha256-QufYQFAJ/cuQlTyPZ7bUphZGQjPYVFoAE4Q1H0i90FM=";
  file = ./default.nix;
  zipName = "View Manager.zip";
  meta = {
    description = "This plugin allows you to easily switch between different views of your library.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/view_manager";
  };
}
