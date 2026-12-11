--  A host with a small stack (#218), as a process on Rose has: 256 KB.
--  It can make a VM, which reads the standard library, and evaluate a
--  large text.  Each source used to be decoded whole, four bytes a
--  character, on the stack, and libraries/raven/base-impl.scm alone
--  took 300 KB of it, so neither was possible.

private package Raven.Tests.Small_Stack is

   procedure Run_Tests;

end Raven.Tests.Small_Stack;
