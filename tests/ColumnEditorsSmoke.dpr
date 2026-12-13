program ColumnEditorsSmoke;
{$IFDEF MSWINDOWS}{$APPTYPE CONSOLE}{$ENDIF}

uses
  System.SysUtils, System.Classes, FMX.Forms, FMX.Types, FMX.Graphics,
  FMX.Controls, FMX.Layouts, FMX.Edit, FMX.ListBox, FMX.StdCtrls,
  UniList.DesignDialog in '..\design\UniList.DesignDialog.pas',
  UniList.RuleEditor, UniList.Rules, UniList.Types, UniList.Control, UniList.Columns, UniList.Editors;

procedure Check(Ok: Boolean; const Msg: string);
begin
  if not Ok then raise Exception.Create(Msg);
end;

procedure TestDesign(Grid: TUniListView);
begin
  Grid.ColorRules.Add.FieldName := 'label';
  for var Mode := Low(TUniListCommand) to High(TUniListCommand) do
  begin
    var Dialog := TUniListDesignDialog.CreateNew(nil);
    try
      Dialog.Prepare(Grid,Mode);
      Dialog.Show;
      Application.ProcessMessages;
      if ParamCount > 0 then
      begin
        var Content: TLayout := nil;
        for var K := 0 to Dialog.ComponentCount-1 do
          if (Dialog.Components[K] is TLayout) and
             (TLayout(Dialog.Components[K]).Parent=Dialog) then
            Content := TLayout(Dialog.Components[K]);
        Check(Assigned(Content),'dialog content');
        var Image := Content.MakeScreenshot;
        try Image.SaveToFile(ParamStr(1)+'dialog'+IntToStr(Ord(Mode))+'.png');
        finally Image.Free; end;
      end;
      Check(not Dialog.Commit,'unchanged dialog');
      for var I := 0 to Dialog.ComponentCount-1 do
      begin
        var C := Dialog.Components[I];
        if C is TUniFilterBar then
        begin
          TEdit(C.FindComponent('FilterText')).Text := 'bad';
          Check(not Dialog.Commit,'invalid filter rejected');
          TEdit(C.FindComponent('FilterText')).Text := '3';
          Check(Grid.NavigationItemCount=4,'filter preview isolated');
          Check(Dialog.Commit and (Grid.NavigationItemCount=2),'filter accepted');
        end;
        if C is TUniColorRulesEditor then
        begin
          var V := TEdit(C.FindComponent('RuleValue'));
          var H := TEdit(C.FindComponent('Hex0'));
          var List := TListBox(C.FindComponent('RuleList'));
          Check((List.Count=3) and (V.Text='2'),'old thresholds imported');
          V.Text := 'bad';
          Check(not Dialog.Commit,'invalid rule rejected');
          V.Text := '1';
          H.Text := '#zz';
          Check(TComboBox(C.FindComponent('RuleTone')).ItemIndex=0,'HEX switches to custom color');
          Check(not Dialog.Commit,'invalid color rejected');
          H.Text := '#809A23A4';
          TCheckBox(C.FindComponent('UseColor1')).IsChecked := True;
          TEdit(C.FindComponent('Hex1')).Text := '#FFFFFF';
          TButton(C.FindComponent('AddRule')).OnClick(C.FindComponent('AddRule'));
          Check(List.Count=4,'add rule');
          TButton(C.FindComponent('MoveDown')).OnClick(C.FindComponent('MoveDown'));
          Check(List.ItemIndex=1,'move down');
          TButton(C.FindComponent('MoveUp')).OnClick(C.FindComponent('MoveUp'));
          Check(List.ItemIndex=0,'move up');
          TButton(C.FindComponent('RemoveRule')).OnClick(C.FindComponent('RemoveRule'));
          Check(List.Count=3,'remove rule');
          Check(Grid.Columns[0].HighlightDanger='2','color preview isolated');
          Check(Dialog.Commit and (Grid.ColorRules.Count=3) and
            (Grid.ColorRules[2].Value='1') and (Grid.ColorRules[2].BackgroundColor=$809A23A4)
            and (Grid.ColorRules[2].TextColor=$FFFFFFFF) and Grid.ColorRules[2].UseTextColor
            and (Grid.Columns[0].HighlightDanger=''),'custom colors accepted');
        end;
      end;
    finally Dialog.Free; end;
  end;
  var Layout := Grid.SaveLayoutToJSON;
  Grid.ColorRules.Clear;
  Grid.LoadLayoutFromJSON(Layout);
  Check((Grid.ColorRules.Count=3) and (Grid.ColorRules[2].BackgroundColor=$809A23A4)
    and (Grid.ColorRules[2].TextColor=$FFFFFFFF) and (Grid.ColorRules[1].ThemeTone=ucrttWarning),
    'palette JSON roundtrip');
  Grid.Columns[0].HighlightMode := uhmBelow;
  Grid.Columns[0].HighlightWarning := '3';
  Grid.Columns[0].HighlightDanger := '1';
  Grid.Columns[0].HighlightWholeRow := True;
  Grid.Columns[1].HighlightMode := uhmTextEquals;
  Grid.Columns[1].HighlightDanger := 'Offline';
  Grid.Columns[0].HighlightField := 'raw';
  Grid.ColorRules.Add.Scope := ucrsCardBorder;
  Grid.ColorRules.Add.Scope := ucrsCardIcon;
  var Binary := TMemoryStream.Create;
  var FMX := TMemoryStream.Create;
  var Copy := TUniListView.Create(nil);
  try
    Binary.WriteComponent(Grid);
    Binary.Position := 0;
    ObjectBinaryToText(Binary,FMX);
    FMX.Position := 0;
    Binary.Clear;
    ObjectTextToBinary(FMX,Binary);
    Binary.Position := 0;
    Binary.ReadComponent(Copy);
    Check((Copy.ColorRules.Count=5) and (Copy.ColorRules[3].Scope=ucrsCardBorder)
      and (Copy.ColorRules[4].Scope=ucrsCardIcon) and (Copy.ColorRules[2].BackgroundColor=$809A23A4)
      and (Copy.ColorRules[2].TextColor=$FFFFFFFF),'FMX palette roundtrip');
    Check((Copy.Columns.Count=2) and (Copy.Columns[0].FilterOperator=ufoLess) and
      (Copy.Columns[0].FilterValue='3') and (Copy.Columns[0].HighlightMode=uhmBelow) and
      (Copy.Columns[0].HighlightWarning='3') and (Copy.Columns[0].HighlightDanger='1') and
      Copy.Columns[0].HighlightWholeRow and (Copy.Columns[0].HighlightField='raw') and
      (Copy.Columns[1].HighlightMode=uhmTextEquals) and
      (Copy.Columns[1].HighlightDanger='Offline'),'FMX text roundtrip');
  finally Copy.Free; FMX.Free; Binary.Free; end;
