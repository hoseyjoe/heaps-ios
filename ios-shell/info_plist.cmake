# Writes the app's Info.plist to INFO_PLIST from Info.plist.in and the APP_* options. A file of its own,
# with nothing in it that needs a Mac or a compiler, so tests/info_plist.cmake can run it.

# Which of the two the bundle is for: a device install checks it.
if(CMAKE_OSX_SYSROOT MATCHES "[Ss]imulator")
    set(APP_PLATFORM iPhoneSimulator)
    set(APP_PLATFORM_NAME iphonesimulator)
else()
    set(APP_PLATFORM iPhoneOS)
    set(APP_PLATFORM_NAME iphoneos)
endif()
# The icon's keys are written here, not only merged in after the link by add_assets.sh: CMake
# copies Info.plist into the bundle again whenever it reconfigures, WITHOUT relinking, and so
# without the POST_BUILD that would have put them back - an iPhone then shows the blank icon.
# They name what actool makes of one 1024 px AppIcon (add_assets.sh's catalog).
set(APP_ICON_KEYS "")
if(APP_ICON)
    set(APP_ICON_KEYS [=[    <key>CFBundleIcons</key>
    <dict><key>CFBundlePrimaryIcon</key><dict>
        <key>CFBundleIconFiles</key><array><string>AppIcon60x60</string></array>
        <key>CFBundleIconName</key><string>AppIcon</string>
    </dict></dict>
    <key>CFBundleIcons~ipad</key>
    <dict><key>CFBundlePrimaryIcon</key><dict>
        <key>CFBundleIconFiles</key><array><string>AppIcon60x60</string><string>AppIcon76x76</string></array>
        <key>CFBundleIconName</key><string>AppIcon</string>
    </dict></dict>
]=])
endif()
# The launch screen's background, a colour of add_assets.sh's catalog. Without one it is the system's:
# white, or black in Dark Mode.
set(APP_LAUNCH_KEYS "")
if(APP_LAUNCH_COLOR)
    set(APP_LAUNCH_KEYS "<key>UIColorName</key><string>LaunchBackground</string>")
endif()
# Whether the app has encryption the App Store wants papers for. Left out unless the project says: it is
# the developer's legal answer, and without the key App Store Connect asks at every upload.
set(APP_ENCRYPTION_KEYS "")
if(APP_ENCRYPTION STREQUAL "exempt")
    set(APP_ENCRYPTION_KEYS "    <key>ITSAppUsesNonExemptEncryption</key><false/>\n")
elseif(APP_ENCRYPTION STREQUAL "nonexempt")
    set(APP_ENCRYPTION_KEYS "    <key>ITSAppUsesNonExemptEncryption</key><true/>\n")
    if(APP_EXPORT_CODE)
        string(APPEND APP_ENCRYPTION_KEYS "    <key>ITSEncryptionExportComplianceCode</key><string>${APP_EXPORT_CODE}</string>\n")
    endif()
endif()
configure_file("${CMAKE_CURRENT_LIST_DIR}/Info.plist.in" "${INFO_PLIST}" @ONLY)
