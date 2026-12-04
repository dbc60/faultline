#!/usr/bin/env bash
# faultline.sh - Build faultline_tests.dll, faultline_test_data.dll, and faultline.exe.
# Mirrors build/app/faultline.cmd.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/options.sh" "$@"
source "$SCRIPT_DIR/setup.sh"

PROJECT_NAME="FaultLine"

if [[ $timed -eq 1 ]]; then
    mkdir -p "$DIR_REPO/metrics/clang"
    ctime.exe -begin "$DIR_REPO/metrics/clang/faultline.ctm"
fi

if [[ $build -eq 1 ]]; then
    # Always C. cxx selects the dialect of a test suite, and this is not one.
    _compiler="$CLANG"
    _compiler_flags="$COMMON_COMPILER_FLAGS"
    _linker_flags="$COMMON_LINKER_FLAGS"

    # --- sqlite3.o (shared by test DLL and exe; suppress all warnings) ---
    [[ $verbose -eq 1 ]] && echo "Compile sqlite3"
    "$CLANG" -target x86_64-w64-mingw32 -std=c17 -w \
        -c "$DIR_THIRD_PARTY/sqlite/sqlite3.c" \
        -o "$DIR_OUT_OBJ/sqlite3.o"

    # --- cwalk.o (shared by test DLL and exe; suppress all warnings) ---
    [[ $verbose -eq 1 ]] && echo "Compile cwalk"
    "$CLANG" -target x86_64-w64-mingw32 -std=c17 -w \
        -I "$DIR_THIRD_PARTY/cwalk/include" \
        -c "$DIR_THIRD_PARTY/cwalk/src/cwalk.c" \
        -o "$DIR_OUT_OBJ/cwalk.o"

    # --- faultline_tests.dll ---
    [[ $verbose -eq 1 ]] && echo "Build $PROJECT_NAME test suite"

    # Unity TU: faultline_tests_unity.c pulls in the implementation sources plus
    # the embedded test cases (faultline_test.c, faultline_sqlite_test.c) and the
    # suite registration (faultline_tests.c). The cases are now defined in those
    # separate files, so compiling faultline_tests.c alone leaves their symbols
    # undefined at link time.
    "$_compiler" $_compiler_flags -DDLL_BUILD \
        -I "$DIR_INCLUDE" -I "$DIR_THIRD_PARTY" -I "$DIR_THIRD_PARTY/cwalk/include" \
        -c "$DIR_REPO/src/faultline_tests_unity.c" \
        -o "$DIR_OUT_OBJ/faultline_tests.o" \
        -MJ "$DIR_OUT_OBJ/faultline_tests.json"

    "$_compiler" -target x86_64-w64-mingw32 -shared \
        "$DIR_OUT_OBJ/faultline_tests.o" \
        "$DIR_OUT_OBJ/sqlite3.o" \
        "$DIR_OUT_OBJ/cwalk.o" \
        $_linker_flags \
        -o "$DIR_OUT_BIN/faultline_tests.dll"

    # --- faultline_test_data.dll ---
    [[ $verbose -eq 1 ]] && echo "Build $PROJECT_NAME driver test-data DLL"

    "$_compiler" $_compiler_flags -DDLL_BUILD -DFL_PLATFORM_BUILD \
        -I "$DIR_INCLUDE" -I "$DIR_THIRD_PARTY" \
        -c "$DIR_REPO/src/faultline_test_data.c" \
        -o "$DIR_OUT_OBJ/faultline_test_data.o" \
        -MJ "$DIR_OUT_OBJ/faultline_test_data.json"

    "$_compiler" -target x86_64-w64-mingw32 -shared \
        "$DIR_OUT_OBJ/faultline_test_data.o" \
        $_linker_flags \
        -o "$DIR_OUT_BIN/faultline_test_data.dll"

    # --- faultline.exe ---
    [[ $verbose -eq 1 ]] && echo "Build $PROJECT_NAME driver"

    # Unity TU: main_unity_windows.c pulls in the implementation sources and the
    # command handlers; main_windows.c is now just the CLI entry point and no
    # longer aggregates the implementation.
    "$_compiler" $_compiler_flags -DFL_PLATFORM_BUILD -DFL_EMBEDDED \
        -I "$DIR_INCLUDE" -I "$DIR_THIRD_PARTY" -I "$DIR_THIRD_PARTY/cwalk/include" -I "$DIR_REPO/src" \
        -c "$DIR_REPO/app/faultline/main_unity_windows.c" \
        -o "$DIR_OUT_OBJ/faultline_main.o" \
        -MJ "$DIR_OUT_OBJ/faultline_main.json"

    "$_compiler" -target x86_64-w64-mingw32 \
        "$DIR_OUT_OBJ/faultline_main.o" \
        "$DIR_OUT_OBJ/sqlite3.o" \
        "$DIR_OUT_OBJ/cwalk.o" \
        $_linker_flags \
        -o "$DIR_OUT_BIN/faultline.exe"
fi

if [[ $timed -eq 1 ]]; then
    ctime.exe -end "$DIR_REPO/metrics/clang/faultline.ctm" $?
fi

if [[ $test -eq 1 ]]; then
    [[ $verbose -eq 1 ]] && echo "Run $PROJECT_NAME tests"
    pushd "$DIR_OUT_BIN" > /dev/null
    # `|| _run_rc=$?` rather than a following `_run_rc=$?`: under `set -e` a bare
    # non-zero command ends the script before the listing below.
    _run_rc=0
    ./faultline.exe run faultline_tests.dll || _run_rc=$?
    ./faultline.exe result list --limit 1
    popd > /dev/null
    if [[ $_run_rc -ne 0 ]]; then
        echo "faultline.sh: ERROR: the test driver exited with $_run_rc --" \
             "a case failed, a suite did not run, the command line was malformed," \
             "or the driver stopped early" >&2
        exit 1
    fi
fi
