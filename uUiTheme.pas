unit uUiTheme;

interface

uses
  SysUtils, Graphics, Controls, StdCtrls;

const
  clUiBg = TColor($00F8F6F4);
  clUiCard = TColor($00FFFFFF);
  clUiBorder = TColor($00EBE6E2);
  clUiText = TColor($0030251E);
  clUiMuted = TColor($00857066);
  clUiAccent = TColor($000F48D9);
  clUiAccentHover = TColor($000C41C2);
  clUiAccentPressed = TColor($0012349A);
  clUiHover = TColor($00F7F4F2);
  clUiSelection = TColor($00E8F1FF);
  clUiRowSelected = TColor($00C8DCFF);
  clUiPressed = TColor($00ECE7E4);
  clUiDanger = TColor($001823B4);
  clUiDangerHover = TColor($00F2F3FE);
  clUiDangerBorder = TColor($009BA2FD);
  clUiDisabledFill = TColor($00F0ECEA);
  clUiDisabledText = TColor($00B3A298);
  clUiWarning = TColor($000847B5);
  clUiSuccess = TColor($003D8015);
  clUiScrollThumb = TColor($00D6CFC9);
  clUiScrollThumbHot = TColor($00A99D95);
  clUiTableHeader = TColor($00F3EFEC);
  clUiTableHeaderDivider = TColor($00C2B8B1);
  cUiFontName = 'Segoe UI';
  cUiFontSemibold = 'Segoe UI Semibold';
  cUiFontMono = 'Consolas';
  cUiFontSize = 10;

  cUiIconAdd = #$E710;
  cUiIconDelete = #$E74D;
  cUiIconEdit = #$E70F;
  cUiIconCalculator = #$E8EF;
  cUiIconClock = #$E823;
  cUiIconComment = #$E90A;
  cUiIconCalendar = #$E787;
  cUiIconPeople = #$E716;
  cUiIconContact = #$E77B;
  cUiIconHistory = #$E81C;
  cUiIconMore = #$E712;
  cUiIconSearch = #$E721;
  cUiIconPause = #$E769;
  cUiIconPlay = #$E768;
  cUiIconTag = #$E8EC;
  cUiIconSwitch = #$E8AB;
  cUiIconMoney = #$E8C7;
  cUiIconCheckList = #$E9D5;

  clUiInfo = TColor($00C0782B);
  clUiPurple = TColor($00B0457E);

type
  EUiError = class(Exception);

  TUiLabelStyle = (ulsTitle, ulsSection, ulsBody, ulsMuted);

  TUiColorRole = (
    urBg, urCard, urBorder, urText,
    urMuted, urAccent, urAccentHover, urAccentPressed,
    urHover, urSelection, urRowSelected, urPressed,
    urDanger, urDangerHover, urDangerBorder, urDisabledFill,
    urDisabledText, urWarning, urSuccess, urScrollThumb,
    urScrollThumbHot, urTableHeader, urTableHeaderDivider, urInfo,
    urPurple);
  TUiThemePalette = record
    Colors: array[TUiColorRole] of TColor;
  end;

function UiColor(const ARole: TUiColorRole): TColor;
function UiPreset(const ADark: Boolean): TUiThemePalette;
function UiCustomPalette(const ADark: Boolean; const ABackground, ASurface, AText, AAccent: TColor): TUiThemePalette;
function UiBlend(const AColor, ATarget: TColor; const APercent: Integer): TColor;
function UiSurfaceTint(const AColor: TColor; const APercent: Integer): TColor;
function UiContrastText(const ABackground: TColor): TColor;
function UiReadableText(const APreferred, ABackground: TColor): TColor;
function UiContrast(const AFirst, ASecond: TColor): Double;
function CurrentUiPalette: TUiThemePalette;
procedure SetUiPalette(const APalette: TUiThemePalette);
procedure RefreshUiAppearance(const AControl: TWinControl);

const
  CM_UI_PALETTE_CHANGED = CM_BASE + $03F0;

function AddUiLabel(const AParent: TWinControl; const ACaption: string; const ALeft, ATop: Integer;
  const AStyle: TUiLabelStyle = ulsBody): TLabel;
