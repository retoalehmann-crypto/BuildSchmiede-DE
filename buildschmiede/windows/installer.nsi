; BuildSchmiede DE - Windows-Installer (NSIS 3)
; Aufruf ueber buildschmiede/tools/windows_installer.py:
;   makensis -DVERSION=0.1.0 -DSRCDIR=/pfad/dist/BuildSchmiede-DE -DOUTFILE=/pfad/dist/...Setup.exe installer.nsi
Unicode true
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 64
Name "BuildSchmiede DE"
OutFile "${OUTFILE}"
InstallDir "$LOCALAPPDATA\Programs\BuildSchmiede DE"
InstallDirRegKey HKCU "Software\BuildSchmiedeDE" "InstallDir"
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "BuildSchmiede DE"
VIAddVersionKey "FileDescription" "BuildSchmiede DE - deutscher Build-Planer für Path of Exile"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "Path of Building Community (MIT), SimpleGraphic (David Gowor u. a.), Spielinhalte (c) Grinding Gear Games"
UninstPage uninstConfirm
UninstPage instfiles

!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "WordFunc.nsh"
!insertmacro VersionCompare
!define MUI_ABORTWARNING
!define MUI_ICON "${ICON}"
!define MUI_UNICON "${ICON}"
!define MUI_WELCOMEPAGE_TITLE "BuildSchmiede DE ${VERSION}"
!define MUI_WELCOMEPAGE_TEXT "BuildSchmiede DE installiert eine deutsche, vereinfachte Oberfläche für Path of Building (Open-Source-Projekt Path of Building Community).$\r$\n$\r$\nDas Programm wird in den Benutzerordner installiert; es sind keine Administratorrechte nötig."
!define MUI_LICENSEPAGE_CHECKBOX
!define MUI_LICENSEPAGE_CHECKBOX_TEXT "Ich habe den Hinweis gelesen und stimme zu."
!define MUI_FINISHPAGE_RUN "$INSTDIR\Path of Building.exe"
!define MUI_FINISHPAGE_RUN_TEXT "BuildSchmiede DE jetzt starten"
!define MUI_FINISHPAGE_LINK "Projekt-Repository: BuildSchmiede-DE auf GitHub"
!define MUI_FINISHPAGE_LINK_LOCATION "https://github.com/retoalehmann-crypto/BuildSchmiede-DE"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "${SRCDIR}\README-BuildSchmiede-DE.txt"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "German"

Var behalten
Var alteVersion
Var vergleich

; Kein Downgrade: ist eine gleiche oder neuere Version installiert, nicht
; "aktualisieren" (auch aus dem eingebauten Updater, dort still beenden).
Function .onInit
  ReadRegStr $alteVersion HKCU "Software\BuildSchmiedeDE" "Version"
  ${If} $alteVersion != ""
    ${VersionCompare} "${VERSION}" "$alteVersion" $vergleich
    ${If} $vergleich == 1
      ${IfNot} ${Silent}
        MessageBox MB_OK|MB_ICONINFORMATION "BuildSchmiede DE $alteVersion ist bereits installiert. Eine aeltere Version wird nicht installiert."
      ${EndIf}
      Quit
    ${EndIf}
  ${EndIf}
FunctionEnd

Section "BuildSchmiede DE" Hauptteil
  SectionIn RO
  SetOutPath "$INSTDIR"
  File /r "${SRCDIR}\*.*"
  WriteRegStr HKCU "Software\BuildSchmiedeDE" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "Software\BuildSchmiedeDE" "Version" "${VERSION}"
  WriteUninstaller "$INSTDIR\Deinstallieren-BuildSchmiede-DE.exe"

  CreateShortCut "$DESKTOP\BuildSchmiede DE.lnk" "$INSTDIR\Path of Building.exe" "" "$INSTDIR\BuildSchmiede-DE.ico" 0
  CreateDirectory "$SMPROGRAMS\BuildSchmiede DE"
  CreateShortCut "$SMPROGRAMS\BuildSchmiede DE\BuildSchmiede DE.lnk" "$INSTDIR\Path of Building.exe" "" "$INSTDIR\BuildSchmiede-DE.ico" 0
  CreateShortCut "$SMPROGRAMS\BuildSchmiede DE\Deinstallieren BuildSchmiede DE.lnk" "$INSTDIR\Deinstallieren-BuildSchmiede-DE.exe"

  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BuildSchmiedeDE" "DisplayName" "BuildSchmiede DE (inoffiziell)"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BuildSchmiedeDE" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BuildSchmiedeDE" "Publisher" "BuildSchmiede DE"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BuildSchmiedeDE" "DisplayIcon" "$INSTDIR\BuildSchmiede-DE.ico"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BuildSchmiedeDE" "UninstallString" "$\"$INSTDIR\Deinstallieren-BuildSchmiede-DE.exe$\""
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BuildSchmiedeDE" "NoModify" 1
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BuildSchmiedeDE" "NoRepair" 1
SectionEnd

Section "Uninstall"
  StrCpy $behalten "1"
  MessageBox MB_YESNO|MB_ICONQUESTION "Eigene Builds und Einstellungen behalten?$\r$\n$\r$\nSie werden nach %APPDATA%\BuildSchmiede DE\ gesichert." IDNO weiter IDYES sichern
  sichern:
    IfFileExists "$INSTDIR\Settings.xml" 0 builds
      CreateDirectory "$APPDATA\BuildSchmiede DE"
      CopyFiles /SILENT "$INSTDIR\Settings.xml" "$APPDATA\BuildSchmiede DE\"
    builds:
    IfFileExists "$INSTDIR\Builds\*.*" 0 weiter
      CreateDirectory "$APPDATA\BuildSchmiede DE\Builds"
      CopyFiles /SILENT "$INSTDIR\Builds\*.*" "$APPDATA\BuildSchmiede DE\Builds\"
    Goto weiter
  weiter:
  Delete "$DESKTOP\BuildSchmiede DE.lnk"
  Delete "$SMPROGRAMS\BuildSchmiede DE\BuildSchmiede DE.lnk"
  Delete "$SMPROGRAMS\BuildSchmiede DE\Deinstallieren BuildSchmiede DE.lnk"
  RMDir "$SMPROGRAMS\BuildSchmiede DE"
  RMDir /r "$INSTDIR"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BuildSchmiedeDE"
  DeleteRegKey HKCU "Software\BuildSchmiedeDE"
SectionEnd
