{
  description = "devcontainerctl (dctl) dev shell — bash CLI + bats tests";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    # `...` is required: Nix always applies `outputs (inputs // { self = …; })`,
    # so a closed attrset breaks the flake the moment `self` is unused.
    {
      nixpkgs,
      flake-utils,
      ...
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs { inherit system; };
        # bats plus the bats-support / bats-assert helper libraries. tests/
        # currently rolls its own assertions in test_helper.bash and loads
        # neither, but the sibling runtime branch's suite does.
        batsWithLibs = pkgs.bats.withLibraries (p: [
          p.bats-support
          p.bats-assert
        ]);
      in
      {
        formatter = pkgs.nixfmt-rfc-style;

        # The same file that a host configuration builds from its pin of
        # this repository.
        packages = rec {
          dctl = pkgs.callPackage ./nix/package.nix { };
          default = dctl;
        };

        # The test runners, the tools that the Makefile targets and the
        # `language: system` hooks call, and the node of the slides build.
        # The host supplies the hook runner prek, which builds every other
        # hook tool from its upstream hook, and the exobrain CLI. Without this shell, `make check`
        # and `make test` cannot run inside a dctl agents container: these
        # tools are not in the container's global toolset, and by design
        # they should not be (see nix-secrets images/agents/flake.nix,
        # SCOPE).
        devShells.default = pkgs.mkShell {
          packages = [
            # The shellharden hook keeps language: system: shellharden
            # publishes no pre-commit hook. The hook runner builds shellcheck,
            # shfmt, bashate, and commitizen from their upstream hooks.
            pkgs.shellharden

            # test runner; GNU parallel is what `bats --jobs` requires
            batsWithLibs
            pkgs.parallel
            # script, which gives the picker test of tests/dctl_test.bats a
            # terminal. It is not a base tool of the host.
            pkgs.util-linux

            # YAML/JSON tooling for the devcontainer manifests and schemas/
            pkgs.yq-go
            pkgs.jq

            # slides/ (Slidev) build, run by the slidev-build pre-push hook
            pkgs.nodejs

            # prettier for the prettier hook, which keeps language: system:
            # prettier publishes no pre-commit hook.
            pkgs.prettier
          ];
          # stderr, not stdout: `nix develop --command CMD` runs this hook
          # first, and the two share stdout.
          shellHook = ''echo "dctl dev shell ready" >&2'';
        };
      }
    );
}