procedure ApplyUiFont(const AFont: TFont);
function UiIconFontName: string;
function TintColor(const AColor: TColor; const APercent: Integer): TColor;

implementation

uses
  Windows, Classes, Forms, Math, Generics.Collections;

const
  cLightPalette: TUiThemePalette = (Colors: (
    clUiBg, clUiCard, clUiBorder, clUiText, clUiMuted,
    clUiAccent, clUiAccentHover, clUiAccentPressed, clUiHover, clUiSelection,
    clUiRowSelected, clUiPressed, clUiDanger, clUiDangerHover, clUiDangerBorder,
    clUiDisabledFill, clUiDisabledText, clUiWarning, clUiSuccess, clUiScrollThumb,
    clUiScrollThumbHot, clUiTableHeader, clUiTableHeaderDivider, clUiInfo, clUiPurple));
  cDarkPalette: TUiThemePalette = (Colors: (
    $00191716, $00252221, $00413A36, $00F0EAE5, $00C1B5AC,
    $004B96F0, $005DA5F7, $003988E1, $00322D2A, $003E3125,
    $00523D2D, $00483F39, $00958EFF, $00383044, $0067567D,
    $0034302D, $009D9087, $0065BDFA, $0091CB83, $00625851,
    $008E8177, $00302926, $00695D55, $00F5BE81, $00FF70AD));

var
  GIconFontName: string;


type
  TThemeControl = class(TControl);
  TThemeProperty = (tpColor, tpFont);
  TThemeBinding = record
    Role: TUiColorRole;
    LastColor: TColor;
    Bound: Boolean;
  end;
  TThemeBindings = array[TThemeProperty] of TThemeBinding;

  TUiThemeTracker = class(TComponent)
  private
    FBindings: TDictionary<TControl, TThemeBindings>;
    procedure Refresh(const AControl: TControl; const APrevious: TUiThemePalette; const ANotify: Boolean);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  GPalette: TUiThemePalette;
  GTracker: TUiThemeTracker;

function UiColor(const ARole: TUiColorRole): TColor;
begin
  Result := GPalette.Colors[ARole];
end;

function UiPreset(const ADark: Boolean): TUiThemePalette;
begin
  if ADark then
    Result := cDarkPalette
  else
    Result := cLightPalette;
end;

function CurrentUiPalette: TUiThemePalette;
begin
  Result := GPalette;
end;

function UiBlend(const AColor, ATarget: TColor; const APercent: Integer): TColor;
var
  vColor, vTarget: COLORREF;
  vPercent: Integer;

  function Mix(const AFrom, ATo: Byte): Byte;
  begin
    Result := (AFrom * (100 - vPercent) + ATo * vPercent) div 100;
  end;

begin
  vColor := ColorToRGB(AColor);
  vTarget := ColorToRGB(ATarget);
  vPercent := EnsureRange(APercent, 0, 100);
  Result := TColor(RGB(Mix(GetRValue(vColor), GetRValue(vTarget)),
    Mix(GetGValue(vColor), GetGValue(vTarget)), Mix(GetBValue(vColor), GetBValue(vTarget))));
end;

function UiSurfaceTint(const AColor: TColor; const APercent: Integer): TColor;
begin
  Result := UiBlend(AColor, UiColor(urCard), APercent);
end;

function UiLuminance(const AColor: TColor): Double;
var
  vRgb: COLORREF;

  function LinearChannel(const AValue: Byte): Double;
  begin
    Result := AValue / 255;
    if Result <= 0.04045 then
      Result := Result / 12.92
    else
      Result := Power((Result + 0.055) / 1.055, 2.4);
  end;

begin
  vRgb := ColorToRGB(AColor);
  Result := 0.2126 * LinearChannel(GetRValue(vRgb)) + 0.7152 * LinearChannel(GetGValue(vRgb)) +
    0.0722 * LinearChannel(GetBValue(vRgb));
end;

function UiContrast(const AFirst, ASecond: TColor): Double;
var
  vFirst, vSecond: Double;
begin
  vFirst := UiLuminance(AFirst) + 0.05;
  vSecond := UiLuminance(ASecond) + 0.05;
  Result := Max(vFirst, vSecond) / Min(vFirst, vSecond);
