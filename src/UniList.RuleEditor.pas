unit UniList.RuleEditor;

interface

uses
  System.Classes, System.SysUtils, System.Math, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Layouts, FMX.ListBox, FMX.StdCtrls, FMX.Edit,
  FMX.Colors, UniList.Control, UniList.Columns, UniList.Rules;

type
  TUniColorRulesEditor = class(TLayout)
  private
    Grid: TUniListView;
    Busy, FModified: Boolean;
    FError: string;
    Entries: TListBox;
    Options: TLayout;
    EmptyHint: TLabel;
    Source, Comparison, Target, Tone: TComboBox;
    Active: TCheckBox;
    ValueEdit: TEdit;
    UseColor: array[0..1] of TCheckBox;
    Hex: array[0..1] of TEdit;
    Picker: array[0..1] of TColorPanel;
    Sample: array[0..1] of TColorBox;
    Buttons: array[0..3] of TButton;
    Fields: TArray<string>;
    VisibleRules: TArray<Integer>;
    FieldOffset: Integer;
    function Index: Integer;
    function FieldIndex(const Field: string): Integer;
    function Description(R: TUniColorRule): string;
    procedure SelectRule(Sender: TObject);
    procedure Change(Sender: TObject);
    procedure EditList(Sender: TObject);
    procedure Refresh(Selected: Integer);
    procedure EnableInputs;
    procedure Notify;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    OnChange: TNotifyEvent;
    constructor Create(AOwner: TComponent); override;
    procedure Bind(AList: TUniListView);
    property Modified: Boolean read FModified;
    property ErrorText: string read FError;
  end;

// Use on a preview copy. Existing thresholds stay intact on the original until OK.
procedure ExpandColumnHighlights(Grid: TUniListView);

implementation

const
  Operators: array[TUniColorRuleOperator] of string =
    ('= Равно','≠ Не равно','Содержит','Не содержит','Начинается с','Заканчивается на',
     '> Больше','≥ Не меньше','< Меньше','≤ Не больше','Пусто','Не пусто','= Текст');

procedure ExpandColumnHighlights(Grid: TUniListView);
begin
  Grid.Columns.BeginUpdate;
  Grid.ColorRules.BeginUpdate;
  try
    for var Danger := False to True do
      for var I := 0 to Grid.Columns.Count-1 do
      begin
        var Col := Grid.Columns[I];
        var H := Col.Highlight;
        var S := H.Warn;
        if Danger then S := H.Danger;
        if S = '' then Continue;
        var R := Grid.ColorRules.Add;
        R.FieldName := Col.FieldName;
        if Col.HighlightField <> '' then R.FieldName := Col.HighlightField;
        if H.TextEquals then R.Operator := ucroTextEqual
        else if H.Below then R.Operator := ucroLess
        else R.Operator := ucroGreaterOrEqual;
        R.Value := S;
        R.TargetColumn := Col.FieldName;
        if not H.WholeRow then R.Scope := ucrsCell;
        R.UseBackgroundColor := True;
        R.UseThemeColors := True;
        if Danger then R.ThemeTone := ucrttDanger else R.ThemeTone := ucrttWarning;
      end;
    for var I := 0 to Grid.Columns.Count-1 do
      Grid.Columns[I].Highlight := Default(TUniHighlight);
  finally
    Grid.ColorRules.EndUpdate;
    Grid.Columns.EndUpdate;
  end;
end;

constructor TUniColorRulesEditor.Create(AOwner: TComponent);
  procedure Put(C: TControl; const ID: string; X,Y,W,H: Single);
  begin
    C.Name := ID;
    C.Parent := Options;
    C.SetBounds(X,Y,W,H);
  end;
  procedure Heading(const Caption: string; X,W: Single);
  begin
    var L := TLabel.Create(Self);
    Put(L,'',X,0,W,20);
    L.Text := Caption;
  end;
const
  Titles: array[0..3] of string = ('Добавить','Удалить','Вверх','Вниз');
  IDs: array[0..3] of string = ('AddRule','RemoveRule','MoveUp','MoveDown');
  Labels: array[0..1] of string = ('Фон','Текст');