end;

procedure CheckCellPriority(Grid: TUniListView);
var
  Data: TBitmapData;
begin
  // The first row is red. The second is yellow with a red label.
  Grid.Columns[1].HighlightMode := uhmTextEquals;
  Grid.Columns[1].HighlightDanger := 'Item 2';
  var Image := Grid.MakeScreenshot;
  try
    if ParamCount > 0 then Image.SaveToFile(ParamStr(1)+'priority.png');
    Check(Image.Map(TMapAccess.Read,Data),'read rendered table');
    try
      var X := Round(170 * Image.Width / Grid.Width);
      var Y1 := Round(55 * Image.Height / Grid.Height);
      var Y2 := Round(90 * Image.Height / Grid.Height);
      Check(Data.GetPixel(X,Y1) <> Data.GetPixel(X,Y2),'distinct row tones');
      Check(Data.GetPixel(2*X,Y2) = Data.GetPixel(X,Y1),'red cell on yellow row');
      Check(Data.GetPixel(2*X,Y1) = Data.GetPixel(X,Y1),'unmatched cell inherits row');
    finally Image.Unmap(Data); end;
  finally Image.Free; end;
  Grid.Columns[1].Highlight := Default(TUniHighlight);
  var CellRule := Grid.ColorRules.Add;
  CellRule.FieldName := 'label';
  CellRule.Value := 'Item 2';
  CellRule.Scope := ucrsCell;
  CellRule.TargetColumn := 'label';
  CellRule.UseBackgroundColor := True;
  CellRule.UseThemeColors := False;
  CellRule.BackgroundColor := $FF204060;
  var RowRule := Grid.ColorRules.Add;
  RowRule.Assign(CellRule);
  RowRule.Scope := ucrsRow;
  RowRule.BackgroundColor := $FF806040;
  Image := Grid.MakeScreenshot;
  try
    Check(Image.Map(TMapAccess.Read,Data),'read ColorRules table');
    try
      var X := Round(170 * Image.Width / Grid.Width);
      var Y := Round(90 * Image.Height / Grid.Height);
      Check(Data.GetPixel(2*X,Y) = CellRule.BackgroundColor,'legacy cell survives row');
      Check(Data.GetPixel(X,Y) <> RowRule.BackgroundColor,'highlight overrides legacy row');
    finally Image.Unmap(Data); end;
  finally Image.Free; end;
  Grid.ColorRules.Clear;
  var Saved := Grid.Columns[0].Highlight;
  Grid.Columns[0].HighlightWholeRow := False;
  Image := Grid.MakeScreenshot;
  try
    Check(Image.Map(TMapAccess.Read,Data),'neutral background');
    try
      Check(Data.GetPixel(170,125)=Data.GetPixel(340,125),'unmatched number stays neutral');
    finally Image.Unmap(Data); end;
  finally Image.Free; end;
  Grid.Columns[0].Highlight := Saved;
