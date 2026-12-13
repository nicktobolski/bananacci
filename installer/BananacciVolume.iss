; Inno Setup script for Bananacci Volume
; Builds a one-click, per-user installer (no admin rights needed).
; CI compiles it with:  ISCC /DAppVersion=1.2.0 installer\BananacciVolume.iss
; Expects the compiled app at dist\BananacciVolume.exe.

#ifndef AppVersion
  #define AppVersion "0.0.0-dev"
#endif

#define AppName "Bananacci Volume"
#define AppExe "BananacciVolume.exe"

[Setup]
; Never change AppId: it's how updates and uninstall find the existing install
AppId={{7D1B22FA-5446-4589-BE3D-6ADE380858A4}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Bananacci
AppPublisherURL=https://github.com/nicktobolski/bananacci
AppSupportURL=https://github.com/nicktobolski/bananacci/issues

; Per-user install, no UAC prompt
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\{#AppName}
DefaultGroupName={#AppName}

; One click: skip every wizard page, just install and launch
DisableWelcomePage=yes
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
DisableFinishedPage=yes

; Updates: close the running copy politely (Restart Manager) before replacing it
CloseApplications=yes
RestartApplications=no

OutputDir=..\dist
OutputBaseFilename=BananacciVolume-Setup
SetupIconFile=..\assets\icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Files]
Source: "..\dist\{#AppExe}"; DestDir: "{app}"; Flags: ignoreversion overwritereadonly uninsremovereadonly

[Icons]
Name: "{userprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"
; Start with Windows (on by default; users can turn it off from the tray icon menu)
Name: "{userstartup}\{#AppName}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; Check: IsFirstInstall

[Run]
Filename: "{app}\{#AppExe}"; Parameters: "{code:LaunchParams}"; Flags: nowait skipifsilent

[UninstallDelete]
; The tray menu may have (re)created this shortcut after install
Type: files; Name: "{userstartup}\{#AppName}.lnk"
; Remove the install folder even if setup didn't create it (e.g. left by an older version)
Type: dirifempty; Name: "{app}"
; The user's settings (chosen emoji). Updates don't run the uninstaller, so they keep them.
Type: filesandordirs; Name: "{userappdata}\{#AppName}"

[Code]
var
  FirstInstall: Boolean;

function InitializeSetup(): Boolean;
begin
  // On updates, keep the user's Start-with-Windows choice instead of re-adding it
  FirstInstall := not RegKeyExists(HKCU,
    'Software\Microsoft\Windows\CurrentVersion\Uninstall\{7D1B22FA-5446-4589-BE3D-6ADE380858A4}_is1');
  Result := True;
end;

function IsFirstInstall(): Boolean;
begin
  Result := FirstInstall;
end;

function LaunchParams(Param: String): String;
begin
  if FirstInstall then
    Result := '/installed'
  else
    Result := '/updated';
end;

const
  WM_CLOSE = $0010;

// Politely ask a running copy to exit, waiting at most 5 seconds. The app is an
// AutoHotkey program whose hidden main window is titled with the exe's full path.
// Never launches anything and never blocks, so setup can't hang here; if the app
// is somehow still running, Restart Manager (CloseApplications) takes over.
procedure CloseRunningApp();
var
  Wnd: HWND;
  Waited: Integer;
begin
  Wnd := FindWindowByWindowName(ExpandConstant('{app}\{#AppExe}'));
  if Wnd = 0 then
    Exit;
  if not PostMessage(Wnd, WM_CLOSE, 0, 0) then
    Exit;
  Waited := 0;
  while (FindWindowByWindowName(ExpandConstant('{app}\{#AppExe}')) <> 0) and (Waited < 5000) do
  begin
    Sleep(100);
    Waited := Waited + 100;
  end;
  Sleep(300);  // let the process release the exe file
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  CloseRunningApp();
  Result := '';
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  // After the user confirms, before any files are removed
  if CurUninstallStep = usUninstall then
    CloseRunningApp();
end;
