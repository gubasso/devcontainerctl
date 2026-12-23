# Per-Project Registry

**Status:** Implemented

## Purpose

This document describes the implemented host-side project registry used by
`dctl` for project-specific overrides and defaults.

## Location

The registry lives at:

```text
~/.config/dctl/projects.yaml
```

This path honors `${XDG_CONFIG_HOME:-$HOME/.config}/dctl/projects.yaml`.

## Format

The file is YAML. Each top-level key is a canonical project name and each value
is a flat mapping of project settings.

Example:

```yaml
org-repo:
  devcontainer-manifest: example

acme-docs:
  devcontainer-manifest: docs
  sibling_discovery: false
```

Format rules:

- top-level keys are canonical project names
- values are flat mappings
- comments are allowed
- unknown keys are rejected with an error
- invalid YAML is an error

## Host Dependency: `yq`

`dctl` reads and writes the registry with `yq`. If `yq` is missing when a
registry-backed operation runs, `dctl` errors with an install hint.

## Schema

The registry schema ships with the project at:

```text
schemas/projects.schema.yaml
```

and ships beside the shell modules, in the package and in the repository:

```text
schemas/projects.schema.yaml
```

Validation happens on every read. If `check-jsonschema` is present, `dctl` uses
it; otherwise it falls back to `yq`-based structural validation.

## Canonical Name Derivation

Canonical names resolve in this order:

1. derive from the git remote when available
2. otherwise use the workspace basename
3. strip the work-clone suffix after the first `.`

Examples:

- `https://github.com/org/repo.git` -> `org-repo`
- `git@github.com:org/repo.git` -> `org-repo`
- `repo.42-add-auth` -> `repo`

## Fields

### `devcontainer-manifest`

- manifest stem only, with no `.yaml` suffix and no path
- maps to `~/.config/dctl/devcontainer/<name>.yaml`
- participates in the main resolution chain by regenerating the merged config
  fresh from the manifest layers (never cached) and returning
  `$XDG_RUNTIME_DIR/dctl/devcontainer/<name>/devcontainer.json`

### `sibling_discovery`

- boolean
- defaults to `true`
- disables work-clone sibling discovery when set to `false`

## Resolution Behavior

The registry is third in the `devcontainer.json` precedence chain, after the
CLI flag and environment variable and before the local workspace file.

## Security and Trust Model

- the registry is parsed as data, not sourced as shell
- validation happens before field use
- generated config paths are checked before use
- the registry is only read from the XDG config path
