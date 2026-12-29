@echo off
title Smart Spend AI - Local Server
cd /d "%~dp0"
echo Starting Smart Spend AI on http://localhost:8080 ...
start "" http://localhost:8080
python server.py
pause
