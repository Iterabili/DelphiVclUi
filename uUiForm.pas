unit uUiForm;

interface

uses
  Windows, Messages, SysUtils, Classes, System.UITypes, Graphics, Controls, Forms, Vcl.TitleBarCtrls,
  uUiMenuBar, uUiTheme;

type
  TUiForm = class(TForm)
  private
    FTitleBarPanel: TTitleBarPanel;
    FMenuBar: TUiMenuBar;
    FTitleBarReady: Boolean;
    procedure SetupTitleBar;
    procedure ApplyTitleBarPalette;
    procedure ShiftContent(const ADelta: Integer);
    procedure PositionMenuBar;
    function CaptionTextWidth: Integer;
    procedure CMTextChanged(var Message: TMessage); message CM_TEXTCHANGED;
    procedure CMUiPaletteChanged(var Message: TMessage); message CM_UI_PALETTE_CHANGED;
  protected
    procedure DoShow; override;
    procedure Loaded; override;
    procedure Resize; override;
    procedure UiPaletteChanged; virtual;
  public
    constructor CreateNew(AOwner: TComponent; Dummy: Integer = 0); override;
    function ContentTop: Integer;
    property MenuBar: TUiMenuBar read FMenuBar;
  end;

function UiMessageDlg(const AMessage: string; const AKind: TMsgDlgType; const AButtons: TMsgDlgButtons;
  const AHelpContext: Integer = 0): TModalResult;
procedure ShowUiMessage(const AMessage: string);
function UiInputQuery(const AOwner: TCustomForm; const ACaption, APrompt: string; var AValue: string): Boolean;

implementation

uses
  Math, Menus, Types, StdCtrls, uUiButton, uUiMemo, uUiEdit;

function UiMessageDlg(const AMessage: string; const AKind: TMsgDlgType; const AButtons: TMsgDlgButtons;
  const AHelpContext: Integer): TModalResult;
const
  cTitles: array[TMsgDlgType] of string = ('Предупреждение', 'Ошибка', 'Сообщение', 'Подтверждение', 'Сообщение');
  cButtons: array[TMsgDlgBtn] of string = ('Да', 'Нет', 'ОК', 'Отмена', 'Прервать', 'Повторить',
    'Пропустить', 'Все', 'Нет для всех', 'Да для всех', 'Справка', 'Закрыть');
  cResults: array[TMsgDlgBtn] of TModalResult = (mrYes, mrNo, mrOk, mrCancel, mrAbort, mrRetry,
    mrIgnore, mrAll, mrNoToAll, mrYesToAll, mrNone, mrClose);
var
  vDialog: TUiForm;
  vButton: TUiButton;
  vChoice, vDefault: TMsgDlgBtn;
  vLabel: TLabel;
  vMemo: TUiMemo;
  vText: TRect;
  vLeft, vTop, vMargin, vWidth, vButtonWidth, vGap, vCount: Integer;
