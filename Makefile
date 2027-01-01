# SPDX-License-Identifier: Apache-2.0

# Bootstrap the seed compiler. The Crust entry point supplies the build graph.
SHELL := /bin/bash
.SHELLFLAGS := -eo pipefail -c
windows := $(filter Windows_NT UCRT64,$(OS) $(MSYSTEM))
profile := $(if $(windows),windows_x64,linux_x64)
seed := crust/build/$(if $(windows),windows/crust.exe,crust)
goals := $(or $(MAKECMDGOALS),all)
.PHONY: $(goals) dispatch
$(goals): dispatch ;
dispatch:
	@test -f crust/Makefile || git submodule update --init crust
	@$(MAKE) -C crust PROFILE=$(profile) CC="$(if $(and $(windows),$(filter default,$(origin CC))),gcc,$(CC))" all
	@$(seed) build.crs | $(MAKE) --no-print-directory -f - $(goals)
