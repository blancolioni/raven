with Raven.Containers;
with Raven.Engine;
with Raven.Memory;
with Raven.Objects;

package body Raven.Tests.Memory is

   type Stack_Record is
     new Raven.Containers.Abstraction with
      record
         Top : Object := Raven.Objects.Nil;
      end record;

   overriding procedure Mark
     (This : in out Stack_Record;
      Process : not null access procedure (Value : in out Object));

   type Stack_Reference is access all Stack_Record'Class;

   ----------
   -- Mark --
   ----------

   overriding procedure Mark
     (This : in out Stack_Record;
      Process : not null access procedure (Value : in out Object))
   is
   begin
      Process (This.Top);
   end Mark;

   procedure Test_Timing;

   ---------------
   -- Run_Tests --
   ---------------

   procedure Run_Tests is
      Size : constant Natural := 65536;
      Count : constant Natural := 1000;
      M     : constant Raven.Memory.Reference :=
                Raven.Engine.Create_Memory (Size);
      Stack : constant Stack_Reference := new Stack_Record;
   begin
      M.Add_Container (Stack);

      for I in 1 .. Count loop
         Stack.Top := M.Cons (Raven.Objects.To_Object (I), Stack.Top);
      end loop;

      for I in reverse 1 .. Count loop
         declare
            Cell : constant Raven.Memory.Cell_Type :=
                     M.Get (Raven.Objects.Get_Address (Stack.Top));
         begin
            pragma Assert (Cell.Car = Raven.Objects.To_Object (I),
                           "at" & I'Image & ": Expected"
                           & I'Image & " but found "
                           & Raven.Objects.Image (Cell.Car));
            Stack.Top := Cell.Cdr;
         end;
      end loop;

      Test_Timing;
   end Run_Tests;

   -----------------
   -- Test_Timing --
   -----------------

   procedure Test_Timing is

      --  A small memory, and many more cells than it holds, none of
      --  them kept: it collects again and again.  With timing off,
      --  which is how a memory starts, no collection adds to the time,
      --  because none reads the clock (#212).

      Size  : constant Natural := 1024;
      M     : constant Raven.Memory.Reference :=
                Raven.Engine.Create_Memory (Size);
      Stack : constant Stack_Reference := new Stack_Record;
      Junk  : Object := Raven.Objects.Nil;
   begin
      M.Add_Container (Stack);

      for I in 1 .. 20 * Size loop
         Junk := M.Cons (Raven.Objects.To_Object (I), Raven.Objects.Nil);
      end loop;

      Test ("collections happen in a small memory", M.Collections > 0);
      Test ("collections with timing off take no time",
            M.Collection_Time = 0.0);

      M.Set_Timing (True);
      for I in 1 .. 20 * Size loop
         Junk := M.Cons (Raven.Objects.To_Object (I), Raven.Objects.Nil);
      end loop;

      Test ("timing on is a time, not an error",
            M.Collection_Time >= 0.0);
      pragma Unreferenced (Junk);
   end Test_Timing;

end Raven.Tests.Memory;
