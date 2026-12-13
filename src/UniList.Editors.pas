unit UniList.Editors;

interface

uses
  System.Classes, System.SysUtils, System.UITypes, System.Math,
  FMX.Types, FMX.Controls, FMX.Layouts, FMX.StdCtrls, FMX.Edit, FMX.ListBox,
  UniList.Control, UniList.Columns;

type
  TUniFilterBar = class(TLayout)
  private
    Grid: TUniListView;
    FilterField, Comparison: TComboBox;
    FilterValue: TEdit;
    ChangingFilter: Boolean;
    FError: string;
    procedure ChooseFilter(Sender: TObject);
    procedure ChangeFilter(Sender: TObject);
    procedure ResetFilters(Sender: TObject);
    procedure Notify;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    OnChange, OnReset: TNotifyEvent;
    constructor Create(AOwner: TComponent); override;
    procedure Bind(AList: TUniListView);
    property FilterError: string read FError;
    function Summary: string;
  end;

  TUniHighlightEditor = class(TLayout)
  private
    Grid: TUniListView;
    ColumnBox: TComboBox;
    ApplyButton: TButton;
    ThresholdMode: TComboBox;
    Warn, Danger: TEdit;
    HighlightRow: TCheckBox;
    Loading: Boolean;
    procedure SelectColumn(Sender: TObject);
    procedure ApplyColumn(Sender: TObject);
    procedure SetThresholdChoices(IsText: Boolean);
    procedure Change(Sender: TObject);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    OnChange: TNotifyEvent;
    procedure Bind(AList: TUniListView);
    constructor Create(AOwner: TComponent); override;
    procedure Load(const Rule: TUniHighlight; IsText: Boolean);
    function Value: TUniHighlight;
    procedure SetCardMode(IsCard: Boolean);
    procedure SetTextMode(IsText: Boolean);
    procedure SetTextColor(Color: TAlphaColor);
    procedure ApplyTo(Column: TUniListColumn);
  end;

implementation

procedure Place(Bar: TLayout; C: TControl; W: Single);
begin
  C.Parent := Bar;
  C.Width := Abs(W);
  if W = 0 then C.Align := TAlignLayout.Client
  else if W < 0 then
  begin
    C.Align := TAlignLayout.Right;
    C.Margins.Left := 6;
  end
  else
  begin
    C.Position.X := 10000;
    C.Align := TAlignLayout.Left;
    C.Margins.Right := 6;
  end;
end;

function Input(Bar: TLayout; const Hint: string; W: Single): TEdit;
begin
  Result := TEdit.Create(Bar);
  Place(Bar,Result,W);
  Result.TextPrompt := Hint;
  Result.Hint := Hint;
  Result.ShowHint := True;
end;

constructor TUniHighlightEditor.Create(AOwner: TComponent);
begin
  inherited;
  Height := 30;
  ColumnBox := TComboBox.Create(Self);
  Place(Self,ColumnBox,155);
  ColumnBox.Visible := False;
  ColumnBox.OnChange := SelectColumn;
  ApplyButton := TButton.Create(Self);
  Place(Self,ApplyButton,-110);
  ApplyButton.Text := 'Применить';
  ApplyButton.Visible := False;
  ApplyButton.OnClick := ApplyColumn;
  ThresholdMode := TComboBox.Create(Self);
  Place(Self,ThresholdMode,160);
  ThresholdMode.Name := 'ThresholdDirection';
  SetThresholdChoices(False);
  ThresholdMode.ItemIndex := 0;
  ThresholdMode.OnChange := Change;
  Warn := Input(Self,'Жёлтый',100);
  Warn.Name := 'YellowLimit';
  Danger := Input(Self,'Красный',100);
  Danger.Name := 'RedLimit';
  HighlightRow := TCheckBox.Create(Self);
  Place(Self,HighlightRow,114);
  HighlightRow.Name := 'HighlightWholeRow';
  HighlightRow.Text := 'Вся строка';
  HighlightRow.OnChange := Change;
  Warn.OnChangeTracking := Change;
  Danger.OnChangeTracking := Change;
end;

procedure TUniHighlightEditor.Notification(AComponent: TComponent; Operation: TOperation);
begin
  if (Operation = opRemove) and (AComponent = Grid) then Grid := nil;
  inherited;
end;

procedure TUniHighlightEditor.Bind(AList: TUniListView);
begin
  if Grid <> nil then Grid.RemoveFreeNotification(Self);
  Grid := AList;
  Loading := True;
  try
    ColumnBox.Items.Clear;
    ColumnBox.Visible := Grid <> nil;
    ApplyButton.Visible := Grid <> nil;
    if Grid <> nil then
    begin
      Grid.FreeNotification(Self);
      SetCardMode(Grid.ViewMode = uvmCards);
      for var I := 0 to Grid.Columns.Count-1 do
        ColumnBox.Items.Add(Grid.Columns[I].Caption);
      if Grid.Columns.Count > 0 then ColumnBox.ItemIndex := 0;
    end;
  finally Loading := False; end;
  SelectColumn(nil);
