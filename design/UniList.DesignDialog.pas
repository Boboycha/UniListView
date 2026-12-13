unit UniList.DesignDialog;

interface

uses
  System.Classes, System.SysUtils, System.UITypes, FMX.Forms, FMX.Controls,
  FMX.Types, FMX.Layouts, FMX.ListBox, FMX.StdCtrls,
  UniList.Control, UniList.Columns, UniList.Editors, UniList.RuleEditor;

type
  TUniListCommand = (ulcFilters, ulcHighlight, ulcPreview);

  TUniListDesignDialog = class(TForm)
  private
    Source, Grid: TUniListView;
    Command: TUniListCommand;
    Filters: TUniFilterBar;
    Rules: TUniColorRulesEditor;
    Status: TLabel;
    Accept: TButton;
    procedure RefreshStatus(Sender: TObject);
    procedure CopyPreview;
  public
    procedure Prepare(AList: TUniListView; ACommand: TUniListCommand);
    function Commit: Boolean;
    function Execute: Boolean;
  end;

function UniListCommandCaption(Command: TUniListCommand): string;

implementation

uses System.Types, UniList.Types;

function UniListCommandCaption(Command: TUniListCommand): string;
const
  Titles: array[TUniListCommand] of string = ('Редактор фильтров…',
    'Условное форматирование…', 'Предпросмотр…');
begin
  Result := Titles[Command];
end;

procedure TUniListDesignDialog.CopyPreview;
begin
  Grid.DesignPreviewMode := dpmNone;
  Grid.ThemeName := Source.ThemeName;
  Grid.CardColor := Source.CardColor;
  Grid.TextColor := Source.TextColor;
  Grid.HeaderColor := Source.HeaderColor;
  Grid.GridColor := Source.GridColor;
  Grid.AlternateRowColor := Source.AlternateRowColor;

  Grid.ViewMode := Source.ViewMode;
  if Grid.ViewMode = uvmCards then
  begin
    Grid.CardTemplate.Assign(Source.CardTemplate);
    Grid.CardLayout := Source.CardLayout;
    Grid.CardSizingMode := Source.CardSizingMode;
    Grid.FixedColumnCount := Source.FixedColumnCount;
    Grid.CardWidth := Source.CardWidth;
    Grid.CardHeight := Source.CardHeight;
    Grid.CardMinWidth := Source.CardMinWidth;
    Grid.CardMaxWidth := Source.CardMaxWidth;
    Grid.HorizontalGap := Source.HorizontalGap;
    Grid.VerticalGap := Source.VerticalGap;
    Grid.ContentPadding := Source.ContentPadding;
    Grid.CornerRadius := Source.CornerRadius;
    Grid.ContentFlow := Source.ContentFlow;
    Grid.ScrollMode := Source.ScrollMode;
    Grid.SecondaryTextColor := Source.SecondaryTextColor;
    Grid.BackgroundColor := Source.BackgroundColor;
    Grid.AccentColor := Source.AccentColor;
    Grid.FontFamily := Source.FontFamily;
    Grid.FontSize := Source.FontSize;
    Grid.TitleFontSize := Source.TitleFontSize;
    Grid.DetailFontSize := Source.DetailFontSize;
    // Preserve the designer's field aliases when copying into a runtime form.
    for var Part := utpTitle to utpDetail do
    begin
      var Col := Source.CardFieldColumn(Part);
      if Col = nil then Continue;
      case Part of
        utpTitle: Grid.CardTemplate.TitleField := Col.FieldName;
        utpText: Grid.CardTemplate.TextField := Col.FieldName;
        utpDetail: Grid.CardTemplate.DetailField := Col.FieldName;
      end;
    end;
  end;
  Grid.AllowColumnReorder := False;
  Grid.Actions.Clear;
  if Grid.ViewMode = uvmCards then
  begin
    Grid.ActionVisibility := Source.ActionVisibility;
    Grid.Actions.Assign(Source.Actions);
    for var I := 0 to Grid.Actions.Count-1 do
      Grid.Actions[I].Action := nil;
  end;
  Grid.Columns.Assign(Source.Columns);
  Grid.ColorRules.Assign(Source.ColorRules);
  Grid.Items.BeginUpdate;
  try
    Grid.Items.Clear;
    for var I := 0 to Source.Items.Count - 1 do
    begin
      var Item := Grid.Items.Add;
      var Original := Source.Items[I];
      for var Pair in Original.Data do
        Item.SetField(Pair.Key, Pair.Value);
    end;
  finally
    Grid.Items.EndUpdate;
  end;
end;

procedure TUniListDesignDialog.Prepare(AList: TUniListView; ACommand: TUniListCommand);
  procedure AddHeading(Parent: TLayout; X, W: Single; const Text: string);
  begin
    var Heading := TLabel.Create(Self);
    Heading.Parent := Parent;
    Heading.SetBounds(X,0,W,22);
    Heading.Text := Text;
  end;
