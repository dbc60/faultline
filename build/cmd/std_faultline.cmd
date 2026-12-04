@ECHO OFF
SETLOCAL ENABLEDELAYEDEXPANSION ENABLEEXTENSIONS

:: See LICENSE.txt for copyright and licensing information about this file.
::
:: Standard (non-unity) build of the FaultLine driver: each source compiled as a
:: separate translation unit and linked. Builds std_faultline_tests.dll and
:: std_faultline.exe, linking the prebuilt sqlite3.obj / cwalk.obj and sharing
:: faultline_test_data.dll produced by faultline_fixtures.cmd. Run
:: faultline_fixtures.cmd first (all.cmd does this automatically).
:: Timing (std_faultline.ctm) covers only the standard FaultLine compiles, so it
:: is directly comparable to faultline.ctm (the unity build of the same code).

SET PROJECT_NAME="Std Faultline"
SET PROJECT_NAME=%PROJECT_NAME:"=%
TITLE %PROJECT_NAME%

SET DIR_CMD=%~dp0
SET DIR_CMD=%DIR_CMD:~0,-1%
SET DIR_LOCAL=%DIR_CMD%\local
CALL %DIR_CMD%\options.cmd %*

CALL %DIR_CMD%\setup.cmd %*

:: cl output capture, named per script inside this configuration's obj directory
SET "TEMP_OUT=%DIR_OUT_OBJ%\%~n0_cl_out.tmp"

:: The nested fixtures build must not repeat the clean that setup.cmd already
:: performed, and it must write into the same output tree this script links
:: from: setup.cmd derives target\<vs>\<platform>\<buildtype> from the
:: option flags, and a nested call starts them all at zero, so without the
:: options forwarded it would default to debug/x64/newest-VS and put its
:: objects in the wrong target directory. Forward the options but strip the
:: clean/test verbs (test maps to build), the same filtering all.cmd uses.
set "args="
for %%A in (%*) do (
    if /I not "%%~A"=="test" if /I not "%%~A"=="clean" if /I not "%%~A"=="cleanall" if /I not "%%~A"=="cleanplat" (
        set "args=!args! %%~A"
    )
    if /I "%%~A"=="test" (
        set "args=!args! build"
    )
)

:: After 'clean' the shared fixtures are gone; rebuild them (untimed) so the
:: timed compile below can link sqlite3.obj / cwalk.obj and the test step can
:: load faultline_test_data.dll. all.cmd builds fixtures up front, so this is a
:: no-op there and on incremental rebuilds.
IF %build% EQU 1 IF NOT EXIST %DIR_OUT_OBJ%\sqlite3.obj (
    CALL %DIR_CMD%\faultline_fixtures.cmd !args!
    IF ERRORLEVEL 1 GOTO :ERROR
)

if %timed% EQU 1 (
    if NOT EXIST metrics\vs (
        md metrics\vs
    )
    ctime.exe -begin metrics\vs\std_faultline.ctm
)

:: Always C. cxx selects the dialect of a test suite, and this is not one.
SET "STD_FLAGS=%CommonCompilerFlagsFinal%"

