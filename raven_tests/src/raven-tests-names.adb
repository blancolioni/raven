with Ada.Containers.Indefinite_Ordered_Sets;

package body Raven.Tests.Names is

   --  Iterate_Names, which a host completes names from: what is defined
   --  at the top level, the macros there, and what the imports give,
   --  all of a plain import and only what an import set names.

   package Name_Sets is
     new Ada.Containers.Indefinite_Ordered_Sets (String);

   function Names_Of (VM : Raven_VM) return Name_Sets.Set;
   --  The names Iterate_Names gives, once each.

   --------------
   -- Names_Of --
   --------------

   function Names_Of (VM : Raven_VM) return Name_Sets.Set is
      Result : Name_Sets.Set;

      procedure Add (Name : String);

      ---------
      -- Add --
      ---------

      procedure Add (Name : String) is
      begin
         Result.Include (Name);
      end Add;

   begin
      VM.Iterate_Names (Add'Access);
      return Result;
   end Names_Of;

   ---------------
   -- Run_Tests --
   ---------------

   procedure Run_Tests is
      VM : Raven_VM := New_VM (Library_Path => Library_Path);
   begin
      VM.Evaluate ("(define names-test-value 1)");
      VM.Evaluate ("(define (names-test-procedure) 2)");
      VM.Evaluate
        ("(define-syntax names-test-macro"
         & " (syntax-rules () ((_) 3)))");
      VM.Evaluate ("(import (scheme base))");
      VM.Evaluate ("(import (only (scheme cxr) caddar))");

      declare
         Names : constant Name_Sets.Set := Names_Of (VM);
      begin
         Test ("a value defined at the top level is named",
               Names.Contains ("names-test-value"));
         Test ("a procedure defined at the top level is named",
               Names.Contains ("names-test-procedure"));
         Test ("a macro defined at the top level is named",
               Names.Contains ("names-test-macro"));
         Test ("a plain import gives its procedures",
               Names.Contains ("string-append"));
         Test ("a plain import gives its macros",
               Names.Contains ("when"));
         Test ("an import set gives what it names",
               Names.Contains ("caddar"));
         Test ("an import set gives only what it names",
               not Names.Contains ("cdddar"));
         Test ("a name nothing binds isn't named",
               not Names.Contains ("names-test-undefined"));
      end;

      VM.Close_VM;
   end Run_Tests;

end Raven.Tests.Names;
