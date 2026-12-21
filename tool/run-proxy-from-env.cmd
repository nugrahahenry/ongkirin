@echo off
cd /d "%~dp0.."
set "NODE_USE_SYSTEM_CA=1"
node proxy\server.mjs