end;

type
  TDesignGrid = class(TUniListView)
    procedure Samples;
  end;

procedure TDesignGrid.Samples;
begin
  SetDesigning(True);
  DesignPreviewMode := dpmNone;
  DesignPreviewMode := dpmSampleData;
end;

procedure TestCardColors(Dialog: TUniListDesignDialog; Preview: TUniListView; CaseIndex: Integer);
var Editor: TUniColorRulesEditor;
begin
  Editor := nil;
  for var K := 0 to Dialog.ComponentCount-1 do
    if Dialog.Components[K] is TUniColorRulesEditor then Editor := TUniColorRulesEditor(Dialog.Components[K]);
  Check(Assigned(Editor),'card rule editor');
  var Target := TComboBox(Editor.FindComponent('RuleTarget'));
  var Add := TButton(Editor.FindComponent('AddRule'));
  var Field := TComboBox(Editor.FindComponent('RuleField'));
  var Op := TComboBox(Editor.FindComponent('RuleOperator'));
  var V := TEdit(Editor.FindComponent('RuleValue'));
  var Bg := TEdit(Editor.FindComponent('Hex0'));
  var Ink := TEdit(Editor.FindComponent('Hex1'));
  var Icon := Target.Items.IndexOf('Значок');
  var Border := Target.Items.IndexOf('Рамка карточки');
  Check((Icon>=0) and (Border>=0),'card targets offered');
  Add.OnClick(Add);
  Field.ItemIndex := 2;
  Target.ItemIndex := Icon;
  Op.ItemIndex := Ord(ucroLess);
  V.Text := '12';
  Ink.Text := '#FFFF00';
  TCheckBox(Editor.FindComponent('UseColor0')).IsChecked := True;
  Bg.Text := '#163080';
  Add.OnClick(Add);
  Target.ItemIndex := Border;
  Op.ItemIndex := Ord(ucroLess);
  V.Text := '12';
  Bg.Text := '#D01168';
  Check(not Ink.Visible,'border uses one palette');
  var Layout := Preview.SaveLayoutToJSON;
  Preview.ColorRules.Clear;
  Preview.LoadLayoutFromJSON(Layout);
  var N := Preview.ColorRules.Count;
  Check((Preview.ColorRules[N-1].Scope=ucrsCardBorder) and
    (Preview.ColorRules[N-2].Scope=ucrsCardIcon),'JSON preserves card targets');
  var Shot := Preview.MakeScreenshot;
  try
    if ParamCount>0 then Shot.SaveToFile(ParamStr(1)+'cards'+(CaseIndex+4).ToString+'.png');
    var Data: TBitmapData;
    Check(Shot.Map(TMapAccess.Read,Data),'map decorated cards');
    try
      Check(Data.GetPixel(150,11)=$FFD01168,'border color');
      Check(Data.GetPixel(30,32)=$FF163080,'icon fill');
      var Hits := 0;
      for var X := 30 to 55 do
        for var Y := 30 to 54 do
        begin
          var Color := Data.GetPixel(X,Y);
          if ((Color shr 16) and 255 > 190) and ((Color shr 8) and 255 > 190) then Inc(Hits);
        end;
      Check(Hits>0,'glyph color');
      Check(Data.GetPixel(150,35)=Preview.CardColor,'icon and frame do not tint body');
      if CaseIndex=0 then Check(Data.GetPixel(730,11)<>$FFD01168,'unmatched card no frame');
    finally Shot.Unmap(Data); end;
  finally Shot.Free; end;
  Preview.ViewMode := uvmList;
  Editor.Bind(Preview);
  Check((Target.Items.IndexOf('Значок')<0) and (Target.Items.IndexOf('Рамка карточки')<0)
    and (Preview.ColorRules.Count=N),'table hides and retains card targets');
