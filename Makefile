JOBS ?= 8
.PHONY: all bootstrap run test clean
all: build/apsides build/shaders/vert.spv build/shaders/frag.spv
	sha256sum --quiet -c shaders/manifest

SDK := build/sdk/usr
SHADER_LLVM ?= $(abspath build/spirv-llvm)
SPIRV_VAL ?= $(or $(abspath $(wildcard $(SDK)/bin/spirv-val)),$(shell command -v spirv-val))
CRUST := crust/build/crust compile.crs
SIMULATION := crust/lib/result.crs $(wildcard src/math/*.crs src/sim/*.crs)
GAME := $(SIMULATION) $(wildcard src/game/*.crs)
RENDER := $(GAME) $(wildcard src/render/*.crs src/storage/*.crs) src/input/events.crs
SOURCES := $(RENDER) $(filter-out src/input/events.crs,$(wildcard src/app/*.crs src/input/*.crs src/ui/*.crs tests/game/*.crs))
LIBS := --ldflag -Lbuild/sdl --ldflag -lSDL3 --ldflag '-Wl,-rpath,$$ORIGIN/sdl' --ldflag -l:libvulkan.so.1 --ldflag -lm

bootstrap: | build
	@test -f crust/Makefile || git submodule update --init crust
	$(MAKE) -C crust all
	@test -f SDL/CMakeLists.txt || git submodule update --init SDL
	cmake -S SDL -B build/sdl -GNinja -DCMAKE_BUILD_TYPE=Release -DSDL_TEST_LIBRARY=OFF -DSDL_X11_XTEST=OFF -DSDL_WAYLAND_LIBDECOR=OFF > build/sdl-config.log || { cat build/sdl-config.log; exit 1; }
	cmake --build build/sdl --parallel $(JOBS)

build:
	mkdir -p $@

.PHONY: shaders
shaders: bootstrap | build
	crust/build/crust shaders/build.crs "$(SHADER_LLVM)" "$(SPIRV_VAL)" build
	cp build/vert.spv build/frag.spv shaders/
	sha256sum shaders/*.crs shaders/*.spv > shaders/manifest

build/shaders/%.spv: shaders/%.spv | build
	mkdir -p build/shaders
	cp $< $@

crust/lib/result.crs: | bootstrap
	test -f $@

build/apsides: compile.crs $(wildcard tools/*.crs src/native/*.crs) $(SOURCES) Makefile .gitmodules | bootstrap build
	$(CRUST) -o $@ $(LIBS) $(SOURCES)

run: all
	./build/apsides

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
	check_rejection use-after-move 'value is uninitialized or has been moved'

# Compile the inner layers without any declarations from their callers.
.PHONY: check-layers
check-layers: | bootstrap
	$(CRUST) --simulation --check $(SIMULATION)
	$(CRUST) --game --check $(GAME)
	$(CRUST) --render --check $(RENDER)

test: all check-ownership check-layers
	./build/apsides --test

.PHONY: smoke
smoke: all
	./build/apsides --smoke

clean:
	rm -f build/apsides build/shaders/vert.spv build/shaders/frag.spv

.PHONY: bundle
bundle: all
	mkdir -p build/apsides-linux-x86_64/shaders build/apsides-linux-x86_64/sdl build/apsides-linux-x86_64/docs
	cp build/apsides README.md build/apsides-linux-x86_64/
	cp docs/vehicle-physics.md build/apsides-linux-x86_64/docs/
	cp build/sdl/libSDL3.so.0 SDL/LICENSE.txt build/apsides-linux-x86_64/sdl/
	cp shaders/vert.spv shaders/frag.spv build/apsides-linux-x86_64/shaders/
	tar -czf build/apsides-linux-x86_64.tar.gz -C build apsides-linux-x86_64
