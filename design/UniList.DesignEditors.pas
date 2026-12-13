unit UniList.DesignEditors;

interface

procedure Register;

implementation

uses
  DesignIntf, DesignEditors, UniList.Control, UniList.DesignDialog;

type
  TUniListComponentEditor = class(TDefaultEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(Index: Integer): string; override;
    procedure ExecuteVerb(Index: Integer); override;
  end;

function TUniListComponentEditor.GetVerbCount: Integer;
begin
  Result := 3;
end;

function TUniListComponentEditor.GetVerb(Index: Integer): string;
begin
  Result := UniListCommandCaption(TUniListCommand(Index));
end;

procedure TUniListComponentEditor.ExecuteVerb(Index: Integer);
begin
  var Dialog := TUniListDesignDialog.CreateNew(nil);
  try
    Dialog.Prepare(TUniListView(Component), TUniListCommand(Index));
    if Dialog.Execute then Designer.Modified;
  finally
    Dialog.Free;
  end;
end;

procedure Register;
begin
  RegisterComponentEditor(TUniListView, TUniListComponentEditor);
end;

end.
