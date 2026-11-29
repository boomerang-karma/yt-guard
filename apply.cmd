@echo off
rem Double-click to apply whitelist.txt. Asks for Administrator rights.
rem To also lock the extensions page, run from a command prompt:  apply.cmd -Lock
powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File \"%~dp0apply.ps1\" %*'"
