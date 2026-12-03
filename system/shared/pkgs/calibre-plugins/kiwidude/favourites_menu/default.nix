{ callPackage, lib, ... }:
callPackage ../generic.nix { } {
  pname = "favourites_menu";
  version = "1.3.2";
  hash = "sha256-aPoUuP684FMIGiM6C0QkfM6J6RJ/2IBatAMWWsZhedo=";
  file = ./default.nix;
  zipName = "Favourites Menu.zip";
  meta = {
    description = "This plugin allows you to build a customizable toolbar menu containing shortcuts to your other plugins or calibre features.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/favourites_menu";
  };
}
