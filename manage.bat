@echo off
setlocal

set "SCRIPT_NAME=%~nx0"
set "SCRIPT_DIR=%~dp0"
set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"
set "GENERATE_XXD=%SCRIPT_DIR%\flecs_das\tools\generate_xxd.py"
set "DASLANG=%SCRIPT_DIR%\..\daslang\bin\Debug\daslang.exe"
set "GEN_BIND_DAS=%SCRIPT_DIR%\flecs_das\tools\gen_bind.das"
set "SCRIPT_INC=%SCRIPT_DIR%\flecs_das\tools"
set "DAS_FORMATTER=%SCRIPT_DIR%\..\..\tools\format_das.das"
set "DASROOT=%SCRIPT_DIR%\..\daslang"
set "DAS_SRC_DIR=%SCRIPT_DIR%\flecs_das\src"

set "GEN_FLECS_BIND_PY=%SCRIPT_DIR%\flecs_das\tools\gen_flecs_bindings.py"
set "GENERATED_DIR=%SCRIPT_DIR%\flecs_das\src\generated"
set "FLECS_DAS=%SCRIPT_DIR%\flecs_das\src\scripts\flecs.das"

set "GEN_FLECS_C_BIND_PY=%SCRIPT_DIR%\flecs_das\tools\gen_flecs_c_bindings.py"
set "FLECS_C_DAS=%SCRIPT_DIR%\flecs_das\src\scripts\flecs_c.das"
set "DOXYGEN_DIR=%SCRIPT_DIR%\docs"

set "FLECS_H=%SCRIPT_DIR%\flecs\include\flecs.h"
if not exist "%FLECS_H%" if exist "%SCRIPT_DIR%\..\flecs\include\flecs.h" set "FLECS_H=%SCRIPT_DIR%\..\flecs\include\flecs.h"

set "COMMAND=%~1"
if "%COMMAND%"=="" call :usage & exit /b
if "%COMMAND%"=="help" call :usage & exit /b
if "%COMMAND%"=="gen-inc" call :cmd_gen_inc & exit /b
if "%COMMAND%"=="gen-adapter" call :cmd_gen_adapter & exit /b
if "%COMMAND%"=="gen-flecs-bind" call :cmd_gen_flecs_bind & exit /b
if "%COMMAND%"=="gen-flecs-c-bind" call :cmd_gen_flecs_c_bind & exit /b
if "%COMMAND%"=="fmt" call :cmd_fmt "%~2" & exit /b
if "%COMMAND%"=="fmt-all" call :cmd_fmt_all & exit /b
if "%COMMAND%"=="docs" call :cmd_docs & exit /b
if "%COMMAND%"=="codegen" call :cmd_codegen & exit /b

echo Unknown command: %COMMAND%
call :usage
exit /b 1

:usage
echo Usage: %SCRIPT_NAME% ^<command^> [args]
echo.
echo Commands:
echo   gen-inc           Regenerate all .das.inc files from their .das sources
echo   gen-adapter       Regenerate flecs_das_bind_gen.inc via cpp_bind (BROKEN - see manage.sh)
echo   gen-flecs-bind    Parse flecs.h and generate C++ binding fragments + update flecs.das
echo   fmt ^<file.das^>    Format a .das file in-place (backs up, formats, verifies)
echo   fmt-all           Format all .das files under flecs_das/src
echo   gen-flecs-c-bind  Generate flecs_c.das Layer 2 wrappers from gen_flecs_c_bindings.py
echo   docs              Build the Doxygen HTML documentation
echo   codegen           Run the full pipeline: gen-flecs-bind, gen-flecs-c-bind, gen-inc
echo   help              Show this help message
exit /b 0

:cmd_gen_inc
set /a COUNT=0
for /r "%DAS_SRC_DIR%" %%F in (*.das) do if /i "%%~xF"==".das" (
    echo   %%~nxF -^> %%~nxF.inc
    python "%GENERATE_XXD%" "%%F" "%%F.inc" || exit /b 1
    set /a COUNT+=1
)
echo Generated %COUNT% file(s).
exit /b 0

:cmd_gen_adapter
echo Running gen_bind.das via daslang...
echo WARNING: gen-adapter is known-broken (see comment in manage.sh).
"%DASLANG%" -dasroot "%DASROOT%" -no-dynamic-modules -project "%SCRIPT_INC%\gen_bind.das_project" "%GEN_BIND_DAS%" -- "%SCRIPT_DIR%\flecs_das\src\flecs_das_bind_gen.inc"
exit /b %errorlevel%

:cmd_fmt
if "%~1"=="" (
    echo Usage: %SCRIPT_NAME% fmt ^<file.das^>
    exit /b 1
)
set "DAS_FILE=%~f1"
set "BAK=%~f1.bak"
echo   Formatting %~nx1...
copy /y "%DAS_FILE%" "%BAK%" >nul || exit /b 1
"%DASLANG%" -dasroot "%DASROOT%" "%DAS_FORMATTER%" -- "%DAS_FILE%" || goto :fmt_failed
del /f /q "%BAK%"
echo   Done.
exit /b 0

:fmt_failed
echo   Formatter failed - restoring backup.
copy /y "%BAK%" "%DAS_FILE%" >nul
del /f /q "%BAK%"
exit /b 1

:cmd_fmt_all
set /a COUNT=0
for /r "%DAS_SRC_DIR%" %%F in (*.das) do if /i "%%~xF"==".das" (
    call :cmd_fmt "%%F" || exit /b 1
    set /a COUNT+=1
)
echo Formatted %COUNT% file(s).
exit /b 0

:cmd_gen_flecs_bind
echo Parsing flecs.h and generating C++ binding fragments...
python "%GEN_FLECS_BIND_PY%" "%FLECS_H%" "%GENERATED_DIR%" "%FLECS_DAS%"
exit /b %errorlevel%

:cmd_gen_flecs_c_bind
echo Generating flecs_c.das Layer 2 wrappers...
python "%GEN_FLECS_C_BIND_PY%" "%FLECS_C_DAS%"
exit /b %errorlevel%

:cmd_codegen
echo ==^> gen-flecs-bind
call :cmd_gen_flecs_bind || exit /b 1
echo ==^> gen-flecs-c-bind
call :cmd_gen_flecs_c_bind || exit /b 1
echo ==^> gen-inc
call :cmd_gen_inc || exit /b 1
exit /b 0

:cmd_docs
echo Building Doxygen documentation...
if not exist "%SCRIPT_DIR%\generated_docs" mkdir "%SCRIPT_DIR%\generated_docs" || exit /b 1
pushd "%DOXYGEN_DIR%" || exit /b 1
doxygen Doxyfile
set "DOXYGEN_RC=%errorlevel%"
popd
exit /b %DOXYGEN_RC%
