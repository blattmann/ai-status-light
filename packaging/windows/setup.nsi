Unicode true
RequestExecutionLevel user
SetCompressor /SOLID lzma

!include "MUI2.nsh"
!include "LogicLib.nsh"

Name "AI Status Light Setup"
OutFile "AI-Status-Light-Setup.exe"
!define MUI_WELCOMEPAGE_TEXT "Set up AI Status Light for your Windows account. The setup console shows your ESPHome profile and device connectivity checks."
!define MUI_FINISHPAGE_TEXT "Setup is complete. Open a new PowerShell window and run ai-status-light doctor. Use ESPHome Device Builder for first-time firmware setup."
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_LANGUAGE "English"

Section "AI Status Light"
  InitPluginsDir
  SetOutPath "$PLUGINSDIR"
  File "payload/LICENSE"
  SetOutPath "$PLUGINSDIR\scripts\windows"
  File "payload/scripts/windows/*"
  SetOutPath "$PLUGINSDIR\firmware"
  File "payload/firmware/ai-status-light.yaml"
  File "payload/firmware/ai-status-light.config.json"
  SetOutPath "$PLUGINSDIR\firmware\dashboard"
  File "payload/firmware/dashboard/*"

  ClearErrors
  ExecWait '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "$PLUGINSDIR\scripts\windows\install.ps1"' $0
  ${If} ${Errors}
    SetErrorLevel 1
    Abort "Windows PowerShell could not be started."
  ${EndIf}
  ${If} $0 != 0
    SetErrorLevel $0
    Abort "AI Status Light setup failed (PowerShell exit code $0)."
  ${EndIf}
  SetOutPath "$TEMP"
SectionEnd
