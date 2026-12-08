with Ada.Strings.Fixed;
with Ada.Strings.Wide_Wide_Unbounded;

package body Raven.Tests.Text is

   use Ada.Strings.Wide_Wide_Unbounded;

   LF : constant Character := ASCII.LF;

   --  A host that keeps what goes wrong, so a test can say what a
   --  complaint named.

   type Capture is new IO_Interface with
      record
         Failed : Unbounded_Wide_Wide_String;
      end record;

   overriding procedure Put
     (This : in out Capture;
      Ch   : Wide_Wide_Character);

   overriding procedure Put_Error
     (This : in out Capture;
      Ch   : Wide_Wide_Character);

   overriding procedure Get
     (This      : in out Capture;
      Ch        : out Wide_Wide_Character;
      Available : out Boolean);

   Host : aliased Capture;

   function Failed return String
   is (Encode (To_Wide_Wide_String (Host.Failed)));

   --  The value of Expression, written, or what it raised.

   function Value_Of
     (VM         : Raven_VM;
      Expression : String)
      return String;

   ---------
   -- Get --
   ---------

   overriding procedure Get
     (This      : in out Capture;
      Ch        : out Wide_Wide_Character;
      Available : out Boolean)
   is
      pragma Unreferenced (This);
   begin
      Ch := ' ';
      Available := False;
   end Get;

   ---------
   -- Put --
   ---------

   overriding procedure Put
     (This : in out Capture;
      Ch   : Wide_Wide_Character)
   is
   begin
      null;
   end Put;

   ---------------
   -- Put_Error --
   ---------------

   overriding procedure Put_Error
     (This : in out Capture;
      Ch   : Wide_Wide_Character)
   is
   begin
      Append (This.Failed, Ch);
   end Put_Error;

   ---------------
   -- Run_Tests --
   ---------------

   procedure Run_Tests is
      VM : Raven_VM :=
             New_VM (IO           => Host'Access,
                     Library_Path => Raven.Tests.Library_Path);
      Raised : Boolean := False;
   begin
      --  Forms that use what the forms before them define, with a
      --  comment and a form over several lines between them.

      VM.Evaluate_Text
        ("forms",
         "(define a 20)" & LF
         & "; a comment between forms" & LF
         & "(define (twice x)" & LF
         & "  (* 2 x))" & LF
         & "(define b (+ (twice a) 2))" & LF);
      Test ("each form sees the ones before it",
            "42", Value_Of (VM, "b"));
      Test ("and the host sees them all",
            "10", Value_Of (VM, "(twice 5)"));

      VM.Evaluate_Text ("forms", "(define c (twice 4))");
      VM.Set_Slot (1, Integer'(99));
      VM.Evaluate_Text ("forms", "(define d c)");
      Test ("a text with no final line feed, and slot 1 empty after",
            VM.Kind (1) = Nil_Kind);
      Test ("its form ran", "8", Value_Of (VM, "d"));

      VM.Evaluate_Text ("empty", "");
      VM.Evaluate_Text ("blank", "   " & LF & "; only a comment" & LF);
      Test ("an empty text and a blank one", True);

      --  An import, which has to take effect before the next form is
      --  translated.  (scheme cxr) is not in what New_VM imports.

      VM.Evaluate_Text
        ("imports",
         "(import (scheme cxr))" & LF
         & "(define e (cddddr '(1 2 3 4 5)))" & LF);
      Test ("an import takes effect for the form after it",
            "(5)", Value_Of (VM, "e"));

      --  A form that names something undefined is passed over and
      --  counted, and the forms after it are read.

      declare
         Before : constant Natural := VM.Forms_Abandoned;
      begin
         Host.Failed := Null_Unbounded_Wide_Wide_String;
         VM.Evaluate_Text
           ("scripts/keys",
            "(define f 1)" & LF
            & "(no-such-procedure f)" & LF
            & "(define g 2)" & LF);
         Test ("an undefined name is counted as abandoned",
               VM.Forms_Abandoned = Before + 1);
         Test ("the forms after it are read", "2", Value_Of (VM, "g"));
         Test ("the complaint names the text and its line",
               Ada.Strings.Fixed.Index
                 (Failed, "scripts/keys:2: (no-such-procedure ...)") > 0);
      end;

      --  Anything else is raised, and the forms after it are not read.

      begin
         VM.Evaluate_Text
           ("errors",
            "(define h 1)" & LF
            & "(car 1)" & LF
            & "(define i 2)" & LF);
      exception
         when others =>
            Raised := True;
      end;

      Test ("an error is raised", Raised);
      Test ("the forms before it ran", "1", Value_Of (VM, "h"));
      Test ("the forms after it did not",
            "raised", Value_Of (VM, "i"));
      Test ("and the VM goes on", "3", Value_Of (VM, "(+ 1 2)"));

      Close_VM (VM);
   end Run_Tests;

   --------------
   -- Value_Of --
   --------------

   function Value_Of
     (VM         : Raven_VM;
      Expression : String)
      return String
   is
   begin
      VM.Evaluate (Expression);
      return VM.Show_Slot (1);
   exception
      when others =>
         return "raised";
   end Value_Of;

end Raven.Tests.Text;