end;

procedure TUniHighlightEditor.SelectColumn(Sender: TObject);
begin
  if Loading or (Grid = nil) or (ColumnBox.ItemIndex < 0) or
    (ColumnBox.ItemIndex >= Grid.Columns.Count) then Exit;
  var Col := Grid.Columns[ColumnBox.ItemIndex];
  Load(Col.Highlight,Col.DataType in [ucdtText,ucdtBoolean]);
end;

procedure TUniHighlightEditor.ApplyColumn(Sender: TObject);
begin
  if (Grid <> nil) and (ColumnBox.ItemIndex >= 0) and
    (ColumnBox.ItemIndex < Grid.Columns.Count) then
    ApplyTo(Grid.Columns[ColumnBox.ItemIndex]);
end;

procedure TUniHighlightEditor.SetTextColor(Color: TAlphaColor);
begin
  HighlightRow.StyledSettings := [];
  HighlightRow.TextSettings.FontColor := Color;
end;

procedure TUniHighlightEditor.Change(Sender: TObject);
begin
  if not Loading and Assigned(OnChange) then OnChange(Self);
end;

procedure TUniHighlightEditor.SetThresholdChoices(IsText: Boolean);
begin
  if ThresholdMode.Items.Count = 0 then
  begin
    ThresholdMode.Items.Add('≥ Не меньше');
    ThresholdMode.Items.Add('< Меньше');
  end;
  if IsText and (ThresholdMode.Items.Count = 2) then ThresholdMode.Items.Add('= Равно')
  else if not IsText and (ThresholdMode.Items.Count = 3) then ThresholdMode.Items.Delete(2);
end;

procedure TUniHighlightEditor.SetCardMode(IsCard: Boolean);
begin
  if IsCard then HighlightRow.Text := 'Вся карточка'
  else HighlightRow.Text := 'Вся строка';
end;

procedure TUniHighlightEditor.SetTextMode(IsText: Boolean);
begin
  if Loading then Exit;
  Loading := True;
  try
    SetThresholdChoices(IsText);
    if IsText then ThresholdMode.ItemIndex := 2
    else if not (ThresholdMode.ItemIndex in [0,1]) then ThresholdMode.ItemIndex := 0;
  finally Loading := False; end;
  Change(nil);
end;


procedure TUniHighlightEditor.Load(const Rule: TUniHighlight; IsText: Boolean);
begin
  Loading := True;
  try
    HighlightRow.IsChecked := Rule.WholeRow;
    SetThresholdChoices(IsText);
    if IsText and (Rule.TextEquals or ((Rule.Warn = '') and (Rule.Danger = ''))) then
      ThresholdMode.ItemIndex := 2
    else ThresholdMode.ItemIndex := Ord(Rule.Below);
    Warn.Text := Rule.Warn;
    Danger.Text := Rule.Danger;
  finally Loading := False; end;
end;

function TUniHighlightEditor.Value: TUniHighlight;
begin
  Result.Below := ThresholdMode.ItemIndex = 1;
  Result.WholeRow := HighlightRow.IsChecked;
  Result.TextEquals := ThresholdMode.ItemIndex = 2;
  Result.Warn := Warn.Text.Trim;
  Result.Danger := Danger.Text.Trim;
  if not Result.TextEquals then
  begin
    Result.Warn := Result.Warn.Replace(',','.');
    Result.Danger := Result.Danger.Replace(',','.');
  end;
end;

procedure TUniHighlightEditor.ApplyTo(Column: TUniListColumn);
begin
  var Rule := Value;
  Rule.Validate(Column.Caption);
  Column.Highlight := Rule;
end;

constructor TUniFilterBar.Create(AOwner: TComponent);
begin
  inherited;
  Height := 30;
  FilterField := TComboBox.Create(Self);
  Place(Self,FilterField,180);
  FilterField.Name := 'FilterFieldBox';
  FilterField.OnChange := ChooseFilter;
  Comparison := TComboBox.Create(Self);
  Place(Self,Comparison,130);
  Comparison.Name := 'ComparisonBox';
  Comparison.OnChange := ChangeFilter;
  var Reset := TButton.Create(Self);
  Place(Self,Reset,-120);
  Reset.Text := 'Сбросить всё';
  Reset.OnClick := ResetFilters;
  FilterValue := Input(Self,'Значение фильтра',0);
  FilterValue.Name := 'FilterText';
  FilterValue.OnChangeTracking := ChangeFilter;
end;

procedure TUniFilterBar.Notification(AComponent: TComponent; Operation: TOperation);
begin
  if (Operation = opRemove) and (AComponent = Grid) then Grid := nil;
  inherited;
