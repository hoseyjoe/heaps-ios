# Which C files ios-shell/hlc_sources.cmake gives the app: those hlc.json lists, and no others.
# Runs anywhere CMake does, no Mac needed:
#
#   cmake -P tests/hlc_sources.cmake
#   cmake -DREAL=<dir> -P tests/hlc_sources.cmake     a folder haxe wrote, as well
cmake_minimum_required(VERSION 3.28)
set(SHELL "${CMAKE_CURRENT_LIST_DIR}/../ios-shell")
# A space in the path: a project's folder may have one.
set(OUT "${CMAKE_CURRENT_LIST_DIR}/../bin/tests/hlc sources")

# An hlc.json whose "files" are the given ones, each of them on disk.
function(generated)
    file(REMOVE_RECURSE "${OUT}")
    list(JOIN ARGN "\",\n\t\t\"" names)
    file(WRITE "${OUT}/hlc.json" "{\n\t\"version\" : 4307,\n\t\"libs\" : [\"sdl\",\"std\"],\n\t\"defines\" : {\n\t\t\"files\" : \"not/these.c\"\n\t},\n\t\"files\" : [\n\t\t\"${names}\"\n\t]\n}\n")
    foreach(f ${ARGN})
        file(WRITE "${OUT}/${f}" "")
    endforeach()
endfunction()

function(same what got wanted)
    if(NOT got STREQUAL wanted)
        message(SEND_ERROR "${what}: got\n${got}\nwanted\n${wanted}")
    endif()
endfunction()

# What the script says of the folder in a run of its own: it stops CMake when something is wrong.
function(refused what wanted)
    file(WRITE "${OUT}/../run.cmake" "set(HLC_DIR [[${OUT}]])\ninclude([[${SHELL}/hlc_sources.cmake]])\n")
    execute_process(COMMAND "${CMAKE_COMMAND}" -P "${OUT}/../run.cmake" RESULT_VARIABLE code ERROR_VARIABLE said OUTPUT_QUIET)
    string(REGEX REPLACE "[ \r\n]+" " " said "${said}")
    string(FIND "${said}" "${wanted}" at)
    if(code EQUAL 0 OR at EQUAL -1)
        message(SEND_ERROR "${what}: ended with ${code}, no \"${wanted}\" in\n${said}")
    endif()
endfunction()

set(HLC_DIR "${OUT}")

# A class that is gone leaves its file behind: haxe never deletes one.
generated(main.c hl/functions.c haxe/ui/_Backend/Backend_Impl_.c)
file(WRITE "${OUT}/haxe/ui/Gone.c" "#error stale")
include("${SHELL}/hlc_sources.cmake")
same("stale file left out" "${HLC_SOURCES}" "${OUT}/main.c;${OUT}/hl/functions.c;${OUT}/haxe/ui/_Backend/Backend_Impl_.c")

# One that is listed and not there is named, rather than left for the linker to miss.
file(REMOVE "${OUT}/hl/functions.c")
refused("listed file missing" "hl/functions.c")

file(WRITE "${OUT}/hlc.json" "{\"version\" : 4307}")
refused("no list" "lists no C files")

if(REAL)
    set(HLC_DIR "${REAL}")
    include("${SHELL}/hlc_sources.cmake")
    list(LENGTH HLC_SOURCES count)
    file(GLOB_RECURSE on_disk "${REAL}/*.c")
    list(LENGTH on_disk disk)
    message(STATUS "hlc_sources: ${count} of the ${disk} C files in ${REAL}")
endif()

message(STATUS "hlc_sources: done")
