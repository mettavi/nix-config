{ callPackage, ... }:
callPackage ../generic.nix { } {
  pname = "reading_list";
  version = "1.15.9";
  hash = "sha256-TK75faiGjIdg/m0IQCTiUjgo7o/OwPIPaAw6bzwvDxU=";
  file = ./default.nix;
  zipName = "Reading List.zip";
  meta = {
    description = "This plugin is for a number of users who have requested a 'Reading List' ability for their library, allowing them to keep track of which books they would like to read next and in which order.";
    homepage = "https://github.com/kiwidude68/calibre_plugins/tree/main/reading_list";
  };
}
