# HLC_SOURCES: the C files of the app in HLC_DIR, as its hlc.json lists them. haxe writes one .c per
# class in per-package folders and never deletes the file of a class that is gone, so the folder may
# hold more than the app: an old one compiled along breaks the build. Apart from CMakeLists.txt so
# that tests/hlc_sources.cmake can run it without a Mac.
file(READ "${HLC_DIR}/hlc.json" HLC_LIST)
string(JSON HLC_LIST ERROR_VARIABLE HLC_LIST_ERROR GET "${HLC_LIST}" files)
if(HLC_LIST_ERROR)
    message(FATAL_ERROR "${HLC_DIR}/hlc.json lists no C files: ${HLC_LIST_ERROR}")
endif()
# The array's text, taken apart once: string(JSON) would read all of it again for each of a thousand.
string(REGEX MATCHALL "\"[^\"]+\"" HLC_LIST "${HLC_LIST}")
set(HLC_SOURCES "")
foreach(HLC_FILE IN LISTS HLC_LIST)
    string(REPLACE "\"" "" HLC_FILE "${HLC_FILE}")
    if(NOT EXISTS "${HLC_DIR}/${HLC_FILE}")
        message(FATAL_ERROR "${HLC_DIR}/hlc.json lists ${HLC_FILE}, which is not there: compile the project with haxe again")
    endif()
    list(APPEND HLC_SOURCES "${HLC_DIR}/${HLC_FILE}")
endforeach()
unset(HLC_LIST)
unset(HLC_LIST_ERROR)
unset(HLC_FILE)
