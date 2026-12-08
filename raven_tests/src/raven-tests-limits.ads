--  The limit on a call (#209): a host that calls into a program on
--  every event, or a REPL whose expression loops, has to get control
--  back, and the limit is how.

private package Raven.Tests.Limits is

   procedure Run_Tests;

end Raven.Tests.Limits;
