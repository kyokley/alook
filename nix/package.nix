{
  lib,
  stdenv,
  nodejs_22,
  pnpm_10,
  pnpmConfigHook,
  fetchPnpmDeps,
  bun,
  makeWrapper,
  autoPatchelfHook,
  python3,
  pkg-config,
  vips,
  openssl,
  zlib,
  cacert,
}:
let
  nodejs = nodejs_22;
  pnpm = pnpm_10;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "alook";
  version = (lib.importJSON ../src/app/package.json).version;

  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../LICENSE
      ../package.json
      ../pnpm-lock.yaml
      ../pnpm-workspace.yaml
      ../turbo.json
      ../patches
      ../scripts
      ../assets
      ../tests/utils
      ../src/app
      ../src/daemon
      ../src/shared
      ../src/web
      ../src/email-worker
      ../src/ws-do
      ../src/queue-worker
    ];
  };

  patches = [ ./writable-install.patch ];

  postPatch = ''
    substituteInPlace turbo.json \
      --replace-fail '"globalEnv": [' \
        '"globalPassThroughEnv": ["SSL_CERT_FILE", "NODE_EXTRA_CA_CERTS"], "globalEnv": ['
  '';

  pnpmWorkspaces = [
    "alook"
    "@alook/app"
    "@alook/web"
    "@alook/email-worker"
    "@alook/ws-do"
    "@alook/queue-worker"
    "@alook/daemon"
    "@alook/agent-driver"
    "@alook/shared"
    "@alook/test-utils"
  ];

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs)
      pname
      version
      src
      pnpmWorkspaces
      ;
    inherit pnpm;
    fetcherVersion = 5;
    hash = "sha256-kOkqoTgvP2n690+9JxhMqja1CfiWETvWrUJeEdphIGQ=";
  };

  nativeBuildInputs = [
    nodejs
    pnpm
    pnpmConfigHook
    bun
    makeWrapper
    autoPatchelfHook
    python3
    pkg-config
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    vips
    openssl
    zlib
  ];

  CI = "true";
  NEXT_TELEMETRY_DISABLED = "1";
  WRANGLER_SEND_METRICS = "false";
  TURBO_TELEMETRY_DISABLED = "1";
  SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";
  NODE_EXTRA_CA_CERTS = "${cacert}/etc/ssl/certs/ca-bundle.crt";

  preBuild = ''
    autoPatchelf node_modules
    patchShebangs node_modules src/*/node_modules
  '';

  buildPhase = ''
    runHook preBuild
    pnpm -C src/app run bundle
    NODE_ENV=production node scripts/ci/runners/run-turbo.mjs run @alook/app#build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/lib" "$out/bin"
    pnpm --offline --ignore-scripts --config.inject-workspace-packages=true \
      --filter @alook/app deploy --prod "$out/lib/alook"
    install -Dm644 LICENSE "$out/share/licenses/alook/LICENSE"
    makeWrapper ${nodejs}/bin/node "$out/bin/alook-app" \
      --add-flags "$out/lib/alook/dist/index.js" \
      --prefix PATH : ${lib.makeBinPath [ nodejs ]} \
      --set-default SSL_CERT_FILE ${cacert}/etc/ssl/certs/ca-bundle.crt \
      --set-default NODE_EXTRA_CA_CERTS ${cacert}/etc/ssl/certs/ca-bundle.crt
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/alook-app" --version
    "$out/bin/alook-app" --help
    runHook postInstallCheck
  '';

  meta = {
    description = "Self-hosted Alook web application and local Workers";
    homepage = "https://github.com/alookai/alook";
    license = lib.licenses.asl20;
    mainProgram = "alook-app";
    platforms = lib.platforms.linux;
  };
})
