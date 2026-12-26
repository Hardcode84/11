# SPDX-License-Identifier: Apache-2.0

JOBS ?= 8
.PHONY: all bootstrap run test clean
FIXTURES := $(wildcard tests/controllers/*.crs)
SPV := land.spv vert.spv frag.spv mesh.spv solid.spv sky.spv atmosphere.spv particle.spv plume.spv
all: build/tests/parts build/parts build/apsides build/controllers $(addprefix build/,$(FIXTURES)) $(addprefix build/shaders/,$(SPV))
	sha256sum --quiet -c shaders/manifest

SDK := build/sdk/usr
SHADER_LLVM ?= $(abspath build/spirv-llvm)
SPIRV_VAL ?= $(or $(abspath $(wildcard $(SDK)/bin/spirv-val)),$(shell command -v spirv-val))
CRUST := crust/build/crust compile.crs
LLVM_DIR := build/toolchains/llvm
LLVM_INPUTS := tools/llvm/release.json $(wildcard tools/llvm/*.crs crust/stages/llvm/*.crs crust/lib/syscall/*.crs crust/lib/tasks/register.crs crust/lib/tasks/llvm.crs) build/llvm-directory.crs
SOLAR_DATA := src/solar/api.crs
ORBIT_CORE := $(wildcard src/forecast/core/*.crs)
SIMULATION := src/aero/default.crs $(SOLAR_DATA) crust/lib/result.crs $(ORBIT_CORE) $(wildcard src/math/*.crs src/terrain/*.crs src/sim/*.crs)
GAME := $(SIMULATION) $(wildcard src/game/*.crs)
RENDER := $(GAME) $(filter-out src/aero/default.crs,$(wildcard src/aero/*.crs)) $(wildcard src/render/*.crs src/storage/*.crs) src/input/events.crs
SOURCES := $(RENDER) shaders/coverage.crs $(filter-out src/input/events.crs,$(wildcard src/app/*.crs src/input/*.crs src/ui/*.crs tests/game/*.crs))
SCRIPT_LIBS := crust/build/libcrust_script.a crust/build/libcrust0.a
SCRIPT_SOURCES := src/math/vector.crs src/sim/features.crs src/sim/blueprint.crs src/sim/definition.crs $(wildcard src/controller/*.crs src/script/*.crs src/parts/*.crs) src/sim/script_path.crs src/sim/actions.crs src/game/telemetry.crs src/game/subscriptions.crs
EXPORTS := loadDefinitions ctlSize ctlStop ctlRelease ctlCompile ctlStart ctlCall ctlResume ctlSnapshotSize ctlSnapshot ctlRestore ctlOrder
HIGHLIGHT := crust/api/crust0.crs crust/api/crust0_host.crs crust/stages/ascii.crs crust/stages/reader/model.crs crust/stages/reader/lex.crs crust/stages/highlight/model.crs crust/stages/highlight/scan.crs crust/stages/highlight/conditional.crs src/vim/highlight.crs
VIM_EXPORTS := codeOpen codeDestroy codeKey codeQuit codeSaved codeFlush codePaste codeCanClose codePoint codeFrame
LIBS := --ldflag=build/aero-simd.o --ldflag=-latomic --ldflag=-pthread $(addprefix --ldflag=,build/solar.o build/scripts.o build/vim.o build/highlight.o crust/build/libcrust0_host.a $(SCRIPT_LIBS)) --ldflag -Lbuild/sdl --ldflag -lSDL3 --ldflag '-Wl,-rpath,$$ORIGIN/sdl' --ldflag -l:libvulkan.so.1 --ldflag -lm

crust-toolchain: | build
	@test -f crust/Makefile || git submodule update --init crust
	$(MAKE) -C crust all build/libcrust0.a

# Check the cached tools on each build. Preserve the timestamp if the path is unchanged.
build/llvm-directory.crs: tools/llvm/release.json crust-toolchain
	mkdir -p $(LLVM_DIR)
	@set -e; tmp=$$(mktemp -d build/llvm.XXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
		if ! cmp -s $< $(LLVM_DIR)/release.json; then \
			cp $< "$$tmp/release.json"; mv "$$tmp/release.json" $(LLVM_DIR)/release.json; \
		fi; \
		python3 crust/tools/fetch_llvm.py release --locked --directory $(LLVM_DIR) --crust > "$$tmp/path"; \
		if ! cmp -s "$$tmp/path" $@; then mv "$$tmp/path" $@; fi

bootstrap: | build/llvm-directory.crs
	$(MAKE) -C crust build/libcrust0_host.a
	@test -f SDL/CMakeLists.txt || git submodule update --init SDL
	cmake -S SDL -B build/sdl -GNinja -DCMAKE_BUILD_TYPE=Release -DSDL_TEST_LIBRARY=OFF -DSDL_X11_XTEST=OFF -DSDL_WAYLAND_LIBDECOR=ON > build/sdl-config.log || { cat build/sdl-config.log; exit 1; }
	@config=build/sdl/include-config-release/build_config/SDL_build_config.h; \
	if grep -q '^#define SDL_VIDEO_DRIVER_WAYLAND 1$$' "$$config" && ! grep -q '^#define HAVE_LIBDECOR_H 1$$' "$$config"; then \
		echo "Wayland window decorations require the libdecor development package (libdecor-0-dev on Ubuntu)." >&2; exit 1; \
	fi
	cmake --build build/sdl --parallel $(JOBS)

build:
	mkdir -p $@

.PHONY: shaders
shaders: bootstrap | build
	crust/build/crust shaders/build.crs "$(SHADER_LLVM)" "$(SPIRV_VAL)" build
	cp $(addprefix build/,$(SPV)) shaders/
	@{ echo '# SPDX-License-Identifier: Apache-2.0'; echo; sha256sum shaders/*.crs shaders/*.spv; } > shaders/manifest

build/shaders/%.spv: shaders/%.spv | build
	mkdir -p build/shaders
	cp $< $@

crust/build/crust crust/lib/result.crs crust/stages/script/api.crs crust/Makefile crust/build/libcrust0.a: | crust-toolchain
	test -f $@

crust/build/libcrust0_host.a $(filter crust/%,$(HIGHLIGHT)): | bootstrap
	test -f $@

.PHONY: build/tests/parts
build/tests/parts: | build
	mkdir -p $@/custom
	ln -sfnT ../../tests/rejected-parts build/tests/rejected-parts
	ln -sfnT ../../../parts/stock $@/stock
	cp tests/parts/*.crs $@/custom/

build/designs: | build
	ln -sfnT ../designs $@

build/parts: | build
	ln -sfnT ../parts $@

build/controllers: Makefile | build
	@if test ! -L "$@" && test -d "$@"; then \
		if test "$$(readlink "$@/ascent.crs")" = "../../controllers/ascent.crs"; then unlink "$@/ascent.crs"; fi; \
		rmdir "$@" || exit 1; \
	fi
	ln -sfnT ../controllers $@

build/tests/controllers/%.crs: tests/controllers/%.crs | build
	mkdir -p $(@D)
	cp $< $@

build/script-interface.crs: tools/interface.crs tools/embed.crs tools/parts-api.crs src/sim/features.crs src/sim/blueprint.crs src/sim/actions.crs src/game/telemetry.crs src/math/vector.crs tools/flight-api.crs | bootstrap
	crust/build/crust $< > $@.tmp
	mv $@.tmp $@

build/highlight.o: $(HIGHLIGHT) Makefile | bootstrap
	$(CRUST) --raw --library --object --export codeHighlight -o $@ $(HIGHLIGHT)

build/manual.crs: tools/manual.crs tools/embed.crs docs/manual/vim.txt docs/manual/crust.txt docs/manual/flight.txt | bootstrap
	crust/build/crust $< > $@.tmp
	mv $@.tmp $@

build/vim.o: tools/vim.crs build/manual.crs $(wildcard crust/lib/vim/*.crs src/vim/*.crs) Makefile | bootstrap
	crust/build/crust $< --library --object $(addprefix --export=,$(VIM_EXPORTS)) -o $@ src/vim/interaction.crs

build/scripts.o: $(SCRIPT_SOURCES) build/script-interface.crs Makefile crust/stages/script/api.crs | bootstrap
	$(CRUST) --raw --library --object $(addprefix --export ,$(EXPORTS)) -o $@ crust/stages/script/api.crs $(SCRIPT_SOURCES) build/script-interface.crs

build/scripts.o build/coast-script.o build/highlight.o: compile.crs
build/scripts.o build/coast-script.o build/highlight.o build/vim.o build/solar.o: $(LLVM_INPUTS) crust/build/crust

crust/build/libcrust_script.a: $(wildcard crust/stages/script/*.crs) crust/Makefile crust/build/libcrust0.a | crust-toolchain
	$(MAKE) -C crust script

build/apsides: build/aero-simd.o $(wildcard src/aero/native/*.crs) build/solar.o build/scripts.o build/vim.o build/highlight.o crust/build/libcrust0_host.a $(SCRIPT_LIBS) compile.crs src/solar/catalogue.crs $(wildcard crust/lib/tasks/*.crs tools/*.crs src/native/*.crs) src/forecast/host/problem.crs src/forecast/host/sweep.crs $(SOURCES) Makefile .gitmodules | bootstrap build build/designs
	$(CRUST) -o $@ $(LIBS) $(SOURCES)

run: all
	./build/apsides $(if $(strip $(GPU)),--gpu "$$GPU")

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
			Makefile|.gitignore|.gitmodules|*.yaml|*.txt|shaders/manifest) header="# $$tag" ;; \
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
check-ownership: build/apsides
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
	crust/build/crust crust/examples/tasks/main.crs --backend ../tools/llvm/package.crs tasks_llvm_build -o build/task-tests crust/tests/tasks/suite.crs
	./build/task-tests

test: all check-ownership check-layers test-tasks test-forecast test-bundle
	./build/apsides --test
	./build/apsides --single-worker --test

FRAMES := $(wildcard experiments/frames/*.crs)
build/frame-tests: build/apsides $(FRAMES) | build/controllers build/parts
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/suite.crs,$(SOURCES)) $(FRAMES)

.PHONY: test-frames
test-frames: build/frame-tests
	./build/frame-tests --single-worker --test
	./build/frame-tests --test

LOOP_SOURCES := $(filter-out tests/game/suite.crs,$(SOURCES)) experiments/frames/loop/replay.crs
LOOP_LOCAL := $(filter-out src/sim/translation.crs,$(LOOP_SOURCES)) experiments/frames/position.crs experiments/frames/loop/local.crs
build/frame-control: build/apsides $(LOOP_SOURCES) experiments/frames/loop/control.crs | build/controllers build/parts
	$(CRUST) -o $@ $(LIBS) $(LOOP_SOURCES) experiments/frames/loop/control.crs

build/frame-local: build/apsides $(LOOP_LOCAL) | build/controllers build/parts
	$(CRUST) -o $@ $(LIBS) $(LOOP_LOCAL)

.PHONY: test-frame-loop
test-frame-loop: build/frame-control build/frame-local
	./build/frame-control --single-worker --test
	./build/frame-local --single-worker --test
	./build/frame-control --test
	./build/frame-local --test

build/scheduling-bench: build/apsides benchmarks/scheduling.crs tests/game/smoke.crs | build/controllers build/parts
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/%,$(SOURCES)) tests/game/smoke.crs benchmarks/scheduling.crs

.PHONY: bench-scheduling
bench-scheduling: build/scheduling-bench
	./build/scheduling-bench --test
	./build/scheduling-bench --single-worker --test

.PHONY: smoke
smoke: all
	./build/apsides --smoke

clean:
	rm -f build/task-tests build/frame-tests build/frame-control build/frame-local build/aero-bench build/aero-simd.o build/vehicle-bench build/bench-parts/stock build/bench-parts/custom
	if test -L build/controllers; then unlink build/controllers; fi
	if test -L build/designs; then unlink build/designs; fi
	rm -f build/coast-script.o build/coast-interface.crs build/forecast build/forecast-tests build/fleet-bench build/apsides build/scheduling-bench $(addprefix build/shaders/,$(SPV)) build/solar.o build/scripts.o build/vim.o build/highlight.o build/manual.crs build/script-interface.crs $(addprefix build/,$(FIXTURES))

BUNDLE := apsides-linux-x86_64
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
		cp build/apsides LICENSE README.md "$$dir/"; \
		cp crust/LICENSE "$$dir/CRUST-LICENSE"; \
		cp docs/*.md "$$dir/docs/"; \
		cp build/sdl/libSDL3.so.0 SDL/LICENSE.txt "$$dir/sdl/"; \
		cp $(addprefix shaders/,$(SPV) $(addsuffix .license,$(SPV))) "$$dir/shaders/"; \
		tar -czf "$$dir.tar.gz" -C "$$tmp" $(BUNDLE); \
		if test -e build/$(BUNDLE) || test -L build/$(BUNDLE); then mv -T build/$(BUNDLE) "$$tmp/old"; fi; \
		mv -T "$$dir" build/$(BUNDLE); \
		mv -T "$$dir.tar.gz" build/$(BUNDLE).tar.gz

test-bundle: all
	@set -eu; tmp=$$(mktemp -d build/bundle-test.XXXXXX); trap 'rm -r -- "$$tmp"' EXIT; \
		mkdir -p "$$tmp/build/sdl" "$$tmp/SDL" "$$tmp/crust" "$$tmp/tests"; \
		cp -RL controllers designs docs parts shaders LICENSE README.md "$$tmp/"; \
		cp -RL tests/controllers tests/parts tests/rejected-parts "$$tmp/tests/"; \
		cp build/apsides "$$tmp/build/"; cp build/sdl/libSDL3.so.0 "$$tmp/build/sdl/"; \
		cp SDL/LICENSE.txt "$$tmp/SDL/"; cp crust/LICENSE "$$tmp/crust/"; \
		run_bundle() { \
			$(MAKE) -C "$$tmp" -f "$(CURDIR)/Makefile" -o all build/tests/parts bundle; \
			tar -tzf "$$tmp/build/$(BUNDLE).tar.gz" > "$$tmp/list"; \
			tar -xOzf "$$tmp/build/$(BUNDLE).tar.gz" "$(BUNDLE)/LICENSE" | cmp LICENSE -; \
			for file in designs/*.ship $(addprefix shaders/,$(SPV)); do grep -Fxq "$(BUNDLE)/$$file.license" "$$tmp/list"; done; \
			LC_ALL=C sort -o "$$tmp/list" "$$tmp/list"; \
		}; \
		files="docs/removed.md controllers/custom/removed.crs tests/controllers/removed.crs tests/parts/removed.crs tests/rejected-parts/removed.crs"; \
		for file in $$files; do touch "$$tmp/$$file"; done; \
		run_bundle; \
		test "$$(grep -c '/removed\.' "$$tmp/list")" = 5; \
		grep -v '/removed\.' "$$tmp/list" > "$$tmp/expected"; \
		for file in $$files; do unlink "$$tmp/$$file"; done; \
		run_bundle; \
		diff -u "$$tmp/expected" "$$tmp/list"

FORECAST := crust/lib/result.crs $(ORBIT_CORE) $(SOLAR_DATA) $(wildcard src/math/*.crs src/forecast/*.crs)
FORECAST_DRIVER := compile.crs src/solar/catalogue.crs tools/forecast.crs tools/driver.crs tools/package.crs src/native/jobs.crs $(wildcard crust/lib/tasks/*.crs)
FORECAST_DRIVER += src/native/rotation.crs $(wildcard src/forecast/host/*.crs) tools/forecast/script.crs build/coast-script.o $(SCRIPT_LIBS)
COAST_SCRIPT := src/sim/script_path.crs $(wildcard src/script/*.crs) src/forecast/drift_event.crs tools/forecast/runtime.crs build/coast-interface.crs
FORECAST_LIBS := --ldflag=-latomic --ldflag=-pthread $(addprefix --ldflag=,build/coast-script.o $(SCRIPT_LIBS)) --ldflag=-lm

build/coast-script.o: $(COAST_SCRIPT) Makefile crust/stages/script/api.crs | crust-toolchain
	$(CRUST) --raw --library --object --export driftOpen --export driftCall --export driftClose -o $@ crust/stages/script/api.crs $(COAST_SCRIPT)

build/coast-interface.crs: tools/forecast/interface.crs tools/forecast/api.crs tools/embed.crs src/forecast/drift_event.crs | crust-toolchain
	crust/build/crust $< > $@.tmp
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
	./build/forecast-tests --single-worker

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
build/lyra: build/aero-simd.o $(wildcard src/aero/native/*.crs) build/solar.o build/scripts.o build/vim.o build/highlight.o crust/build/libcrust0_host.a $(SCRIPT_LIBS) compile.crs src/solar/catalogue.crs $(wildcard crust/lib/tasks/*.crs tools/*.crs src/native/*.crs) src/forecast/host/problem.crs src/forecast/host/sweep.crs experiments/terrain/host.crs $(TERRAIN) Makefile | bootstrap build
	$(CRUST) --terrain -o $@ $(LIBS) $(TERRAIN)

terrain: build/lyra $(addprefix build/shaders/,$(SPV))
	./build/lyra

test-terrain: build/lyra
	./build/lyra --test
	./build/lyra --single-worker --test

.PHONY: bench-parts
bench-parts: | build
	mkdir -p build/bench-parts
	ln -sfnT ../../parts/stock build/bench-parts/stock
	ln -sfnT ../../benchmarks/parts build/bench-parts/custom

build/vehicle-bench: build/apsides benchmarks/vehicle.crs benchmarks/stack.crs benchmarks/parts/spacer.crs | build/controllers build/parts bench-parts
	$(CRUST) -o $@ $(LIBS) $(filter-out tests/game/%,$(SOURCES)) tests/game/smoke.crs benchmarks/stack.crs benchmarks/vehicle.crs

.PHONY: bench-vehicle
bench-vehicle: build/vehicle-bench
	./build/vehicle-bench --single-worker --test

AERO_HOST := experiments/aero/loose.crs experiments/aero/debris_host.crs experiments/aero/flight_host.crs experiments/aero/host.crs experiments/aero/sweep.crs experiments/aero/flow.crs experiments/aero/coverage.crs experiments/aero/shadow.crs experiments/aero/reduction.crs experiments/aero/adaptive.crs experiments/aero/sections.crs experiments/aero/facets.crs experiments/aero/catalog.crs experiments/aero/instances.crs
AERO := benchmarks/stack.crs $(filter-out $(AERO_HOST),$(wildcard experiments/aero/*.crs))
AERO_SIMD := src/math/float3.crs src/aero/layout.crs $(wildcard src/aero/simd/*.crs)
build/aero-simd.o: $(AERO_SIMD) $(wildcard tools/simd/*.crs crust/lib/simd/*.crs crust/stages/llvm/simd/*.crs) $(LLVM_INPUTS) crust/build/crust Makefile
	crust/build/crust tools/simd/build.crs ../../$@ $(addprefix ../../,$(AERO_SIMD))

build/aero-bench: build/aero-simd.o build/apsides $(AERO) $(AERO_HOST) benchmarks/parts/spacer.crs | build/controllers build/parts bench-parts
	$(CRUST) --aero -o $@ $(LIBS) $(filter-out src/aero/default.crs tests/game/%,$(SOURCES)) tests/game/smoke.crs $(AERO)

.PHONY: bench-aero
bench-aero: build/aero-bench
	./build/aero-bench --test
