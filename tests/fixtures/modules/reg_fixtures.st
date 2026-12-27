"-- tests/fixtures/modules/reg_fixtures.st: proto_db's registry fixture modules of the install tests --

proto_db v2.0.0rc6 tests/unit/registry_modules/reg7_*.py and reg8_*.py, in the Smalltalk module spelling (S1,
decision P2-1): the plain registry modules (no semantic declaration) of rc6's install tests
(test_registry_roots.py, test_base_module.py, test_precondition_roots.py, test_registry_install_concurrency.py,
test_registry_database.py and test_semantic_catalog_store.py). A test fixture, not shipped: no file of src/ imports
it. The unit tests import it as '../fixtures/modules/reg_fixtures'; tests/interop/st_install_to_py.sh puts
tests/fixtures/modules on STPATH and rc6 imports the Python modules of the same names from its tests tree.

  reg7_base      reg7.Partner: kind 'partner'
  reg7_contacts  depends on reg7_base; reg7.Partner: channel 'email'; reg7.Contact (parents reg7.Partner): role
                 'contact'
  reg7_crm       depends on reg7_contacts; reg7.Lead (parents reg7.Contact): stage 'new'
  reg7_a .. d    reg7.Only_<x>: origin 'reg7_<x>'; reg7.Shared: seen_<x> true
  reg7_cyc_x     reg7.X (parents reg7.Y): side 'x'
  reg7_cyc_y     reg7.Y (parents reg7.X): side 'y' (each alone builds; together their parents form a cycle)
  reg7_y         reg7.Y_only: v 1
  reg8_base      reg8.Thing: kind 'thing', greet answering 'base'
  reg8_extra     depends on reg8_base; reg8.Thing: greet answering 'extra+' , the inherited greet
  reg8_other     reg8.Thing: greet answering 'other'"

Import from: 'protobase'.

"=== reg7 ==="
PBModule subclass: #Reg7BaseModule.
Reg7BaseModule class >> moduleName ^ 'reg7_base'.
Reg7BaseModule class >> depends ^ #().
Reg7BaseModule class >> extensions ^ { Reg7BasePartner }.
PBExtension subclass: #Reg7BasePartner.
Reg7BasePartner class >> extends ^ 'reg7.Partner'.
Reg7BasePartner class >> kind ^ 'partner'.

PBModule subclass: #Reg7ContactsModule.
Reg7ContactsModule class >> moduleName ^ 'reg7_contacts'.
Reg7ContactsModule class >> depends ^ #('reg7_base').
Reg7ContactsModule class >> extensions ^ { Reg7ContactsPartner. Reg7ContactsContact }.
PBExtension subclass: #Reg7ContactsPartner.
Reg7ContactsPartner class >> extends ^ 'reg7.Partner'.
Reg7ContactsPartner class >> channel ^ 'email'.
PBExtension subclass: #Reg7ContactsContact.
Reg7ContactsContact class >> extends ^ 'reg7.Contact'.
Reg7ContactsContact class >> parents ^ #('reg7.Partner').
Reg7ContactsContact class >> role ^ 'contact'.

PBModule subclass: #Reg7CrmModule.
Reg7CrmModule class >> moduleName ^ 'reg7_crm'.
Reg7CrmModule class >> depends ^ #('reg7_contacts').
Reg7CrmModule class >> extensions ^ { Reg7CrmLead }.
PBExtension subclass: #Reg7CrmLead.
Reg7CrmLead class >> extends ^ 'reg7.Lead'.
Reg7CrmLead class >> parents ^ #('reg7.Contact').
Reg7CrmLead class >> stage ^ 'new'.

PBModule subclass: #Reg7AModule.
Reg7AModule class >> moduleName ^ 'reg7_a'.
Reg7AModule class >> depends ^ #().
Reg7AModule class >> extensions ^ { Reg7AOnly. Reg7AShared }.
PBExtension subclass: #Reg7AOnly.
Reg7AOnly class >> extends ^ 'reg7.Only_a'.
Reg7AOnly class >> origin ^ 'reg7_a'.
PBExtension subclass: #Reg7AShared.
Reg7AShared class >> extends ^ 'reg7.Shared'.
Reg7AShared class >> seen_a ^ true.

PBModule subclass: #Reg7BModule.
Reg7BModule class >> moduleName ^ 'reg7_b'.
Reg7BModule class >> depends ^ #().
Reg7BModule class >> extensions ^ { Reg7BOnly. Reg7BShared }.
PBExtension subclass: #Reg7BOnly.
Reg7BOnly class >> extends ^ 'reg7.Only_b'.
Reg7BOnly class >> origin ^ 'reg7_b'.
PBExtension subclass: #Reg7BShared.
Reg7BShared class >> extends ^ 'reg7.Shared'.
Reg7BShared class >> seen_b ^ true.

