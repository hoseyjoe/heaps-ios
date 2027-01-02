# Builds <HLC_DIR>'s HashLink C into an iOS app bundle. Configured by ../Run.hx with
# ios.toolchain.cmake; HashLink (libhl and the hdlls, as static libraries) and what it links
# (SDL3, libpng, libjpeg-turbo, vorbis, Mbed TLS, libuv) are compiled from source here, the
# libraries downloaded by HashLink's own DOWNLOAD_DEPENDENCIES.
cmake_minimum_required(VERSION 3.28)
project(heaps-ios LANGUAGES C CXX OBJC)

set(HL_SOURCE "" CACHE PATH "A HashLink 2.0+ checkout (its libs/sdl is the SDL3 binding)")
set(HLC_DIR "" CACHE PATH "The folder haxe -hl <dir>/main.c wrote")
set(ASSETS_DIR "" CACHE PATH "The project's assets folder, copied into the bundle as assets/")
set(APP_ID "com.example.heapsios" CACHE STRING "Bundle identifier")
set(APP_NAME "Heaps App" CACHE STRING "The name under the icon")
set(APP_VERSION "1.0" CACHE STRING "CFBundleShortVersionString")
set(APP_BUILD "1" CACHE STRING "CFBundleVersion")
set(APP_ENCRYPTION "" CACHE STRING "The answer to the App Store's export question: exempt, nonexempt, or empty for none")
set(APP_EXPORT_CODE "" CACHE STRING "ITSEncryptionExportComplianceCode, which Apple gives a nonexempt app")
set(APP_ICON "" CACHE FILEPATH "A 1024 px PNG without transparency: the app's icon")
set(APP_LAUNCH_COLOR "" CACHE STRING "The launch screen's background, RRGGBB; empty for the system's")
set(APP_PRIVACY "${CMAKE_CURRENT_SOURCE_DIR}/PrivacyInfo.xcprivacy" CACHE FILEPATH "The app's privacy manifest")

if(NOT EXISTS "${HL_SOURCE}/libs/sdl/sdl.c")
    message(FATAL_ERROR "HL_SOURCE (${HL_SOURCE}) is not a HashLink checkout")
endif()
if(NOT EXISTS "${HLC_DIR}/main.c")
    message(FATAL_ERROR "HLC_DIR (${HLC_DIR}) has no main.c: compile the project with -hl <dir>/main.c first")
endif()

# ---------------------------------------------------------------------------
# HashLink, static: an iOS app is one executable. No VM (there is no JIT on iOS: the app is
# HashLink C), no tests, and not its OpenAL (sound is below).
# ---------------------------------------------------------------------------
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(DOWNLOAD_DEPENDENCIES ON CACHE BOOL "" FORCE)
set(WITH_VM OFF CACHE BOOL "" FORCE)
set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
set(WITH_OPENAL OFF CACHE BOOL "" FORCE)
set(IOS_PLATFORM ON)
# HashLink 2.0 keeps an object type's method table right after its hl_type, and a Haxe that
# knows this sizes each type to fit (hl_type_proto_slots in hl/types.c). C from an older Haxe
# (4.3) has no room there: HL_LEGACY_HLC, for the runtime and the app alike, puts the table
# apart instead (hl.h). A runtime without the switch compiles it to nothing.
file(READ "${HLC_DIR}/hl/types.c" HLC_TYPES LIMIT 200000)
if(NOT HLC_TYPES MATCHES "hl_type_proto_slots")
    message(STATUS "heaps-ios: HashLink C from a Haxe before HashLink 2.0's type layout: HL_LEGACY_HLC")
    add_compile_definitions(HL_LEGACY_HLC)
endif()
unset(HLC_TYPES)
add_subdirectory("${HL_SOURCE}" hashlink EXCLUDE_FROM_ALL)

# ---------------------------------------------------------------------------
# The app
# ---------------------------------------------------------------------------
# hl2c writes one .c per class in per-package folders; with HL_MAKE main.c does not include them.
# hlc.json says which are the app's: haxe never deletes those of classes that are gone.
include("${CMAKE_CURRENT_SOURCE_DIR}/hlc_sources.cmake")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${HLC_DIR}/hlc.json")

add_executable(app MACOSX_BUNDLE ${HLC_SOURCES} main_shim.m file_dialog.m device.m keyboard.m launch.m)
set_target_properties(app PROPERTIES
    OUTPUT_NAME HeapsApp
    MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_BINARY_DIR}/Info.plist"
)
set(INFO_PLIST "${CMAKE_CURRENT_BINARY_DIR}/Info.plist")
include("${CMAKE_CURRENT_SOURCE_DIR}/info_plist.cmake")

