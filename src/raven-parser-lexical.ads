private with Ada.Containers.Indefinite_Vectors;
private with Ada.Strings.Wide_Wide_Unbounded;

with Raven.Parser.Tokens;             use Raven.Parser.Tokens;

private package Raven.Parser.Lexical is

   type Instance is tagged private;

   --  Fold_Case is whether the source is read as though it began with
   --  #!fold-case, which is how include-ci reads a file.

   procedure Open
     (This      : in out Instance;
      Name      : String;
      Source    : String;
      Fold_Case : Boolean := False);
   --  Source is the text in UTF-8.  It is decoded a line at a time as
   --  it is split into lines (#218), so reading it takes only as much
   --  stack as its longest line: decoded whole, it took four bytes a
   --  character at once, which a host with a small stack doesn't have.

   procedure Close (This : in out Instance);

   procedure Scan (This : in out Instance);

   function Tok (This : Instance'Class)
                 return Token;
   function Tok_Text (This : in out Instance'Class)
                      return Wide_Wide_String;
   function Tok_Character_Value
     (This : in out Instance'Class)
      return Wide_Wide_Character;
   --  Wide, so that a literal too large for an object is read as the
   --  number it is and can be refused as that, rather than overflowing
   --  on the way in.  Past what Long_Long_Integer holds it stops
   --  growing, which is still too large.

   function Tok_Integer_Value (This : in out Instance'Class)
                               return Long_Long_Integer;
   --  A double, which is what an inexact number is (#103).

   function Tok_Float_Value (This : in out Instance'Class)
                             return Long_Float;

   --  Where what the lexer has to say goes.  It wrote to the terminal
   --  whatever the host asked for, because it had no way of reaching
   --  one; the parser hands it the target it is reading into.

   procedure Report_To
     (This   : in out Instance;
      Target : Raven.Target.Reference);

   procedure Error
     (This    : in out Instance;
      Message : Wide_Wide_String);

   function Current_File_Name (This : Instance)  return String;
   function Current_Line (This : Instance)  return Natural;

private

   use Ada.Strings.Wide_Wide_Unbounded;

   package Line_Vectors is
     new Ada.Containers.Indefinite_Vectors (Positive, Wide_Wide_String);

   type Source_Stream_Record is
      record
         Identity   : Unbounded_Wide_Wide_String;
         Lines      : Line_Vectors.Vector;
         Line       : Natural;
         Column     : Natural;
         Tok_Line   : Natural;
         Tok_Column : Natural;
         Ch         : Wide_Wide_Character;
         Tok        : Token;
         Tok_Text   : Unbounded_Wide_Wide_String;
         Tok_Char   : Wide_Wide_Character;
         EOF        : Boolean;
         Fold_Case  : Boolean;
      end record;

   Empty_Stream : constant Source_Stream_Record :=
                    (Identity      => Null_Unbounded_Wide_Wide_String,
                     Lines         => [],
                     Line          => 0,
                     Column        => 0,
                     Tok_Line      => 0,
                     Tok_Column    => 0,
                     Ch            => ' ',
                     Tok           => Tok_None,
                     Tok_Text      => Null_Unbounded_Wide_Wide_String,
                     Tok_Char      => ' ',
                     EOF           => True,
                     Fold_Case     => False);

   Max_Source_Files : constant := 10;

   type Source_Stream is access all Source_Stream_Record;
   type Source_Stream_Array is array (1 .. Max_Source_Files) of Source_Stream;

   type Instance is tagged
      record
         Target               : Raven.Target.Reference := null;
         Source_Stream_Stack  : Source_Stream_Array;
         Current_Stream_Index : Natural := 0;
         Current_Stream       : Source_Stream;
      end record;

   function Hex_Digit (Ch : Wide_Wide_Character) return Natural;

end Raven.Parser.Lexical;
