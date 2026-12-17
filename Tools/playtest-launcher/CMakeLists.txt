# The Linux launcher with the Panorama front end. build.sh drives this;
# run `./build.sh linux` rather than cmake directly. It passes:
#   PANORAMA_ENGINE_DIR  third_party/PanoramaEngine of a bulwark-engine checkout
#   GDIFONT_DIR          src/client of the same checkout (gdifont.c/.h)
#   GEN_DIR              out/gen (font_data.c, panorama_resources.c)
#   SDL2_CFLAGS, SDL2_LIBS, PL_VERSION
cmake_minimum_required(VERSION 3.20)
project(playtest_launcher LANGUAGES C CXX)

set(CMAKE_POSITION_INDEPENDENT_CODE ON)
add_subdirectory(${PANORAMA_ENGINE_DIR} panorama-engine EXCLUDE_FROM_ALL)

separate_arguments(SDL2_CFLAGS_LIST UNIX_COMMAND "${SDL2_CFLAGS}")
separate_arguments(SDL2_LIBS_LIST UNIX_COMMAND "${SDL2_LIBS}")

add_executable(playtest-launcher
	src/main.c src/update.c src/json.c src/sha256.c src/platform.c src/net_curl.c
	src/ui_panorama.cpp
	${GDIFONT_DIR}/gdifont.c
	${GEN_DIR}/font_data.c ${GEN_DIR}/panorama_resources.c)
set_source_files_properties(src/main.c src/update.c src/json.c src/sha256.c src/platform.c src/net_curl.c
	${GEN_DIR}/font_data.c ${GEN_DIR}/panorama_resources.c
	PROPERTIES COMPILE_OPTIONS "-std=gnu11;-Wall;-Wno-unused-function;-Wno-format-truncation")
target_compile_features(playtest-launcher PRIVATE cxx_std_20)
target_compile_definitions(playtest-launcher PRIVATE PL_PANORAMA PL_VERSION="${PL_VERSION}")
target_compile_options(playtest-launcher PRIVATE ${SDL2_CFLAGS_LIST} -O2)
target_include_directories(playtest-launcher PRIVATE src ${GDIFONT_DIR})
target_link_libraries(playtest-launcher PRIVATE PanoramaEngine freetype ${SDL2_LIBS_LIST} dl m pthread)
# libstdc++ and libgcc linked in, so testers only need glibc (as Bulwark does)
target_link_options(playtest-launcher PRIVATE -static-libstdc++ -static-libgcc "-Wl,-rpath,$ORIGIN/lib")