begin
  inherited;
  Width := 944;
  Height := 294;
  var Help := TLabel.Create(Self);
  Help.Parent := Self;
  Help.SetBounds(0,0,290,20);
  Help.Text := 'Правила · верхнее важнее';
  Entries := TListBox.Create(Self);
  Entries.Name := 'RuleList';
  Entries.Parent := Self;
  Entries.SetBounds(0,24,286,230);
  Entries.ItemHeight := 32;
  Entries.OnChange := SelectRule;
  for var I := 0 to 3 do
  begin
    Buttons[I] := TButton.Create(Self);
    Buttons[I].Name := IDs[I];
    Buttons[I].Parent := Self;
    Buttons[I].SetBounds(I*73,262,67,30);
    Buttons[I].Text := Titles[I];
    Buttons[I].Tag := I;
    Buttons[I].OnClick := EditList;
  end;
  EmptyHint := TLabel.Create(Self);
  EmptyHint.Parent := Self;
  EmptyHint.SetBounds(310,36,600,60);
  EmptyHint.WordWrap := True;
  EmptyHint.Text := 'Нажмите «Добавить», выберите поле и условие, затем задайте цвет фона или текста.';
  Options := TLayout.Create(Self);
  Options.Parent := Self;
  Options.SetBounds(302,0,636,294);
  Heading('Поле',0,144);
  Heading('Условие',154,160);
  Heading('Значение',324,140);
  Heading('Выделить',474,162);
  Source := TComboBox.Create(Self);
  Put(Source,'RuleField',0,24,146,30);
  Comparison := TComboBox.Create(Self);
  Put(Comparison,'RuleOperator',154,24,162,30);
  for var Op := Low(TUniColorRuleOperator) to High(TUniColorRuleOperator) do
    Comparison.Items.Add(Operators[Op]);
  ValueEdit := TEdit.Create(Self);
  Put(ValueEdit,'RuleValue',324,24,142,30);
  Target := TComboBox.Create(Self);
  Put(Target,'RuleTarget',474,24,162,30);
  Active := TCheckBox.Create(Self);
  Put(Active,'RuleEnabled',0,62,185,28);
  Active.Text := 'Правило включено';
  Tone := TComboBox.Create(Self);
  Put(Tone,'RuleTone',198,62,438,28);
  for var S in TArray<string>.Create('Свои цвета','Тема · акцент','Тема · успех',
    'Тема · предупреждение','Тема · ошибка','Тема · информация') do Tone.Items.Add(S);
  Source.OnChange := Change;
  Comparison.OnChange := Change;
  ValueEdit.OnChangeTracking := Change;
  Target.OnChange := Change;
  Tone.OnChange := Change;
  Active.OnChange := Change;
  for var I := 0 to 1 do
  begin
    var X := I*326;
    UseColor[I] := TCheckBox.Create(Self);
    Put(UseColor[I],'UseColor'+I.ToString,X,100,105,30);
    UseColor[I].Text := Labels[I];
    UseColor[I].OnChange := Change;
    Sample[I] := TColorBox.Create(Self);
    Put(Sample[I],'Sample'+I.ToString,X+117,100,48,30);
    Hex[I] := TEdit.Create(Self);
    Put(Hex[I],'Hex'+I.ToString,X+175,100,135,30);
    Hex[I].TextPrompt := '#AARRGGBB';
    Hex[I].OnChangeTracking := Change;
    Picker[I] := TColorPanel.Create(Self);
    Put(Picker[I],'Palette'+I.ToString,X,138,310,154);
    Picker[I].UseAlpha := True;
    Picker[I].OnChange := Change;
  end;
end;

function TUniColorRulesEditor.Index: Integer;
begin
  Result := -1;
  if (Grid <> nil) and (Entries.ItemIndex >= 0) and (Entries.ItemIndex < Length(VisibleRules)) then
    Result := VisibleRules[Entries.ItemIndex];
end;

