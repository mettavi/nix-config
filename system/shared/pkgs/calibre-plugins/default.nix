# See https://github.com/jwillikers/media-juggler/tree/main/overlays/calibre-plugins
# for examples of derivations for calibre plugins
{ pkgs, ... }:
{
  recurseForDerivations = true;

  acsm = (pkgs.callPackage ./acsm { });
  annotations = (pkgs.callPackage ./annotations { });
  extract-isbn = (pkgs.callPackage ./kiwidude/extract_isbn { });
  count-pages = (pkgs.callPackage ./kiwidude/count_pages { });
  favourites-menu = (pkgs.callPackage ./kiwidude/favourites_menu { });
  goodreads = (pkgs.callPackage ./kiwidude/goodreads { });
  quality-check = (pkgs.callPackage ./kiwidude/quality_check { });
  reading-list = (pkgs.callPackage ./kiwidude/reading_list { });
  view-manager = (pkgs.callPackage ./kiwidude/view_manager { });
}