end;

procedure TUniFilterBar.Bind(AList: TUniListView);
begin
  if Grid <> nil then Grid.RemoveFreeNotification(Self);
  Grid := AList;
  ChangingFilter := True;
  try
    FError := '';
    FilterField.Items.Clear;
    Comparison.Items.Clear;
    FilterValue.Text := '';
    if Grid <> nil then
    begin
      Grid.FreeNotification(Self);
      for var I := 0 to Grid.Columns.Count-1 do
        FilterField.Items.Add(Grid.Columns[I].Caption);
      if Grid.Columns.Count > 0 then FilterField.ItemIndex := 0;
    end;
  finally ChangingFilter := False; end;
  ChooseFilter(nil);
end;

procedure TUniFilterBar.Notify;
begin
  if Assigned(OnChange) then OnChange(Self);
end;

const
  FilterNames: array[TUniFilterOperator] of string =
    ('Содержит', '=', 'Начинается с', '≠', '>', '≥', '<', '≤');

procedure TUniFilterBar.ChooseFilter(Sender: TObject);
var
  Col: TUniListColumn;
  Op: TUniFilterOperator;
  I: Integer;
begin
  I := FilterField.ItemIndex;
  if (Grid = nil) or ChangingFilter or (I < 0) or (I >= Grid.Columns.Count) then Exit;
  FError := '';
  Col := Grid.Columns[I];
  ChangingFilter := True;
  try
    Comparison.Items.Clear;
    for Op := Low(TUniFilterOperator) to High(TUniFilterOperator) do
    begin
      if Col.DataType in [ucdtFloat,ucdtInteger,ucdtDateTime] then
      begin
        if Op in [ufoContains,ufoStartsWith] then Continue;
      end
      else if Op > ufoNotEqual then Continue;
      Comparison.Items.Add(FilterNames[Op]);
    end;
    Comparison.ItemIndex := Max(0,Comparison.Items.IndexOf(FilterNames[Col.FilterOperator]));
    FilterValue.Text := Col.FilterValue;
    if Col.DataType = ucdtDateTime then FilterValue.TextPrompt := 'Дата и время'
    else if Col.DataType in [ucdtFloat,ucdtInteger] then FilterValue.TextPrompt := 'Число без единиц'
    else FilterValue.TextPrompt := 'Значение фильтра';
  finally ChangingFilter := False; end;
end;

procedure TUniFilterBar.ChangeFilter(Sender: TObject);
var
  I: Integer;
  Col: TUniListColumn;
  Op: TUniFilterOperator;
  S: string;
  N: Double;
begin
  I := FilterField.ItemIndex;
  if (Grid = nil) or ChangingFilter or (I < 0) or (I >= Grid.Columns.Count) or
    (Comparison.ItemIndex < 0) then Exit;
  FError := '';
  Col := Grid.Columns[I];
  S := FilterValue.Text.Trim;
  if (Col.DataType in [ucdtFloat,ucdtInteger]) and (S <> '') then
  begin
    if not TUniHighlight.TryNumber(S,N) then
    begin
      FError := 'Введите число без единиц измерения. Действует предыдущий фильтр.';
      Notify;
      Exit;
    end;
    S := FloatToStr(N);
  end;
  Grid.Columns.BeginUpdate;
  try
    for Op := Low(TUniFilterOperator) to High(TUniFilterOperator) do
      if Comparison.Items[Comparison.ItemIndex] = FilterNames[Op] then
      begin
        Col.FilterOperator := Op;
        Break;
      end;
    Col.FilterValue := S;
  finally Grid.Columns.EndUpdate; end;
  Notify;
end;

function TUniFilterBar.Summary: string;
var I: Integer;
begin
  if Grid = nil then Exit('');
  if FError <> '' then Exit(FError);
  Result := Format('Показано %d из %d', [Grid.NavigationItemCount,Grid.Items.Count]);
  for I := 0 to Grid.Columns.Count-1 do
    with Grid.Columns[I] do
      if FilterValue <> '' then
        Result := Result + '  ·  ' + Caption + ' ' + FilterNames[FilterOperator] + ' ' + FilterValue;
end;

procedure TUniFilterBar.ResetFilters(Sender: TObject);
begin
  if Grid = nil then Exit;
  Grid.SearchText := '';
  if Assigned(OnReset) then OnReset(Self);
  Grid.Columns.BeginUpdate;
  try
    for var I := 0 to Grid.Columns.Count-1 do
      with Grid.Columns[I] do
      begin
        FilterValue := '';
        if DataType in [ucdtFloat,ucdtInteger] then FilterOperator := ufoEquals
        else FilterOperator := ufoContains;
      end;
  finally Grid.Columns.EndUpdate; end;
  ChooseFilter(nil);
  Notify;
end;

end.
