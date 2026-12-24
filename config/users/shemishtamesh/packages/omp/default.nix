{ config, pkgs, ... }:
let
  permissions = import ./permissions.nix { inherit config pkgs; };
in
{
  home.packages = [ permissions.ompWrapper ];
}
