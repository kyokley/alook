{
  alook,
  dockerTools,
  writeShellApplication,
  coreutils,
  gnused,
  cacert,
}:
let
  entrypoint = writeShellApplication {
    name = "alook-container";
    runtimeInputs = [
      alook
      coreutils
      gnused
    ];
    text = ''
      if [[ $# -gt 0 ]]; then
        exec alook-app "$@"
      fi

      unset ALOOK_PROJECT_ROOT
      mkdir -p "$ALOOK_SELF_HOSTED_DIR"
      rm -f "$ALOOK_SELF_HOSTED_DIR/.pids.json"
      alook-app update
      for service in web ws-do; do
        sed -i '/^\[dev\]$/a ip = "0.0.0.0"' \
          "$ALOOK_SELF_HOSTED_DIR/$service/wrangler.toml"
      done
      export NODE_ENV=production
      export ALOOK_PROJECT_ROOT="$HOME"
      exec alook-app start
    '';
  };
in
dockerTools.buildLayeredImage {
  name = "alook";
  tag = alook.version;
  contents = [
    alook
    entrypoint
    cacert
    dockerTools.binSh
    (dockerTools.fakeNss.override {
      extraPasswdLines = [ "alook:x:1000:1000:Alook:/data:/bin/sh" ];
      extraGroupLines = [ "alook:x:1000:" ];
    })
  ];
  extraCommands = ''
    mkdir -p data tmp
    chmod 1777 tmp
  '';
  fakeRootCommands = ''
    chown 1000:1000 data
  '';
  config = {
    Entrypoint = [ "${entrypoint}/bin/alook-container" ];
    Env = [
      "HOME=/data"
      "ALOOK_SELF_HOSTED_DIR=/data/self-hosted"
      "WRANGLER_SEND_METRICS=false"
      "NEXT_TELEMETRY_DISABLED=1"
      "SSL_CERT_FILE=${cacert}/etc/ssl/certs/ca-bundle.crt"
    ];
    WorkingDir = "/data";
    Volumes."/data" = { };
    ExposedPorts."15210/tcp" = { };
    ExposedPorts."15212/tcp" = { };
    User = "1000:1000";
  };
}
