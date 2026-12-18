package body Raven.Tests.Limits is

   --  (call-host procedure n): apply procedure to n from the host, the
   --  way a host calls back into a program, so that the run it starts
   --  is inside the run that called call-host.

   procedure Call_Host (VM : Raven_VM);

   function Raises_Limit
     (VM         : Raven_VM;
      Expression : String)
      return Boolean;

   Checks  : Natural := 0;
   Stop_At : Natural := 0;

   function Check return Boolean;
   --  A host's check (rose#1579): count the calls, and say to stop at
   --  call Stop_At, or never if it is 0.

   function Raises_Interrupted
     (VM         : Raven_VM;
      Expression : String)
      return Boolean;

   --  Apply count-down to N from the host, as the only run, and say
   --  whether it reached the limit.

   function Count_Down_Stops
     (VM : Raven_VM;
      N  : Integer)
      return Boolean;

   ---------------
   -- Call_Host --
   ---------------

   procedure Call_Host (VM : Raven_VM) is
   begin
      VM.Slot_Apply (1, 1);
   end Call_Host;

   -----------
   -- Check --
   -----------

   function Check return Boolean is
   begin
      Checks := Checks + 1;
      return Stop_At > 0 and then Checks >= Stop_At;
   end Check;

   ----------------------
   -- Count_Down_Stops --
   ----------------------

   function Count_Down_Stops
     (VM : Raven_VM;
      N  : Integer)
      return Boolean
   is
   begin
      VM.Evaluate ("count-down");
      VM.Set_Slot (2, N);
      VM.Slot_Apply (1, 1);
      return False;
   exception
      when Step_Limit_Exceeded =>
         return True;
   end Count_Down_Stops;

   ------------------------
   -- Raises_Interrupted --
   ------------------------

   function Raises_Interrupted
     (VM         : Raven_VM;
      Expression : String)
      return Boolean
   is
   begin
      VM.Evaluate (Expression);
      return False;
   exception
      when Interrupted =>
         return True;
   end Raises_Interrupted;

   ------------------
   -- Raises_Limit --
   ------------------

   function Raises_Limit
     (VM         : Raven_VM;
      Expression : String)
      return Boolean
   is
   begin
      VM.Evaluate (Expression);
      return False;
   exception
      when Step_Limit_Exceeded =>
         return True;
   end Raises_Limit;

   ---------------
   -- Run_Tests --
   ---------------

   procedure Run_Tests is
      VM : Raven_VM := New_VM (Library_Path => Library_Path);
   begin
      VM.Evaluate ("(import (scheme base))");
      VM.Bind_Foreign_Function ("call-host", Call_Host'Access, 2);
      VM.Evaluate
        ("(define (count-down n) (if (= n 0) 0 (count-down (- n 1))))");
      VM.Evaluate ("(define (forever) (forever))");

      --  guard is a macro, and expanding one runs the machine, which
      --  takes more than the limit below: these are read before there
      --  is one, so that the limit is reached in forever.

      VM.Evaluate
        ("(define (guarded-loop) (guard (e (#t 'caught)) (forever)))");
      VM.Evaluate
        ("(define (guarded-error) (guard (e (#t 'caught)) (car 1)))");

      --  No limit, which is the default: a long run finishes, and says
      --  how long it was.

      VM.Evaluate ("(count-down 100000)");
      Test ("no limit by default", VM.Steps_Taken > 100_000);

      --  A run the host starts inside another, through a foreign
      --  function, counts against the one it is inside: with the limit
      --  between what the inner run takes alone and what the whole call
      --  takes, the inner run alone finishes and the call doesn't.

      declare
         Inner, Whole : Natural;
      begin
         Test ("count-down from the host", not Count_Down_Stops (VM, 1000));
         Inner := VM.Steps_Taken;
         VM.Evaluate ("(call-host count-down 1000)");
         Whole := VM.Steps_Taken;
         Test ("a callback's steps are its caller's", Whole > Inner);

         VM.Set_Step_Limit (Inner);
         Test ("the inner run alone is inside the limit",
               not Count_Down_Stops (VM, 1000));
         Test ("with its caller it is past the limit",
               Raises_Limit (VM, "(call-host count-down 1000)"));
      end;

      VM.Set_Step_Limit (10_000);

      Test ("a loop stops at the limit", Raises_Limit (VM, "(forever)"));
      Test ("the limit is where it stops", VM.Steps_Taken = 10_001);

      --  A guard can't catch it, or a program could go on for ever.

      VM.Evaluate ("(guarded-error)");
      Test ("the guard catches an error", "caught", VM.Show_Slot (1));
      Test ("a guard does not catch the limit",
            Raises_Limit (VM, "(guarded-loop)"));

      --  The machine is usable afterwards.

      VM.Evaluate ("(+ 1 2)");
      declare
         Answer : constant Integer := VM.Get_Slot (1);
      begin
         Test ("the machine goes on after the limit", Answer = 3);
      end;

      --  Slot_Apply from the host has the same limit.

      Test ("Slot_Apply stops at the limit", Count_Down_Stops (VM, 100_000));

      VM.Set_Step_Limit (0);
      VM.Evaluate ("(count-down 100000)");
      Test ("0 is no limit again", VM.Steps_Taken > 100_000);

      --  A host's check (rose#1579): it is called after every
      --  Check_Interval instructions, and a run stops when it says so.

      Checks := 0;
      Stop_At := 0;
      VM.Set_Interrupt_Check (Check'Access);
      VM.Evaluate ("(count-down 100000)");
      Test ("a check that says go on doesn't stop a run",
            VM.Steps_Taken > 100_000);
      Test ("the check is called every Check_Interval instructions",
            Checks = VM.Steps_Taken / Check_Interval);

      Checks := 0;
      Stop_At := 3;
      Test ("a check stops a loop", Raises_Interrupted (VM, "(forever)"));
      Test ("it stops at the third check",
            VM.Steps_Taken = 3 * Check_Interval);
      Checks := 0;
      Test ("a guard does not catch it",
            Raises_Interrupted (VM, "(guarded-loop)"));
      Checks := 0;
      Test ("a callback's steps count with its caller's",
            Raises_Interrupted (VM, "(call-host count-down 1000000)"));

      Stop_At := 0;
      VM.Evaluate ("(+ 1 2)");
      declare
         Answer : constant Integer := VM.Get_Slot (1);
      begin
         Test ("the machine goes on after a check stops it", Answer = 3);
      end;

      VM.Set_Interrupt_Check (null);
      Checks := 0;
      VM.Evaluate ("(count-down 100000)");
      Test ("null is no check", Checks = 0);

      VM.Close_VM;
   end Run_Tests;

end Raven.Tests.Limits;
