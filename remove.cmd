@echo off
rem Double-click to remove all YT Guard browser policies. Asks for Administrator rights.
powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File \"%~dp0remove.ps1\"'"
