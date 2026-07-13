@echo off
title Genesis AI Server
echo =============================
echo   Genesis AI Server v1.0
echo =============================
echo.
echo Запуск AI-сервера...
echo Сервер будет доступен на http://127.0.0.1:9876
echo.
echo НЕ ЗАКРЫВАЙТЕ это окно пока игра запущена!
echo.
call "%~dp0python\python.exe" "%~dp0ai_server.py"
pause