begin
  vDialog := TUiForm.CreateNew(nil);
  try
    vDialog.Caption := cTitles[AKind];
    vDialog.BorderStyle := bsDialog;
    vDialog.Position := poScreenCenter;
    vDialog.HelpContext := AHelpContext;
    vMargin := vDialog.ScaleValue(20);
    vGap := vDialog.ScaleValue(8);
    vButtonWidth := vDialog.ScaleValue(112);
    vCount := 0;
    vDefault := TMsgDlgBtn.mbOK;
    for vChoice := Low(TMsgDlgBtn) to High(TMsgDlgBtn) do
      if vChoice in AButtons then
      begin
        if vCount = 0 then
          vDefault := vChoice;
        Inc(vCount);
      end;
    if TMsgDlgBtn.mbNo in AButtons then
      vDefault := TMsgDlgBtn.mbNo;

    vDialog.ClientWidth := Max(vDialog.ScaleValue(440),
      vMargin * 2 + vCount * vButtonWidth + Max(0, vCount - 1) * vGap);
    vWidth := vDialog.ClientWidth - 2 * vMargin;
    vText := Rect(0, 0, vWidth, 0);
    vDialog.Canvas.Font.Assign(vDialog.Font);
    DrawText(vDialog.Canvas.Handle, PChar(AMessage), Length(AMessage), vText,
      DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    vTop := Max(vDialog.ScaleValue(24), vText.Height);
    if vTop > vDialog.ScaleValue(240) then
    begin
      vTop := vDialog.ScaleValue(240);
      vMemo := TUiMemo.Create(vDialog);
      vMemo.Parent := vDialog;
      vMemo.ReadOnly := True;
      vMemo.ScrollBars := ssVertical;
      vMemo.Text := AMessage;
      vMemo.SetBounds(vMargin, vMargin, vWidth, vTop);
    end
    else
    begin
      vLabel := AddUiLabel(vDialog, AMessage, vMargin, vMargin);
      vLabel.AutoSize := False;
      vLabel.WordWrap := True;
      vLabel.ShowAccelChar := False;
      vLabel.SetBounds(vMargin, vMargin, vWidth, vTop);
    end;

    Inc(vTop, vMargin * 2);
    vLeft := vDialog.ClientWidth - vMargin - vCount * vButtonWidth - Max(0, vCount - 1) * vGap;
    for vChoice := Low(TMsgDlgBtn) to High(TMsgDlgBtn) do
      if vChoice in AButtons then
      begin
        vButton := AddUiButton(vDialog, cButtons[vChoice], vLeft, vTop, vButtonWidth, vDialog.ScaleValue(36),
          ubkSecondary, nil);
        vButton.ModalResult := cResults[vChoice];
        vButton.Cancel := (vChoice in [TMsgDlgBtn.mbCancel, TMsgDlgBtn.mbNo, TMsgDlgBtn.mbClose]) or (vCount = 1);
        vButton.Default := vChoice = vDefault;
        if vButton.Default then
        begin
          vButton.Kind := ubkPrimary;
          vDialog.ActiveControl := vButton;
        end;
        Inc(vLeft, vButtonWidth + vGap);
      end;
    vDialog.ClientHeight := vTop + vDialog.ScaleValue(36) + vMargin;
    Result := vDialog.ShowModal;
  finally
    vDialog.Free;
  end;
end;

procedure ShowUiMessage(const AMessage: string);
begin
  UiMessageDlg(AMessage, TMsgDlgType.mtInformation, [TMsgDlgBtn.mbOK]);
end;

function UiInputQuery(const AOwner: TCustomForm; const ACaption, APrompt: string; var AValue: string): Boolean;
var
  vDialog: TUiForm;
  vLabel: TLabel;
  vEdit: TUiEdit;
  vButton: TUiButton;
  vPromptRect: TRect;
  vMargin, vWidth, vTop, vButtonWidth, vButtonHeight, vGap: Integer;
begin
  vDialog := TUiForm.CreateNew(AOwner);
  try
    vDialog.Caption := ACaption;
    vDialog.BorderStyle := bsDialog;
    vDialog.Position := poOwnerFormCenter;
    vDialog.PopupMode := pmExplicit;
    vDialog.PopupParent := AOwner;
    vDialog.ClientWidth := vDialog.ScaleValue(440);
    vMargin := vDialog.ScaleValue(16);
    vGap := vDialog.ScaleValue(8);
    vWidth := vDialog.ClientWidth - 2 * vMargin;
    vButtonWidth := vDialog.ScaleValue(100);
    vButtonHeight := vDialog.ScaleValue(34);
    vPromptRect := Rect(0, 0, vWidth, 0);
    vDialog.Canvas.Font.Assign(vDialog.Font);
    DrawText(vDialog.Canvas.Handle, PChar(APrompt), Length(APrompt), vPromptRect,
      DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);

    vLabel := AddUiLabel(vDialog, APrompt, vMargin, vMargin);
    vLabel.AutoSize := False;
    vLabel.WordWrap := True;
    vLabel.ShowAccelChar := False;
    vLabel.SetBounds(vMargin, vMargin, vWidth, Max(vPromptRect.Height, vDialog.ScaleValue(18)));

    vEdit := TUiEdit.Create(vDialog);
    vEdit.Parent := vDialog;
    vTop := vLabel.Top + vLabel.Height + vGap;
    vEdit.SetBounds(vMargin, vTop, vWidth, vButtonHeight);
    vEdit.Text := AValue;
    vLabel.FocusControl := vEdit;
    vDialog.ActiveControl := vEdit;
    vEdit.SelectAll;

    Inc(vTop, vButtonHeight + vMargin);
    vButton := AddUiButton(vDialog, 'ОК', vDialog.ClientWidth - vMargin - 2 * vButtonWidth - vGap,
      vTop, vButtonWidth, vButtonHeight, ubkPrimary, nil);
    vButton.Default := True;
    vButton.ModalResult := mrOk;
    vButton := AddUiButton(vDialog, 'Отмена', vDialog.ClientWidth - vMargin - vButtonWidth,
      vTop, vButtonWidth, vButtonHeight, ubkSecondary, nil);
    vButton.Cancel := True;
    vButton.ModalResult := mrCancel;
    vDialog.ClientHeight := vTop + vButtonHeight + vMargin;
    Result := vDialog.ShowModal = mrOk;
    if Result then
      AValue := vEdit.Text;
  finally
    vDialog.Free;
  end;
end;

constructor TUiForm.CreateNew(AOwner: TComponent; Dummy: Integer);
begin
  inherited;
  Color := UiColor(urBg);
  ApplyUiFont(Font);
end;

function TUiForm.ContentTop: Integer;
begin
  if CustomTitleBar.Enabled then
    Result := GlassFrame.Top
  else
    Result := 0;
end;

procedure TUiForm.Loaded;
begin
  inherited;
  if Color = clBtnFace then
    Color := UiColor(urBg);
end;

procedure TUiForm.DoShow;
begin
  SetupTitleBar;
  RefreshUiAppearance(Self);
  inherited;
  RefreshUiAppearance(Self);
end;

procedure TUiForm.Resize;
begin
  inherited;
  PositionMenuBar;
end;

procedure TUiForm.CMTextChanged(var Message: TMessage);
begin
  inherited;
  PositionMenuBar;
end;

procedure TUiForm.SetupTitleBar;
var
  vClientHeight: Integer;
  vMenu: TMainMenu;
begin
  if FTitleBarReady or (csDesigning in ComponentState) or not TTitleBar.Supported then
    Exit;
  FTitleBarReady := True;
  vClientHeight := ClientHeight;
  vMenu := Menu;
  if Assigned(vMenu) then
    Menu := nil;
  FTitleBarPanel := TTitleBarPanel.Create(nil);
  FTitleBarPanel.Parent := Self;
  CustomTitleBar.Control := FTitleBarPanel;
  CustomTitleBar.Enabled := True;
  CustomTitleBar.SystemColors := False;
  CustomTitleBar.SystemButtons := False;
  ApplyTitleBarPalette;
  if Assigned(vMenu) then
  begin
    FMenuBar := TUiMenuBar.Create(Self);
    FMenuBar.Name := 'MenuBar';
    FMenuBar.Parent := FTitleBarPanel;
    FMenuBar.Font.Name := cUiFontName;
    FMenuBar.Font.Height := -ScaleValue(12);
    FMenuBar.Color := UiColor(urBg);
    FMenuBar.Menu := vMenu;
    PositionMenuBar;
  end;
  ShiftContent(ClientHeight - vClientHeight);
end;

procedure TUiForm.CMUiPaletteChanged(var Message: TMessage);
begin
  UiPaletteChanged;
end;

procedure TUiForm.UiPaletteChanged;
begin
  ApplyTitleBarPalette;
end;

procedure TUiForm.ApplyTitleBarPalette;
begin
  if not FTitleBarReady then
    Exit;
  CustomTitleBar.BackgroundColor := UiColor(urBg);
  CustomTitleBar.InactiveBackgroundColor := UiColor(urBg);
  CustomTitleBar.ForegroundColor := UiColor(urText);
  CustomTitleBar.InactiveForegroundColor := UiColor(urMuted);
  CustomTitleBar.ButtonBackgroundColor := UiColor(urBg);
  CustomTitleBar.ButtonInactiveBackgroundColor := UiColor(urBg);
  CustomTitleBar.ButtonForegroundColor := UiColor(urText);
  CustomTitleBar.ButtonInactiveForegroundColor := UiColor(urMuted);
  CustomTitleBar.ButtonHoverBackgroundColor := UiColor(urPressed);
  CustomTitleBar.ButtonHoverForegroundColor := UiColor(urText);
  CustomTitleBar.ButtonPressedBackgroundColor := UiColor(urScrollThumb);
  CustomTitleBar.ButtonPressedForegroundColor := UiColor(urText);
end;

function TUiForm.CaptionTextWidth: Integer;
var
  vMetrics: TNonClientMetrics;
  vFont: TFont;
  vBitmap: TBitmap;
begin
  FillChar(vMetrics, SizeOf(vMetrics), 0);
  vMetrics.cbSize := SizeOf(vMetrics);
  vFont := TFont.Create;
  vBitmap := TBitmap.Create;
  try
    if SystemParametersInfo(SPI_GETNONCLIENTMETRICS, SizeOf(vMetrics), @vMetrics, 0) then
    begin
      vMetrics.lfCaptionFont.lfHeight := MulDiv(vMetrics.lfCaptionFont.lfHeight, CurrentPPI, Screen.PixelsPerInch);
      vFont.Handle := CreateFontIndirect(vMetrics.lfCaptionFont);
    end;
    vBitmap.Canvas.Font.Assign(vFont);
    Result := vBitmap.Canvas.TextWidth(Caption);
  finally
    vBitmap.Free;
    vFont.Free;
  end;
end;

procedure TUiForm.PositionMenuBar;
var
  vLeft, vTop: Integer;
begin
  if not Assigned(FMenuBar) or not Assigned(FTitleBarPanel) then
    Exit;
  vLeft := CustomTitleBar.IconRect.Right + ScaleValue(8) + CaptionTextWidth + ScaleValue(24);
  vTop := Max(0, (FTitleBarPanel.Height - ScaleValue(30)) div 2);
  FMenuBar.SetBounds(vLeft, vTop, FMenuBar.ContentWidth, Min(ScaleValue(30), FTitleBarPanel.Height));
  FMenuBar.Width := FMenuBar.ContentWidth;
end;

procedure TUiForm.ShiftContent(const ADelta: Integer);
var
  I: Integer;
  vControl: TControl;
begin
  if ADelta = 0 then
    Exit;
  for I := 0 to ControlCount - 1 do
  begin
    vControl := Controls[I];
    if (vControl = FTitleBarPanel) or (vControl.Align <> alNone) or not (akTop in vControl.Anchors) then
      Continue;
    if akBottom in vControl.Anchors then
      vControl.SetBounds(vControl.Left, vControl.Top + ADelta, vControl.Width, vControl.Height - ADelta)
    else
      vControl.Top := vControl.Top + ADelta;
  end;
end;

end.
