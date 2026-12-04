@ECHO OFF
SETLOCAL
:: See LICENSE.txt for copyright and licensing information about this file.

pushd test
ctime.exe -begin timed_test.ctm
.\faultline.exe run ^
    fl_exception_tests.dll ^
    but_tests.dll ^
    dlist_tests.dll ^
    fl_log_service_tests.dll ^
    bits_tests.dll ^
    region_tests.dll ^
    chunk_tests.dll ^
    digital_search_tree_tests.dll ^
    index_generic_tests.dll ^
    index_windows_tests.dll ^
    arena_tests.dll ^
    arena_pool_tests.dll ^
    buffer_tests.dll ^
    fnv_tests.dll ^
    math_tests.dll ^
    set_tests.dll ^
    timer_tests.dll ^
    fault_injector_tests.dll ^
    fl_assert_tests.dll ^
    wb_cli_tests.dll ^
    faultline_cli_tests.dll ^
    faultline_tests.dll ^
    malloc_cleanup_config_tests.dll ^
    flp_memory_service_tests.dll ^
    flp_file_service_tests.dll ^
    flp_stream_service_tests.dll
:: Captured before ctime.exe, which sets errorlevel too.
set "_run_rc=%errorlevel%"
ctime.exe -end timed_test.ctm %_run_rc%
popd
if not "%_run_rc%"=="0" (
    ECHO TIMED_TEST.CMD ERROR: test driver exited with %_run_rc% -- a case failed, 1>&2
    ECHO a suite did not run, the command line was malformed, or the driver 1>&2
    ECHO stopped early. 1>&2
    EXIT /B 1
)
ENDLOCAL
