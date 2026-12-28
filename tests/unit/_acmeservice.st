"-- _acmeservice.st: rc6's registry module acme_service (tests/unit/semantic_modules/acme_service.py; phase 5, Task 14) --

acme.service.Inspection, an entity type whose name a case first declares as data with another shape, so that
installing this code is refused (decision D110: the stored catalog wins). It is in a file of its own, loaded only by
the step that makes its code loadable (import-code, tests/unit/_entitycases.st), after the data type is accepted: a
type a module of the process declares is a name a data type cannot take (decision P5-17, G5), as rc6's MAPPING
imports acme_service only at its install. Never run as a test on its own (the runner skips files starting with '_')."
Import from: 'protobase'.
Import from: 'protobase/modules/acme_sales'.

PBModule subclass: #AcmeServiceFixture.
AcmeServiceFixture class >> moduleName ^ 'acme_service'.
AcmeServiceFixture class >> depends ^ #('acme_sales').
AcmeServiceFixture class >> extensions ^ { AcmeServiceInspection }.

"acme_service.py class Inspection(DBObject)."
PBExtension subclass: #AcmeServiceInspection.
AcmeServiceInspection class >> typeName ^ 'acme.service.Inspection'.
AcmeServiceInspection class >> entity ^ { 'meaning' -> 'An inspection of a customer''s site' }.
AcmeServiceInspection class >> descriptors
  ^ { PBFieldDescriptor named: 'site' type: 'int' with: { 'required' -> true } }.
