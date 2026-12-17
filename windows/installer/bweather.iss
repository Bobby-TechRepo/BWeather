; The Windows installer, made with Inno Setup 6. Run package.ps1 rather than this file.

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\dist"
#endif

[Setup]
; Never change AppId: it is how a new version finds and replaces the old one.
AppId={{23A26B4D-26F8-408D-B786-8F761CFD6DED}
AppName=BWeather
AppVersion={#AppVersion}
AppVerName=BWeather {#AppVersion}
AppPublisher=BSoft Limited
DefaultDirName={autopf}\BWeather
DisableProgramGroupPage=yes
; Installs for the current user, without an administrator, unless asked otherwise.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir={#OutputDir}
OutputBaseFilename=bweather-windows-setup
; Drawn from installer_icon.svg. The app itself keeps its own icon.
SetupIconFile=installer_icon.ico
UninstallDisplayIcon={app}\bweather.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"
Name: "ja"; MessagesFile: "compiler:Languages\Japanese.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[InstallDelete]
; Files of an older version that the new one may no longer have.
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\BWeather"; Filename: "{app}\bweather.exe"
Name: "{autodesktop}\BWeather"; Filename: "{app}\bweather.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\bweather.exe"; Description: "{cm:LaunchProgram,BWeather}"; Flags: nowait postinstall skipifsilent
