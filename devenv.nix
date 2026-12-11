{
  pkgs,
  lib,
  config,
  inputs,
  ...
}:
let
  nodejs = pkgs.nodejs_22;
  alook_app = "@alook/app";
  alook_daemon = "@alook/daemon@0.1.90";
in
{
  # https://devenv.sh/basics/
  env.GREET = "Alook AI";

  # https://devenv.sh/packages/
  packages = [
    pkgs.podman
    pkgs.podman-compose
  ];

  # https://devenv.sh/languages/
  languages.javascript = {
    enable = true;
    package = nodejs;
  };

  # https://devenv.sh/processes/
  # processes.dev.exec = "${lib.getExe pkgs.watchexec} -n -- ls -la";

  # https://devenv.sh/services/
  # services.postgres.enable = true;

  # https://devenv.sh/scripts/
  scripts = {
    hello.exec = ''
      echo Welcome to
      echo $GREET | ${pkgs.figlet}/bin/figlet -f slant | ${pkgs.lolcat}/bin/lolcat
    '';
    alook.exec = ''
      nix run .#alook -- "$@"
    '';
    down.exec = ''
      ${pkgs.podman}/bin/podman compose down "$@"
    '';
    up.exec = ''
      ${pkgs.podman}/bin/podman compose up "$@"
    '';
    onboard.exec = ''
      alook onboard
    '';
    daemon.exec = ''
      ${nodejs}/bin/npx --yes ${alook_daemon} daemon "$@"
    '';
    build.exec = ''
      nix build .#docker
      ${pkgs.podman}/bin/podman load < result
    '';
  };

  # https://devenv.sh/basics/
  enterShell = ''
    hello         # Run scripts directly
  '';

  # https://devenv.sh/tasks/
  # tasks = {
  #   "myproj:setup".exec = "mytool build";
  #   "devenv:enterShell".after = [ "myproj:setup" ];
  # };

  # https://devenv.sh/tests/
  enterTest = ''
    echo "Running tests"
  '';

  # https://devenv.sh/git-hooks/
  # git-hooks.hooks.shellcheck.enable = true;

  # See full reference at https://devenv.sh/reference/options/
}
