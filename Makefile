V ?= v
NODE ?= node
PYTHON ?= python3
VFLAGS ?=

.PHONY: all build check check-all test ownership-check audit generate ui ui-check clean rust-build rust-check rust-test rust-ownership-check rust-audit

all: build rust-build

build:
	mkdir -p bin
	$(V) -ownership $(VFLAGS) -o bin/check_bindings cmd/check_bindings

check:
	$(V) -ownership $(VFLAGS) -check cmd/check_bindings

check-all:
	mkdir -p bin
	$(V) -ownership -no-skip-unused $(VFLAGS) -o bin/check_bindings_all cmd/check_bindings
	./bin/check_bindings_all

test:
	mkdir -p bin
	$(V) -nocache -ownership $(VFLAGS) -o bin/runtime_tests bindings/runtime_test.v
	./bin/runtime_tests

ownership-check:
	$(PYTHON) scripts/check_ownership.py --v "$(V)"

audit:
	$(NODE) scripts/audit_translation.cjs
	$(PYTHON) scripts/audit_rust_ports.py

rust-build:
	$(PYTHON) scripts/check_rust_ports.py --v "$(V)" --vflags="$(VFLAGS)" --mode build

rust-check:
	$(PYTHON) scripts/check_rust_ports.py --v "$(V)" --vflags="$(VFLAGS)" --mode check

rust-test:
	$(PYTHON) scripts/check_rust_ports.py --v "$(V)" --vflags="$(VFLAGS)" --mode test

rust-ownership-check:
	$(PYTHON) scripts/check_rust_ports.py --v "$(V)" --vflags="$(VFLAGS)" --mode ownership

rust-audit:
	$(PYTHON) scripts/audit_rust_ports.py

generate:
	$(NODE) scripts/generate_bindings.cjs
	$(V) fmt -w bindings/commands.v bindings/types.v bindings/types_codec.v bindings/source_comments.v
	$(NODE) scripts/audit_translation.cjs

# The current upstream ui2 module does not pass -ownership. This optional native
# demo is separate from the ownership-checked bindings and has no web backend.
ui:
	mkdir -p bin
	$(V) $(VFLAGS) -o bin/openidea cmd/openidea

ui-check:
	$(V) $(VFLAGS) -check cmd/openidea

clean:
	rm -rf bin
