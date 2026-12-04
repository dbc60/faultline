@ECHO OFF
SETLOCAL ENABLEDELAYEDEXPANSION ENABLEEXTENSIONS

:: See LICENSE.txt for copyright and licensing information about this file.

SET PROJECT_NAME="Malloc Config Cleanup"
SET PROJECT_NAME=%PROJECT_NAME:"=%
TITLE %PROJECT_NAME%

SET DIR_CMD=%~dp0
SET DIR_CMD=%DIR_CMD:~0,-1%
SET DIR_LOCAL=%DIR_CMD%\local
CALL %DIR_CMD%\options.cmd %*

if %timed% EQU 1 (
    if NOT EXIST metrics\vs (
        md metrics\vs
    )
    ctime.exe -begin metrics\vs\malloc_cleanup_config.ctm
)

CALL %DIR_CMD%\setup.cmd %*

:: cl output capture, named per script inside this configuration's obj directory
SET "TEMP_OUT=%DIR_OUT_OBJ%\%~n0_cl_out.tmp"

:: The build defaults to debug unless release is explicitly passed in
IF NOT "%release%"=="" (
    if %release% EQU 1 (
        SET REL_OPT=release
    )
)

:: Build sources as C code by default. If cxx is 1, then build sources as C++.
SET "MCC_FLAGS=%CommonCompilerFlagsFinal%"
IF %cxx% EQU 1 SET "MCC_FLAGS=%CommonCompilerFlagsFinalCXX%"

:: Build the project
IF %build% EQU 1 (
    IF %verbose% EQU 1 (
        ECHO Build the %PROJECT_NAME% test suite: %*
    )
    cl %MCC_FLAGS% /wd4456 /I%DIR_INCLUDE% /I%DIR_REPO%\src /DDLL_BUILD ^
    "%DIR_REPO%\src\malloc_cleanup_config_tests.c" /Fo:%DIR_OUT_OBJ%\ ^
    /Fd:%DIR_OUT_BIN%\malloc_cleanup_config_tests.pdb ^
    /LD /link %CommonLinkerFlagsFinal% /OUT:%DIR_OUT_BIN%\malloc_cleanup_config_tests.dll ^
    /IMPLIB:%DIR_OUT_LIB%\malloc_cleanup_config_tests.lib > "%TEMP_OUT%"
    if errorlevel 1 (
        type "%TEMP_OUT%"
        del "%TEMP_OUT%"
        echo failed to build the %PROJECT_NAME% test suite
        GOTO :ERROR
    )
    del "%TEMP_OUT%"
)

if %test% EQU 1 (
    IF NOT EXIST "%DIR_OUT_BIN%\faultline.exe" (
        call %DIR_CMD%\faultline.cmd build %REL_OPT%
        if errorlevel 1 (
            GOTO :ERROR
        )
    )
)

if %timed% EQU 1 (
    ctime.exe -end metrics\vs\malloc_cleanup_config.ctm %errorlevel%
)

if %test% EQU 1 (
    copy /y %DIR_OUT_BIN%\faultline.exe test\ > NUL
    copy /y %DIR_OUT_BIN%\malloc_cleanup_config_tests.dll test\ > NUL
    if %verbose% EQU 1 (
        ECHO Run the %PROJECT_NAME% unit tests
    )
    pushd test
    .\faultline.exe run malloc_cleanup_config_tests.dll
    REM Captured before the listing, which sets errorlevel too. Compared with
    REM "0" rather than by IF ERRORLEVEL 1, which misses a crash's negative code.
    set "_run_rc=!errorlevel!"
    .\faultline.exe result list --limit 1
    popd
    if not "!_run_rc!"=="0" (
        ECHO MALLOC_CLEANUP_CONFIG.CMD ERROR: test driver exited with !_run_rc! -- a case failed, 1>&2
        ECHO a suite did not run, the command line was malformed, or the driver 1>&2
        ECHO stopped early. 1>&2
        GOTO :ERROR
    )
)
GOTO :SUCCESS

:ERROR
if %timed% EQU 1 (
    ctime.exe -end metrics\vs\malloc_cleanup_config.ctm %errorlevel%
)
EXIT /B 1

:SUCCESS
ENDLOCAL
EXIT /B 0
