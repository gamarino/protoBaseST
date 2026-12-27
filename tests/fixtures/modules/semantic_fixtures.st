"-- tests/fixtures/modules/semantic_fixtures.st: proto_db's semantic fixture modules of the install tests --

proto_db v2.0.0rc6 tests/unit/semantic_modules/semc_0*.py, acme_r282.py (r282_value_type) and acme_ill_kinded.py, in
the Smalltalk module spelling (S1, decision P2-1), and the modules protoBaseST's own install tests add (plan phase
5, Task 8): each depends on acme_sales (the kit's module, src/protobase/modules/acme_sales.st). A test fixture, not
shipped: no file of src/ imports it.

  semc_01 .. semc_08   a str field semc_0<i>_note on an entity of acme_sales (two extend the same entity): the
                       concurrent installs of test_semantic_install_concurrency.py
  r282_value_type      acme.r282.TextNumberOrder, a subtype of acme.sales.Order whose number is a str: refused at
                       composition (R282)
  acme_float_ratio     a computed density dividing a float field (refused: D90)
  acme_decimal_ratio   the same over a decimal field (installs)
  acme_float_field     a float field nothing computes with (installs)
  acme_text_total      an aggregate summing the text field state (refused)
  acme_date_text       a date compared with a text constant (false by D28; installs)
  acme_not_boolean     an operational rule whose and takes a decimal (refused)
  acme_half_surface    depends on acme_float_field: a computed half dividing the float surface (refused)
  st_abstract_company  protoBaseST's: makes the stored acme.core.Company abstract (D84 stricter_on_stored)
  st_unenforceable     protoBaseST's: an enforced invariant of acme.sales.Order that reads its customer's credit
                       limit (check_enforceable)
  st_enum_company      protoBaseST's: an enumeration named acme.core.Company (refused at composition)
  st_meaning_only      protoBaseST's, no dependency: a type st.Note with a meaning and no field, whose catalog needs
                       format 6 only (test_a_catalog_record_lands_in_a_v6_segment through an install)
  acme_unknown         acme_unknown.py: acme.sales.Customer gains tax_id, score and rating, each unknown_allowed
                       (test_the_catalog_record_of_an_opted_in_attribute_is_version_8)"

Import from: 'protobase'.
Import from: 'protobase/modules/acme_sales'.

"=== semc_01 .. semc_08 (semc_0<i>.py: Semc0<i>Note(Extension), one field) ==="
PBModule subclass: #Semc01Module.
Semc01Module class >> moduleName ^ 'semc_01'.
Semc01Module class >> depends ^ #('acme_sales').
Semc01Module class >> extensions ^ { Semc01Note }.
PBExtension subclass: #Semc01Note.
Semc01Note class >> extends ^ 'acme.core.Company'.
Semc01Note class >> descriptors ^ { PBFieldDescriptor named: 'semc_01_note' type: 'str' with: { 'meaning' -> 'A note added by semc_01' } }.

PBModule subclass: #Semc02Module.
Semc02Module class >> moduleName ^ 'semc_02'.
Semc02Module class >> depends ^ #('acme_sales').
Semc02Module class >> extensions ^ { Semc02Note }.
PBExtension subclass: #Semc02Note.
Semc02Note class >> extends ^ 'acme.sales.Customer'.
Semc02Note class >> descriptors ^ { PBFieldDescriptor named: 'semc_02_note' type: 'str' with: { 'meaning' -> 'A note added by semc_02' } }.

PBModule subclass: #Semc03Module.
Semc03Module class >> moduleName ^ 'semc_03'.
Semc03Module class >> depends ^ #('acme_sales').
Semc03Module class >> extensions ^ { Semc03Note }.
PBExtension subclass: #Semc03Note.
Semc03Note class >> extends ^ 'acme.catalog.Product'.
Semc03Note class >> descriptors ^ { PBFieldDescriptor named: 'semc_03_note' type: 'str' with: { 'meaning' -> 'A note added by semc_03' } }.

PBModule subclass: #Semc04Module.
Semc04Module class >> moduleName ^ 'semc_04'.
Semc04Module class >> depends ^ #('acme_sales').
Semc04Module class >> extensions ^ { Semc04Note }.
PBExtension subclass: #Semc04Note.
Semc04Note class >> extends ^ 'acme.sales.OrderLine'.
Semc04Note class >> descriptors ^ { PBFieldDescriptor named: 'semc_04_note' type: 'str' with: { 'meaning' -> 'A note added by semc_04' } }.

PBModule subclass: #Semc05Module.
Semc05Module class >> moduleName ^ 'semc_05'.
Semc05Module class >> depends ^ #('acme_sales').
Semc05Module class >> extensions ^ { Semc05Note }.
PBExtension subclass: #Semc05Note.
Semc05Note class >> extends ^ 'acme.sales.Order'.
Semc05Note class >> descriptors ^ { PBFieldDescriptor named: 'semc_05_note' type: 'str' with: { 'meaning' -> 'A note added by semc_05' } }.

PBModule subclass: #Semc06Module.
Semc06Module class >> moduleName ^ 'semc_06'.
Semc06Module class >> depends ^ #('acme_sales').
Semc06Module class >> extensions ^ { Semc06Note }.
PBExtension subclass: #Semc06Note.
Semc06Note class >> extends ^ 'acme.core.Company'.
Semc06Note class >> descriptors ^ { PBFieldDescriptor named: 'semc_06_note' type: 'str' with: { 'meaning' -> 'A note added by semc_06' } }.

PBModule subclass: #Semc07Module.
Semc07Module class >> moduleName ^ 'semc_07'.
Semc07Module class >> depends ^ #('acme_sales').
Semc07Module class >> extensions ^ { Semc07Note }.
PBExtension subclass: #Semc07Note.
Semc07Note class >> extends ^ 'acme.sales.Customer'.
Semc07Note class >> descriptors ^ { PBFieldDescriptor named: 'semc_07_note' type: 'str' with: { 'meaning' -> 'A note added by semc_07' } }.

PBModule subclass: #Semc08Module.
Semc08Module class >> moduleName ^ 'semc_08'.
Semc08Module class >> depends ^ #('acme_sales').
Semc08Module class >> extensions ^ { Semc08Note }.
PBExtension subclass: #Semc08Note.
Semc08Note class >> extends ^ 'acme.sales.Order'.
Semc08Note class >> descriptors ^ { PBFieldDescriptor named: 'semc_08_note' type: 'str' with: { 'meaning' -> 'A note added by semc_08' } }.

"=== r282_value_type (acme_r282.py: TextNumberOrder(Order)) ==="
PBModule subclass: #R282ValueTypeModule.
R282ValueTypeModule class >> moduleName ^ 'r282_value_type'.
R282ValueTypeModule class >> depends ^ #('acme_sales').
R282ValueTypeModule class >> extensions ^ { R282TextNumberOrder }.
PBExtension subclass: #R282TextNumberOrder.
R282TextNumberOrder class >> typeName ^ 'acme.r282.TextNumberOrder'.
R282TextNumberOrder class >> supertypes ^ #('acme.sales.Order').
R282TextNumberOrder class >> descriptors ^ { PBFieldDescriptor named: 'number' type: 'str' with: { 'required' -> true } }.

"=== acme_ill_kinded.py ==="
PBModule subclass: #AcmeFloatRatioModule.
AcmeFloatRatioModule class >> moduleName ^ 'acme_float_ratio'.
AcmeFloatRatioModule class >> depends ^ #('acme_sales').
AcmeFloatRatioModule class >> extensions ^ { AcmeFloatRatio }.
PBExtension subclass: #AcmeFloatRatio.
AcmeFloatRatio class >> extends ^ 'acme.sales.Customer'.
AcmeFloatRatio class >> descriptors
  ^ { PBFieldDescriptor named: 'area' type: 'float' with: { 'meaning' -> 'The floor area of the customer''s shop' }.
      PBFieldDescriptor named: 'rows' type: 'int' with: { 'meaning' -> 'How many shelf rows the shop has' }.
      PBComputedDescriptor named: 'density' expression: 'area / rows' with: { 'meaning' -> 'The floor area per row' } }.

PBModule subclass: #AcmeDecimalRatioModule.
AcmeDecimalRatioModule class >> moduleName ^ 'acme_decimal_ratio'.
AcmeDecimalRatioModule class >> depends ^ #('acme_sales').
AcmeDecimalRatioModule class >> extensions ^ { AcmeDecimalRatio }.
PBExtension subclass: #AcmeDecimalRatio.
AcmeDecimalRatio class >> extends ^ 'acme.sales.Customer'.
AcmeDecimalRatio class >> descriptors
  ^ { PBFieldDescriptor named: 'plot' type: 'decimal' with: { 'meaning' -> 'The floor area of the customer''s shop' }.
      PBFieldDescriptor named: 'beds' type: 'int' with: { 'meaning' -> 'How many shelf rows the shop has' }.
      PBComputedDescriptor named: 'per_bed' expression: 'plot / beds' with: { 'meaning' -> 'The floor area per row' } }.

PBModule subclass: #AcmeFloatFieldModule.
AcmeFloatFieldModule class >> moduleName ^ 'acme_float_field'.
AcmeFloatFieldModule class >> depends ^ #('acme_sales').
AcmeFloatFieldModule class >> extensions ^ { AcmeFloatField }.
PBExtension subclass: #AcmeFloatField.
AcmeFloatField class >> extends ^ 'acme.sales.Customer'.
AcmeFloatField class >> descriptors
  ^ { PBFieldDescriptor named: 'surface' type: 'float' with: { 'meaning' -> 'The floor area of the customer''s shop' } }.

PBModule subclass: #AcmeTextTotalModule.
AcmeTextTotalModule class >> moduleName ^ 'acme_text_total'.
AcmeTextTotalModule class >> depends ^ #('acme_sales').
AcmeTextTotalModule class >> extensions ^ { AcmeTextTotal }.
PBExtension subclass: #AcmeTextTotal.
AcmeTextTotal class >> extends ^ 'acme.sales.Customer'.
AcmeTextTotal class >> descriptors
  ^ { PBAggregateDescriptor named: 'states' with: { 'over' -> 'orders'. 'sum' -> 'state'. 'meaning' -> 'Every order''s state added up' } }.

PBModule subclass: #AcmeDateTextModule.
AcmeDateTextModule class >> moduleName ^ 'acme_date_text'.
AcmeDateTextModule class >> depends ^ #('acme_sales').
AcmeDateTextModule class >> extensions ^ { AcmeDateText }.
PBExtension subclass: #AcmeDateText.
AcmeDateText class >> extends ^ 'acme.sales.Order'.
AcmeDateText class >> descriptors
  ^ { PBComputedDescriptor named: 'late' expression: 'date > ''soon''' with: { 'meaning' -> 'Whether the order is dated after soon' } }.

PBModule subclass: #AcmeNotBooleanModule.
AcmeNotBooleanModule class >> moduleName ^ 'acme_not_boolean'.
AcmeNotBooleanModule class >> depends ^ #('acme_sales').
AcmeNotBooleanModule class >> extensions ^ { AcmeNotBoolean }.
PBExtension subclass: #AcmeNotBoolean.
AcmeNotBoolean class >> extends ^ 'acme.sales.Customer'.
AcmeNotBoolean class >> descriptors
  ^ { PBInvariant expression: 'credit_limit and name == ''x'''
        with: { 'name' -> 'odd_limit'. 'meaning' -> 'An odd rule'. 'enforced' -> false. 'level' -> 'warned' } }.

PBModule subclass: #AcmeHalfSurfaceModule.
AcmeHalfSurfaceModule class >> moduleName ^ 'acme_half_surface'.
AcmeHalfSurfaceModule class >> depends ^ #('acme_float_field').
AcmeHalfSurfaceModule class >> extensions ^ { AcmeHalfSurface }.
PBExtension subclass: #AcmeHalfSurface.
AcmeHalfSurface class >> extends ^ 'acme.sales.Customer'.
AcmeHalfSurface class >> descriptors
  ^ { PBComputedDescriptor named: 'half' expression: 'surface / 2' with: { 'meaning' -> 'Half the floor area' } }.

"=== protoBaseST's own (Task 8) ==="
PBModule subclass: #StAbstractCompanyModule.
StAbstractCompanyModule class >> moduleName ^ 'st_abstract_company'.
StAbstractCompanyModule class >> depends ^ #('acme_sales').
StAbstractCompanyModule class >> extensions ^ { StAbstractCompany }.
PBExtension subclass: #StAbstractCompany.
StAbstractCompany class >> extends ^ 'acme.core.Company'.
StAbstractCompany class >> entity ^ { 'abstract' -> true }.

PBModule subclass: #StUnenforceableModule.
StUnenforceableModule class >> moduleName ^ 'st_unenforceable'.
StUnenforceableModule class >> depends ^ #('acme_sales').
StUnenforceableModule class >> extensions ^ { StUnenforceable }.
PBExtension subclass: #StUnenforceable.
StUnenforceable class >> extends ^ 'acme.sales.Order'.
StUnenforceable class >> descriptors
  ^ { PBInvariant expression: 'customer.credit_limit > 0'
        with: { 'name' -> 'customer_has_credit'. 'meaning' -> 'An order''s customer has credit'. 'enforced' -> true } }.

PBModule subclass: #StEnumCompanyModule.
StEnumCompanyModule class >> moduleName ^ 'st_enum_company'.
StEnumCompanyModule class >> depends ^ #('acme_sales').
StEnumCompanyModule class >> extensions ^ { StEnumCompany }.
PBExtension subclass: #StEnumCompany.
StEnumCompany class >> extends ^ 'acme.sales.Order'.
StEnumCompany class >> descriptors
  ^ { PBFieldDescriptor named: 'tier' type: (PBEnum values: #('a' 'b') with: { 'name' -> 'acme.core.Company'. 'enforced' -> true }) }.

PBModule subclass: #StMeaningOnlyModule.
StMeaningOnlyModule class >> moduleName ^ 'st_meaning_only'.
StMeaningOnlyModule class >> depends ^ #().
StMeaningOnlyModule class >> extensions ^ { StMeaningOnly }.
PBExtension subclass: #StMeaningOnly.
StMeaningOnly class >> typeName ^ 'st.Note'.
StMeaningOnly class >> entity ^ { 'meaning' -> 'A note' }.

"=== acme_unknown (acme_unknown.py: CustomerUnknown(Extension)), for test_the_catalog_record_of_an_opted_in_attribute_is_version_8 ==="
PBModule subclass: #AcmeUnknownModule.
AcmeUnknownModule class >> moduleName ^ 'acme_unknown'.
AcmeUnknownModule class >> depends ^ #('acme_sales').
AcmeUnknownModule class >> extensions ^ { AcmeUnknownCustomer }.
PBExtension subclass: #AcmeUnknownCustomer.
AcmeUnknownCustomer class >> extends ^ 'acme.sales.Customer'.
AcmeUnknownCustomer class >> descriptors
  ^ { PBFieldDescriptor named: 'tax_id' type: 'str'
        with: { 'unknown_allowed' -> true. 'meaning' -> 'The tax identifier, when the customer has one' }.
      PBFieldDescriptor named: 'score' type: 'int'
        with: { 'unknown_allowed' -> true. 'meaning' -> 'The credit score, from 0 to 10' }.
      PBFieldDescriptor named: 'rating' type: 'int'
        with: { 'unknown_allowed' -> true. 'sensitivity' -> 'secret'. 'meaning' -> 'The internal risk rating' } }.
