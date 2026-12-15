{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
  zip,
  jq,
  strip-nondeterminism,
  runtimeShell,
  coreutils,
  python3,
  addonPath,
}:
let
  python = python3.withPackages (ps: [ ps.kicad-python ]);
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "kicadaddon-kisi";
  version = "0.3.4";

  src = fetchurl {
    url = "https://github.com/riehlies/kisi/releases/download/v${finalAttrs.version}/kisi-kicad-${finalAttrs.version}.zip";
    hash = "sha256-+TaqNsKEP/4ir1nAomrbK8k2v0sfqHuyOcY6LMjJur0=";
  };

  nativeBuildInputs = [
    unzip
    zip
    jq
    strip-nondeterminism
  ];

  unpackPhase = ''
    runHook preUnpack
    unzip -q $src -d addon
    runHook postUnpack
  '';

  # KiCad gives a "python" plugin a venv and fetches requirements.txt with pip.
  # Run it as "exec" instead, with kicad-python from nixpkgs.
  buildPhase = ''
    runHook preBuild

    cat > addon/plugins/kisi_action <<EOF
    #!${runtimeShell}
    unset PYTHONPATH PYTHONHOME
    exec ${python.interpreter} "\$(${coreutils}/bin/dirname "\$(${coreutils}/bin/readlink -f "\$0")")/kisi_action.py" "\$@"
    EOF
    chmod +x addon/plugins/kisi_action
    rm addon/plugins/requirements.txt

    jq '.runtime.type = "exec" | .actions[].entrypoint = "kisi_action"' \
      addon/plugins/plugin.json > plugin.json
    mv plugin.json addon/plugins/plugin.json

    (cd addon && zip -qrX ../addon.zip .)
    strip-nondeterminism --type zip addon.zip

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 addon.zip $out/${addonPath}
    runHook postInstall
  '';

  meta = {
    description = "Signal and power integrity checks for KiCad boards";
    homepage = "https://github.com/riehlies/kisi";
    changelog = "https://github.com/riehlies/kisi/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Only;
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryBytecode
    ];
    maintainers = with lib.maintainers; [ korken89 ];
    platforms = lib.platforms.all;
  };
})
