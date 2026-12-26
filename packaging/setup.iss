; Setup for the user's own account, no administrator needed. Made by scripts\package-windows.ps1,
; which passes the name, the version, the folder of the project and the one with the pictures.
#ifndef Id
  #define Id "6E0B7C52-3C0D-4B0B-9A53-5B1C7B2F4D10"
#endif
; What the program was called up to 0.1.5. Setup takes everything over from it.
#ifndef OldName
  #define OldName "Motter Player"
#endif

[Setup]
AppId={{{#Id}}
AppName={#Name}
AppVersion={#Version}
AppPublisher={#Company}
VersionInfoVersion={#Version}
DefaultDirName={localappdata}\Programs\{#Plain}
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir={#Root}\dist
OutputBaseFilename={#Output}
SetupIconFile={#Root}\emblem\motter.ico
UninstallDisplayIcon={app}\{#Plain}.exe
UninstallDisplayName={#Name}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern dark hidebevels
WizardBackColor=#0b0b0e
; Our own window asks for the language, see Choosing below. That of Windows is offered first.
ShowLanguageDialog=no
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "uk"; MessagesFile: "compiler:Languages\Ukrainian.isl"
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "pl"; MessagesFile: "compiler:Languages\Polish.isl"
Name: "de"; MessagesFile: "compiler:Languages\German.isl"
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"

[Files]
; First, because they are needed before anything is installed.
Source: "{#Pictures}\*.bmp"; Flags: dontcopy
Source: "{#Program}"; DestDir: "{app}"; DestName: "{#Plain}.exe"; Flags: ignoreversion
Source: "{#Root}\THIRD_PARTY_LICENSES.txt"; DestDir: "{app}"; Flags: ignoreversion
; For the window of the removal.
Source: "{#Root}\emblem\motter.ico"; DestDir: "{app}"; DestName: "emblem.ico"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#Plain}"; Filename: "{app}\{#Plain}.exe"
Name: "{autodesktop}\{#Plain}"; Filename: "{app}\{#Plain}.exe"; Tasks: desktopicon

[Registry]
; The program writes this itself when the listener asks for it in the settings.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "{#Plain}"; Flags: dontcreatekey uninsdeletevalue

; The language of the first start.
Root: HKCU; Subkey: "Software\{#Plain}"; ValueType: string; ValueName: "Language"; ValueData: "{code:ChosenCode}"; Flags: uninsdeletekey

[Run]
Filename: "{app}\{#Plain}.exe"; Description: "{cm:LaunchProgram,{#Name}}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: files; Name: "{app}\{#Plain}.exe.previous"
Type: files; Name: "{app}\{#Plain}.exe.update"

[Code]
{ One quiet window in place of the usual pages: the emblem, a name, one button. The usual pages
  still do the work, they only lie outside of what is seen. }

const
  WindowWidth = 420;
  WindowHeight = 484;
  Back = $0E0B0B;    { colors are written as blue, green, red }
  White = $F5F2F2;
  Gray = $A29A9A;
  Accent = $0D59FF;
  CaptionColor = 35;
  CaptionTextColor = 36;
  CloseCross = $F060;

var
  Percent: Integer;
  Title, Under: TNewStaticText;
  Main, Shortcut, Folder, Language: TBitmapButton;
  Choices: array of TBitmapButton;
  Choosing: Boolean;    { the list of languages is seen instead of the rest }
  Chosen: Integer;      { the language, see LanguageNames }
  OldDir, OldFile: String;    { where the program is now, and its name there without .exe }
  Track, Line: TBitmapImage;
  WantsShortcut, Asked: Boolean;

function DwmSetWindowAttribute(Window: HWND; Attribute: Integer; var Value: Integer; Size: Integer): Integer;
  external 'DwmSetWindowAttribute@dwmapi.dll stdcall delayload';

function GetSystemMenu(Window: HWND; Reset: Integer): THandle;
  external 'GetSystemMenu@user32.dll stdcall';

function EnableMenuItem(Menu: THandle; Item, How: Integer): Integer;
  external 'EnableMenuItem@user32.dll stdcall';

{ The texts are kept here and not in [CustomMessages], because Setup cannot change its own language
  while it is open. The order is that of LanguageNames. }
function Say(Name: String): String;
var
  All: array of String;
begin
  if Name = 'OurVersion' then
    All := ['Версія %1', 'Version %1', 'Версия %1', 'Wersja %1', 'Version %1', 'Versión %1']
  else if Name = 'OurInstall' then
    All := ['Встановити', 'Install', 'Установить', 'Zainstaluj', 'Installieren', 'Instalar']
  else if Name = 'OurUpdate' then
    All := ['Оновити', 'Update', 'Обновить', 'Zaktualizuj', 'Aktualisieren', 'Actualizar']
  else if Name = 'OurShortcut' then
    All := ['Ярлик на робочому столі', 'Shortcut on the desktop', 'Ярлык на рабочем столе', 'Skrót na pulpicie', 'Verknüpfung auf dem Desktop', 'Acceso directo en el escritorio']
  else if Name = 'OurChange' then
    All := ['Змінити папку', 'Change folder', 'Изменить папку', 'Zmień folder', 'Ordner ändern', 'Cambiar carpeta']
  else if Name = 'OurWhere' then
    All := ['Виберіть папку для %1', 'Choose a folder for %1', 'Выберите папку для %1', 'Wybierz folder dla %1', 'Wähle einen Ordner für %1', 'Elige una carpeta para %1']
  else if Name = 'OurNoRight' then
    All := ['У цю папку програму поставити не можна. Виберіть іншу.', 'The program cannot be put into this folder. Please choose another one.', 'В эту папку программу поставить нельзя. Выберите другую.', 'W tym folderze nie można zainstalować programu. Wybierz inny.', 'In diesen Ordner kann das Programm nicht installiert werden. Wähle einen anderen.', 'No se puede instalar el programa en esta carpeta. Elige otra.']
  else if Name = 'OurLanguage' then
    All := ['Виберіть мову', 'Choose your language', 'Выберите язык', 'Wybierz język', 'Wähle deine Sprache', 'Elige tu idioma']
  else if Name = 'OurRemove' then
    All := ['Видалити %1?', 'Remove %1?', 'Удалить %1?', 'Usunąć %1?', '%1 entfernen?', '¿Eliminar %1?']
  else if Name = 'OurRemoveWhy' then
    All := ['Ваші налаштування залишаться на комп’ютері', 'Your settings stay on this computer', 'Ваши настройки останутся на компьютере', 'Twoje ustawienia zostaną na komputerze', 'Deine Einstellungen bleiben auf dem Computer', 'Tus ajustes se quedan en el ordenador']
  else if Name = 'OurRemoveIt' then
    All := ['Видалити', 'Remove', 'Удалить', 'Usuń', 'Entfernen', 'Eliminar']
  else if Name = 'OurInstalling' then
    All := ['Встановлення…', 'Installing…', 'Установка…', 'Instalowanie…', 'Wird installiert…', 'Instalando…']
  else if Name = 'OurDone' then
    All := ['Готово', 'All set', 'Готово', 'Gotowe', 'Fertig', 'Listo']
  else if Name = 'OurDoneWhy' then
    All := ['%1 встановлено', '%1 is installed', 'Программа %1 установлена', 'Program %1 jest zainstalowany', '%1 ist installiert', '%1 está instalado']
  else if Name = 'OurOpen' then
    All := ['Відкрити', 'Open', 'Открыть', 'Otwórz', 'Öffnen', 'Abrir']
  else if Name = 'OurBusy' then
    All := ['Плеєр відкритий', 'The player is open', 'Плеер открыт', 'Odtwarzacz jest otwarty', 'Der Player ist geöffnet', 'El reproductor está abierto']
  else if Name = 'OurBusyWhy' then
    All := ['Щоб оновити, його треба закрити', 'It has to close to be updated', 'Чтобы обновить, его нужно закрыть', 'Aby go zaktualizować, trzeba go zamknąć', 'Zum Aktualisieren muss er geschlossen werden', 'Hay que cerrarlo para actualizarlo']
  else if Name = 'OurCloseIt' then
    All := ['Закрити й продовжити', 'Close and continue', 'Закрыть и продолжить', 'Zamknij i kontynuuj', 'Schließen und fortfahren', 'Cerrar y continuar']
  else if Name = 'OurRemoving' then
    All := ['Видалення…', 'Removing…', 'Удаление…', 'Usuwanie…', 'Wird entfernt…', 'Eliminando…']
  else if Name = 'OurKeep' then
    All := ['Скасувати', 'Cancel', 'Отмена', 'Anuluj', 'Abbrechen', 'Cancelar'];
  Result := All[Chosen];
end;

function S(Value: Integer): Integer;
begin
  Result := (Value * Percent + 50) div 100;
end;

{ The scales that there are pictures for. }
function NearestScale(Wanted: Integer): Integer;
var
  All: array of Integer;
  I: Integer;
begin
  All := [100, 125, 150, 175, 200, 225, 250, 300];
  Result := All[0];
  for I := 1 to High(All) do
    if Abs(All[I] - Wanted) < Abs(Result - Wanted) then
      Result := All[I];
end;

function Picture(Name: String): String;
begin
  Name := Name + '-' + IntToStr(Percent) + '.bmp';
  Result := ExpandConstant('{tmp}\') + Name;
  if not FileExists(Result) then
    ExtractTemporaryFile(Name);
end;

{ The bar above the window takes its color. Older Windows keeps its own dark bar. }
procedure PaintCaption(Form: TSetupForm);
var
  Value: Integer;
begin
  try
    Value := Back;
    DwmSetWindowAttribute(Form.Handle, CaptionColor, Value, 4);
    DwmSetWindowAttribute(Form.Handle, CaptionTextColor, Value, 4);
  except
  end;
end;

function AddText(Form: TSetupForm; Y, High, Size: Integer; Face: String; Color: Integer): TNewStaticText;
begin
  Result := TNewStaticText.Create(Form);
  Result.Parent := Form;
  Result.AutoSize := False;
  Result.Alignment := taCenter;
  Result.ShowAccelChar := False;
  Result.StyleElements := [];
  Result.Color := Back;
  Result.Font.Name := Face;
  Result.Font.Height := -S(Size);
  Result.Font.Color := Color;
  Result.SetBounds(S(16), S(Y), S(WindowWidth - 32), S(High));
end;

function AddImage(Form: TSetupForm; Name: String; X, Y, Wide, High: Integer): TBitmapImage;
begin
  Result := TBitmapImage.Create(Form);
  Result.Parent := Form;
  Result.BackColor := Back;
  Result.Bitmap.LoadFromFile(Picture(Name));
  Result.SetBounds(S(X), S(Y), S(Wide), S(High));
end;

function AddButton(Form: TSetupForm): TBitmapButton;
begin
  Result := TBitmapButton.Create(Form);
  Result.Parent := Form;
  Result.BackColor := Back;
  Result.Cursor := crHand;
end;

{ Two points around the picture are left for the ring of the Tab key. }
procedure PlaceButton(Button: TBitmapButton; Y: Integer);
begin
  Button.SetBounds((WizardForm.ClientWidth - Button.Bitmap.Width) div 2 - 2, S(Y) - 2, Button.Bitmap.Width + 4, Button.Bitmap.Height + 4);
  Button.Invalidate;
end;

procedure NameMain(Text: String);
var
  C: TCanvas;
begin
  Main.Caption := Text;
  Main.Bitmap.LoadFromFile(Picture('button'));
  C := Main.Bitmap.Canvas;
  C.Font.Name := 'Segoe UI Semibold';
  C.Font.Height := -S(16);
  C.Font.Color := Back;
  C.Brush.Style := bsClear;
  C.TextOut((Main.Bitmap.Width - C.TextWidth(Text)) div 2, (Main.Bitmap.Height - C.TextHeight(Text)) div 2 - S(1), Text);
  PlaceButton(Main, 316);
end;

procedure DrawShortcut;
var
  C: TCanvas;
  Name, Text: String;
  X: Integer;
begin
  if WantsShortcut then
    Name := 'on'
  else
    Name := 'off';
  Text := Say('OurShortcut');
  Shortcut.Caption := Text;
  { The picture has room for the text, what is left of it is cut away. }
  Shortcut.Bitmap.LoadFromFile(Picture(Name));
  C := Shortcut.Bitmap.Canvas;
  C.Font.Name := 'Segoe UI';
  C.Font.Height := -S(14);
  C.Font.Color := Gray;
  C.Brush.Style := bsClear;
  X := S(30);
  C.TextOut(X, (Shortcut.Bitmap.Height - C.TextHeight(Text)) div 2 - S(1), Text);
  Shortcut.Bitmap.Width := X + C.TextWidth(Text) + S(2);
  PlaceButton(Shortcut, 380);
end;

{ Where the program goes, and the way to change it. }
procedure DrawFolder;
var
  C: TCanvas;
  Path, Change: String;
  Wide, X, Y: Integer;
begin
  Change := Say('OurChange');
  Folder.Bitmap.LoadFromFile(Picture('plain'));
  C := Folder.Bitmap.Canvas;
  C.Font.Name := 'Segoe UI';
  C.Font.Height := -S(13);
  C.Brush.Style := bsClear;
  Wide := C.TextWidth(Change);
  Path := MinimizePathName(WizardDirValue, C.Font, Folder.Bitmap.Width - Wide - S(14));
  Folder.Caption := WizardDirValue + '. ' + Change;
  X := (Folder.Bitmap.Width - C.TextWidth(Path) - S(10) - Wide) div 2;
  Y := (Folder.Bitmap.Height - C.TextHeight(Path)) div 2;
  C.Font.Color := Gray;
  C.TextOut(X, Y, Path);
  X := X + C.TextWidth(Path) + S(10);
  C.Font.Color := Accent;
  C.TextOut(X, Y, Change);
  PlaceButton(Folder, 418);
end;

{ The languages in their own words, in the order in which they are offered. }
function LanguageNames: array of String;
begin
  Result := ['Українська', 'English', 'Русский', 'Polski', 'Deutsch', 'Español'];
end;

function LanguageCodes: array of String;
begin
  Result := ['uk', 'en', 'ru', 'pl', 'de', 'es'];
end;

{ What was chosen before, or else the language that Setup itself took from Windows. }
procedure FindLanguage(Code: String);
var
  Codes: array of String;
  Before: String;
  I: Integer;
begin
  if (Pos('/LANG=', Uppercase(GetCmdTail)) = 0) and (RegQueryStringValue(HKCU, 'Software\{#Plain}', 'Language', Before) or RegQueryStringValue(HKCU, 'Software\{#OldName}', 'Language', Before)) then
    Code := Before;
  Codes := LanguageCodes;
  Chosen := 1;
  for I := 0 to High(Codes) do
    if Codes[I] = Code then
      Chosen := I;
end;

{ For the registry, where the program looks at its first start. }
function ChosenCode(Param: String): String;
var
  Codes: array of String;
begin
  Codes := LanguageCodes;
  Result := Codes[Chosen];
end;

{ The small name of the language in the corner. }
procedure DrawLanguage;
var
  C: TCanvas;
  Names: array of String;
begin
  Names := LanguageNames;
  Language.Caption := Names[Chosen];
  Language.Bitmap.LoadFromFile(Picture('plain'));
  C := Language.Bitmap.Canvas;
  C.Font.Name := 'Segoe UI';
  C.Font.Height := -S(13);
  C.Font.Color := Accent;
  C.Brush.Style := bsClear;
  C.TextOut(S(4), (Language.Bitmap.Height - C.TextHeight(Language.Caption)) div 2, Language.Caption);
  Language.Bitmap.Width := C.TextWidth(Language.Caption) + S(8);
  Language.SetBounds(WizardForm.ClientWidth - Language.Bitmap.Width - S(14), S(8), Language.Bitmap.Width + 4, Language.Bitmap.Height + 4);
end;

procedure DrawChoice(Index: Integer);
var
  C: TCanvas;
  Names: array of String;
  B: TBitmapButton;
begin
  Names := LanguageNames;
  B := Choices[Index];
  B.Caption := Names[Index];
  if Index = Chosen then
    B.Bitmap.LoadFromFile(Picture('chosen'))
  else
    B.Bitmap.LoadFromFile(Picture('choice'));
  C := B.Bitmap.Canvas;
  C.Font.Name := 'Segoe UI';
  C.Font.Height := -S(15);
  C.Font.Color := White;
  C.Brush.Style := bsClear;
  C.TextOut((B.Bitmap.Width - C.TextWidth(B.Caption)) div 2, (B.Bitmap.Height - C.TextHeight(B.Caption)) div 2 - S(1), B.Caption);
  B.SetBounds(S(36 + (Index mod 2) * 180) - 2, S(298 + (Index div 2) * 52) - 2, B.Bitmap.Width + 4, B.Bitmap.Height + 4);
end;

{ Tried out, because rights say little: the program also has to replace itself there later. }
function CanWrite(Dir: String): Boolean;
var
  Trial: String;
begin
  while (Dir <> '') and not DirExists(Dir) do begin
    if ExtractFileDir(Dir) = Dir then
      break;
    Dir := ExtractFileDir(Dir);
  end;
  Trial := AddBackslash(Dir) + 'motter-setup-trial.tmp';
  Result := DirExists(Dir) and SaveStringToFile(Trial, '', False);
  if Result then
    DeleteFile(Trial);
end;

{ A folder of its own, so that nothing of others lies beside the program. }
function OwnFolder(Dir: String): String;
begin
  Dir := RemoveBackslashUnlessRoot(Dir);
  if CompareText(ExtractFileName(Dir), '{#Plain}') = 0 then
    Result := Dir
  else
    Result := AddBackslash(Dir) + '{#Plain}';
end;

procedure FolderClick(Sender: TObject);
var
  Dir: String;
begin
  Dir := WizardDirValue;
  while not DirExists(Dir) and (ExtractFileDir(Dir) <> Dir) do
    Dir := ExtractFileDir(Dir);
  while BrowseForFolder(FmtMessage(Say('OurWhere'), ['{#Name}']), Dir, True) do begin
    if CanWrite(OwnFolder(Dir)) then begin
      WizardForm.DirEdit.Text := OwnFolder(Dir);
      DrawFolder;
      exit;
    end;
    MsgBox(Say('OurNoRight'), mbError, MB_OK);
  end;
end;

function IsMoved: Boolean;
begin
  Result := (OldDir <> '') and (CompareText(RemoveBackslashUnlessRoot(OldDir), RemoveBackslashUnlessRoot(WizardDirValue)) <> 0);
end;

{ The program may still run from the folder that it leaves. }
procedure RegisterExtraCloseApplicationsResources;
begin
  if OldDir <> '' then
    RegisterExtraCloseApplicationsResource(AddBackslash(OldDir) + OldFile + '.exe');
end;

{ The player hides beside the clock when its window is closed, so it is told to end. Versions before
  0.1.6 do not know this message, they are ended by force. What was
  playing is already stored when the window hides. }
procedure ClosePlayer(Name: String);
var
  I, Code: Integer;
begin
  if FindWindowByClassName('{#Desk}') <> 0 then begin
    PostMessage(FindWindowByClassName('{#Desk}'), $8003, 0, 0);
    for I := 1 to 30 do begin
      if FindWindowByClassName('{#Desk}') = 0 then
        break;
      Sleep(100);
    end;
    { Its window goes first, the rest of it needs up to a second more. }
    Sleep(1500);
  end;
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM "' + Name + '.exe"', '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

{ Before Setup itself looks for programs that use the files. }
function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if OldDir <> '' then
    ClosePlayer(OldFile);
end;

{ After a move only our own files go from the old folder, and the folder if nothing else is in it. }
procedure CurStepChanged(CurStep: TSetupStep);
var
  Files: array of String;
  Start: String;
  I: Integer;
begin
  if CurStep <> ssPostInstall then
    exit;
  { In the list of programs our own window asks before the removal, see InitializeUninstall. }
  RegWriteStringValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{' + '{#Id}' + '}_is1', 'UninstallString', '"' + ExpandConstant('{uninstallexe}') + '" /SILENT /ASK');
  if OldDir = '' then
    exit;
  if OldFile <> '{#Plain}' then begin
    DeleteFile(ExpandConstant('{autoprograms}\') + OldFile + '.lnk');
    DeleteFile(ExpandConstant('{autodesktop}\') + OldFile + '.lnk');
    RegDeleteValue(HKCU, 'Software\' + OldFile, 'Language');
    RegDeleteKeyIfEmpty(HKCU, 'Software\' + OldFile);
    DeleteFile(AddBackslash(OldDir) + OldFile + '.exe');
  end
  else if not IsMoved then
    exit;
  if IsMoved then begin
    Files := [OldFile + '.exe', OldFile + '.exe.previous', OldFile + '.exe.update', 'THIRD_PARTY_LICENSES.txt', 'emblem.ico', 'unins000.exe', 'unins000.dat', 'unins000.msg'];
    for I := 0 to High(Files) do
      DeleteFile(AddBackslash(OldDir) + Files[I]);
    RemoveDir(OldDir);
  end;
  { It may be started together with Windows. }
  if RegQueryStringValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', OldFile, Start) then begin
    RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', OldFile);
    StringChangeEx(Start, AddBackslash(OldDir) + OldFile + '.exe', ExpandConstant('{app}\{#Plain}.exe'), True);
    RegWriteStringValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', '{#Plain}', Start);
  end;
end;

procedure CurPageChanged(CurPageID: Integer); forward;

procedure LanguageClick(Sender: TObject);
begin
  Choosing := True;
  CurPageChanged(wpReady);
end;

procedure ChoiceClick(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to High(Choices) do
    if Choices[I] = Sender then
      Chosen := I;
  for I := 0 to High(Choices) do
    DrawChoice(I);
  DrawShortcut;
  Choosing := False;
  CurPageChanged(wpReady);
end;

procedure MainClick(Sender: TObject);
begin
  if WizardForm.CurPageID = wpReady then begin
    if WantsShortcut then
      WizardSelectTasks('desktopicon')
    else
      WizardSelectTasks('!desktopicon');
  end;
  WizardForm.NextButton.OnClick(WizardForm.NextButton);
end;

procedure ShortcutClick(Sender: TObject);
begin
  WantsShortcut := not WantsShortcut;
  DrawShortcut;
end;

{ At the end Setup ignores the cross of the window. Here it closes without opening the program. }
procedure CloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if WizardForm.CurPageID = wpFinished then begin
    CanClose := False;
    if WizardForm.RunList.Items.Count > 0 then
      WizardForm.RunList.Checked[0] := False;
    WizardForm.NextButton.OnClick(WizardForm.NextButton);
  end;
end;

procedure InitializeWizard;
var
  I: Integer;
begin
  Percent := NearestScale(ScaleX(100));
  FindLanguage(ActiveLanguage);
  WizardForm.Caption := '{#Name}';
  WizardForm.Color := Back;
  WizardForm.ClientWidth := S(WindowWidth);
  WizardForm.ClientHeight := S(WindowHeight);
  WizardForm.BorderIcons := [biSystemMenu];
  WizardForm.OnCloseQuery := @CloseQuery;
  { Not hidden, because Setup gives them the focus by itself. }
  WizardForm.OuterNotebook.Anchors := [akLeft, akTop];
  WizardForm.OuterNotebook.Left := -S(4000);
  WizardForm.NextButton.Left := -S(4000);
  WizardForm.BackButton.Left := -S(4000);
  WizardForm.CancelButton.Left := -S(4000);
  WizardForm.BackButton.TabStop := False;
  WizardForm.CancelButton.TabStop := False;
  WizardForm.Bevel.Visible := False;
  WizardForm.BeveledLabel.Visible := False;

  AddImage(WizardForm, 'emblem', (WindowWidth - 128) div 2, 52, 128, 128);
  Title := AddText(WizardForm, 206, 42, 30, 'Segoe UI Semibold', White);
  Under := AddText(WizardForm, 252, 24, 15, 'Segoe UI', Gray);
  Track := AddImage(WizardForm, 'track', (WindowWidth - 240) div 2, 336, 240, 4);
  Line := AddImage(WizardForm, 'line', (WindowWidth - 240) div 2, 336, 0, 4);
  Main := AddButton(WizardForm);
  Main.OnClick := @MainClick;
  Shortcut := AddButton(WizardForm);
  Shortcut.OnClick := @ShortcutClick;
  Folder := AddButton(WizardForm);
  Folder.OnClick := @FolderClick;
  Language := AddButton(WizardForm);
  Language.OnClick := @LanguageClick;
  SetArrayLength(Choices, 6);
  for I := 0 to High(Choices) do begin
    Choices[I] := AddButton(WizardForm);
    Choices[I].OnClick := @ChoiceClick;
    DrawChoice(I);
  end;
  { Asked once. Later the language can be changed in the corner. }
  Choosing := (WizardForm.PrevAppDir = '') and (ExpandConstant('{param:lang}') = '');
  OldDir := WizardForm.PrevAppDir;
  OldFile := '{#Plain}';
  if (OldDir <> '') and not FileExists(AddBackslash(OldDir) + '{#Plain}.exe') then begin
    OldFile := '{#OldName}';
    if not FileExists(AddBackslash(OldDir) + OldFile + '.exe') then
      OldDir := ''
    else if (CompareText(ExtractFileName(RemoveBackslashUnlessRoot(OldDir)), OldFile) = 0) and not IsMoved then
      WizardForm.DirEdit.Text := AddBackslash(ExtractFileDir(RemoveBackslashUnlessRoot(OldDir))) + '{#Plain}';
  end;
  PaintCaption(WizardForm);
end;

function ShouldSkipPage(PageID: Integer): Boolean;
begin
  Result := PageID = wpSelectTasks;
end;

procedure CurPageChanged(CurPageID: Integer);
var
  Works, Rest: Boolean;
  I: Integer;
begin
  Works := CurPageID = wpInstalling;
  Title.Caption := '{#Name}';
  case CurPageID of
    wpReady: begin
      { Only now it is known what was chosen the last time. }
      if not Asked then begin
        Asked := True;
        WantsShortcut := WizardIsTaskSelected('desktopicon');
        DrawShortcut;
      end;
      DrawFolder;
      DrawLanguage;
      if Choosing then
        Under.Caption := Say('OurLanguage')
      else
        Under.Caption := FmtMessage(Say('OurVersion'), ['{#Version}']);
      if WizardForm.PrevAppDir = '' then
        NameMain(Say('OurInstall'))
      else
        NameMain(Say('OurUpdate'));
    end;
    wpPreparing: begin
      Title.Caption := Say('OurBusy');
      Under.Caption := Say('OurBusyWhy');
      NameMain(Say('OurCloseIt'));
    end;
    wpInstalling:
      Under.Caption := Say('OurInstalling');
    wpFinished: begin
      Title.Caption := Say('OurDone');
      Under.Caption := FmtMessage(Say('OurDoneWhy'), ['{#Name}']);
      NameMain(Say('OurOpen'));
      EnableMenuItem(GetSystemMenu(WizardForm.Handle, 0), CloseCross, 0);
    end;
  end;
  Rest := (CurPageID = wpReady) and not Choosing;
  for I := 0 to High(Choices) do
    Choices[I].Visible := (CurPageID = wpReady) and Choosing;
  Main.Visible := Rest or ((CurPageID <> wpReady) and not Works);
  Track.Visible := Works;
  Line.Visible := Works;
  Shortcut.Visible := Rest;
  Folder.Visible := Rest;
  Language.Visible := Rest;
  PaintCaption(WizardForm);
  WizardForm.Update;
end;

procedure CurInstallProgressChanged(CurProgress, MaxProgress: Integer);
begin
  if MaxProgress > 0 then begin
    Line.Width := MulDiv(Track.Width, CurProgress, MaxProgress);
    WizardForm.Update;
  end;
end;

{ Nothing is lost when the window is closed before the installation, so there is nothing to ask. }
procedure CancelButtonClick(CurPageID: Integer; var Cancel, Confirm: Boolean);
begin
  Confirm := CurPageID = wpInstalling;
end;

procedure AddEmblem(Form: TSetupForm);
var
  Emblem: TBitmapImage;
begin
  Emblem := TBitmapImage.Create(Form);
  Emblem.Parent := Form;
  Emblem.SetBounds(S((WindowWidth - 128) div 2), S(52), S(128), S(128));
  { It takes the largest that fits and sets the size to it. }
  InitializeBitmapImageFromIcon(Emblem, ExpandConstant('{app}\emblem.ico'), Back, [128, 256]);
  Emblem.Left := (Form.ClientWidth - Emblem.Width) div 2;
end;

function AddAnswer(Form: TSetupForm; X: Integer; Text: String; Answer: Integer): TNewButton;
begin
  Result := TNewButton.Create(Form);
  Result.Parent := Form;
  Result.Caption := Text;
  Result.ModalResult := Answer;
  Result.SetBounds(S(X), S(312), S(150), S(34));
end;

function InitializeUninstall: Boolean;
var
  Form: TSetupForm;
begin
  Result := True;
  FindLanguage(ActiveLanguage);
  if Pos('/ASK', Uppercase(GetCmdTail)) = 0 then
    exit;
  Percent := NearestScale(ScaleX(100));
  Form := CreateCustomForm(S(WindowWidth), S(372), False, False);
  try
    Form.Caption := '{#Name}';
    Form.Color := Back;
    Form.ClientWidth := S(WindowWidth);
    Form.ClientHeight := S(372);
    Form.Position := poScreenCenter;
    AddEmblem(Form);
    AddText(Form, 206, 42, 26, 'Segoe UI Semibold', White).Caption := FmtMessage(Say('OurRemove'), ['{#Name}']);
    AddText(Form, 252, 24, 15, 'Segoe UI', Gray).Caption := Say('OurRemoveWhy');
    with AddAnswer(Form, 216, Say('OurKeep'), mrCancel) do begin
      Cancel := True;
      Default := True;
    end;
    { After the other one, so that Enter does not remove anything by accident. }
    AddAnswer(Form, 54, Say('OurRemoveIt'), mrYes);
    PaintCaption(Form);
    Result := Form.ShowModal = mrYes;
  finally
    Form.Free;
  end;
end;

{ The player may still play from the tray, and Windows does not delete what runs. }
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
    ClosePlayer('{#Plain}');
end;

procedure InitializeUninstallProgressForm;
var
  Form: TUninstallProgressForm;
begin
  Form := UninstallProgressForm;
  Form.Caption := '{#Name}';
  Percent := NearestScale(ScaleX(100));
  Form.Color := Back;
  Form.ClientWidth := S(WindowWidth);
  Form.ClientHeight := S(330);
  Form.OuterNotebook.Anchors := [akLeft, akTop];
  Form.OuterNotebook.Left := -S(4000);
  Form.CancelButton.Left := -S(4000);
  Form.Bevel.Visible := False;
  Form.BeveledLabel.Visible := False;
  AddEmblem(Form);
  AddText(Form, 206, 42, 30, 'Segoe UI Semibold', White).Caption := '{#Name}';
  AddText(Form, 252, 24, 15, 'Segoe UI', Gray).Caption := Say('OurRemoving');
  PaintCaption(Form);
end;
