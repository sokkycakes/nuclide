# The launcher with the Panorama front end, for Linux and for Windows
# (cross-built with llvm-mingw). build.sh drives this; run
# `./build.sh linux` or `./build.sh windows` rather than cmake directly. It passes:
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

if(WIN32)
	set(PL_NET src/net_winhttp.c)
	set(PL_RES src/launcher.rc)
else()
	set(PL_NET src/net_curl.c)
	set(PL_RES)
endif()
add_executable(playtest-launcher WIN32
	src/main.c src/update.c src/json.c src/sha256.c src/platform.c ${PL_NET} ${PL_RES}
	src/ui_panorama.cpp
	${GDIFONT_DIR}/gdifont.c
	${GEN_DIR}/font_data.c ${GEN_DIR}/panorama_resources.c)
set_source_files_properties(src/main.c src/update.c src/json.c src/sha256.c src/platform.c ${PL_NET}
	${GEN_DIR}/font_data.c ${GEN_DIR}/panorama_resources.c
	PROPERTIES COMPILE_OPTIONS "-std=gnu11;-Wall;-Wno-unused-function;-Wno-format-truncation")
target_compile_features(playtest-launcher PRIVATE cxx_std_20)
target_compile_definitions(playtest-launcher PRIVATE PL_PANORAMA PL_VERSION="${PL_VERSION}")
target_compile_options(playtest-launcher PRIVATE ${SDL2_CFLAGS_LIST} -O2)
target_include_directories(playtest-launcher PRIVATE src ${GDIFONT_DIR})
if(WIN32)
	# SDL_main supplies WinMain; everything is linked in, so testers need only
	# Windows 10's own DLLs
	target_compile_definitions(playtest-launcher PRIVATE main=SDL_main)
	target_link_libraries(playtest-launcher PRIVATE PanoramaEngine freetype ${SDL2_LIBS_LIST}
		winhttp setupapi winmm imm32 version ole32 oleaut32 gdi32 user32 shell32 uuid cfgmgr32 m)
	target_link_options(playtest-launcher PRIVATE -static)
else()
	target_link_libraries(playtest-launcher PRIVATE PanoramaEngine freetype ${SDL2_LIBS_LIST} dl m pthread)
	# libstdc++ and libgcc linked in, so testers only need glibc (as Bulwark does)
	target_link_options(playtest-launcher PRIVATE -static-libstdc++ -static-libgcc "-Wl,-rpath,$ORIGIN/lib")
endif()