begin
  Source := AList;
  Command := ACommand;
  Caption := Source.Name + ' — ' + UniListCommandCaption(Command);
  Position := TFormPosition.ScreenCenter;
  ClientWidth := 900;
  ClientHeight := 480;
  var Host := TLayout.Create(Self);
  Host.Parent := Self;
  Host.Align := TAlignLayout.Client;
  Host.Padding.Rect := RectF(12,12,12,12);
  var Footer := TLayout.Create(Self);
  Footer.Parent := Host;
  Footer.Align := TAlignLayout.Bottom;
  Footer.Height := 34;
  Footer.Margins.Top := 10;
  var CloseButton := TButton.Create(Self);
  CloseButton.Parent := Footer;
  CloseButton.Align := TAlignLayout.Right;
  CloseButton.Width := 100;
  CloseButton.Cancel := True;
  CloseButton.ModalResult := mrCancel;
  CloseButton.Text := 'Закрыть';
  Status := TLabel.Create(Self);
  Status.Parent := Footer;
  Status.Align := TAlignLayout.Client;
  Status.WordWrap := True;
  Grid := TUniListView.Create(Self);
  Grid.Parent := Host;
  Grid.Align := TAlignLayout.Client;
  CopyPreview;
  if Command <> ulcPreview then
  begin
    CloseButton.Text := 'Отмена';
    Accept := TButton.Create(Self);
    Accept.Parent := Footer;
    Accept.Align := TAlignLayout.Right;
    Accept.Margins.Right := 8;
    Accept.Width := 100;
    Accept.Default := True;
    Accept.ModalResult := mrOk;
    Accept.Text := 'ОК';
    var Bar := TLayout.Create(Self);
    Bar.Parent := Host;
    Bar.Align := TAlignLayout.Top;
    Bar.Height := 56;
    Bar.Padding.Top := 24;
    Bar.Margins.Bottom := 10;
    if Command = ulcFilters then
    begin
      AddHeading(Bar,0,180,'Столбец');
      AddHeading(Bar,186,130,'Условие');
      AddHeading(Bar,322,200,'Значение');
      Filters := TUniFilterBar.Create(Self);
      Filters.Parent := Bar;
      Filters.Align := TAlignLayout.Client;
      Filters.Bind(Grid);
      Filters.OnChange := RefreshStatus;
    end
    else
    begin
      ClientWidth := 970;
      ClientHeight := 650;
      Bar.Height := 296;
      Bar.Padding.Top := 0;
      ExpandColumnHighlights(Grid);
      Rules := TUniColorRulesEditor.Create(Self);
      Rules.Parent := Bar;
      Rules.Align := TAlignLayout.Client;
      Rules.Bind(Grid);
      Rules.OnChange := RefreshStatus;
    end;
  end;
  RefreshStatus(nil);
end;

procedure TUniListDesignDialog.RefreshStatus(Sender: TObject);
begin
  if Assigned(Accept) then Accept.Enabled := False;
  if Grid.Columns.Count = 0 then
  begin
    Status.Text := 'Сначала добавьте колонки в Columns.';
    Exit;
  end;
  if Assigned(Filters) and (Filters.FilterError <> '') then
  begin
    Status.Text := Filters.FilterError;
    Exit;
  end;
  if Assigned(Rules) and (Rules.ErrorText <> '') then
  begin
    Status.Text := Rules.ErrorText;
    Exit;
  end;
  if Assigned(Accept) then Accept.Enabled := True;
  if Grid.Items.Count = 0 then
    Status.Text := 'Нет данных. Для примера включите DesignPreviewMode = dpmSampleData.'
  else if Assigned(Filters) then Status.Text := Filters.Summary
  else if Grid.ViewMode = uvmCards then
    Status.Text := Format('Карточки · показано %d из %d', [Grid.NavigationItemCount,Grid.Items.Count])
  else Status.Text := Format('Таблица · показано %d из %d',
    [Grid.NavigationItemCount,Grid.Items.Count]);
end;

function TUniListDesignDialog.Commit: Boolean;
begin
  Result := False;
  if (Command = ulcPreview) or not Accept.Enabled then Exit;
  if Assigned(Rules) and not Rules.Modified then Exit;
  Source.Columns.BeginUpdate;
  Source.ColorRules.BeginUpdate;
  try
    for var I := 0 to Grid.Columns.Count-1 do
    begin
      var Dest := Source.Columns[I];
      var Draft := Grid.Columns[I];
      if Command = ulcFilters then
      begin
        if (Dest.FilterOperator = Draft.FilterOperator) and
           (Dest.FilterValue = Draft.FilterValue) then Continue;
        Dest.FilterOperator := Draft.FilterOperator;
        Dest.FilterValue := Draft.FilterValue;
      end
      else
        Dest.Highlight := Default(TUniHighlight);
      Result := True;
    end;
    if Assigned(Rules) then Source.ColorRules.Assign(Grid.ColorRules);
  finally
    Source.ColorRules.EndUpdate;
    Source.Columns.EndUpdate;
  end;
end;

function TUniListDesignDialog.Execute: Boolean;
begin
  Result := (ShowModal = mrOk) and Commit;
end;

end.
