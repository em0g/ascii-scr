# The screen saver on KDE Plasma 6: a wallpaper for the lock screen (and the desktop), in
# which the engine draws live, as in the .saver on the Mac. build/package is the wallpaper
# as it is installed: its QML and settings (package/), the QML plugin that draws (src/) and
# the engine (../core and ../unix, built with NativeAOT as a library). See the Makefile.
cmake_minimum_required(VERSION 3.22)

# the program's version, as ../unix/AsciiSS.Unix.csproj has it
file(STRINGS ${CMAKE_CURRENT_SOURCE_DIR}/../unix/AsciiSS.Unix.csproj VERSION_LINE REGEX "<Version>")
string(REGEX MATCH "[0-9]+\\.[0-9]+\\.[0-9]+" ASCIISS_VERSION "${VERSION_LINE}")
project(asciiss-kde VERSION ${ASCIISS_VERSION} LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 6.5 REQUIRED COMPONENTS Quick OpenGL DBus)
qt_standard_project_setup(REQUIRES 6.5)

set(PLUGIN_ID io.github.em0g.asciiss)
set(STAGE ${CMAKE_BINARY_DIR}/package)
set(LIB ${STAGE}/contents/lib)

# the QML plugin, which the wallpaper imports as "../lib"
qt_add_qml_module(asciissplugin
    URI ${PLUGIN_ID}
    VERSION 1.0
    PLUGIN_TARGET asciissplugin
    OUTPUT_DIRECTORY ${LIB}
    SOURCES
        src/library.h src/library.cpp
        src/view.h src/view.cpp
        src/power.h src/power.cpp
)
set_target_properties(asciissplugin PROPERTIES LIBRARY_OUTPUT_DIRECTORY ${LIB})
target_include_directories(asciissplugin PRIVATE src)
target_link_libraries(asciissplugin PRIVATE Qt6::Quick Qt6::OpenGL Qt6::DBus ${CMAKE_DL_LIBS})

# the engine, beside the plugin: needs the .NET 10 SDK and clang
find_program(DOTNET dotnet REQUIRED)
if(CMAKE_SYSTEM_PROCESSOR MATCHES "aarch64|arm64")
    set(RID linux-arm64)
else()
    set(RID linux-x64)
endif()
set(UNIX_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../unix)
file(GLOB_RECURSE ENGINE_SOURCES CONFIGURE_DEPENDS
    ${CMAKE_CURRENT_SOURCE_DIR}/../core/*.cs ${CMAKE_CURRENT_SOURCE_DIR}/../core/*.glsl ${UNIX_DIR}/src/*.cs)
add_custom_command(
    OUTPUT ${LIB}/asciiss.so
    COMMAND ${CMAKE_COMMAND} -E env DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
        ${DOTNET} publish ${UNIX_DIR}/AsciiSS.Unix.csproj -c Release -r ${RID} -p:NativeLib=Shared
        -p:IntermediateOutputPath=${CMAKE_BINARY_DIR}/engine/obj/ -o ${CMAKE_BINARY_DIR}/engine
    COMMAND ${CMAKE_COMMAND} -E copy ${CMAKE_BINARY_DIR}/engine/asciiss.so ${LIB}/asciiss.so
    DEPENDS ${ENGINE_SOURCES} ${UNIX_DIR}/AsciiSS.Unix.csproj
    COMMENT "Building the engine with NativeAOT"
    VERBATIM
)
add_custom_target(engine ALL DEPENDS ${LIB}/asciiss.so)

# the QML and the settings; metadata.json with the version
file(GLOB_RECURSE PACKAGE_FILES CONFIGURE_DEPENDS RELATIVE ${CMAKE_CURRENT_SOURCE_DIR}/package
    ${CMAKE_CURRENT_SOURCE_DIR}/package/*)
foreach(f IN LISTS PACKAGE_FILES)
    if(f STREQUAL "metadata.json")
        configure_file(package/${f} ${STAGE}/${f} @ONLY)
    else()
        configure_file(package/${f} ${STAGE}/${f} COPYONLY)
    endif()
endforeach()
configure_file(preview.qml ${CMAKE_BINARY_DIR}/preview.qml COPYONLY)

# for a package of the system's (the Makefile installs it for one user, in ~/.local/share)
install(DIRECTORY ${STAGE}/ DESTINATION share/plasma/wallpapers/${PLUGIN_ID}
    PATTERN "*.so" PERMISSIONS OWNER_READ OWNER_WRITE OWNER_EXECUTE GROUP_READ GROUP_EXECUTE WORLD_READ WORLD_EXECUTE)
