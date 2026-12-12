; Kiwi Encoder Windows installer. GPL v2, see COPYING.
Unicode true
RequestExecutionLevel admin
SetCompressor /SOLID lzma
!include "MUI2.nsh"
!include "x64.nsh"
!include "WinVer.nsh"
!define VERSION "0.1.3"
!define APP "Kiwi Encoder"
!define KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\KiwiEncoder"
!define MUI_ICON "KiwiEncoder.ico"
!define MUI_UNICON "KiwiEncoder.ico"

Name "${APP} ${VERSION} (${ARCH})"
OutFile "KiwiEncoder-${VERSION}-${ARCH}-Win_GUI.exe"
InstallDir "$PROGRAMFILES64\Kiwi Encoder"
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${APP}"
VIAddVersionKey "FileDescription" "${APP} ${ARCH} Setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "GPL v2. See the bundled license and authors."
!define MUI_WELCOMEPAGE_TEXT "Install Kiwi Encoder for Windows ${ARCH}.$\r$\n$\r$\nRequires Microsoft .NET Desktop Runtime 10 for the same processor architecture."
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

Function .onInit
  ${IfNot} ${AtLeastBuild} 17763
    MessageBox MB_ICONSTOP "Windows 10 version 1809 or later is required." /SD IDOK
    Abort
  ${EndIf}
!if "${ARCH}" == "arm64"
  ${IfNot} ${IsNativeARM64}
!else if "${ARCH}" == "x86_64"
  ${IfNot} ${IsNativeAMD64}
!else
  !error "Invalid architecture"
!endif
    MessageBox MB_ICONSTOP "Please select the installer for your processor." /SD IDOK
    Abort
  ${EndIf}
FunctionEnd

Section "Kiwi Encoder"
  SetRegView 64
  SetShellVarContext all
  SetOutPath "$INSTDIR"
  File "KiwiEncoder.exe"
  File "HandBrake.Worker.exe"
  File "hb.dll"
  File "portable.ini.template"
  SetOutPath "$INSTDIR\doc"
  File "COPYING"
  File "LICENSE"
  File "AUTHORS.markdown"
  File "Source.txt"
  SetOutPath "$INSTDIR"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Kiwi Encoder.lnk" "$INSTDIR\KiwiEncoder.exe"
  WriteRegStr HKLM "${KEY}" "DisplayName" "${APP}"
  WriteRegStr HKLM "${KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKLM "${KEY}" "DisplayIcon" "$INSTDIR\KiwiEncoder.exe"
  WriteRegStr HKLM "${KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
SectionEnd

Section Uninstall
  SetRegView 64
  SetShellVarContext all
  Delete "$SMPROGRAMS\Kiwi Encoder.lnk"
  Delete "$INSTDIR\KiwiEncoder.exe"
  Delete "$INSTDIR\HandBrake.Worker.exe"
  Delete "$INSTDIR\hb.dll"
  Delete "$INSTDIR\portable.ini.template"
  Delete "$INSTDIR\doc\COPYING"
  Delete "$INSTDIR\doc\LICENSE"
  Delete "$INSTDIR\doc\AUTHORS.markdown"
  Delete "$INSTDIR\doc\Source.txt"
  RMDir "$INSTDIR\doc"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKLM "${KEY}"
SectionEnd
