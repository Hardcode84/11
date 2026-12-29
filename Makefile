# SPDX-License-Identifier: Apache-2.0

JOBS ?= 8
ifneq ($(filter Windows_NT UCRT64,$(OS) $(MSYSTEM)),)
PLATFORM := windows
ifeq ($(origin CC),default)
CC := gcc
endif
EXE := .exe
CRUST_BUILD := build/windows
CRUST_API := crust/$(CRUST_BUILD)/profile/api
LLVM_PIN := tools/llvm/windows.json
LLVM_CACHE := build/toolchains/llvm/windows_x64
THREAD_LIBS := -lsynchronization -lbcrypt -static -Wl,--stack,8388608
# The Windows backend links in the output directory.
LINK_ROOT := ../
VIDEO_LIBS := -l:libSDL3.dll.a -l:libvulkan-1.dll.a -ladvapi32
SDL_OPTIONS := -DSDL_SYSTEM_ICONV=OFF
SDL_LIB := SDL3.dll
ARCHIVE := zip
pack = (cd "$$tmp" && zip -qr $(BUNDLE).zip $(BUNDLE))
list_archive = unzip -Z1
read_archive = unzip -p
RUNTIME := build/SDL3.dll
else
PLATFORM := linux
CRUST_BUILD := build
CRUST_API := crust/api
LLVM_PIN := tools/llvm/release.json
LLVM_CACHE := build/toolchains/llvm
THREAD_LIBS := -latomic -pthread
VIDEO_LIBS := -lSDL3 '-Wl,-rpath,$$ORIGIN/sdl' -l:libvulkan.so.1
SDL_LIB := libSDL3.so.0
SDL_SUBDIR := sdl/
ARCHIVE := tar.gz
pack = tar -czf "$$dir.tar.gz" -C "$$tmp" $(BUNDLE)
list_archive = tar -tzf
read_archive = tar -xOzf
SDL_OPTIONS := -DSDL_X11_XTEST=OFF -DSDL_WAYLAND_LIBDECOR=ON
endif
PROFILE := $(PLATFORM)_x64
SEED := crust/$(CRUST_BUILD)/crust$(EXE)
NATIVE := $(wildcard src/native/*.crs src/native/$(PLATFORM)/*.crs)

.PHONY: all bootstrap run test clean
FIXTURES := $(wildcard tests/controllers/*.crs)
SPV := land.spv vert.spv frag.spv mesh.spv hull.spv solid.spv sky.spv atmosphere.spv particle.spv plume.spv
all: build/tests/parts build/parts build/apsides$(EXE) build/controllers $(addprefix build/,$(FIXTURES)) $(addprefix build/shaders/,$(SPV))
	sha256sum --quiet -c shaders/manifest

SDK := build/sdk/usr
SHADER_LLVM ?= $(abspath build/spirv-llvm)
SPIRV_VAL ?= $(or $(abspath $(wildcard $(SDK)/bin/spirv-val)),$(shell command -v spirv-val))
CRUST := $(SEED) compile.crs
LLVM_DIR := build/toolchains/llvm
LLVM_INPUTS := $(LLVM_PIN) $(wildcard tools/llvm/*.crs crust/stages/llvm/*.crs crust/lib/syscall/*.crs crust/lib/tasks/register.crs crust/lib/tasks/llvm.crs) build/llvm-directory.crs
SOLAR_DATA := src/solar/api.crs
ORBIT_CORE := $(wildcard src/forecast/core/*.crs)
SIMULATION := src/aero/default.crs $(SOLAR_DATA) crust/lib/result.crs $(ORBIT_CORE) $(wildcard src/math/*.crs src/terrain/*.crs src/sim/*.crs)
GAME := $(SIMULATION) $(wildcard src/game/*.crs)
RENDER := $(GAME) $(filter-out src/aero/default.crs,$(wildcard src/aero/*.crs)) $(wildcard src/render/*.crs src/storage/*.crs) src/input/events.crs
SOURCES := $(RENDER) shaders/coverage.crs $(filter-out src/input/events.crs,$(wildcard src/audio/*.crs src/app/*.crs src/input/*.crs src/ui/*.crs tests/game/*.crs))
SCRIPT_LIBS := crust/$(CRUST_BUILD)/libcrust_script.a crust/$(CRUST_BUILD)/libcrust0.a
SCRIPT_SOURCES := src/math/vector.crs src/sim/features.crs src/sim/blueprint.crs src/sim/definition.crs $(wildcard src/controller/*.crs src/script/*.crs src/parts/*.crs) src/sim/script_path.crs src/sim/actions.crs src/game/telemetry.crs src/game/subscriptions.crs
EXPORTS := loadDefinitions ctlSize ctlStop ctlRelease ctlCompile ctlStart ctlCall ctlResume ctlSnapshotSize ctlSnapshot ctlRestore ctlOrder
HIGHLIGHT := $(CRUST_API)/crust0.crs $(CRUST_API)/crust0_host.crs crust/stages/ascii.crs crust/stages/reader/model.crs crust/stages/reader/lex.crs crust/stages/highlight/model.crs crust/stages/highlight/scan.crs crust/stages/highlight/conditional.crs src/vim/highlight.crs
VIM_EXPORTS := codeOpen codeDestroy codeKey codeQuit codeSaved codeFlush codePaste codeCanClose codePoint codeFrame
LIBS := $(addprefix --ldflag=$(LINK_ROOT),build/aero-simd.o build/solar.o build/scripts.o build/vim.o build/highlight.o crust/$(CRUST_BUILD)/libcrust0_host.a $(SCRIPT_LIBS)) $(addprefix --ldflag=,$(THREAD_LIBS)) --ldflag -L$(LINK_ROOT)build/sdl $(addprefix --ldflag=,$(VIDEO_LIBS)) --ldflag -lm

crust-toolchain: | build
	@test -f crust/Makefile || git submodule update --init crust
	$(MAKE) -C crust PROFILE=$(PROFILE) CC="$(CC)" all $(CRUST_BUILD)/libcrust0.a $(CRUST_BUILD)/libcrust0_host.a

# Check the cached tools on each build. Preserve the timestamp if the path is unchanged.
build/llvm-directory.crs: $(LLVM_PIN) crust-toolchain
	mkdir -p $(LLVM_CACHE)
	@set -e; tmp=$$(mktemp -d build/llvm.XXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
		if ! cmp -s $< $(LLVM_CACHE)/release.json; then \
			cp $< "$$tmp/release.json"; mv "$$tmp/release.json" $(LLVM_CACHE)/release.json; \
		fi; \
		python3 crust/tools/fetch_llvm.py release --profile $(PROFILE) --locked --directory $(LLVM_DIR) --crust > "$$tmp/path"; \
		if ! cmp -s "$$tmp/path" $@; then mv "$$tmp/path" $@; fi

bootstrap: | build/llvm-directory.crs
	@test -f SDL/CMakeLists.txt || git submodule update --init SDL
	cmake -S SDL -B build/sdl -GNinja -DCMAKE_BUILD_TYPE=Release -DSDL_TEST_LIBRARY=OFF $(SDL_OPTIONS) > build/sdl-config.log || { cat build/sdl-config.log; exit 1; }
ifeq ($(PLATFORM),linux)
	@config=build/sdl/include-config-release/build_config/SDL_build_config.h; \
	if grep -q '^#define SDL_VIDEO_DRIVER_WAYLAND 1$$' "$$config" && ! grep -q '^#define HAVE_LIBDECOR_H 1$$' "$$config"; then \
		echo "Wayland window decorations require the libdecor development package (libdecor-0-dev on Ubuntu)." >&2; exit 1; \
	fi
endif
	cmake --build build/sdl --parallel $(JOBS)

build/SDL3.dll: bootstrap
	cmp -s build/sdl/SDL3.dll $@ || cp build/sdl/SDL3.dll $@

build:
	mkdir -p $@

.PHONY: shaders
shaders: bootstrap | build
	$(SEED) shaders/build.crs "$(SHADER_LLVM)" "$(SPIRV_VAL)" build
	cp $(addprefix build/,$(SPV)) shaders/
	@{ echo '# SPDX-License-Identifier: Apache-2.0'; echo; sha256sum shaders/*.crs shaders/*.spv; } > shaders/manifest

build/shaders/%.spv: shaders/%.spv | build
	mkdir -p build/shaders
	cp $< $@

$(SEED) crust/lib/result.crs crust/stages/script/api.crs crust/Makefile crust/$(CRUST_BUILD)/libcrust0.a: | crust-toolchain
	test -f $@

crust/$(CRUST_BUILD)/libcrust0_host.a $(filter crust/%,$(HIGHLIGHT)): | crust-toolchain
	test -f $@

ifeq ($(PLATFORM),windows)
# Directory junctions keep editor writes in the checkout without symlink privileges.
link_dir = MSYS2_ARG_CONV_EXCL='*' cmd.exe /d /c mklink /J "$$(cygpath -aw "$(1)")" "$$(cygpath -aw "$(2)")"
else
link_dir = ln -sfnTr "$(2)" "$(1)"
endif

.PHONY: build/tests/parts
build/tests/parts: build/tests/rejected-parts build/tests/parts/stock
	mkdir -p $@/custom
	cp tests/parts/*.crs $@/custom/

build/tests/rejected-parts: | build
	mkdir -p $(@D)
	$(call link_dir,$@,tests/rejected-parts)

build/tests/parts/stock: | build
	mkdir -p $(@D)
	$(call link_dir,$@,parts/stock)

build/designs build/parts build/controllers: | build
	$(call link_dir,$@,$(@F))

build/tests/controllers/%.crs: tests/controllers/%.crs | build
	mkdir -p $(@D)
	cp $< $@

build/script-interface.crs: tools/interface.crs tools/embed.crs tools/parts-api.crs src/sim/features.crs src/sim/blueprint.crs src/sim/actions.crs src/game/telemetry.crs src/math/vector.crs tools/flight-api.crs | bootstrap
	$(SEED) $< > $@.tmp
	mv $@.tmp $@

build/highlight.o: $(HIGHLIGHT) Makefile | bootstrap
	$(CRUST) --raw --library --object --export codeHighlight -o $@ $(HIGHLIGHT)
ifeq ($(PLATFORM),windows)
	# Both the highlighter and the script runtime embed the Crust ABI tag in COFF.
	objcopy --redefine-sym CRUST_ABI_crust0=highlight_crust0_abi $@
endif

build/manual.crs: tools/manual.crs tools/embed.crs docs/manual/vim.txt docs/manual/crust.txt docs/manual/flight.txt | bootstrap
	$(SEED) $< > $@.tmp
	mv $@.tmp $@

build/vim.o: tools/vim.crs build/manual.crs $(wildcard crust/lib/vim/*.crs src/vim/*.crs) Makefile | bootstrap
	$(SEED) $< --library --object $(addprefix --export=,$(VIM_EXPORTS)) -o $@ src/vim/interaction.crs

build/scripts.o: $(SCRIPT_SOURCES) build/script-interface.crs Makefile crust/stages/script/api.crs | bootstrap
	$(CRUST) --raw --library --object $(addprefix --export ,$(EXPORTS)) -o $@ crust/stages/script/api.crs $(SCRIPT_SOURCES) build/script-interface.crs

build/scripts.o build/coast-script.o build/highlight.o: compile.crs
build/scripts.o build/coast-script.o build/highlight.o build/vim.o build/solar.o: $(LLVM_INPUTS) $(SEED)

crust/$(CRUST_BUILD)/libcrust_script.a: $(wildcard crust/stages/script/*.crs) crust/Makefile crust/$(CRUST_BUILD)/libcrust0.a | crust-toolchain
	$(MAKE) -C crust PROFILE=$(PROFILE) CC="$(CC)" script

build/apsides$(EXE): $(RUNTIME) build/aero-simd.o $(wildcard src/aero/native/*.crs) build/solar.o build/scripts.o build/vim.o build/highlight.o crust/$(CRUST_BUILD)/libcrust0_host.a $(SCRIPT_LIBS) compile.crs src/solar/catalogue.crs $(wildcard crust/lib/tasks/*.crs tools/*.crs) $(NATIVE) src/forecast/host/problem.crs src/forecast/host/sweep.crs $(SOURCES) Makefile .gitmodules | bootstrap build build/designs
	$(CRUST) -o $@ $(LIBS) $(SOURCES)

run: all
	./build/apsides$(EXE) $(if $(strip $(GPU)),--gpu "$$GPU")

.PHONY: check-spdx
check-spdx: SHELL := /bin/bash
check-spdx: .SHELLFLAGS := -eu -o pipefail -c
check-spdx:
	@git ls-files --error-unmatch LICENSE >/dev/null
	@echo 'cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30  LICENSE' | sha256sum --quiet -c -
	@tag='SPDX-License-Identifier: Apache-2.0'; \
	git ls-files -z | while IFS= read -r -d '' file; do \
		case "$$file" in \
			LICENSE|SDL|crust) continue ;; \
			*.crs) header="// $$tag" ;; \
			*.md) header="<!-- $$tag -->" ;; \
			Makefile|.gitattributes|.gitignore|.gitmodules|*.yaml|*.txt|shaders/manifest) header="# $$tag" ;; \
			*.ship|*.spv|*.json) \
				git --literal-pathspecs ls-files --error-unmatch -- "$$file.license" >/dev/null; continue ;; \
			*.license) \
				git --literal-pathspecs ls-files --error-unmatch -- "$${file%.license}" >/dev/null; header="$$tag" ;; \
			*) echo "$$file: specify an SPDX header format" >&2; exit 1 ;; \
		esac; \
		if ! IFS= read -r line < "$$file" || [[ $$line != "$$header" ]]; then \
			echo "$$file: expected first line '$$header'" >&2; exit 1; \
		fi; \
	done

# Each fixture must fail at the expected ownership rule.
.PHONY: check-ownership
check-ownership: build/apsides$(EXE)
	@set -eu; check_rejection() { \
		file=tests/ownership/$$1.crs; log=build/$$1.log; \
		if $(CRUST) --check $(SOURCES) "$$file" >"$$log" 2>&1; then \
			echo "$$file passed unexpectedly" >&2; exit 1; \
		fi; \
		grep -F "$$file:" "$$log" | grep -F "error: $$2" >/dev/null || { cat "$$log"; exit 1; }; \
	}; \
	check_rejection borrow 'access conflicts with an active payload loan'; \
	check_rejection inactive-result 'conditional field requires proof of its active tag'; \
	check_rejection manual-destroy 'destructor calls require drop of an owned value'; \
	check_rejection raw-handle 'opaque fields are private to the trusted implementation'; \
	check_rejection task-host 'opaque fields are private to the trusted implementation'; \
	check_rejection double-completion 'value is uninitialized or has been moved'; \
	check_rejection use-after-move 'value is uninitialized or has been moved'

# Compile the inner layers without any declarations from their callers.
.PHONY: check-layers
check-layers: | bootstrap
	$(CRUST) --forecast-library --check $(FORECAST)
	$(CRUST) --simulation --check $(SIMULATION)
	$(CRUST) --game --check $(GAME)
	$(CRUST) --render --check $(RENDER)

# Run the Crust task suite with the same LLVM adapter and optimization level as the game.
.PHONY: test-tasks
test-tasks: $(LLVM_INPUTS)
	$(SEED) crust/examples/tasks/main.crs --backend ../tools/llvm/package.crs tasks_llvm_build -o build/task-tests crust/tests/tasks/suite.crs
	./build/task-tests

test: all check-ownership check-layers test-tasks test-forecast test-bundle
	./build/apsides$(EXE) --test

build/audio-tests$(EXE): build/apsides$(EXE) tests/audio/suite.crs | build/controllers build/parts build/tests/rejected-parts
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/suite.crs,$(SOURCES)) tests/audio/suite.crs

.PHONY: test-audio
test-audio: build/audio-tests$(EXE)
	./build/audio-tests$(EXE) --test

FRAMES := $(wildcard experiments/frames/*.crs)
build/frame-tests: build/apsides$(EXE) $(FRAMES) | build/controllers build/parts
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/suite.crs,$(SOURCES)) $(FRAMES)

.PHONY: test-frames
test-frames: build/frame-tests
	./build/frame-tests --single-worker --test
	./build/frame-tests --test

LOOP_SOURCES := $(filter-out tests/game/suite.crs,$(SOURCES)) experiments/frames/loop/replay.crs
LOOP_LOCAL := $(filter-out src/sim/translation.crs,$(LOOP_SOURCES)) experiments/frames/position.crs experiments/frames/loop/local.crs
build/frame-control: build/apsides$(EXE) $(LOOP_SOURCES) experiments/frames/loop/control.crs | build/controllers build/parts
	$(CRUST) -o $@ $(LIBS) $(LOOP_SOURCES) experiments/frames/loop/control.crs

build/frame-local: build/apsides$(EXE) $(LOOP_LOCAL) | build/controllers build/parts
	$(CRUST) -o $@ $(LIBS) $(LOOP_LOCAL)

.PHONY: test-frame-loop
test-frame-loop: build/frame-control build/frame-local
	./build/frame-control --single-worker --test
	./build/frame-local --single-worker --test
	./build/frame-control --test
	./build/frame-local --test

build/ascent-bench build/scheduling-bench: build/%-bench: build/apsides$(EXE) benchmarks/%.crs benchmarks/replay.crs tests/game/smoke.crs | build/controllers build/parts
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/%,$(SOURCES)) tests/game/smoke.crs benchmarks/replay.crs benchmarks/$*.crs

.PHONY: bench-scheduling
bench-scheduling: build/scheduling-bench
	./build/scheduling-bench --test
	./build/scheduling-bench --single-worker --test

SCALE_AUDIT := $(wildcard benchmarks/scale/*.crs)
build/scale-bench$(EXE): build/apsides$(EXE) $(SCALE_AUDIT) | build/controllers build/parts build/designs
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/%,$(SOURCES)) tests/game/smoke.crs $(SCALE_AUDIT)

.PHONY: audit-scale
audit-scale: build/scale-bench$(EXE)
	./build/scale-bench$(EXE) --test

MISSION_AUDIT := $(wildcard benchmarks/mission/*.crs)
build/mission-bench$(EXE): build/apsides$(EXE) $(MISSION_AUDIT) | build/controllers build/parts
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/suite.crs,$(SOURCES)) $(MISSION_AUDIT)

.PHONY: audit-mission
audit-mission: build/mission-bench$(EXE)
	./build/mission-bench$(EXE) --single-worker --test

TRANSFER_EXPERIMENT := $(wildcard experiments/transfers/*.crs)
build/transfer-bench$(EXE): build/apsides$(EXE) $(TRANSFER_EXPERIMENT) | build/controllers build/parts build/designs
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/suite.crs,$(SOURCES)) $(TRANSFER_EXPERIMENT)

.PHONY: experiment-transfers
experiment-transfers: build/transfer-bench$(EXE)
	./build/transfer-bench$(EXE) --test

build/entry-bench$(EXE): build/apsides$(EXE) benchmarks/entry.crs | build/controllers build/parts
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/suite.crs,$(SOURCES)) benchmarks/entry.crs

.PHONY: audit-entry
audit-entry: build/entry-bench$(EXE)
	./build/entry-bench$(EXE) --single-worker --test

STAR_HEAT := experiments/thermal/star_floor.crs $(wildcard experiments/star_heat/*.crs)
build/star-heat-bench$(EXE): build/apsides$(EXE) $(STAR_HEAT) | build/controllers build/parts
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/suite.crs,$(SOURCES)) $(STAR_HEAT)

.PHONY: experiment-star-heat
experiment-star-heat: build/star-heat-bench$(EXE)
	./build/star-heat-bench$(EXE) --test

THERMAL_EXPERIMENT := benchmarks/stack.crs $(wildcard experiments/thermal/*.crs)
THERMAL_SOURCES := $(filter-out tests/game/suite.crs src/aero/pressure.crs,$(SOURCES)) $(filter-out experiments/thermal/host.crs,$(THERMAL_EXPERIMENT))
build/thermal-bench$(EXE): build/apsides$(EXE) $(THERMAL_EXPERIMENT) experiments/thermal/parts/shield.crs benchmarks/parts/spacer.crs | bench-parts thermal-parts build/controllers build/parts build/designs
	$(CRUST) --thermal -o $@ $(LIBS) $(THERMAL_SOURCES)

.PHONY: thermal-parts
thermal-parts: | build
	mkdir -p build/thermal-parts
	test -d build/thermal-parts/stock || $(call link_dir,build/thermal-parts/stock,parts/stock)
	test -d build/thermal-parts/custom || $(call link_dir,build/thermal-parts/custom,experiments/thermal/parts)

.PHONY: experiment-thermal
experiment-thermal: build/thermal-bench$(EXE)
	./build/thermal-bench$(EXE) --test

POWER_EXPERIMENT := $(wildcard experiments/power/*.crs)
build/power-bench$(EXE): build/apsides$(EXE) $(POWER_EXPERIMENT) | build/controllers build/parts
	$(CRUST) --power -o $@ $(LIBS) $(filter-out tests/game/suite.crs,$(SOURCES)) $(filter-out experiments/power/host.crs,$(POWER_EXPERIMENT))

.PHONY: experiment-power
experiment-power: build/power-bench$(EXE)
	./build/power-bench$(EXE) --test

POWER_PRECISION := $(filter-out experiments/power/run.crs,$(POWER_EXPERIMENT)) $(wildcard experiments/power/precision/*.crs)
build/power-precision$(EXE): build/apsides$(EXE) $(POWER_PRECISION) | build/controllers build/parts
	$(CRUST) --power -o $@ $(LIBS) $(filter-out tests/game/suite.crs,$(SOURCES)) $(filter-out experiments/power/host.crs,$(POWER_PRECISION))

.PHONY: experiment-power-precision
experiment-power-precision: build/power-precision$(EXE)
	./build/power-precision$(EXE) --test

KEEL_EXPERIMENT := $(wildcard experiments/keel/*.crs) benchmarks/scale/transfers.crs $(filter-out experiments/transfers/loom.crs,$(TRANSFER_EXPERIMENT))
build/keel-bench$(EXE): build/apsides$(EXE) $(KEEL_EXPERIMENT) | build/controllers build/parts build/designs
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/suite.crs,$(SOURCES)) $(KEEL_EXPERIMENT)

.PHONY: experiment-keel
experiment-keel: build/keel-bench$(EXE)
	./build/keel-bench$(EXE) --test

LOOM_AUDIT := $(wildcard benchmarks/loom/*.crs)
build/loom-bench$(EXE): build/apsides$(EXE) $(LOOM_AUDIT) | build/controllers build/parts build/designs
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/suite.crs,$(SOURCES)) $(LOOM_AUDIT)

.PHONY: audit-loom
audit-loom: build/loom-bench$(EXE)
	./build/loom-bench$(EXE) --single-worker --test
	./build/loom-bench$(EXE) --test

.PHONY: smoke
smoke: all
	./build/apsides$(EXE) --smoke

PROGRAMS := apsides audio-tests task-tests frame-tests frame-control frame-local aero-bench vehicle-bench forecast forecast-tests fleet-bench scheduling-bench scale-bench mission-bench loom-bench entry-bench star-heat-bench thermal-bench power-bench power-precision transfer-bench keel-bench lyra
clean:
	rm -f $(addprefix build/,$(addsuffix $(EXE),$(PROGRAMS))) $(RUNTIME)
	rm -f build/launch.wav build/coast-script.o build/coast-interface.crs build/aero-simd.o $(addprefix build/shaders/,$(SPV)) build/solar.o build/scripts.o build/vim.o build/highlight.o build/manual.crs build/script-interface.crs $(addprefix build/,$(FIXTURES))

BUNDLE := apsides-$(PLATFORM)-x86_64
.PHONY: bundle test-bundle
bundle: all
	@set -eu; tmp=$$(mktemp -d build/bundle.XXXXXX); trap 'rm -r -- "$$tmp"' EXIT; \
		dir="$$tmp/$(BUNDLE)"; \
		mkdir -p "$$dir/shaders" "$$dir/sdl" "$$dir/docs" "$$dir/tests/controllers" "$$dir/tests/parts/custom"; \
		cp $(FIXTURES) "$$dir/tests/controllers/"; \
		cp -R parts designs controllers "$$dir/"; \
		cp -RL tests/rejected-parts "$$dir/tests/"; \
		cp -RL parts/stock "$$dir/tests/parts/"; \
		cp tests/parts/*.crs "$$dir/tests/parts/custom/"; \
		cp build/apsides$(EXE) LICENSE README.md "$$dir/"; \
		cp crust/LICENSE "$$dir/CRUST-LICENSE"; \
		cp docs/*.md "$$dir/docs/"; \
		cp SDL/LICENSE.txt "$$dir/sdl/"; \
		cp build/sdl/$(SDL_LIB) "$$dir/$(SDL_SUBDIR)"; \
		cp $(addprefix shaders/,$(SPV) $(addsuffix .license,$(SPV))) "$$dir/shaders/"; \
		$(pack); \
		if test -e build/$(BUNDLE) || test -L build/$(BUNDLE); then mv -T build/$(BUNDLE) "$$tmp/old"; fi; \
		mv -T "$$dir" build/$(BUNDLE); \
		mv -T "$$dir.$(ARCHIVE)" build/$(BUNDLE).$(ARCHIVE)

# Use grep -U to preserve the ZIP listing's line endings on MSYS2.
# GNU Make runs recursive recipes under -n, but the submake creates no archive.
test-bundle: all
	@case "$${MAKEFLAGS%% *}" in -*) ;; *n*) exit 0 ;; esac; \
		set -eu; tmp=$$(mktemp -d build/bundle-test.XXXXXX); trap 'rm -r -- "$$tmp"' EXIT; \
		mkdir -p "$$tmp/build/sdl" "$$tmp/SDL" "$$tmp/crust" "$$tmp/tests"; \
		cp -RL controllers designs docs parts shaders LICENSE README.md "$$tmp/"; \
		cp -RL tests/controllers tests/parts tests/rejected-parts "$$tmp/tests/"; \
		cp build/apsides$(EXE) "$$tmp/build/"; cp build/sdl/$(SDL_LIB) "$$tmp/build/sdl/"; \
		cp SDL/LICENSE.txt "$$tmp/SDL/"; cp crust/LICENSE "$$tmp/crust/"; \
		run_bundle() { \
			$(MAKE) -C "$$tmp" -f "$(CURDIR)/Makefile" -o all bundle; \
			$(list_archive) "$$tmp/build/$(BUNDLE).$(ARCHIVE)" > "$$tmp/list"; \
			$(read_archive) "$$tmp/build/$(BUNDLE).$(ARCHIVE)" "$(BUNDLE)/LICENSE" | cmp LICENSE -; \
			grep -Fxq "$(BUNDLE)/apsides$(EXE)" "$$tmp/list"; \
			grep -Fxq "$(BUNDLE)/$(SDL_SUBDIR)$(SDL_LIB)" "$$tmp/list"; \
			for file in designs/*.ship $(addprefix shaders/,$(SPV)); do grep -Fxq "$(BUNDLE)/$$file.license" "$$tmp/list"; done; \
			LC_ALL=C sort -o "$$tmp/list" "$$tmp/list"; \
		}; \
		files="docs/removed.md controllers/custom/removed.crs tests/controllers/removed.crs tests/parts/removed.crs tests/rejected-parts/removed.crs"; \
		for file in $$files; do touch "$$tmp/$$file"; done; \
		run_bundle; \
		test "$$(grep -c '/removed\.' "$$tmp/list")" = 5; \
		grep -Uv '/removed\.' "$$tmp/list" > "$$tmp/expected"; \
		for file in $$files; do unlink "$$tmp/$$file"; done; \
		run_bundle; \
		diff -u "$$tmp/expected" "$$tmp/list"

FORECAST := crust/lib/result.crs $(ORBIT_CORE) $(SOLAR_DATA) $(wildcard src/math/*.crs src/forecast/*.crs)
FORECAST_DRIVER := compile.crs src/solar/catalogue.crs tools/forecast.crs tools/driver.crs tools/package.crs src/native/jobs.crs $(wildcard crust/lib/tasks/*.crs)
FORECAST_DRIVER += src/native/$(PLATFORM)/rotation.crs $(wildcard src/forecast/host/*.crs) tools/forecast/script.crs build/coast-script.o $(SCRIPT_LIBS)
COAST_SCRIPT := src/sim/script_path.crs $(wildcard src/script/*.crs) src/forecast/drift_event.crs tools/forecast/runtime.crs build/coast-interface.crs
FORECAST_LIBS := $(addprefix --ldflag=$(LINK_ROOT),build/coast-script.o $(SCRIPT_LIBS)) $(addprefix --ldflag=,$(THREAD_LIBS)) --ldflag=-lm

build/coast-script.o: $(COAST_SCRIPT) Makefile crust/stages/script/api.crs | crust-toolchain
	$(CRUST) --raw --library --object --export driftOpen --export driftCall --export driftClose -o $@ crust/stages/script/api.crs $(COAST_SCRIPT)

build/coast-interface.crs: tools/forecast/interface.crs tools/forecast/api.crs tools/embed.crs src/forecast/drift_event.crs | crust-toolchain
	$(SEED) $< > $@.tmp
	mv $@.tmp $@

.PHONY: crust-toolchain forecast test-forecast

FORECAST_CLIENT := tools/fleet.crs tools/mission.crs tools/coast.crs tools/transfer.crs tools/world.crs

build/solar.o: $(FORECAST) $(FORECAST_DRIVER) Makefile | crust-toolchain
	$(CRUST) --forecast-library --library --object --export routeOpen --export routeClose --export routeNext --export routePeek --export routePower --export liveOpen --export liveMarkers --export liveSpin --export liveNavigation --export liveRead --export liveClose --export solarBegin --export solarNext --export solarEnd -o $@ $(FORECAST)

build/forecast: $(FORECAST) $(FORECAST_DRIVER) $(FORECAST_CLIENT) Makefile | crust-toolchain
	$(CRUST) --forecast -o $@ $(FORECAST_LIBS) $(FORECAST) $(FORECAST_CLIENT)

forecast: build/forecast
	./build/forecast

build/forecast-tests: $(FORECAST) $(FORECAST_DRIVER) $(wildcard tests/forecast/*.crs) Makefile | crust-toolchain
	$(CRUST) --forecast -o $@ $(FORECAST_LIBS) $(FORECAST) $(wildcard tests/forecast/*.crs)

test-forecast: build/forecast build/forecast-tests
	./build/forecast-tests

.PHONY: bench-forecast bench-planning bench-stellar
FLEET := $(filter-out benchmarks/fleet/storage.crs,$(wildcard benchmarks/fleet/*.crs))

build/fleet-bench: $(FORECAST) $(FORECAST_DRIVER) $(FLEET) benchmarks/fleet/storage.crs Makefile | crust-toolchain
	$(CRUST) --fleet -o $@ $(FORECAST_LIBS) $(FORECAST) $(FLEET)

bench-forecast: build/fleet-bench
	./build/fleet-bench --single-worker

bench-stellar: build/fleet-bench
	./build/fleet-bench --single-worker --stellar

bench-planning: build/fleet-bench
	./build/fleet-bench --single-worker --planning

TERRAIN := $(filter-out src/app/session.crs tests/game/%,$(SOURCES)) $(filter-out experiments/terrain/host.crs,$(wildcard experiments/terrain/*.crs))
.PHONY: terrain test-terrain
build/lyra: $(RUNTIME) build/aero-simd.o $(wildcard src/aero/native/*.crs) build/solar.o build/scripts.o build/vim.o build/highlight.o crust/$(CRUST_BUILD)/libcrust0_host.a $(SCRIPT_LIBS) compile.crs src/solar/catalogue.crs $(wildcard crust/lib/tasks/*.crs tools/*.crs) $(NATIVE) src/forecast/host/problem.crs src/forecast/host/sweep.crs experiments/terrain/host.crs $(TERRAIN) Makefile | bootstrap build
	$(CRUST) --terrain -o $@ $(LIBS) $(TERRAIN)

terrain: build/lyra $(addprefix build/shaders/,$(SPV))
	./build/lyra

test-terrain: build/lyra
	./build/lyra --test
	./build/lyra --single-worker --test

.PHONY: bench-parts
bench-parts: | build
	mkdir -p build/bench-parts
	test -d build/bench-parts/stock || $(call link_dir,build/bench-parts/stock,parts/stock)
	test -d build/bench-parts/custom || $(call link_dir,build/bench-parts/custom,benchmarks/parts)

build/vehicle-bench: build/apsides$(EXE) benchmarks/vehicle.crs benchmarks/stack.crs benchmarks/parts/spacer.crs | build/controllers build/parts bench-parts
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/%,$(SOURCES)) tests/game/smoke.crs benchmarks/stack.crs benchmarks/vehicle.crs

.PHONY: bench-vehicle
bench-vehicle: build/vehicle-bench
	./build/vehicle-bench --single-worker --test

AERO_HOST := experiments/aero/loose.crs experiments/aero/debris_host.crs experiments/aero/flight_host.crs experiments/aero/host.crs experiments/aero/sweep.crs experiments/aero/flow.crs experiments/aero/coverage.crs experiments/aero/shadow.crs experiments/aero/reduction.crs experiments/aero/adaptive.crs experiments/aero/sections.crs experiments/aero/facets.crs experiments/aero/catalog.crs experiments/aero/instances.crs
AERO := benchmarks/stack.crs $(filter-out $(AERO_HOST),$(wildcard experiments/aero/*.crs))
AERO_SIMD := src/math/float3.crs src/aero/layout.crs $(wildcard src/aero/simd/*.crs)
build/aero-simd.o: $(AERO_SIMD) $(wildcard tools/simd/*.crs crust/lib/simd/*.crs crust/stages/llvm/simd/*.crs) $(LLVM_INPUTS) $(SEED) Makefile
	$(SEED) tools/simd/build.crs ../../$@ $(addprefix ../../,$(AERO_SIMD))

build/aero-bench: build/aero-simd.o build/apsides$(EXE) $(AERO) $(AERO_HOST) benchmarks/parts/spacer.crs | build/controllers build/parts bench-parts
	$(CRUST) --aero -o $@ $(LIBS) $(filter-out src/aero/default.crs tests/game/%,$(SOURCES)) tests/game/smoke.crs $(AERO)

.PHONY: bench-aero
bench-aero: build/aero-bench
	./build/aero-bench --test