end;

function UiContrastText(const ABackground: TColor): TColor;
begin
  if UiContrast(clWhite, ABackground) >= UiContrast(clBlack, ABackground) then
    Result := clWhite
  else
    Result := clBlack;
end;

function UiReadableText(const APreferred, ABackground: TColor): TColor;
begin
  Result := APreferred;
  if UiContrast(Result, ABackground) >= 4.5 then
    Exit;
  Result := UiColor(urText);
  if UiContrast(Result, ABackground) < 4.5 then
    Result := UiContrastText(ABackground);
end;

function UiCustomPalette(const ADark: Boolean; const ABackground, ASurface, AText, AAccent: TColor): TUiThemePalette;
begin
  Result := UiPreset(ADark);
  Result.Colors[urBg] := ABackground;
  Result.Colors[urCard] := ASurface;
  Result.Colors[urText] := AText;
  Result.Colors[urAccent] := AAccent;
  Result.Colors[urMuted] := UiBlend(AText, ASurface, 28);
  Result.Colors[urBorder] := UiBlend(ASurface, AText, 18);
  Result.Colors[urHover] := UiBlend(ASurface, AText, 6);
  Result.Colors[urPressed] := UiBlend(ASurface, AText, 12);
  Result.Colors[urAccentHover] := UiBlend(AAccent, UiContrastText(AAccent), 10);
  Result.Colors[urAccentPressed] := UiBlend(AAccent, UiContrastText(AAccent), 20);
  Result.Colors[urSelection] := UiBlend(ASurface, AAccent, 16);
  Result.Colors[urRowSelected] := UiBlend(ASurface, AAccent, 26);
  Result.Colors[urDangerHover] := UiBlend(ASurface, Result.Colors[urDanger], 12);
  Result.Colors[urDangerBorder] := UiBlend(ASurface, Result.Colors[urDanger], 50);
  Result.Colors[urDisabledFill] := UiBlend(ASurface, AText, 8);
  Result.Colors[urDisabledText] := UiBlend(ASurface, AText, 48);
  Result.Colors[urScrollThumb] := UiBlend(ASurface, AText, 22);
  Result.Colors[urScrollThumbHot] := UiBlend(ASurface, AText, 36);
  Result.Colors[urTableHeader] := UiBlend(ASurface, AText, 8);
  Result.Colors[urTableHeaderDivider] := UiBlend(ASurface, AText, 34);
end;

function TryUiRole(const AColor: TColor; const APrevious: TUiThemePalette; const AProperty: TThemeProperty;
  out ARole: TUiColorRole): Boolean;
var
  vRole: TUiColorRole;

  function Matches(const AValue: TColor): Boolean;
  begin
    Result := (AColor = AValue) and ((AProperty <> tpFont) or
      (vRole in [urText, urMuted, urAccent, urDanger, urWarning, urSuccess, urInfo, urPurple]));
  end;

begin
  case AColor of
    clWindow: ARole := urCard;
    clBtnFace: ARole := urBg;
    clWindowText, clBtnText: ARole := urText;
    clGrayText: ARole := urMuted;
  else
    for vRole := Low(TUiColorRole) to High(TUiColorRole) do
      if Matches(APrevious.Colors[vRole]) then
      begin
        ARole := vRole;
        Exit(True);
      end;
    for vRole := Low(TUiColorRole) to High(TUiColorRole) do
      if Matches(cLightPalette.Colors[vRole]) then
      begin
        ARole := vRole;
        Exit(True);
      end;
    Exit(False);
  end;
  Result := True;
end;

constructor TUiThemeTracker.Create(AOwner: TComponent);
begin
  inherited;
  FBindings := TDictionary<TControl, TThemeBindings>.Create;
end;

destructor TUiThemeTracker.Destroy;
begin
  FreeAndNil(FBindings);
  inherited;
end;

procedure TUiThemeTracker.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and Assigned(FBindings) and (AComponent is TControl) then
    FBindings.Remove(TControl(AComponent));
end;

