{
  pkgs,
  lib,
  config,
  inputs,
  ...
}:
let
  nodejs = pkgs.nodejs_22;
in
{
  # https://devenv.sh/basics/
  env.GREET = "Alook AI";

  # https://devenv.sh/packages/
  packages = [];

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
    stop.exec = ''
      ${nodejs}/bin/npx @alook/app stop
    '';
    start.exec = ''
      ${nodejs}/bin/npx @alook/app start
    '';
    onboard.exec = ''
      ${nodejs}/bin/npx @alook/app onboard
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
