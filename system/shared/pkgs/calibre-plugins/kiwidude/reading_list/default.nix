{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "reading_list";
  version = "1.15.11";
  hash = "sha256-LhjJ3rpwLgU0ucqg6i4g58L6qJPIGGPWM2k5VabHCuc=";
  file = ./default.nix;
  zipName = "Reading List.zip";
  meta = {
    description = "This plugin is for a number of users who have requested a 'Reading List' ability for their library, allowing them to keep track of which books they would like to read next and in which order.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/reading_list";
  };
}