procedure TUiThemeTracker.Refresh(const AControl: TControl; const APrevious: TUiThemePalette; const ANotify: Boolean);
var
  vControl: TThemeControl;
  vBindings: TThemeBindings;
  I: Integer;

  function Recolor(const AProperty: TThemeProperty; const AColor: TColor): TColor;
  begin
    with vBindings[AProperty] do
    begin
      if not Bound or (LastColor <> AColor) then
        Bound := TryUiRole(AColor, APrevious, AProperty, Role);
      Result := AColor;
      if Bound then
        Result := UiColor(Role);
      LastColor := Result;
    end;
  end;

begin
  if (csDesigning in AControl.ComponentState) or (csDestroying in AControl.ComponentState) then
    Exit;
  vControl := TThemeControl(AControl);
  if not FBindings.TryGetValue(AControl, vBindings) then
  begin
    vBindings := Default(TThemeBindings);
    AControl.FreeNotification(Self);
  end;
  if not vControl.ParentColor then
    vControl.Color := Recolor(tpColor, vControl.Color);
  if not vControl.ParentFont then
    vControl.Font.Color := Recolor(tpFont, vControl.Font.Color);
  FBindings.AddOrSetValue(AControl, vBindings);
  if AControl is TWinControl then
    for I := 0 to TWinControl(AControl).ControlCount - 1 do
      Refresh(TWinControl(AControl).Controls[I], APrevious, ANotify);
  if ANotify then
    AControl.Perform(CM_UI_PALETTE_CHANGED, 0, 0);
  AControl.Invalidate;
end;

procedure RefreshUiAppearance(const AControl: TWinControl);
begin
  GTracker.Refresh(AControl, GPalette, False);
end;

procedure SetUiPalette(const APalette: TUiThemePalette);
var
  vPrevious: TUiThemePalette;
  I: Integer;
begin
  if CompareMem(@GPalette, @APalette, SizeOf(TUiThemePalette)) then
    Exit;
  vPrevious := GPalette;
  GPalette := APalette;
  for I := 0 to Screen.FormCount - 1 do
    GTracker.Refresh(Screen.Forms[I], vPrevious, True);
end;

function UiIconFontName: string;
begin
  if GIconFontName = '' then
  begin
    if Screen.Fonts.IndexOf('Segoe Fluent Icons') >= 0 then
      GIconFontName := 'Segoe Fluent Icons'
    else
      GIconFontName := 'Segoe MDL2 Assets';
  end;
  Result := GIconFontName;
end;

function TintColor(const AColor: TColor; const APercent: Integer): TColor;
var
  vRgb: COLORREF;
begin
  vRgb := ColorToRGB(AColor);
  Result := TColor(RGB(GetRValue(vRgb) + (255 - GetRValue(vRgb)) * APercent div 100,
    GetGValue(vRgb) + (255 - GetGValue(vRgb)) * APercent div 100,
    GetBValue(vRgb) + (255 - GetBValue(vRgb)) * APercent div 100));
end;

procedure ApplyUiFont(const AFont: TFont);
begin
  AFont.Name := cUiFontName;
  AFont.Size := cUiFontSize;
  AFont.Color := UiColor(urText);
end;

function AddUiLabel(const AParent: TWinControl; const ACaption: string; const ALeft, ATop: Integer;
  const AStyle: TUiLabelStyle): TLabel;
begin
  Result := TLabel.Create(AParent);
  Result.Parent := AParent;
  Result.Transparent := True;
  Result.Caption := ACaption;
  Result.Left := ALeft;
  Result.Top := ATop;
  Result.Font.Name := cUiFontName;
  Result.Font.Color := UiColor(urText);
  case AStyle of
    ulsTitle:
      begin
        Result.Font.Name := cUiFontSemibold;
        Result.Font.Size := 18;
      end;
    ulsSection:
      begin
        Result.Font.Name := cUiFontSemibold;
        Result.Font.Size := 11;
      end;
    ulsBody:
      Result.Font.Size := cUiFontSize;
    ulsMuted:
      begin
        Result.Font.Size := 9;
        Result.Font.Color := UiColor(urMuted);
      end;
  end;
end;

initialization
  GPalette := cLightPalette;
  GTracker := TUiThemeTracker.Create(nil);

finalization
  FreeAndNil(GTracker);

end.
