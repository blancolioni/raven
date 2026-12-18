private with Ada.Containers.Doubly_Linked_Lists;

package Raven is

   Version_Major   : constant Natural := 0;
   Version_Minor   : constant Natural := 1;
   Version_Release : constant Natural := 0;
   Version_Name    : constant String := "raven";
   Version_String  : constant String := "raven-0.1.0";

   type User_Data_Interface is interface;
   type User_Data_Reference is access all User_Data_Interface'Class;

   --  A value of the machine's, held without being looked into.  What
   --  it is made of is the encoding's business and is private, but a
   --  host has to be able to keep one: a foreign value that stands
   --  for something of the host's and refers to something of the
   --  program's has nowhere else to put it.
   --
   --  Keeping one is not free.  The collector moves what it copies,
   --  so a value kept anywhere the collector does not walk is wrong
   --  after the next collection.  Foreign_Value_Instance.Mark is how
   --  a foreign value hands over what it keeps.

   type Object is private;

   --  Where a VM writes, where it writes what went wrong, and where
   --  it reads.  A host that embeds raven gives New_VM one of these
   --  to say where each of the three goes; a VM without one uses the
   --  terminal it was started from.
   --
   --  Every operation is abstract rather than a default that does
   --  nothing, because a host that forgets one should be told so
   --  where it is compiled and not by output quietly going nowhere.
   --
   --  There are no files here.  What a VM reads is the library it ships
   --  with, found on a path the host sets, and what the host hands to
   --  Import_Library, so a program reads nothing the host did not
   --  choose.  File ports, and a host's way of refusing them, are #201.

   type IO_Interface is interface;
   type IO_Reference is access all IO_Interface'Class;

   procedure Put
     (This : in out IO_Interface;
      Ch   : Wide_Wide_Character)
   is abstract;

   procedure Put_Error
     (This : in out IO_Interface;
      Ch   : Wide_Wide_Character)
   is abstract;

   --  Available says whether there was a character to be had.  A host
   --  that has none says so rather than waiting: read-char answers
   --  with the end of the port, so a program is never held up by one
   --  of these, and char-ready? is true whichever way it goes.

   procedure Get
     (This      : in out IO_Interface;
      Ch        : out Wide_Wide_Character;
      Available : out Boolean)
   is abstract;

   --  Where a host keeps the scheme library itself (#208), in place of
   --  files: a host with no file system to read the library from, or
   --  one that builds the library into its program so that the two
   --  always match.  A path is what the loader would have opened: a
   --  directory of the library path, "/", and the library's file name,
   --  such as "libraries/scheme/base.scm", or a file a library includes
   --  beside it.  Contents is only asked of a path that Contains has.

   type Library_Source_Interface is interface;
   type Library_Source_Reference is
     access all Library_Source_Interface'Class;

   function Contains
     (This : Library_Source_Interface;
      Path : String)
      return Boolean
      is abstract;

   function Contents
     (This : Library_Source_Interface;
      Path : String)
      return String
      is abstract;

   type Raven_VM is tagged private;

   --  How many cells a VM's heap has.  The collector copies what is
   --  live into the other half of it, so a program has half of these
   --  to itself: the default gives it 32,768, which is 512 KB of heap
   --  all told at eight bytes a cell.
   --
   --  A host says how large a heap it can give, less than the default
   --  or more.  The standard library is loaded into it before anything
   --  else and stays live, so it is the floor under anything useful.

   Default_Heap_Size : constant := 65_536;

   --  Library_Path is where the scheme library this VM is built with
   --  is read from, and the first place (import ...) looks.  Empty is
   --  the one installed beside the executable, which is what a program
   --  that ships with raven wants; a host that keeps the library
   --  somewhere of its own says where.  A raven built without Alire
   --  (RAVEN_HOST=minimal, #208) has no installation to find, so its
   --  host always says where.

   --  IO is the host of this VM: where it writes, where it writes
   --  what went wrong, and where it reads.  Null is the terminal.
   --
   --  Library_Source, if there is one, is where every library and every
   --  file a library includes is read from, and the file system is not
   --  asked.  Library_Path then names directories of its paths.  It is
   --  the host's, and must last as long as the VM.

   function New_VM
     (IO            : IO_Reference := null;
      User_Data     : access User_Data_Interface'Class := null;
      Configuration : String := "";
      Library_Path   : String := "";
      Heap_Size      : Positive := Default_Heap_Size;
      Library_Source : Library_Source_Reference := null)
      return Raven_VM;

   procedure Close_VM (This : in out Raven_VM);

   function User_Data
     (This : Raven_VM)
      return User_Data_Reference;

   --  How many forms this VM has abandoned: read, and then given up
   --  on part way through, because the form named something undefined,
   --  the translator refused it, or the file it was in stopped being
   --  read.  A bad form does not stop the file it is in, and this is how
   --  a caller finds out that one was given up on.
   --
   --  It only ever goes up, so a caller that wants to know whether
   --  some particular thing was read whole reads this before and
   --  after and compares.

   function Forms_Abandoned (This : Raven_VM) return Natural;

   --  A whole line of complaint, written where this VM's host said
   --  errors go, which is where the loader, the translator and the
   --  reader write theirs.

   procedure Write_Error
     (This    : Raven_VM'Class;
      Message : String);

   type Handle is private;

   function Is_Null (This : Handle) return Boolean;

   --  Giving a handle back.  A handle keeps what it names alive, and
   --  every collection walks every handle there is, until it is
   --  released.
   --
   --  The one released is left null, which Is_Null answers for.  A
   --  copy of it taken beforehand is not, and using one of those is
   --  the same fault as using anything else that has been given back.
   --
   --  One handle per call and one release each: asking twice for a
   --  handle on the same object gives two, and both want releasing.

   procedure Release
     (This  : Raven_VM;
      Value : in out Handle);

   function Bind_Name
     (This : Raven_VM;
      Name : String)
      return Handle;

   type Slot_Index is range 1 .. 16;

   --  What is in a slot, so that a host can find out before it asks.
   --  Every one of the getters below but the boolean one is wrong to
   --  call on the wrong kind of value, and this says which is right.
   --
   --  A string is a foreign value rather than one of the machine's,
   --  and says so, because a host that is handed one almost always
   --  wants its characters.  Any other foreign value says Foreign_Kind
   --  and wants To_Foreign_Value.
   --
   --  Integer_Kind is a fixnum and Float_Kind an immediate float.
   --  Other_Kind is everything else: a bignum, a rational or a boxed
   --  double; a record, several values or a continuation; and what a
   --  program cannot hold, such as an instruction.  It is here so that
   --  this is a total answer rather than an error of its own.

   type Value_Kind is
     (Nil_Kind,
      Boolean_Kind,
      Integer_Kind,
      Float_Kind,
      Character_Kind,
      Symbol_Kind,
      String_Kind,
      Pair_Kind,
      Vector_Kind,
      Bytevector_Kind,
      Procedure_Kind,
      Eof_Kind,
      Foreign_Kind,
      Other_Kind);

   function Kind
     (This  : Raven_VM;
      Index : Slot_Index)
      return Value_Kind;

   --  What the value in a slot would be written as, whatever kind it
   --  is.  Readable says which of the two renderings is wanted, the
   --  way write and display differ.  Get_Slot returning a String is
   --  for a string, and refuses anything else.

   function Show_Slot
     (This     : Raven_VM;
      Index    : Slot_Index;
      Readable : Boolean := True)
      return String;

   function Get_Slot
     (This  : Raven_VM;
      Index : Slot_Index)
      return Boolean;

   function Get_Slot
     (This  : Raven_VM;
      Index : Slot_Index)
      return Integer;

   --  It is an error to ask for a string from a slot that does not
   --  hold one.  Ask Kind first.

   function Get_Slot
     (This  : Raven_VM;
      Index : Slot_Index)
      return String;

   function Get_Slot
     (This  : Raven_VM;
      Index : Slot_Index)
      return Handle;

   procedure Set_Slot_Nil
     (This  : Raven_VM;
      Index : Slot_Index);

   procedure Set_Slot
     (This  : Raven_VM;
      Index : Slot_Index;
      Value : Boolean);

   procedure Set_Slot
     (This  : Raven_VM;
      Index : Slot_Index;
      Value : Integer);

   --  A string, which is what Get_Slot of one answers with.
   --  Set_Slot_Symbol makes a symbol of a name.

   procedure Set_Slot
     (This  : Raven_VM;
      Index : Slot_Index;
      Value : String);

   procedure Set_Slot
     (This  : Raven_VM;
      Index : Slot_Index;
      Value : Handle);

   --  And the same for an object, which is the whole of a value
   --  rather than one of the kinds above.  These are what a foreign
   --  value that holds something of the program's is written with: it
   --  takes one out of a slot, keeps it, hands it to Mark when the
   --  collector asks, and puts it back in a slot to answer with.
   --
   --  An object is only safe where the collector can find it: in a
   --  slot, or inside something whose Mark hands it over.  Kept in an
   --  Ada variable across anything that might allocate, it is wrong
   --  by the next collection and says nothing about it.  A handle is
   --  the answer where that is not good enough -- it is a root in its
   --  own right, and costs an entry in a table and a release.

   function Get_Slot
     (This  : Raven_VM'Class;
      Index : Slot_Index)
      return Object;

   procedure Set_Slot
     (This  : Raven_VM'Class;
      Index : Slot_Index;
      Value : Object);

   procedure Slot_Cons
     (This     : Raven_VM;
      Index    : Slot_Index;
      Car_Slot : Slot_Index);

   --  The kinds a slot could carry in neither direction: a float, a
   --  character, and a symbol, which is a name rather than a string
   --  and says so.
   --
   --  Each of these is wrong to call on the wrong kind and says so.
   --  Kind is how a host finds out first.

   function Get_Slot
     (This  : Raven_VM;
      Index : Slot_Index)
      return Float;

   function Get_Slot
     (This  : Raven_VM;
      Index : Slot_Index)
      return Wide_Wide_Character;

   procedure Set_Slot
     (This  : Raven_VM;
      Index : Slot_Index;
      Value : Float);

   procedure Set_Slot
     (This  : Raven_VM;
      Index : Slot_Index;
      Value : Wide_Wide_Character);

   function Symbol_Name
     (This  : Raven_VM;
      Index : Slot_Index)
      return String;

   procedure Set_Slot_Symbol
     (This  : Raven_VM;
      Index : Slot_Index;
      Name  : String);

   --  Taking a pair apart, and changing one.  Into may be Index, which
   --  is how a list is walked.

   procedure Slot_Car
     (This  : Raven_VM;
      Index : Slot_Index;
      Into  : Slot_Index);

   procedure Slot_Cdr
     (This  : Raven_VM;
      Index : Slot_Index;
      Into  : Slot_Index);

   procedure Slot_Set_Car
     (This  : Raven_VM;
      Index : Slot_Index;
      From  : Slot_Index);

   procedure Slot_Set_Cdr
     (This  : Raven_VM;
      Index : Slot_Index;
      From  : Slot_Index);

   --  Vectors.  Making one may collect, so it is made into a slot
   --  rather than handed back, and what goes in it comes from a slot
   --  for the same reason.

   procedure Slot_New_Vector
     (This   : Raven_VM;
      Index  : Slot_Index;
      Length : Natural);

   function Slot_Vector_Length
     (This  : Raven_VM;
      Index : Slot_Index)
      return Natural;

   procedure Slot_Vector_Element
     (This     : Raven_VM;
      Index    : Slot_Index;
      At_Index : Natural;
      Into     : Slot_Index);

   procedure Slot_Set_Vector_Element
     (This     : Raven_VM;
      Index    : Slot_Index;
      At_Index : Natural;
      From     : Slot_Index);

   --  Calling a procedure the host has been handed: the procedure in
   --  Index, its arguments in the Count slots after it, and the answer
   --  left in Index.  It is how a host calls back into a program -- a
   --  comparator, a handler, anything where the program decides and
   --  the host asks -- and it may be called from inside a foreign
   --  function as well as from outside the machine.
   --
   --  The machine runs again to do it, and three things follow.
   --
   --  Every slot but Index is as it was afterwards, arguments included,
   --  whatever the procedure did with the slots while it ran.
   --
   --  It may collect, which moves every object.  One the host holds in
   --  an Ada variable across the call is left naming a place the object
   --  has moved from; hold it in a slot or a handle instead.
   --
   --  What goes wrong inside it is raised out of it, as it would be out
   --  of Evaluate, and the machine is put back first: a foreign function
   --  that handles the exception finds the program it was called from
   --  as it left it, and can go on.

   procedure Slot_Apply
     (This  : Raven_VM;
      Index : Slot_Index;
      Count : Natural)
     with Pre => Natural (Index) + Count <= Natural (Slot_Index'Last);

   --  A limit on how long a call may run (#209), for a host that must
   --  get control back: one that calls a program on every event, or a
   --  REPL whose expression loops.
   --
   --  The limit is a number of the machine's instructions, not a time,
   --  so it gives the same answer on every host and needs no clock.  It
   --  is on each run of the machine that the host starts: Evaluate's
   --  run of an expression, each macro expansion while it is read, and
   --  Slot_Apply.  A run that a foreign function starts inside another,
   --  with Slot_Apply, counts against the one it is inside.
   --
   --  At the limit, Step_Limit_Exceeded is raised out of the call, and
   --  the machine is put back as for any other error.  A program can't
   --  catch it: neither guard nor with-exception-handler sees it.
   --
   --  0, the default, is no limit.  Steps_Taken is what the last run
   --  took, so that a host can choose a limit.

   Step_Limit_Exceeded : exception;

   procedure Set_Step_Limit
     (This  : Raven_VM;
      Limit : Natural);

   function Steps_Taken (This : Raven_VM) return Natural;

   --  A host's check, for a run that has to stop when something outside
   --  the machine says so, such as Ctrl-C at a REPL (rose#1579).  The
   --  machine calls it after every Check_Interval instructions of a run,
   --  and when it returns True, Interrupted is raised out of the call,
   --  and the machine is put back as for Step_Limit_Exceeded.  A program
   --  can't catch it either.  A run that a foreign function starts inside
   --  another counts with the one it is inside, as for the limit.
   --
   --  null, the default, is no check.  The check is a host's, so it
   --  mustn't run the machine.

   type Interrupt_Check is access function return Boolean;

   Check_Interval : constant := 4096;

   Interrupted : exception;

   procedure Set_Interrupt_Check
     (This  : Raven_VM;
      Check : Interrupt_Check);

   --  Every name a form given to Evaluate can write: what has been
   --  defined at the top level, the macros defined there, and what the
   --  libraries imported there give, for a host that completes a name
   --  as it is typed.  A name that comes by more than one way is given
   --  once for each, in no order.

   procedure Iterate_Names
     (This    : Raven_VM;
      Process : not null access procedure (Name : String));

   --  Bytevectors, whose elements are bytes rather than values and so
   --  need no slot to travel in.

   procedure Slot_New_Bytevector
     (This   : Raven_VM;
      Index  : Slot_Index;
      Length : Natural);

   function Slot_Bytevector_Length
     (This  : Raven_VM;
      Index : Slot_Index)
      return Natural;

   function Slot_Bytevector_Element
     (This     : Raven_VM;
      Index    : Slot_Index;
      At_Index : Natural)
      return Natural;

   procedure Slot_Set_Bytevector_Element
     (This     : Raven_VM;
      Index    : Slot_Index;
      At_Index : Natural;
      Value    : Natural);

   --  equal?, which walks what it is given.  The = that Ada gives the
   --  private type Object is eq?, by which two lists of the same
   --  numbers are two lists.

   function Slot_Equal
     (This         : Raven_VM;
      Left, Right  : Slot_Index)
      return Boolean;

   procedure Evaluate
     (This       : Raven_VM;
      Expression : String);

   procedure Evaluate
     (This  : Raven_VM;
      Value : Handle);

   --  Every form of a program's text, one after another, as the forms
   --  of a file are read: each is translated where the host's own
   --  forms are, so what one defines the next can use, and so can the
   --  host.  An import takes effect before the form after it.  A host
   --  that keeps a program's text itself, with no file to read it
   --  from, hands it over here, where Evaluate would take only the
   --  first of its forms.
   --
   --  Name is what the text is called where something goes wrong: a
   --  complaint names it and the line, as it names a file's path.  An
   --  include in a define-library among the forms is looked for beside
   --  Name, as it would be beside a file of that path.
   --
   --  A form that names something undefined, or that the translator
   --  refuses, is reported, counted in Forms_Abandoned, and passed
   --  over, and the forms after it are read.  Anything else a form
   --  raises is raised from here, as it would be from Evaluate, and
   --  the forms after it are not read.  Slot 1 is left empty: the
   --  forms' values are not kept.

   procedure Evaluate_Text
     (This : Raven_VM;
      Name : String;
      Text : String);

   type Foreign_Value_Instance is abstract tagged private;

   --  What a foreign value looks like written so that it can be read
   --  back, and what it looks like for a person to read.  They are the
   --  same thing unless the kind of value has quotation marks or
   --  escapes that are only there for the reader, which is why Display
   --  has an answer of its own to give and Show does not.
   --
   --  Show_Object is how an object the value holds is shown: written by
   --  Show and displayed by Display, as the machine would show it in the
   --  same place.  It is the one thing either needs of the machine, and
   --  all it is given -- as Mark is given Process -- so neither can make
   --  anything or run anything while a message is being put together.

   function Show
     (This        : Foreign_Value_Instance;
      Show_Object : not null access function (X : Object) return String)
      return String
      is abstract;

   function Display
     (This        : Foreign_Value_Instance;
      Show_Object : not null access function (X : Object) return String)
      return String;

   --  What this value holds that the collector must know about.
   --  Process is called with each object in it, and may replace it:
   --  the collector moves what it copies, so a value that keeps an
   --  object and does not hand it over here has it collected while it
   --  is still named, and left pointing into the half of the heap
   --  that was abandoned even when something else kept it alive.
   --
   --  Null for a value holding nothing of the machine's, which is
   --  every one raven has of its own.

   procedure Mark
     (This    : in out Foreign_Value_Instance;
      Process : not null access procedure (Value : in out Object))
   is null;

   --  Told when the collector has given this value up, so that
   --  whatever it stood for can be given back.
   --
   --  No VM: a collection is under way when this is called, and that
   --  is not the moment to call back into the machine.  So a value
   --  that keeps a handle cannot release it here, which is a reason
   --  to keep objects and a Mark rather than handles.  Wren's
   --  finalize has the same shape for the same reason.

   procedure Free (This : in out Foreign_Value_Instance) is null;

   --  Whether two values of the same kind are equal?.  Equal_Object is
   --  equal? on the objects they hold, so a value holding a pair is equal
   --  to one holding an equal pair rather than only to one holding the
   --  same pair, and equal? walks a structure with a foreign value in it
   --  all the way down.

   function Equal
     (This         : Foreign_Value_Instance;
      To           : Foreign_Value_Instance;
      Equal_Object : not null access function (X, Y : Object) return Boolean)
      return Boolean
      is abstract;

   --  Making an object of a foreign value, and getting the value back
   --  from one.  To_Foreign_Value answers with a copy.

   function Create_Foreign_Value
     (This  : Raven_VM'Class;
      Value : Foreign_Value_Instance'Class)
      return Object;

   function To_Foreign_Value
     (This  : Raven_VM'Class;
      Value : Object)
      return Foreign_Value_Instance'Class;

   --  The same value without the copy, for a look at part of a large
   --  one.  Process must not make anything while it runs: nothing that
   --  allocates, collects, or makes another foreign value.

   procedure Query_Foreign_Value
     (This    : Raven_VM'Class;
      Value   : Object;
      Process : not null access
        procedure (Item : Foreign_Value_Instance'Class));

   --  Changing a value where it is: Update changes what it holds,
   --  under the same rule as Query, and Replace puts another value of
   --  the same kind in its place.  Every object that is the
   --  value sees the change, because they are all the one value.

   procedure Update_Foreign_Value
     (This    : Raven_VM'Class;
      Value   : Object;
      Process : not null access
        procedure (Item : in out Foreign_Value_Instance'Class));

   procedure Replace_Foreign_Value
     (This      : Raven_VM'Class;
      Value     : Object;
      New_Value : Foreign_Value_Instance'Class);

   type Foreign_Function_Handler is access
     procedure (VM : Raven_VM);

   procedure Bind_Foreign_Function
     (This           : Raven_VM;
      Name           : String;
      Handler        : Foreign_Function_Handler;
      Argument_Count : Natural);

   procedure Set_Parameter
     (This  : Raven_VM;
      Name  : String;
      Value : String);

   --  Where (import (scheme base)) looks for a library: the directory
   --  a name is taken as a path below.  The standard library's own
   --  directory is on the path already.

   procedure Add_Library_Path
     (This : Raven_VM;
      Path : String);

   procedure Report_State (This : Raven_VM);

   --  Whether the collector times itself, which Report_State then
   --  reports.  Off by default: with it off, nothing in the VM reads
   --  Ada.Calendar.Clock, so a host that has no clock, or where reading
   --  one is costly, can run a VM without one.

   procedure Set_Timing
     (This    : Raven_VM;
      Enabled : Boolean);

private

   --  An object is a tagged word, and the tag is two bits: three types
   --  and an escape.  The three are the ones that want a payload wider
   --  than the escape leaves -- an integer, which is the range; a
   --  float, which is an immediate and needs every bit there is; and a
   --  pair, whose payload is the ceiling on the heap.  Everything else
   --  is reached through the escape, with six more bits of tag above
   --  it and twenty four of payload below.
   --
   --  Asking about an extended type costs what asking about a primary
   --  one costs, because the whole eight bit pattern is a constant: a
   --  mask and a compare either way, and one shift to get the payload
   --  out.  So what a primary slot buys is width and not speed, which
   --  is why the three that have one are the three that need it.

   Object_Size           : constant := 32;
   Object_Tag_Bits       : constant := 2;
   Object_Payload_Bits   : constant := Object_Size - Object_Tag_Bits;

   Extended_Tag_Bits     : constant := 6;
   Full_Tag_Bits         : constant := Object_Tag_Bits + Extended_Tag_Bits;
   Extended_Payload_Bits : constant := Object_Size - Full_Tag_Bits;

   --  Completing the private type above.  A child of Raven sees this
   --  and works with the bits; anything outside holds it and hands it
   --  to Mark.

   type Object is mod 2 ** Object_Size;

   --  A pair is a primary type, so an address is as wide as a payload
   --  and the heap's ceiling is not the encoding's business.

   type Address_Type is mod 2 ** Object_Payload_Bits;

   package Object_Lists is
     new Ada.Containers.Doubly_Linked_Lists (Object);

   type Object_Array is array (Positive range <>) of Object;

   type Handle is
      record
         Position : Object_Lists.Cursor := Object_Lists.No_Element;
      end record;

   function Is_Null (This : Handle) return Boolean
   is (not Object_Lists.Has_Element (This.Position));

   type Raven_VM_Record;

   type Raven_VM_Access is access Raven_VM_Record;

   type Raven_VM is tagged
      record
         Data : Raven_VM_Access;
      end record;

   function New_Symbol
     (This   : Raven_VM'Class;
      Prefix : String)
      return Object;

   function Car (This : Raven_VM'Class;
                 Pair : Object)
                 return Object;

   function Cdr (This : Raven_VM'Class;
                 Pair : Object)
                 return Object;

   --  Writing a cell, as RAP and set! on an argument do.  Nothing is
   --  asked of what is replaced.

   procedure Set_Car (This  : Raven_VM'Class;
                      Pair  : Object;
                      Value : Object);

   procedure Set_Cdr (This  : Raven_VM'Class;
                      Pair  : Object;
                      Value : Object);

   --  The symbol this name reads as.  Not New_Symbol, which mints one
   --  that no name reads as: two calls of this with the same name give
   --  the same symbol, which is the whole of what string->symbol
   --  promises.

   function To_Symbol
     (This : Raven_VM'Class;
      Name : String)
      return Object;

   --  A vector of this many elements, every one of them nil, and the
   --  three things that can be asked of one.  Making one may collect,
   --  so whatever is to go in it belongs in a slot until it is made.

   function New_Vector
     (This   : Raven_VM'Class;
      Length : Natural)
      return Object;

   --  What the host reads, a character at a time, and whether there
   --  was one.

   procedure Read_Character
     (This      : Raven_VM'Class;
      Ch        : out Wide_Wide_Character;
      Available : out Boolean);

   procedure Write_Character
     (This   : Raven_VM'Class;
      Ch     : Wide_Wide_Character;
      Errors : Boolean);

   function New_Bytevector
     (This   : Raven_VM'Class;
      Length : Natural)
      return Object;

   --  A bignum's block and its sign, for Raven.Numbers, which is the one
   --  thing that makes or reads one.

   function New_Bignum
     (This     : Raven_VM'Class;
      Length   : Natural;
      Negative : Boolean)
      return Object;

   function Is_Negative
     (This : Raven_VM'Class;
      X    : Object)
      return Boolean;

   function New_Flonum
     (This  : Raven_VM'Class;
      Value : Long_Float)
      return Object;

   function Flonum_Value
     (This : Raven_VM'Class;
      X    : Object)
      return Long_Float;

   --  An exact rational's cell, and its two halves.  New_Ratnum is a
   --  cons, which keeps both its arguments across the collection it may
   --  make.

   function New_Ratnum
     (This        : Raven_VM'Class;
      Numerator   : Object;
      Denominator : Object)
      return Object;

   function Ratnum_Numerator
     (This : Raven_VM'Class;
      X    : Object)
      return Object;

   --  Several values, from the list of them.  A cons, which keeps the
   --  list across the collection it may make.

   function New_Values
     (This : Raven_VM'Class;
      List : Object)
      return Object;

   function Values_Of
     (This : Raven_VM'Class;
      X    : Object)
      return Object;

   function Ratnum_Denominator
     (This : Raven_VM'Class;
      X    : Object)
      return Object;

   --  An object kept on the machine's stack, which the collector walks,
   --  across something that may collect, and taken back afterwards --
   --  where it may no longer be where it was.  They go in pairs, and in
   --  order.

   procedure Hold_Object
     (This  : Raven_VM'Class;
      Value : Object);

   function Release_Object (This : Raven_VM'Class) return Object;

   function Vector_Length
     (This : Raven_VM'Class;
      V    : Object)
      return Natural;

   function Vector_Element
     (This  : Raven_VM'Class;
      V     : Object;
      Index : Natural)
      return Object;

   procedure Set_Vector_Element
     (This  : Raven_VM'Class;
      V     : Object;
      Index : Natural;
      Value : Object);

   --  Table_Id is the value's id, set by the memory that holds it, so
   --  that the collector can sweep the values there are and still know
   --  which id each gives back.  It is a Natural rather than the id
   --  type because that belongs to Raven.Objects, which is below here.

   type Foreign_Value_Instance is abstract tagged
      record
         Marked   : Boolean := False;
         Table_Id : Natural := 0;
      end record;

   --  Readable says which of the two is wanted: what the reader could
   --  read back, or what a person reads.  It is the first by default,
   --  because every caller but display wants a thing it can quote in a
   --  message about what went wrong.  A pair or vector the value runs
   --  back into is written with a datum label either way; Shared labels
   --  every one reached more than once, as write-shared does.

   function Display
     (This     : Raven_VM'Class;
      Value    : Object;
      Readable : Boolean := True;
      Shared   : Boolean := False)
      return Wide_Wide_String;

   function Equal
     (This : Raven_VM'Class;
      X, Y : Object)
      return Boolean;

   --  Where the installed scheme library is, or "" in a raven built
   --  without Alire (#208).

   function Standard_Library_Path return String;

   --  Load a scheme source file as a library of this name, and import
   --  it into the library the host's own forms are translated in.  The
   --  file is read whether or not a library of the name is loaded, so
   --  this is also how a library is loaded again over itself.  New_VM
   --  imports the standard library itself; this is for libraries that
   --  are not part of it, such as the scheme test suite, which belongs
   --  to the test harness rather than to every VM.

   procedure Import_Library
     (This : Raven_VM'Class;
      Name : String;
      Path : String);

   function Encode (T : Wide_Wide_String) return String;
   function Decode (S : String) return Wide_Wide_String;

end Raven;
