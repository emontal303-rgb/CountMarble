#ifndef MyAppVersion
  #define MyAppVersion "1.0.0"
#endif

[Setup]
AppId={{8F6E2A14-4C9B-4B9E-9B4A-7E5A12349001}
AppName=CountMarble
AppVersion={#MyAppVersion}
AppPublisher=CountMarble ERP
DefaultDirName={autopf}\CountMarble
DefaultGroupName=CountMarble
AllowNoIcons=yes
OutputDir=..\dist\windows
OutputBaseFilename=CountMarble-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\count_marble.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\CountMarble"; Filename: "{app}\count_marble.exe"; IconFilename: "{app}\count_marble.exe"
Name: "{autodesktop}\CountMarble"; Filename: "{app}\count_marble.exe"; IconFilename: "{app}\count_marble.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\count_marble.exe"; Description: "{cm:LaunchProgram,CountMarble}"; Flags: nowait postinstall skipifsilent