function TUniColorRulesEditor.FieldIndex(const Field: string): Integer;
begin
  for var I := 0 to High(Fields) do
    if SameText(Fields[I],Field) then Exit(I);
  Result := -1;
end;

procedure TUniColorRulesEditor.Notification(AComponent: TComponent; Operation: TOperation);
begin
  if (Operation = opRemove) and (AComponent = Grid) then Grid := nil;
  inherited;
end;

procedure TUniColorRulesEditor.Bind(AList: TUniListView);
  procedure AddField(const Name, Caption: string);
  begin
    if (Name = '') or (FieldIndex(Name) >= 0) then Exit;
    Fields := Fields + [Name];
    var Title := Caption;
    if Title = '' then Title := Name;
    Source.Items.Add(Title);
    Target.Items.Add(Title);
  end;
begin
  if Grid <> nil then Grid.RemoveFreeNotification(Self);
  Grid := AList;
  FModified := False;
  Busy := True;
  try
    Fields := nil;
    Source.Items.Clear;
    Target.Items.Clear;
    if Grid <> nil then
    begin
      Grid.FreeNotification(Self);
      if Grid.ViewMode = uvmCards then Target.Items.Add('Вся карточка')
      else Target.Items.Add('Вся строка');
      Target.Items.Add('Все поля');
      if Grid.ViewMode = uvmCards then
      begin
        Target.Items.Add('Значок');
        Target.Items.Add('Рамка карточки');
      end;
      FieldOffset := Target.Items.Count;
      for var I := 0 to Grid.Columns.Count-1 do
        AddField(Grid.Columns[I].FieldName,Grid.Columns[I].Caption);
      for var I := 0 to Grid.ColorRules.Count-1 do
      begin
        AddField(Grid.ColorRules[I].FieldName,'');
        AddField(Grid.ColorRules[I].TargetColumn,'');
      end;
    end;
  finally Busy := False; end;
  Refresh(0);
end;

function TUniColorRulesEditor.Description(R: TUniColorRule): string;
begin
  var I := FieldIndex(R.FieldName);
  Result := R.FieldName;
  if I >= 0 then Result := Source.Items[I];
  Result := Result+' '+Operators[R.Operator];
  if not (R.Operator in [ucroIsEmpty,ucroIsNotEmpty]) then Result := Result+' '+R.Value;
  case R.Scope of
    ucrsCardIcon: Result := 'Значок · '+Result;
    ucrsCardBorder: Result := 'Рамка · '+Result;
  end;
  if not R.Enabled then Result := '○ '+Result;
end;

procedure TUniColorRulesEditor.Refresh(Selected: Integer);
begin
  Busy := True;
  try
    Entries.Items.Clear;
    VisibleRules := nil;
    if Grid <> nil then
    begin
      SetLength(VisibleRules,Grid.ColorRules.Count);
      for var I := Grid.ColorRules.Count-1 downto 0 do
      begin
        if (Grid.ViewMode <> uvmCards) and
           (Grid.ColorRules[I].Scope in [ucrsCardIcon,ucrsCardBorder]) then Continue;
        VisibleRules[Entries.Count] := I;
        Entries.Items.Add(Description(Grid.ColorRules[I]));
      end;
      SetLength(VisibleRules,Entries.Count);
    end;
    if Entries.Count > 0 then Entries.ItemIndex := EnsureRange(Selected,0,Entries.Count-1);
  finally Busy := False; end;
  SelectRule(nil);
