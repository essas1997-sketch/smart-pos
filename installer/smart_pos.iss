; ملف تنصيب الويندوز. يبنى في GitHub Actions بـ Inno Setup.
#define App "Smart POS"
#define Source "..\apps\pos\build\windows\x64\runner\Release"

[Setup]
AppId={{B3D6A3B2-6C7E-4C8B-9E2D-5A1F0C9D7E41}
AppName={#App}
AppVersion={#Version}
AppPublisher=Smart POS
; داخل Program Files: لا يعدل ملفات البرنامج إلا مدير الجهاز.
DefaultDirName={autopf}\{#App}
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=output
OutputBaseFilename=SmartPOS-Setup-{#Version}
SetupIconFile=..\apps\pos\branding\windows\app_icon.ico
UninstallDisplayIcon={app}\pos_app.exe
Compression=lzma2
SolidCompression=yes
CloseApplications=yes

[Languages]
#if FileExists(CompilerPath + "Languages\Arabic.isl")
Name: "arabic"; MessagesFile: "compiler:Languages\Arabic.isl"
#endif
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"

[Files]
Source: "{#Source}\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\{#App}"; Filename: "{app}\pos_app.exe"
Name: "{autodesktop}\{#App}"; Filename: "{app}\pos_app.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\pos_app.exe"; Description: "{cm:LaunchProgram,{#App}}"; Flags: nowait postinstall skipifsilent

; بيانات المبيعات في AppData ولا يحذفها إلغاء التنصيب.