# libs/sdl: ios_safe_area.h, what of the screen Heaps takes for its window.
target_include_directories(app PRIVATE "${HLC_DIR}" "${HL_SOURCE}/src" "${HL_SOURCE}/libs/sdl")
# The shim's Objective-C uses ARC (the picker's delegate is kept by a strong static).
set_source_files_properties(main_shim.m file_dialog.m device.m keyboard.m launch.m PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
if(APP_LAUNCH_COLOR)
    set_source_files_properties(main_shim.m PROPERTIES COMPILE_DEFINITIONS "LAUNCH_COLOR=\"${APP_LAUNCH_COLOR}\"")
endif()
target_compile_definitions(app PRIVATE HL_MAKE)
# The generated C is not written for a human's warnings.
target_compile_options(app PRIVATE -w)
# hlc_main.c's main: main_shim.m's is the one SDL calls.
set_source_files_properties("${HLC_DIR}/main.c" PROPERTIES COMPILE_DEFINITIONS "main=heaps_ios_hl_main")

target_link_libraries(app PRIVATE
    libhl
    sdl.hdll fmt.hdll ui.hdll uv.hdll ssl.hdll sqlite.hdll fontsys.hdll heaps.hdll
    SDL3::SDL3
    "-framework UIKit" "-framework Foundation" "-framework OpenGLES" "-framework CoreText"
    "-framework UniformTypeIdentifiers" "-framework AVFAudio"
)

# Sound, when the project asks for it (-lib hlopenal puts "openal" in hlc.json): HashLink's
# binding, linked against Apple's own OpenAL.framework (deprecated, still in the SDK) rather than
# a static OpenAL Soft (LGPL, which an app bundle cannot ship relinkable). The binding is
# compiled against OpenAL Soft's HEADERS only (`openal_soft`): every prim heaps references
# (the EFX reverb, the SOFT extensions) must exist in a static link, and Apple's headers name
# none of them. They stay function pointers that alc_load_extensions asks the device for; on
# Apple's OpenAL they come back null, and a call to one is a Haxe error, not a crash.
file(READ "${HLC_DIR}/hlc.json" HLC_JSON)
if(HLC_JSON MATCHES "\"openal\"")
    message(STATUS "heaps-ios: hlc.json names openal: sound through OpenAL.framework")
    include(FetchContent)
    # The release HashLink's own CMake fetches for Android and Linux; only its include/ is used.
    FetchContent_Declare(openal-soft-headers
        URL https://github.com/kcat/openal-soft/archive/refs/tags/1.24.3.tar.gz
        URL_HASH SHA256=7e1fecdeb45e7f78722b776c5cf30bd33934b961d7fd2a11e0494e064cc631ce
        SOURCE_SUBDIR no-cmake-here
    )
    FetchContent_MakeAvailable(openal-soft-headers)
    add_library(openal.hdll STATIC "${HL_SOURCE}/libs/openal/openal.c")
    target_include_directories(openal.hdll PRIVATE "${openal-soft-headers_SOURCE_DIR}/include")
    target_compile_definitions(openal.hdll PRIVATE openal_soft)
    target_link_libraries(openal.hdll PRIVATE libhl)
    target_compile_options(openal.hdll PRIVATE -Wno-deprecated-declarations)
    target_link_libraries(app PRIVATE openal.hdll "-framework OpenAL")
endif()
unset(HLC_JSON)

# What goes into the bundle beside the app is put there after each link (POST_BUILD), and only then: so
# the app relinks (LINK_DEPENDS) when one of these files changes, though none is linked.
if(ASSETS_DIR AND EXISTS "${ASSETS_DIR}")
    # Listed again at each configure, which Run.hx does every time. Emptied first: an asset that is gone goes.
    file(GLOB_RECURSE ASSET_FILES LIST_DIRECTORIES false "${ASSETS_DIR}/*")
    set_property(TARGET app APPEND PROPERTY LINK_DEPENDS ${ASSET_FILES})
    add_custom_command(TARGET app POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E rm -rf "$<TARGET_BUNDLE_CONTENT_DIR:app>/assets"
        COMMAND ${CMAKE_COMMAND} -E copy_directory "${ASSETS_DIR}" "$<TARGET_BUNDLE_CONTENT_DIR:app>/assets"
        COMMENT "Copying assets into the bundle")
endif()

# Apple's privacy manifest, at the root of the bundle under the one name Apple looks for.
if(NOT EXISTS "${APP_PRIVACY}")
    message(FATAL_ERROR "APP_PRIVACY (${APP_PRIVACY}) does not exist")
endif()
set_property(TARGET app APPEND PROPERTY LINK_DEPENDS "${APP_PRIVACY}")
add_custom_command(TARGET app POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy "${APP_PRIVACY}" "$<TARGET_BUNDLE_CONTENT_DIR:app>/PrivacyInfo.xcprivacy"
    COMMENT "Copying the privacy manifest into the bundle")

# The app icon and the launch screen's colour: after the assets, and after CMake has written Info.plist
# into the bundle.
if(APP_ICON OR APP_LAUNCH_COLOR)
    if(APP_ICON AND NOT EXISTS "${APP_ICON}")
        message(FATAL_ERROR "APP_ICON (${APP_ICON}) does not exist")
    endif()
    set_property(TARGET app APPEND PROPERTY LINK_DEPENDS ${APP_ICON} "${CMAKE_CURRENT_SOURCE_DIR}/add_assets.sh")
    add_custom_command(TARGET app POST_BUILD
        COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/add_assets.sh" "${APP_ICON}" "${APP_LAUNCH_COLOR}" "${CMAKE_CURRENT_BINARY_DIR}/icon"
                "$<TARGET_BUNDLE_DIR:app>" "${CMAKE_OSX_SYSROOT}" "${CMAKE_OSX_DEPLOYMENT_TARGET}"
        COMMENT "Compiling the app icon and the launch colour"
        VERBATIM)
endif()