end;
procedure TUniColorRulesEditor.EnableInputs;
begin
  var Border := (FieldOffset=4) and (Target.ItemIndex=3);
  var Icon := (FieldOffset=4) and (Target.ItemIndex=2);
  if Border then UseColor[0].Text := 'Контур'
  else UseColor[0].Text := 'Фон';
  if Icon then UseColor[1].Text := 'Значок'
  else UseColor[1].Text := 'Текст';
  UseColor[1].Visible := not Border;
  Hex[1].Visible := not Border;
  Picker[1].Visible := not Border;
  Options.Visible := Index >= 0;
  EmptyHint.Visible := not Options.Visible;
  if (Index >= 0) and (Tone.ItemIndex>0) then
  begin
    var Bg, Fg: TAlphaColor;
    Grid.ResolveThemeRuleColors(TUniColorRuleThemeTone(Tone.ItemIndex-1),Bg,Fg);
    if Border then Bg := Fg;
    Sample[0].Color := Bg;
    Sample[1].Color := Fg;
    for var I := 0 to 1 do
    begin
      Hex[I].Text := '#'+IntToHex(Sample[I].Color,8);
      Picker[I].Color := Sample[I].Color;
    end;
  end;
  Buttons[0].Enabled := (Length(Fields)>0) and (FError='');
  Buttons[1].Enabled := Index >= 0;
  Buttons[2].Enabled := (Entries.ItemIndex>0) and (FError='');
  Buttons[3].Enabled := (Index>=0) and (Entries.ItemIndex<Entries.Count-1) and (FError='');
  ValueEdit.Enabled := not (Comparison.ItemIndex in [Ord(ucroIsEmpty),Ord(ucroIsNotEmpty)]);
  for var I := 0 to 1 do
  begin
    Hex[I].Enabled := UseColor[I].IsChecked;
    Picker[I].Enabled := Hex[I].Enabled;
    Sample[I].Visible := UseColor[I].Visible and UseColor[I].IsChecked;
  end;
end;

procedure TUniColorRulesEditor.Notify;
begin
  Busy := True;
  try EnableInputs; finally Busy := False; end;
  if Assigned(OnChange) then OnChange(Self);
end;

procedure TUniColorRulesEditor.SelectRule(Sender: TObject);
begin
  if Busy then Exit;
  Busy := True;
  try
    FError := '';
    if Index >= 0 then
    begin
      var R := Grid.ColorRules[Index];
      Source.ItemIndex := FieldIndex(R.FieldName);
      Comparison.ItemIndex := Ord(R.Operator);
      ValueEdit.Text := R.Value;
      case R.Scope of
        ucrsRow: Target.ItemIndex := 0;
        ucrsCardIcon: Target.ItemIndex := 2;
        ucrsCardBorder: Target.ItemIndex := 3;
        ucrsCell:
          if R.TargetColumn = '' then Target.ItemIndex := 1
          else Target.ItemIndex := FieldIndex(R.TargetColumn)+FieldOffset;
      end;
      Active.IsChecked := R.Enabled;
      if R.UseThemeColors then Tone.ItemIndex := Ord(R.ThemeTone)+1 else Tone.ItemIndex := 0;
      UseColor[0].IsChecked := R.UseBackgroundColor;
      UseColor[1].IsChecked := R.UseTextColor;
      for var I := 0 to 1 do
      begin
        var C := R.BackgroundColor;
        if I=1 then C := R.TextColor;
        Hex[I].Text := '#'+IntToHex(C,8);
        Picker[I].Color := C;
        Sample[I].Color := C;
      end;
    end;
  finally Busy := False; end;
  Notify;
end;

