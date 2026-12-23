# The dctl of PATH, which the package of nix/package.nix installs. The
# service runs it by its absolute path.
DCTL_BIN ?= $(shell command -v dctl)
SYSTEMD_DIR ?= $(HOME)/.local/share/systemd/user

INSTALL := install

.PHONY: install-systemd uninstall-systemd test test-unit test-integration lint check gate-no-eval gate-no-raw-ansi gate-one-public-fn-per-file

install-systemd:
	@test -n "$(DCTL_BIN)" || { printf '%s\n' "dctl is not on PATH: install the package of nix/package.nix, or set DCTL_BIN" >&2; exit 1; }
	$(INSTALL) -d "$(SYSTEMD_DIR)"
	sed "s|^ExecStart=.*|ExecStart=$(DCTL_BIN) image build --all|" systemd/dctl-image-build.service \
		>"$(SYSTEMD_DIR)/dctl-image-build.service"
	chmod 644 "$(SYSTEMD_DIR)/dctl-image-build.service"
	$(INSTALL) -m 644 systemd/dctl-image-build.timer "$(SYSTEMD_DIR)/dctl-image-build.timer"
	@printf '%s\n' "Run: systemctl --user daemon-reload && systemctl --user enable --now dctl-image-build.timer"

uninstall-systemd:
	systemctl --user disable --now dctl-image-build.timer >/dev/null 2>&1 || true
	rm -f "$(SYSTEMD_DIR)/dctl-image-build.service"
	rm -f "$(SYSTEMD_DIR)/dctl-image-build.timer"
	systemctl --user daemon-reload >/dev/null 2>&1 || true

test-unit:
	exobrain host-check git bash
	bats --filter-tags 'unit,!integration' tests

test-integration:
	exobrain host-check git bash
	bats --filter-tags integration tests

test: test-unit test-integration

lint:
	exobrain host-check prek
	prek run shellcheck --all-files
	prek run shfmt --all-files
	prek run shellharden --all-files
	prek run bashate --all-files

check:
	exobrain host-check git bash prek
	prek run --all-files
	bats -r tests/

gate-no-eval:
	@exobrain host-check grep
	! grep -rn --include='*.sh' -E '^[[:space:]]*eval\b' bin lib hooks | grep -v '# allow-eval'

gate-no-raw-ansi:
ifdef DCTL_ENFORCE_ANSI_GATE
	@exobrain host-check grep
	! grep -rn --include='*.sh' -F "\\033[" bin lib | grep -v 'lib/dctl/common.sh'
else
	@printf '%s\n' "gate-no-raw-ansi deferred until Phase 2 (set DCTL_ENFORCE_ANSI_GATE=1 to enable)"
endif

gate-one-public-fn-per-file:
ifdef DCTL_ENFORCE_ONEFN_GATE
	@exobrain host-check find grep
	@find lib/dctl/commands lib/dctl/functions -type f -name '*.sh' 2>/dev/null | while read -r file; do \
		count=$$(grep -E -c '^dctl::(cmd|fn)::[A-Za-z0-9_]+[[:space:]]*\(\)' "$$file"); \
		if [ "$$count" -gt 1 ]; then \
			printf '%s\n' "$$file: $$count public functions"; \
			exit 1; \
		fi; \
	done
else
	@printf '%s\n' "gate-one-public-fn-per-file deferred until Phase 4 (set DCTL_ENFORCE_ONEFN_GATE=1 to enable)"
endif
