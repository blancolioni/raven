with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

package body Raven.Tests.Small_Stack is

   use Ada.Strings.Unbounded;

   Stack_Size : constant := 256 * 1024;
   --  The stack of a process on Rose.

   Definitions : constant := 4_000;
   --  How many forms the large text has: about 100 KB of them, more
   --  than any file of the standard library.

   type Text_Access is access constant String;

   function Image (N : Natural) return String
   is (Ada.Strings.Fixed.Trim (N'Image, Ada.Strings.Left));

   ---------------
   -- Run_Tests --
   ---------------

   procedure Run_Tests is

      --  The text is made out here and kept on the heap, so that only
      --  the VM's reading of it is done in the small stack.

      function Large_Text return String;

      ----------------
      -- Large_Text --
      ----------------

      function Large_Text return String is
         Text : Unbounded_String;
      begin
         for I in 1 .. Definitions loop
            Append (Text,
                    "(define value-" & Image (I) & " " & Image (I) & ")"
                    & ASCII.LF);
         end loop;
         return To_String (Text);
      end Large_Text;

      Text    : constant Text_Access := new String'(Large_Text);
      Made    : Boolean := False;
      Value   : Unbounded_String;
      Failure : Unbounded_String;

   begin
      declare
         task Reader with Storage_Size => Stack_Size;

         task body Reader is
         begin
            declare
               VM : Raven_VM := New_VM (Library_Path => Library_Path);
            begin
               Made := VM.Forms_Abandoned = 0;
               VM.Evaluate_Text ("large text", Text.all);
               VM.Evaluate
                 ("(+ value-1 value-" & Image (Definitions) & ")");
               Value := To_Unbounded_String (VM.Show_Slot (1));
               VM.Close_VM;
            end;
         exception
            when E : others =>
               Failure :=
                 To_Unbounded_String
                   (Ada.Exceptions.Exception_Name (E) & ": "
                    & Ada.Exceptions.Exception_Message (E));
         end Reader;
      begin
         null;
      end;

      Test ("a VM is made in a 256 KB stack, its library read whole",
            Made);
      Test ("a" & Text'Length'Image & "-byte text is read in a 256 KB stack",
            Image (Definitions + 1),
            (if Length (Failure) > 0 then To_String (Failure)
             else To_String (Value)));
   end Run_Tests;

end Raven.Tests.Small_Stack;
