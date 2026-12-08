with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Directories;
with Ada.Strings.Hash;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

package body Raven.Tests.Sources is

   package Text_Maps is
     new Ada.Containers.Indefinite_Hashed_Maps
       (Key_Type        => String,
        Element_Type    => String,
        Hash            => Ada.Strings.Hash,
        Equivalent_Keys => "=");

   --  The library's files as a host that built them into its program
   --  would have them, under a directory that is on no disk.

   Root : constant String := "built-in";

   type Map_Source is new Library_Source_Interface with
      record
         Files      : Text_Maps.Map;
         Asked      : Natural := 0;
         Looked_For : Ada.Strings.Unbounded.Unbounded_String;
      end record;

   overriding function Contains
     (This : Map_Source;
      Path : String)
      return Boolean;

   overriding function Contents
     (This : Map_Source;
      Path : String)
      return String;

   Source : aliased Map_Source;

   --  Every file below Directory, under Prefix in Source.

   procedure Add_Directory
     (Directory : String;
      Prefix    : String);

   function Read_Whole (Path : String) return String;

   -------------------
   -- Add_Directory --
   -------------------

   procedure Add_Directory
     (Directory : String;
      Prefix    : String)
   is
      use Ada.Directories;
      Search : Search_Type;
      Item   : Directory_Entry_Type;
   begin
      Start_Search (Search, Directory, "");
      while More_Entries (Search) loop
         Get_Next_Entry (Search, Item);
         declare
            Name : constant String := Simple_Name (Item);
         begin
            if Name /= "." and then Name /= ".." then
               case Kind (Item) is
                  when Ada.Directories.Directory =>
                     Add_Directory (Full_Name (Item), Prefix & "/" & Name);
                  when Ordinary_File =>
                     Source.Files.Insert
                       (Prefix & "/" & Name, Read_Whole (Full_Name (Item)));
                  when Special_File =>
                     null;
               end case;
            end if;
         end;
      end loop;
      End_Search (Search);
   end Add_Directory;

   --------------
   -- Contains --
   --------------

   overriding function Contains
     (This : Map_Source;
      Path : String)
      return Boolean
   is
   begin
      Source.Looked_For := Ada.Strings.Unbounded.To_Unbounded_String (Path);
      return This.Files.Contains (Path);
   end Contains;

   --------------
   -- Contents --
   --------------

   overriding function Contents
     (This : Map_Source;
      Path : String)
      return String
   is
   begin
      Source.Asked := Source.Asked + 1;
      return This.Files.Element (Path);
   end Contents;

   ----------------
   -- Read_Whole --
   ----------------

   function Read_Whole (Path : String) return String is
      use Ada.Text_IO;
      use Ada.Strings.Unbounded;
      File : File_Type;
      Text : Unbounded_String;
   begin
      Open (File, In_File, Path);
      while not End_Of_File (File) loop
         Append (Text, Get_Line (File));
         Append (Text, ASCII.LF);
      end loop;
      Close (File);
      return To_String (Text);
   end Read_Whole;

   ---------------
   -- Run_Tests --
   ---------------

   procedure Run_Tests is
   begin
      Add_Directory (Library_Path, Root);

      --  A library of the host's own, whose body it includes beside it.

      Source.Files.Insert
        (Root & "/test/greeting.scm",
         "(define-library (test greeting)" & ASCII.LF
         & "  (export hello)" & ASCII.LF
         & "  (import (scheme base))" & ASCII.LF
         & "  (include ""greeting-impl.scm""))" & ASCII.LF);
      Source.Files.Insert
        (Root & "/test/greeting-impl.scm",
         "(define (hello) (list 'hello 'from 'the 'host))" & ASCII.LF);

      declare
         VM : Raven_VM :=
                New_VM (Library_Path   => Root,
                        Library_Source => Source'Access);
      begin
         Test ("the standard library is read from the source",
               Source.Asked > 0
               and then not Ada.Directories.Exists (Root));

         VM.Evaluate ("(+ 1 2)");
         Test ("(+ 1 2) with the source's library", "3", VM.Show_Slot (1));

         VM.Evaluate ("(import (scheme cxr))");
         VM.Evaluate ("(cddddr '(1 2 3 4 5))");
         Test ("(scheme cxr) from the source", "(5)", VM.Show_Slot (1));

         VM.Evaluate ("(import (test greeting))");
         VM.Evaluate ("(hello)");
         Test ("a library the source has, with an include",
               "(hello from the host)", VM.Show_Slot (1));

         VM.Evaluate ("(import (test missing))");
         Test ("a library the source lacks is looked for there",
               Root & "/test/missing.scm",
               Ada.Strings.Unbounded.To_String (Source.Looked_For));

         Close_VM (VM);
      end;
   end Run_Tests;

end Raven.Tests.Sources;