IF %build% EQU 1 (
    if %verbose% EQU 1 (
        ECHO Build the %PROJECT_NAME% test suite ^(non-unity^): std_faultline_tests.dll
    )
    cl %STD_FLAGS% /MP /wd4456 /wd4200 /wd4115 ^
    /I"%DIR_INCLUDE%" /I"%DIR_THIRD_PARTY%" /I"%DIR_THIRD_PARTY%\cwalk\include" ^
    /DDLL_BUILD ^
    %DIR_REPO%\src\faultline_tests.c ^
    %DIR_REPO%\src\faultline_test.c %DIR_REPO%\src\faultline_sqlite_test.c ^
    %DIR_REPO%\src\faultline_dal_test.c ^
    %DIR_REPO%\src\arena.c %DIR_REPO%\src\arena_dbg.c %DIR_REPO%\src\arena_malloc.c ^
    %DIR_REPO%\src\buffer.c %DIR_REPO%\src\digital_search_tree.c ^
    %DIR_REPO%\src\fault_injector.c %DIR_REPO%\src\fla_memory_service.c ^
    %DIR_REPO%\src\faultline_context.c %DIR_REPO%\src\faultline_driver.c ^
    %DIR_REPO%\src\faultline_sqlite.c %DIR_REPO%\src\faultline_dal.c ^
    %DIR_REPO%\src\fl_exception.c ^
    %DIR_REPO%\src\fl_threads.c ^
    %DIR_REPO%\src\fla_log_service.c %DIR_REPO%\src\region.c ^
    %DIR_REPO%\src\region_node.c %DIR_REPO%\src\region_os.c ^
    %DIR_REPO%\src\lock_os.c ^
    %DIR_REPO%\src\set.c %DIR_REPO%\src\win_timer.c ^
    %DIR_THIRD_PARTY%\fnv\FNV64.c %DIR_REPO%\src\fla_timer_service.c ^
    /Fo:%DIR_OUT_OBJ%\ ^
    /Fd:%DIR_OUT_BIN%\std_faultline_tests.pdb ^
    /LD /link %CommonLinkerFlagsFinal% /LIBPATH:%DIR_OUT_LIB% ^
    %DIR_OUT_OBJ%\sqlite3.obj %DIR_OUT_OBJ%\cwalk.obj ^
    /OUT:%DIR_OUT_BIN%\std_faultline_tests.dll /IMPLIB:%DIR_OUT_LIB%\std_faultline_tests.lib > "%TEMP_OUT%"
    if errorlevel 1 (
        type "%TEMP_OUT%"
        del "%TEMP_OUT%"
        echo failed to build the %PROJECT_NAME% test suite ^(non-unity^)
        GOTO :ERROR
    )
    del "%TEMP_OUT%"

    IF %verbose% EQU 1 (
        ECHO.
        ECHO Build the Faultline Test Program ^(non-unity^): std_faultline.exe
    )
    cl %STD_FLAGS% /MP /wd4200 /wd4115 /wd4456 /DFL_PLATFORM_BUILD ^
    /I%DIR_INCLUDE% /I"%DIR_THIRD_PARTY%" /I"%DIR_THIRD_PARTY%\cwalk\include" ^
    /I%DIR_REPO%\src ^
    %DIR_REPO%\app\faultline\main_windows.c ^
    %DIR_REPO%\app\faultline\faultline_cli_commands.c ^
    %DIR_REPO%\app\faultline\faultline_cli.c ^
    %DIR_REPO%\src\arena.c %DIR_REPO%\src\arena_dbg.c %DIR_REPO%\src\arena_malloc.c ^
    %DIR_REPO%\src\buffer.c %DIR_REPO%\src\wb_cli.c ^
    %DIR_REPO%\src\digital_search_tree.c %DIR_REPO%\src\fault_injector.c ^
    %DIR_REPO%\src\faultline_context.c %DIR_REPO%\src\faultline_driver.c ^
    %DIR_REPO%\src\faultline_sqlite.c %DIR_REPO%\src\faultline_dal.c ^
    %DIR_REPO%\src\fl_exception.c ^
    %DIR_REPO%\src\fl_threads.c ^
    %DIR_REPO%\src\flp_log_service.c %DIR_REPO%\src\flp_memory_service.c ^
    %DIR_REPO%\src\flp_fault_memory_service.c %DIR_REPO%\src\flp_timer_service.c ^
    %DIR_REPO%\src\flp_file_service.c %DIR_REPO%\src\flp_stream_service.c ^
    %DIR_REPO%\src\output_junit.c ^
    %DIR_REPO%\src\region.c %DIR_REPO%\src\region_node.c %DIR_REPO%\src\region_os.c ^
    %DIR_REPO%\src\lock_os.c ^
    %DIR_REPO%\src\set.c %DIR_REPO%\src\win_timer.c ^
    %DIR_THIRD_PARTY%\fnv\FNV64.c /Fo:%DIR_OUT_OBJ%\ ^
    /Fd:%DIR_OUT_BIN%\std_faultline.pdb /Fe:%DIR_OUT_BIN%\std_faultline.exe /link ^
    %CommonLinkerFlagsFinal% %DIR_OUT_OBJ%\sqlite3.obj %DIR_OUT_OBJ%\cwalk.obj ^
    /ENTRY:mainCRTStartup > "%TEMP_OUT%"
    if errorlevel 1 (
        type "%TEMP_OUT%"
        del "%TEMP_OUT%"
        echo failed to build the %PROJECT_NAME% Test Program ^(non-unity^)
        GOTO :ERROR
    )
    del "%TEMP_OUT%"
)
if %timed% EQU 1 (
    ctime.exe -end metrics\vs\std_faultline.ctm %errorlevel%
)

if %test% EQU 1 (
    if %verbose% EQU 1 (
        ECHO Run %PROJECT_NAME% unit tests
        ECHO.
    )
    pushd %DIR_OUT_BIN%
    .\std_faultline.exe run std_faultline_tests.dll
    REM Captured before the listing, which sets errorlevel too. Compared with
    REM "0" rather than by IF ERRORLEVEL 1, which misses a crash's negative code.
    set "_run_rc=!errorlevel!"
    .\std_faultline.exe result list --limit 1
    popd
    if not "!_run_rc!"=="0" (
        ECHO STD_FAULTLINE.CMD ERROR: test driver exited with !_run_rc! -- a case failed, 1>&2
        ECHO a suite did not run, the command line was malformed, or the driver 1>&2
        ECHO stopped early. 1>&2
        GOTO :ERROR
    )
)
GOTO :SUCCESS

:ERROR
if %timed% EQU 1 (
    ctime.exe -end metrics\vs\std_faultline.ctm %errorlevel%
)
EXIT /B 1

:SUCCESS
ENDLOCAL
EXIT /B 0
