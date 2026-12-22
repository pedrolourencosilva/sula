cmake_minimum_required(VERSION 3.21)
project(SulaPointer LANGUAGES C CXX)

find_package(Qt6 6.10 REQUIRED COMPONENTS Gui GuiPrivate Qml WaylandClient)
find_package(PkgConfig REQUIRED)
pkg_check_modules(Wayland REQUIRED IMPORTED_TARGET wayland-client)
pkg_get_variable(protocols wayland-protocols pkgdatadir)
find_program(scanner wayland-scanner REQUIRED)

set(xml "${protocols}/unstable/pointer-constraints/pointer-constraints-unstable-v1.xml")
set(header "${CMAKE_CURRENT_BINARY_DIR}/pointer-constraints.h")
set(code "${CMAKE_CURRENT_BINARY_DIR}/pointer-constraints.c")
add_custom_command(OUTPUT "${header}" "${code}"
    COMMAND "${scanner}" client-header "${xml}" "${header}"
    COMMAND "${scanner}" private-code "${xml}" "${code}"
    DEPENDS "${xml}" VERBATIM)

qt_standard_project_setup(REQUIRES 6.10)
qt_add_qml_module(sula_pointer
    URI Sula.Pointer
    OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/Sula/Pointer"
    SOURCES pointerfence.h pointerfence.cpp coversall.h coversall.cpp "${header}" "${code}")
target_include_directories(sula_pointer PRIVATE "${CMAKE_CURRENT_BINARY_DIR}")
target_link_libraries(sula_pointer PRIVATE
    Qt6::GuiPrivate Qt6::Qml Qt6::WaylandClient PkgConfig::Wayland)

# The Bluetooth pairing agent (docs/bluetooth.md). It needs only libsystemd, not Qt.
pkg_check_modules(Systemd IMPORTED_TARGET libsystemd)
if(Systemd_FOUND)
    add_executable(sula-bluetooth sula-bluetooth.c)
    target_link_libraries(sula-bluetooth PRIVATE PkgConfig::Systemd)
endif()