procedure TUniColorRulesEditor.Change(Sender: TObject);
var Colors: array[0..1] of TAlphaColor;
begin
  if Busy or (Index < 0) then Exit;
  Busy := True;
  try
    FError := '';
    var R := Grid.ColorRules[Index];
    if (Sender=Hex[0]) or (Sender=Hex[1]) or (Sender=Picker[0]) or (Sender=Picker[1]) then
      Tone.ItemIndex := 0;
    if (Sender=Tone) and (Tone.ItemIndex=0) then
      for var I := 0 to 1 do
      begin
        Hex[I].Text := '#'+IntToHex(Sample[I].Color,8);
        Picker[I].Color := Sample[I].Color;
      end;
    if (Sender=Source) and (Target.ItemIndex=FieldIndex(R.FieldName)+FieldOffset) then
      Target.ItemIndex := Source.ItemIndex+FieldOffset;
    if (Source.ItemIndex<0) or (Target.ItemIndex<0) or
       (Comparison.ItemIndex<0) or (Tone.ItemIndex<0) then Exit;
    var Scope := ucrsCell;
    if Target.ItemIndex=0 then Scope := ucrsRow
    else if (FieldOffset=4) and (Target.ItemIndex=2) then Scope := ucrsCardIcon
    else if (FieldOffset=4) and (Target.ItemIndex=3) then Scope := ucrsCardBorder;
    if (Sender=Target) and (Scope<>R.Scope) then
    begin
      if Scope=ucrsCardBorder then
      begin
        UseColor[0].IsChecked := True;
        UseColor[1].IsChecked := False;
      end
      else if Scope=ucrsCardIcon then
      begin
        UseColor[0].IsChecked := False;
        UseColor[1].IsChecked := True;
      end;
    end;
    var Op := TUniColorRuleOperator(Comparison.ItemIndex);
    var N: Double;
    if (Op in [ucroGreater..ucroLessOrEqual]) and
      not TUniHighlight.TryNumber(ValueEdit.Text,N) then
      FError := 'Для сравнения введите число.';
    for var I := 0 to 1 do
    begin
      if Sender=Picker[I] then Hex[I].Text := '#'+IntToHex(Picker[I].Color,8);
      var S := Hex[I].Text.Trim;
      if S.StartsWith('#') then Delete(S,1,1);
      if S.Length=6 then S := 'FF'+S;
      var Code: UInt64;
      if (S.Length<>8) or not TryStrToUInt64('$'+S,Code) or (Code>High(Cardinal)) then
      begin
        if (Tone.ItemIndex=0) and UseColor[I].IsChecked then
          FError := 'Цвет задаётся как #RRGGBB или #AARRGGBB.';
        Colors[I] := Sample[I].Color;
      end
      else
      begin
        Colors[I] := TAlphaColor(Code);
        Sample[I].Color := Colors[I];
        if Sender=Hex[I] then Picker[I].Color := Colors[I];
      end;
    end;
    if FError<>'' then Exit;
    Grid.ColorRules.BeginUpdate;
    try
      R.FieldName := Fields[Source.ItemIndex];
      R.Operator := Op;
      R.Value := ValueEdit.Text;
      R.Enabled := Active.IsChecked;
      R.Scope := Scope;
      if Target.ItemIndex>=FieldOffset then R.TargetColumn := Fields[Target.ItemIndex-FieldOffset]
      else R.TargetColumn := '';
      R.UseThemeColors := Tone.ItemIndex>0;
      if R.UseThemeColors then R.ThemeTone := TUniColorRuleThemeTone(Tone.ItemIndex-1);
      R.UseBackgroundColor := UseColor[0].IsChecked;
      R.UseTextColor := UseColor[1].IsChecked;
      R.BackgroundColor := Colors[0];
      R.TextColor := Colors[1];
    finally Grid.ColorRules.EndUpdate; end;
    if Entries.ListItems[Entries.ItemIndex].Text <> Description(R) then
      Entries.ListItems[Entries.ItemIndex].Text := Description(R);
    FModified := True;
  finally
    Busy := False;
    Notify;
  end;
end;

procedure TUniColorRulesEditor.EditList(Sender: TObject);
begin
  if Grid=nil then Exit;
  var Selected := Entries.ItemIndex;
  var I := Index;
  case TButton(Sender).Tag of
    0: begin
      if Length(Fields)=0 then Exit;
      var R := Grid.ColorRules.Add;
      R.FieldName := Fields[Max(0,Source.ItemIndex)];
      R.Scope := ucrsCell;
      R.TargetColumn := R.FieldName;
      R.UseBackgroundColor := True;
      R.BackgroundColor := $FFFFD4CE;
      R.TextColor := $FF561B14;
      Selected := 0;
    end;
    1: Grid.ColorRules.Delete(I);
    2: begin Grid.ColorRules[I].Index := VisibleRules[Selected-1]; Dec(Selected); end;
    3: begin Grid.ColorRules[I].Index := VisibleRules[Selected+1]; Inc(Selected); end;
  end;
  FModified := True;
  Refresh(Selected);
end;

end.
