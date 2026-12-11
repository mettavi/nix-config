{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "favourites_menu";
  version = "1.4.2";
  hash = "sha256-Y5dV8/VlAEpYvpcG2QlfGfxsvK5zBFIDMZn1bumYjY4=";
  file = ./default.nix;
  zipName = "Favourites Menu.zip";
  meta = {
    description = "This plugin allows you to build a customizable toolbar menu containing shortcuts to your other plugins or calibre features.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/favourites_menu";
  };
}