end;

procedure TestCards(Form: TForm);
begin
  var Source := TDesignGrid.Create(Form);
  try
    Source.ViewMode := uvmCards;
    Source.Samples;
    Check(Source.Items.Count=8,'design samples');
    Source.Columns[1].HighlightMode := uhmTextEquals;
    Source.Columns[1].HighlightDanger := 'Offline';
    Source.Columns[1].HighlightWholeRow := True;
    Source.Columns[2].HighlightMode := uhmBelow;
    Source.Columns[2].HighlightDanger := '12';
    Check(Source.CardFieldColumn(utpDetail)=Source.Columns[2],'design alias');
    Check(Source.RowHighlightLevel(Source.Items[2])=uhlDanger,'offline card');
    for var CaseIndex := 0 to 3 do
    begin
      if CaseIndex > 0 then Source.CardLayout := uclFullWidth;
      if CaseIndex = 2 then
      begin
        Source.Columns[0].CardRole := ucrTitle;
        Source.Columns[1].CardRole := ucrSubtitle;
        Source.Columns[2].CardRole := ucrTrailing;
      end;
      if CaseIndex = 3 then Source.Columns[2].CardRole := ucrSubtitle;
      var Dialog := TUniListDesignDialog.CreateNew(nil);
      try
        Dialog.Prepare(Source,ulcHighlight);
        Dialog.Show;
        Application.ProcessMessages;
        var Preview: TUniListView := nil;
        for var K := 0 to Dialog.ComponentCount-1 do
          if Dialog.Components[K] is TUniListView then Preview := TUniListView(Dialog.Components[K]);
        Check(Assigned(Preview) and (Preview.ViewMode=uvmCards) and
          (Preview.CardLayout=Source.CardLayout),'preview follows cards');
        Check(Preview.CardFieldColumn(utpDetail)=Preview.Columns[2],'preview detail binding');
        if CaseIndex=3 then
        begin
          var R := Preview.ColorRules.Add;
          R.FieldName := Preview.Columns[2].FieldName;
          R.TargetColumn := Preview.Columns[2].FieldName;
          R.Scope := ucrsCell;
          R.Operator := ucroIsNotEmpty;
          R.UseTextColor := True;
          R.TextColor := $FF0012EF;
        end;
        var Shot := Preview.MakeScreenshot;
        try
          if ParamCount>0 then Shot.SaveToFile(ParamStr(1)+'cards'+CaseIndex.ToString+'.png');
          if CaseIndex = 0 then
          begin
            var Data: TBitmapData;
            Check(Shot.Map(TMapAccess.Read,Data),'read card pixels');
            try
              var Red := Data.GetPixel(180,70);
              var Normal := Data.GetPixel(180,40);
              Check(Red<>Normal,'red latency on ordinary card');
              Check(Data.GetPixel(730,40)=Red,'offline card red');
              Check(Data.GetPixel(730,70)=Red,'unmatched latency inherits offline card');
            finally Shot.Unmap(Data); end;
          end;
        finally Shot.Free; end;
        if CaseIndex<2 then TestCardColors(Dialog,Preview,CaseIndex);
      finally Dialog.Free; end;
    end;
  finally Source.Free; end;
end;

procedure Test;
var
  Form: TForm;
  Host: TLayout;
  Grid: TUniListView;
  Filters: TUniFilterBar;
  Rules: TUniHighlightEditor;
  Layout: string;
