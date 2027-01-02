# What ios-shell/info_plist.cmake writes for each option. Runs anywhere CMake does, no Mac needed:
#
#   cmake -P tests/info_plist.cmake
cmake_minimum_required(VERSION 3.28)
set(SHELL "${CMAKE_CURRENT_LIST_DIR}/../ios-shell")
set(OUT "${CMAKE_CURRENT_LIST_DIR}/../bin/tests")

# The plist for the options given as NAME=value, its white space gone, in PLIST.
function(plist)
    set(CMAKE_OSX_DEPLOYMENT_TARGET 15.0)
    set(CMAKE_OSX_SYSROOT iphoneos)
    set(APP_ID com.example.test)
    set(APP_NAME Test)
    set(APP_VERSION 1.0)
    set(APP_BUILD 1)
    foreach(o ${ARGN})
        string(REGEX MATCH "^([A-Z_]+)=(.*)$" _ "${o}")
        set(${CMAKE_MATCH_1} "${CMAKE_MATCH_2}")
    endforeach()
    file(REMOVE "${OUT}/Info.plist")
    set(INFO_PLIST "${OUT}/Info.plist")
    include("${SHELL}/info_plist.cmake")
    file(READ "${OUT}/Info.plist" text)
    string(REGEX REPLACE "[ \t\r\n]+" "" text "${text}")
    set(PLIST "${text}" PARENT_SCOPE)
endfunction()

macro(has what wanted)
    string(FIND "${PLIST}" "${wanted}" at)
    if(at EQUAL -1)
        message(SEND_ERROR "${what}: no ${wanted} in\n${PLIST}")
    endif()
endmacro()

macro(lacks what unwanted)
    string(FIND "${PLIST}" "${unwanted}" at)
    if(NOT at EQUAL -1)
        message(SEND_ERROR "${what}: ${unwanted} in\n${PLIST}")
    endif()
endmacro()

plist(APP_VERSION=2.3 APP_BUILD=45)
has("version" "<key>CFBundleShortVersionString</key><string>2.3</string>")
has("build" "<key>CFBundleVersion</key><string>45</string>")
has("device" "<string>iPhoneOS</string>")
lacks("no icon given" "CFBundleIcons")
lacks("export question not answered" "ITSAppUsesNonExemptEncryption")
lacks("export question not answered" "ITSEncryptionExportComplianceCode")
lacks("every placeholder filled in" "@")

plist(CMAKE_OSX_SYSROOT=/x/iPhoneSimulator.sdk APP_ICON=icon.png)
has("simulator" "<string>iPhoneSimulator</string>")
has("icon" "<key>CFBundleIconName</key><string>AppIcon</string>")

# The launch screen is the system's background, white or (Dark Mode) black, until a colour is given.
plist()
has("launch screen, no colour given" "<key>UILaunchScreen</key><dict></dict>")
plist(APP_LAUNCH_COLOR=FFFFFF)
has("launch colour" "<key>UILaunchScreen</key><dict><key>UIColorName</key><string>LaunchBackground</string></dict>")
# Black, whose zeros CMake must not take for "no".
plist(APP_LAUNCH_COLOR=000000)
has("black launch colour" "<string>LaunchBackground</string>")

plist(APP_ENCRYPTION=exempt)
has("exempt" "<key>ITSAppUsesNonExemptEncryption</key><false/>")
lacks("exempt" "ITSEncryptionExportComplianceCode")

plist(APP_ENCRYPTION=nonexempt)
has("nonexempt" "<key>ITSAppUsesNonExemptEncryption</key><true/>")
lacks("no code yet" "ITSEncryptionExportComplianceCode")

plist(APP_ENCRYPTION=nonexempt APP_EXPORT_CODE=test-code)
has("with Apple's code" "<key>ITSAppUsesNonExemptEncryption</key><true/><key>ITSEncryptionExportComplianceCode</key><string>test-code</string>")

message(STATUS "info_plist: done")
