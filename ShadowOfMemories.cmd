@echo off
rem Shadow of Memories: build from your disc, then play.
rem   ShadowOfMemories.cmd --prepare --game "D:\path\disc.iso"   builds the game
rem   ShadowOfMemories.cmd [--play]                             starts it
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\launch.ps1" %*
exit /b %errorlevel%
