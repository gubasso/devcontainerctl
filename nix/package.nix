# The one package expression of dctl. The flake of devcontainerctl builds it
# with `pkgs.callPackage`, and a host configuration can build the same file
# from a pin of this repository, with its own nixpkgs:
#
#   pkgs.callPackage "${src}/nix/package.nix" { }
#
# The package keeps the layout of the repository under share/dctl: bin/dctl,
# lib/dctl/*.sh, and schemas/. bin/dctl finds lib/dctl next to itself, and
# common.sh finds schemas/ next to lib/. bin/dctl is a wrapper that appends
# the runtime tools to PATH, so a tool on the PATH of the caller comes first.
# The host supplies docker, the devcontainer CLI, ssh, and the optional
# tools gh, glab, fzf, and check-jsonschema.
{
  lib,
  stdenvNoCC,
  makeWrapper,
  # The interpreter of bin/dctl and lib/dctl.
  bash,
  # realpath, mktemp, dirname, basename, readlink, sort, tail, and the other
  # base tools.
  coreutils,
  # xargs.
  findutils,
  gnused,
  gnugrep,
  # The JSON of devcontainer.json and of the docker inspections.
  jq,
  # The YAML of the manifests and of the project registry.
  yq-go,
}:
stdenvNoCC.mkDerivation {
  pname = "dctl";
  version = "0-unstable";

  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../bin
      ../lib
      ../schemas
    ];
  };

  nativeBuildInputs = [ makeWrapper ];
  # The fixup phase points the shebang of bin/dctl at this bash.
  buildInputs = [ bash ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/dctl $out/bin
    cp -r bin lib schemas $out/share/dctl/
    makeWrapper $out/share/dctl/bin/dctl $out/bin/dctl \
      --suffix PATH : ${
        lib.makeBinPath [
          bash
          coreutils
          findutils
          gnused
          gnugrep
          jq
          yq-go
        ]
      }
    runHook postInstall
  '';

  meta = {
    description = "Build and run AI-agent devcontainer sandboxes from the user's configuration";
    homepage = "https://github.com/gubasso/devcontainerctl";
    license = lib.licenses.mit;
    mainProgram = "dctl";
    platforms = lib.platforms.unix;
  };
}