begin
  Form := TForm.CreateNew(nil);
  try
    Form.SetBounds(10,10,1100,460);
    Host := TLayout.Create(Form);
    Host.Parent := Form;
    Host.SetBounds(0,0,1000,340);
    Grid := TUniListView.Create(Form);
    Grid.Parent := Host;
    Grid.Align := TAlignLayout.Client;
    Grid.ViewMode := uvmList;
    Grid.DesignPreviewMode := dpmNone;
    Grid.Columns.Clear;
    Grid.Items.Clear;
    var Col := Grid.Columns.Add;
    Col.FieldName := 'quantity';
    Col.Caption := 'Quantity';
    Col.DataType := ucdtFloat;
    Col.Width := 200;
    var LabelCol := Grid.Columns.Add;
    LabelCol.FieldName := 'label';
    LabelCol.Caption := 'Label';
    LabelCol.Width := 280;
    for var I := 1 to 5 do
    begin
      var Item := Grid.Items.Add;
      Item.ID := I.ToString;
      Item.SetField('quantity',Double(I));
      Item.SetField('label','Item '+I.ToString);
    end;
    Filters := TUniFilterBar.Create(Form);
    Filters.Parent := Host;
    Filters.Align := TAlignLayout.Top;
    Filters.Bind(Grid);
    Rules := TUniHighlightEditor.Create(Form);
    Rules.Parent := Host;
    Rules.Position.Y := 50;
    Rules.Align := TAlignLayout.Top;
    Rules.Bind(Grid);
    Form.Show;
    TComboBox(Rules.FindComponent('ThresholdDirection')).ItemIndex := 1;
    TEdit(Rules.FindComponent('RedLimit')).Text := '2';
    TEdit(Rules.FindComponent('YellowLimit')).Text := '3';
    TCheckBox(Rules.FindComponent('HighlightWholeRow')).IsChecked := True;
    for var I := 0 to Rules.ComponentCount-1 do
      if Rules.Components[I] is TButton then TButton(Rules.Components[I]).OnClick(Rules.Components[I]);
    Check(Grid.RowHighlightLevel(Grid.Items[0])=uhlDanger,'row danger '+Col.Highlight.Danger+' '+BoolToStr(Col.Highlight.WholeRow,True)+' '+Grid.Items[0].FieldAsString('quantity')+' '+IntToStr(Grid.Columns.Count));
    Check(Grid.RowHighlightLevel(Grid.Items[1])=uhlWarning,'row warning');
    Check(Grid.RowHighlightLevel(Grid.Items[2])=uhlNone,'strict boundary');
    var Op := TComboBox(Filters.FindComponent('ComparisonBox'));
    Op.ItemIndex := Op.Items.IndexOf('<');
    TEdit(Filters.FindComponent('FilterText')).Text := '4,5';
    Check(Grid.NavigationItemCount=4,'numeric filter');
    Layout := Grid.SaveLayoutToJSON;
    Col.Highlight := Default(TUniHighlight);
    Grid.ClearFilters;
    Check(Grid.NavigationItemCount=5,'reset');
    Grid.LoadLayoutFromJSON(Layout);
    Filters.Bind(Grid);
    Rules.Bind(Grid);
    Check(Grid.NavigationItemCount=4,'filter roundtrip');
    Check(Grid.RowHighlightLevel(Grid.Items[0])=uhlDanger,'rule roundtrip');
    Check(Rules.Value.WholeRow and (Rules.Value.Warn='3'),'editor roundtrip');
    for var J := 0 to 1 do
    begin
      var W := 820 + J * 180;
      Host.Width := W;
      Application.ProcessMessages;
      var Image := Host.MakeScreenshot;
      try
        if ParamCount>0 then Image.SaveToFile(ParamStr(1)+IntToStr(W)+'.png');
      finally Image.Free; end;
    end;
    Grid.ClearFilters;
    CheckCellPriority(Grid);
    Grid.LoadLayoutFromJSON(Layout.Replace('4,5','4.5'));
    Check(Grid.NavigationItemCount=4,'decimal point in layout');
    Filters.Bind(Grid);
    TComboBox(Filters.FindComponent('FilterFieldBox')).ItemIndex := 1;
    TEdit(Filters.FindComponent('FilterText')).Text := 'Item 5';
    Check(Grid.NavigationItemCount=0,'filters combine across columns');
    TEdit(Filters.FindComponent('FilterText')).Text := 'Item 2';
    Check(Grid.NavigationItemCount=1,'combined match');
    var TextRule := Default(TUniHighlight);
    TextRule.TextEquals := True;
    TextRule.Danger := 'ITEM 2';
    TextRule.WholeRow := True;
    LabelCol.Highlight := TextRule;
    Check(Grid.RowHighlightLevel(Grid.Items[1])=uhlDanger,'text rule overrides warning');
    Grid.ClearFilters;
    Grid.LoadLayoutFromJSON(Layout);
    TestDesign(Grid);
    Grid.Free;
    TestCards(Form);
    Check(Filters.Summary='','freed list detached');
  finally Form.Free; end;
end;

begin
  try
    Application.Initialize;
    Test;
    {$IFDEF MSWINDOWS}Writeln('COLUMN EDITORS PASS');{$ENDIF}
  except
    on E: Exception do
    begin
      {$IFDEF MSWINDOWS}Writeln(E.Message);{$ENDIF}
      Halt(1);
    end;
  end;
end.
