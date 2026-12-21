JOBS ?= 8
.PHONY: all bootstrap run test clean
all: build/apsides build/shaders/vert.spv build/shaders/frag.spv
	sha256sum --quiet -c shaders/manifest

SDK := build/sdk/usr
SHADER_LLVM ?= $(abspath build/spirv-llvm)
SPIRV_VAL ?= $(or $(abspath $(wildcard $(SDK)/bin/spirv-val)),$(shell command -v spirv-val))
CRUST := crust/build/crust crust/stages/build/run.crs stages/c/tool.crs
SOURCES := $(wildcard src/*.crs)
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

build/apsides: $(SOURCES) Makefile .gitmodules | bootstrap build
	$(CRUST) -o $@ $(LIBS) $(SOURCES)

run: all
	./build/apsides

test: all
	./build/apsides --test

.PHONY: smoke
smoke: all
	./build/apsides --smoke

clean:
	rm -f build/apsides build/shaders/vert.spv build/shaders/frag.spv

.PHONY: bundle
bundle: all
	mkdir -p build/apsides-linux-x86_64/shaders build/apsides-linux-x86_64/sdl
	cp build/apsides README.md build/apsides-linux-x86_64/
	cp build/sdl/libSDL3.so.0 SDL/LICENSE.txt build/apsides-linux-x86_64/sdl/
	cp shaders/vert.spv shaders/frag.spv build/apsides-linux-x86_64/shaders/
	tar -czf build/apsides-linux-x86_64.tar.gz -C build apsides-linux-x86_64