PBModule subclass: #Reg7CModule.
Reg7CModule class >> moduleName ^ 'reg7_c'.
Reg7CModule class >> depends ^ #().
Reg7CModule class >> extensions ^ { Reg7COnly. Reg7CShared }.
PBExtension subclass: #Reg7COnly.
Reg7COnly class >> extends ^ 'reg7.Only_c'.
Reg7COnly class >> origin ^ 'reg7_c'.
PBExtension subclass: #Reg7CShared.
Reg7CShared class >> extends ^ 'reg7.Shared'.
Reg7CShared class >> seen_c ^ true.

PBModule subclass: #Reg7DModule.
Reg7DModule class >> moduleName ^ 'reg7_d'.
Reg7DModule class >> depends ^ #().
Reg7DModule class >> extensions ^ { Reg7DOnly. Reg7DShared }.
PBExtension subclass: #Reg7DOnly.
Reg7DOnly class >> extends ^ 'reg7.Only_d'.
Reg7DOnly class >> origin ^ 'reg7_d'.
PBExtension subclass: #Reg7DShared.
Reg7DShared class >> extends ^ 'reg7.Shared'.
Reg7DShared class >> seen_d ^ true.

PBModule subclass: #Reg7CycXModule.
Reg7CycXModule class >> moduleName ^ 'reg7_cyc_x'.
Reg7CycXModule class >> depends ^ #().
Reg7CycXModule class >> extensions ^ { Reg7CycX }.
PBExtension subclass: #Reg7CycX.
Reg7CycX class >> extends ^ 'reg7.X'.
Reg7CycX class >> parents ^ #('reg7.Y').
Reg7CycX class >> side ^ 'x'.

PBModule subclass: #Reg7CycYModule.
Reg7CycYModule class >> moduleName ^ 'reg7_cyc_y'.
Reg7CycYModule class >> depends ^ #().
Reg7CycYModule class >> extensions ^ { Reg7CycY }.
PBExtension subclass: #Reg7CycY.
Reg7CycY class >> extends ^ 'reg7.Y'.
Reg7CycY class >> parents ^ #('reg7.X').
Reg7CycY class >> side ^ 'y'.

PBModule subclass: #Reg7YModule.
Reg7YModule class >> moduleName ^ 'reg7_y'.
Reg7YModule class >> depends ^ #().
Reg7YModule class >> extensions ^ { Reg7YOnly }.
PBExtension subclass: #Reg7YOnly.
Reg7YOnly class >> extends ^ 'reg7.Y_only'.
Reg7YOnly class >> v ^ 1.

"=== reg8 ==="
PBModule subclass: #Reg8BaseModule.
Reg8BaseModule class >> moduleName ^ 'reg8_base'.
Reg8BaseModule class >> depends ^ #().
Reg8BaseModule class >> extensions ^ { Reg8BaseThing }.
PBExtension subclass: #Reg8BaseThing.
Reg8BaseThing class >> extends ^ 'reg8.Thing'.
Reg8BaseThing class >> kind ^ 'thing'.
Reg8BaseThing class >> greet ^ [:this | 'base'].

PBModule subclass: #Reg8ExtraModule.
Reg8ExtraModule class >> moduleName ^ 'reg8_extra'.
Reg8ExtraModule class >> depends ^ #('reg8_base').
Reg8ExtraModule class >> extensions ^ { Reg8ExtraThing }.
PBExtension subclass: #Reg8ExtraThing.
Reg8ExtraThing class >> extends ^ 'reg8.Thing'.
Reg8ExtraThing class >> greet ^ [:this | 'extra+' , this inherited greet].

PBModule subclass: #Reg8OtherModule.
Reg8OtherModule class >> moduleName ^ 'reg8_other'.
Reg8OtherModule class >> depends ^ #().
Reg8OtherModule class >> extensions ^ { Reg8OtherThing }.
PBExtension subclass: #Reg8OtherThing.
Reg8OtherThing class >> extends ^ 'reg8.Thing'.
Reg8OtherThing class >> greet ^ [:this | 'other'].

"The module classes of the fixtures (a test passes them to PBObjectSpace storage:modules:, with PBBaseModule)."
Object subclass: #RegFixtures.
RegFixtures class >> reg7
  ^ { Reg7BaseModule. Reg7ContactsModule. Reg7CrmModule. Reg7AModule. Reg7BModule. Reg7CModule. Reg7DModule.
      Reg7CycXModule. Reg7CycYModule. Reg7YModule }.
RegFixtures class >> reg8
  ^ { Reg8BaseModule. Reg8ExtraModule. Reg8OtherModule }.
RegFixtures class >> all
  ^ { PBBaseModule } , self reg7 , self reg8.
