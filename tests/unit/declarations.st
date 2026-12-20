"EXPECT: ok 171"
"The declarations of S1-D (plan phase 2, Task 9d; decision P2-11; declarations.st): each descriptor's element
 against the items of proto_db v2.0.0rc6 tests/unit/test_semantic_descriptors.py (value kinds, defaults omitted,
 label maps, the cardinality spellings as two ends, the unnamed invariant's name, the intent's parameters), every
 refusal with Python's text where Python has one, and the compiler of extension classes (PBExtension class >>
 declarationFor:): a type declaration, a relationship, a plain extension, validity, and the refusals of
 classes.py:249-293 and of the reserved selectors (test_semantic_classes.py). A module item's elements in another
 order than Python's are another item (Review Focus 8): the order is the descriptors Array's. The rows of
 declarations_checklist.tsv name the checks below."
Import from: 'protobase'.
Import from: '_check'.
Import from: '../conformance/_rc6_catalog_fixture'.

| c errorOf named field el order registry item sales decl dict ext |
c := Check new.
errorOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
dict := [:pairs | | d | d := Dictionary new. pairs do: [:each | d at: each key put: each value]. d].

"=== test_field_types_map_to_value_kinds ==="
c that: 'every value kind is a field''s value_type'
  is: (#('int' 'decimal' 'str' 'bool' 'bytes' 'float' 'date' 'time' 'datetime' 'timedelta' 'uuid')
    collect: [:kind | (PBFieldDescriptor named: 'x' type: kind) element])
  equals: (#('int' 'decimal' 'str' 'bool' 'bytes' 'float' 'date' 'time' 'datetime' 'timedelta' 'uuid')
    collect: [:kind | dict value: { 'name' -> 'x'. 'kind' -> 'field'. 'value_type' -> kind }]).
c that: 'list, tuple and map are value kinds too'
  is: ((#('list' 'tuple' 'map') collect: [:kind | ((PBFieldDescriptor named: 'x' type: kind) element) at: 'value_type']))
  equals: #('list' 'tuple' 'map').

"=== test_field_states_only_what_it_declares ==="
c that: 'a field states what it declares'
  is: (PBFieldDescriptor named: 'number' type: 'int'
    with: { 'required' -> true. 'label' -> 'Number'. 'meaning' -> 'Sequential'. 'examples' -> #(1001) }) element
  equals: (dict value: { 'name' -> 'number'. 'kind' -> 'field'. 'value_type' -> 'int'. 'required' -> true.
    'meaning' -> 'Sequential'. 'label' -> (dict value: { 'und' -> 'Number' }). 'examples' -> #(1001) }).
c that: 'a field states no value at its default'
  is: (PBFieldDescriptor named: 'x' type: 'int'
    with: { 'required' -> false. 'indexed' -> false. 'sensitivity' -> 'internal'. 'deprecated' -> false }) element
  equals: (dict value: { 'name' -> 'x'. 'kind' -> 'field'. 'value_type' -> 'int' }).
c that: 'a field states every option it is given'
  is: (PBFieldDescriptor named: 'x' type: 'str'
    with: { 'default' -> nil. 'unit' -> 'u'. 'indexed' -> true. 'sensitivity' -> 'secret'. 'ext' -> { 'k' -> 1 }.
      'label' -> { 'en' -> 'X'. 'es' -> 'X es' }. 'help' -> 'Help'. 'group' -> 'g'. 'order' -> 2.
      'synonyms' -> #('y'). 'caveats' -> 'c'. 'certification' -> (PBDeclarationChecks certifiedBy: 'gamarino' on: '2026-11-14').
      'deprecated' -> true }) element
  equals: (dict value: { 'name' -> 'x'. 'kind' -> 'field'. 'value_type' -> 'str'. 'default' -> nil. 'unit' -> 'u'.
    'indexed' -> true. 'sensitivity' -> 'secret'. 'ext' -> (dict value: { 'k' -> 1 }).
    'label' -> (dict value: { 'en' -> 'X'. 'es' -> 'X es' }). 'help' -> (dict value: { 'und' -> 'Help' }).
    'group' -> 'g'. 'order' -> 2. 'synonyms' -> #('y'). 'caveats' -> 'c'.
    'certification' -> 'certified by gamarino on 2026-11-14'. 'deprecated' -> true }).
c that: 'an option is a keyword given once'
  is: (errorOf value: [PBFieldDescriptor named: 'x' type: 'int' with: { 'unit' -> 'a'. 'unit' -> 'b' }])
  equals: 'PBValidationError: Field ''x'': the keyword ''unit'' is given twice'.
c that: 'options may be a Dictionary'
  is: (PBFieldDescriptor named: 'x' type: 'int' with: (dict value: { 'indexed' -> true })) element
  equals: (dict value: { 'name' -> 'x'. 'kind' -> 'field'. 'value_type' -> 'int'. 'indexed' -> true }).
c that: 'a map value inside ext is canonical'
  is: (((PBFieldDescriptor named: 'x' type: 'int' with: { 'ext' -> { 'k' -> (PBFrozenDict withAssociations: { 'a' -> 1 }) } })
    element at: 'ext') at: 'k') class
  equals: PBFrozenDict.
c that: 'an element is a fresh Dictionary'
  is: [| d | d := PBFieldDescriptor named: 'x' type: 'int' with: { 'synonyms' -> #('y') }.
    (d element at: 'synonyms') at: 1 put: 'changed'. d element at: 'synonyms'] value
  equals: #('y').

"=== test_enum_gives_str_with_values ==="
field := PBFieldDescriptor named: 'state' type: (PBEnum values: #('open' 'confirmed' 'cancelled')) with: { 'default' -> 'open' }.
c that: 'an enumeration gives a str field with its values'
  is: field element
  equals: (dict value: { 'name' -> 'state'. 'kind' -> 'field'. 'value_type' -> 'str'.
    'values' -> #('open' 'confirmed' 'cancelled'). 'default' -> 'open' }).
c that: 'a field answers its default' is: (field valueFor: nil) equals: 'open'.
c that: 'a field without a default answers undeclared'
  is: ((PBFieldDescriptor named: 'n' type: 'int') valueFor: nil) equals: PBResolution undeclared.
c that: 'an enumeration has a value' is: (errorOf value: [PBEnum values: #()])
  equals: 'PBValidationError: Enum needs at least one value'.
c that: 'an enumeration names a value once' is: (errorOf value: [PBEnum values: #('a' 'a')])
  equals: 'PBValidationError: Enum: [''a'', ''a''] names one item twice'.
c that: 'a named enumeration gives the field its name'
  is: ((PBFieldDescriptor named: 's' type: (PBEnum values: #('a' 'b') with: { 'name' -> 'acme.State'. 'enforced' -> true }))
    element at: 'enumeration')
  equals: 'acme.State'.
c that: 'an enforced enumeration is named'
  is: (errorOf value: [PBEnum values: #('a') with: { 'enforced' -> true }])
  equals: 'PBValidationError: Enum: an enforced enumeration is named (name=''module.Name''): its rule is stated once, in one place, for every field that uses it'.
c that: 'a default outside an enforced enumeration is refused'
  is: (errorOf value: [PBFieldDescriptor named: 's' type: (PBEnum values: #('a') with: { 'name' -> 'acme.S'. 'enforced' -> true })
    with: { 'default' -> 'b' }])
  equals: 'PBValidationError: Field ''s'', default: ''b'' is not a value of the enforced enumeration ''acme.S'' [''a'']'.

"=== test_refused_field_arguments ==="
c that: 'a field''s value_type is a value kind or a PBEnum'
  is: (errorOf value: [PBFieldDescriptor named: 'x' type: 'object'])
  equals: 'PBValidationError: Field ''x'': value_type is one of [''bool'', ''int'', ''decimal'', ''str'', ''bytes'', ''float'', ''date'', ''time'', ''datetime'', ''timedelta'', ''uuid'', ''list'', ''tuple'', ''map''] or a PBEnum, not ''object'''.
c that: 'a field refuses unknown semantic keywords'
  is: (errorOf value: [PBFieldDescriptor named: 'x' type: 'int' with: { 'colour' -> 'red' }])
  equals: 'PBValidationError: Field ''x'': unknown semantic keywords [''colour'']; they are [''meaning'', ''label'', ''help'', ''group'', ''order'', ''synonyms'', ''examples'', ''caveats'', ''sensitivity'', ''certification'', ''deprecated'', ''ext'']'.
c that: 'a field refuses an unknown sensitivity'
  is: (errorOf value: [PBFieldDescriptor named: 'x' type: 'int' with: { 'sensitivity' -> 'top' }])
  equals: 'PBValidationError: Field ''x'', sensitivity: ''top'' is not one of [''internal'', ''personal'', ''public'', ''secret'']'.
c that: 'a field refuses a label that is not a text or a map'
  is: (errorOf value: [PBFieldDescriptor named: 'x' type: 'int' with: { 'label' -> 3 }])
  equals: 'PBValidationError: Field ''x'', label: a str or a dict from language tag to text, not 3'.
c that: 'a field refuses a required that is not a bool'
  is: (errorOf value: [PBFieldDescriptor named: 'x' type: 'int' with: { 'required' -> 1 }])
  equals: 'PBValidationError: Field ''x'', required: a bool, not 1'.
c that: 'a field refuses a default that is not a canonical value'
  is: ((errorOf value: [PBFieldDescriptor named: 'x' type: 'int' with: { 'default' -> Object new }])
    beginsWith: 'PBValidationError: Field ''x'', default: ')
  equals: true.
c that: 'a field refuses an order that is not an int'
  is: (errorOf value: [PBFieldDescriptor named: 'x' type: 'int' with: { 'order' -> true }])
  equals: 'PBValidationError: Field ''x'', order: an int, not True'.
c that: 'a field refuses ext keys that are not texts'
  is: (errorOf value: [PBFieldDescriptor named: 'x' type: 'int' with: { 'ext' -> { 1 -> 2 } }])
  equals: 'PBValidationError: Field ''x'', ext: a dict from str to a value, not [1->2]'.
c that: 'a field refuses an atom in an example'
  is: (errorOf value: [PBFieldDescriptor named: 'x' type: 'int' with: { 'examples' -> { PBObject new } }])
  equals: 'PBValidationError: Field ''x'', examples[0]: a catalogued value holds no atoms or identity handles'.

"=== transitions (the lifecycle of a field) ==="
c that: 'a lifecycle is stored in the order of the values'
  is: ((PBFieldDescriptor named: 's' type: (PBEnum values: #('open' 'confirmed' 'cancelled'))
    with: { 'transitions' -> { 'open' -> #('cancelled' 'confirmed') } }) element at: 'transitions')
  equals: (dict value: { 'open' -> #('confirmed' 'cancelled') }).
c that: 'a lifecycle needs declared values'
  is: (errorOf value: [PBFieldDescriptor named: 's' type: 'str' with: { 'transitions' -> { 'a' -> #('b') } }])
  equals: 'PBValidationError: Field ''s'', transitions: a lifecycle belongs to a stored field that declares its values (Enum(...))'.
"catalog/model.py:310-311 (fix round 1, M2): an empty lifecycle is refused; transitions None states none (rc6 venv)."
c that: 'an empty lifecycle is refused'
  is: { errorOf value: [PBFieldDescriptor named: 's' type: (PBEnum values: #('a' 'b')) with: { 'transitions' -> Dictionary new }].
        errorOf value: [PBFieldDescriptor named: 's' type: (PBEnum values: #('a' 'b')) with: { 'transitions' -> #() }] }
  equals: { 'PBValidationError: Field ''s'', transitions: a lifecycle is a non-empty dict from a state to the list of the states an update may move it to'.
            'PBValidationError: Field ''s'', transitions: a lifecycle is a non-empty dict from a state to the list of the states an update may move it to' }.
c that: 'transitions nil declares no lifecycle'
  is: ((PBFieldDescriptor named: 's' type: (PBEnum values: #('a' 'b')) with: { 'transitions' -> nil }) element includesKey: 'transitions')
  equals: false.

"=== test_text_computed_is_neutral_and_lambda_computed_is_python_only ==="
c that: 'a computed text is stored as its tree'
  is: (PBComputedDescriptor named: 'amount' expression: 'quantity * price') element
  equals: (dict value: { 'name' -> 'amount'. 'kind' -> 'computed'.
    'expression' -> (dict value: { 'ast' -> #('*' #('attr' 'quantity') #('attr' 'price')) }) }).
c that: 'a computed tree is stored as given'
  is: (PBComputedDescriptor named: 'x' expression: #('+' #('attr' 'a') #('const' 1))) element
  equals: (dict value: { 'name' -> 'x'. 'kind' -> 'computed'.
    'expression' -> (dict value: { 'ast' -> #('+' #('attr' 'a') #('const' 1)) }) }).
c that: 'a computed block is refused: a callable is Python-only'
  is: ((errorOf value: [PBComputedDescriptor named: 'amount' expression: [:this | this quantity]])
    beginsWith: 'PBValidationError: Computed ''amount'', expression: an expression text or tree, not a block')
  equals: true.
c that: 'a computed text the expression form refuses'
  is: ((errorOf value: [PBComputedDescriptor named: 'x' expression: 'quantity in (1, 2)']) includesSubstring: 'column')
  equals: true.
c that: 'a computed expression that is neither a text nor a tree'
  is: (errorOf value: [PBComputedDescriptor named: 'x' expression: 42])
  equals: 'PBValidationError: Computed ''x'', expression: an expression text or tree, not 42'.
c that: 'a computed descriptor evaluates' is: (PBComputedDescriptor named: 'x' expression: 'a') evaluates equals: true.

"A computed value defined in Python (S3-P, decision P3-11): the items are rc6's for Computed(lambda self: 1) and
 Computed(lambda self: 1, unit='currency:company', meaning='m') named py (_Descriptor.element in the rc6 venv)."
c that: 'a Python-defined computed is catalogued as Python-only'
  is: (PBComputedDescriptor named: 'py' languages: #('python') with: #()) element
  equals: (dict value: { 'name' -> 'py'. 'kind' -> 'computed'. 'languages' -> #('python') }).
c that: 'a Python-defined computed keeps its unit and semantic keywords'
  is: (PBComputedDescriptor named: 'py' languages: #('python') with: { 'unit' -> 'currency:company'. 'meaning' -> 'm' }) element
  equals: (dict value: { 'name' -> 'py'. 'kind' -> 'computed'. 'languages' -> #('python'). 'unit' -> 'currency:company'. 'meaning' -> 'm' }).
c that: 'a computed value defined in a language other than Python is refused'
  is: (errorOf value: [PBComputedDescriptor named: 'py' languages: #('sql') with: #()])
  equals: 'PBValidationError: Computed ''py'', languages: a computed value defined in another language is catalogued with the languages [''python''], not [''sql'']'.

"=== test_aggregate_trees ==="
c that: 'a maintained sum aggregate'
  is: (PBAggregateDescriptor named: 'total' with: { 'over' -> 'lines'. 'sum' -> 'amount'. 'maintained' -> true. 'unit' -> 'currency:order' }) element
  equals: (dict value: { 'name' -> 'total'. 'kind' -> 'computed_stored'.
    'expression' -> (dict value: { 'ast' -> #('sum' 'lines' #('attr' 'amount')) }). 'unit' -> 'currency:order' }).
c that: 'a count aggregate with where'
  is: (PBAggregateDescriptor named: 'x' with: { 'over' -> 'orders'. 'count' -> true. 'where' -> 'state != ''cancelled''' }) element
  equals: (dict value: { 'name' -> 'x'. 'kind' -> 'computed'.
    'expression' -> (dict value: { 'ast' -> #('count' 'orders' #('!=' #('attr' 'state') #('const' 'cancelled'))) }) }).
c that: 'an aggregate states sum or count'
  is: (errorOf value: [PBAggregateDescriptor named: 'x' with: { 'over' -> 'lines' }])
  equals: 'PBValidationError: Aggregate ''x'': state exactly one of sum=<attribute> and count=True'.
c that: 'an aggregate states only one of sum and count'
  is: (errorOf value: [PBAggregateDescriptor named: 'x' with: { 'over' -> 'lines'. 'sum' -> 'amount'. 'count' -> true }])
  equals: 'PBValidationError: Aggregate ''x'': state exactly one of sum=<attribute> and count=True'.
c that: 'an aggregate''s where block is refused'
  is: ((errorOf value: [PBAggregateDescriptor named: 'x' with: { 'over' -> 'lines'. 'sum' -> 'amount'. 'where' -> [:m | true] }])
    beginsWith: 'PBValidationError: Aggregate ''x'', where: an expression text or tree, not a block')
  equals: true.
c that: 'an aggregate states over'
  is: (errorOf value: [PBAggregateDescriptor named: 'x' with: { 'count' -> true }])
  equals: 'PBValidationError: Aggregate ''x'', over: a non-empty str, not None'.
c that: 'a maintained aggregate' is: (PBAggregateDescriptor named: 'x' with: { 'over' -> 'l'. 'count' -> true. 'maintained' -> true }) isMaintainedAggregate equals: true.

"=== test_cardinality_spellings_give_both_ends ==="
c that: 'every relation spelling gives its two ends'
  is: (#('many-to-one' 'one-to-many' 'one-to-one' 'many-to-many') collect: [:spelling |
    | e | e := (PBRelationDescriptor named: 'x' target: 'acme.x.T' with: { 'cardinality' -> spelling. 'inverse' -> 'back' }) element.
    { e at: 'cardinality'. e at: 'inverse_cardinality' }])
  equals: #(#('one' 'many') #('many' 'one') #('one' 'one') #('many' 'many')).
c that: 'an end spelling gives one end'
  is: (#('one' 'many' '0..1' '1..*') collect: [:end | (PBRelationDescriptor named: 'x' target: 'acme.x.T' with: { 'cardinality' -> end }) element])
  equals: (#('one' 'many' '0..1' '1..*') collect: [:end | dict value: { 'name' -> 'x'. 'target' -> 'acme.x.T'. 'cardinality' -> end }]).
c that: 'a bounded relation spelling gives its two ends'
  is: ((PBRelationDescriptor named: 'x' target: 'acme.x.T' with: { 'cardinality' -> '2..5-to-0..1'. 'inverse' -> 'b' }) element at: 'inverse_cardinality')
  equals: '2..5'.
c that: 'an end spelling with an inverse is refused'
  is: (errorOf value: [PBRelationDescriptor named: 'x' target: 'acme.x.T' with: { 'cardinality' -> 'one'. 'inverse' -> 'back' }])
  equals: 'PBValidationError: Relation ''x'', cardinality: ''one'' gives one end only; a relation with an inverse is declared with a relation spelling [''many-to-many'', ''many-to-one'', ''one-to-many'', ''one-to-one''] or ''<inverse end>-to-<this end>'''.
c that: 'an unknown cardinality is refused'
  is: (errorOf value: [PBRelationDescriptor named: 'x' target: 'acme.x.T' with: { 'cardinality' -> 'several' }])
  equals: 'PBValidationError: Relation ''x'', cardinality: ''several'' is not one of [''many-to-many'', ''many-to-one'', ''one-to-many'', ''one-to-one''], ''<inverse end>-to-<this end>'' or an end, ''one'', ''many'', ''0..1'', ''1..*'', ''n..m'' (0 <= n <= m, m >= 2) or ''n..*'' (n >= 2)'.
c that: 'a relation''s target is a type name'
  is: (errorOf value: [PBRelationDescriptor named: 'x' target: 'Order' with: { 'cardinality' -> 'many-to-one' }])
  equals: 'PBValidationError: Relation ''x'', target: a type name such as ''acme.sales.Order'' or a type declaration class, not ''Order'''.
c that: 'a relation needs a cardinality'
  is: (errorOf value: [PBRelationDescriptor named: 'x' target: 'acme.x.T' with: #()])
  equals: 'PBValidationError: Relation ''x'', cardinality: None is not one of [''many-to-many'', ''many-to-one'', ''one-to-many'', ''one-to-one''], ''<inverse end>-to-<this end>'' or an end, ''one'', ''many'', ''0..1'', ''1..*'', ''n..m'' (0 <= n <= m, m >= 2) or ''n..*'' (n >= 2)'.

"=== test_role_and_relation_to_are_the_two_ends_of_a_relationship_role ==="
c that: 'a role is one end of a relationship'
  is: (PBRoleDescriptor named: 'order' target: 'acme.sales.Order' with: { 'inverse' -> 'lines'. 'ordered' -> true }) element
  equals: (dict value: { 'name' -> 'order'. 'target' -> 'acme.sales.Order'. 'inverse' -> 'lines'. 'cardinality' -> 'one'.
    'inverse_cardinality' -> 'many'. 'participant' -> true. 'ordered' -> true }).
c that: 'a role states index_by, binding and on_delete'
  is: (PBRoleDescriptor named: 'product' target: 'acme.catalog.Product'
    with: { 'index_by' -> #('order.date'). 'binding' -> 'version'. 'on_delete' -> 'cascade' }) element
  equals: (dict value: { 'name' -> 'product'. 'target' -> 'acme.catalog.Product'. 'cardinality' -> 'one'.
    'participant' -> true. 'index_by' -> #('order.date'). 'binding' -> 'version'. 'on_delete' -> 'cascade' }).
c that: 'restrict is the default on_delete'
  is: (PBRoleDescriptor named: 'x' target: 'acme.x.T' with: { 'on_delete' -> 'restrict' }) element
  equals: (PBRoleDescriptor named: 'x' target: 'acme.x.T') element.
c that: 'a relation-to is the inverse end of a role'
  is: (PBRelationToDescriptor named: 'lines' target: 'acme.sales.OrderLine' with: { 'role' -> 'order'. 'ordered' -> true }) element
  equals: (dict value: { 'name' -> 'lines'. 'target' -> 'acme.sales.OrderLine'. 'inverse' -> 'order'. 'cardinality' -> 'many'.
    'inverse_cardinality' -> 'one'. 'ordered' -> true }).
c that: 'a target may be a type declaration class'
  is: ((PBRelationToDescriptor named: 'lines' target: ConformanceCatalogSalesOrderLine with: { 'role' -> 'order' }) element at: 'target')
  equals: 'conformance.sales.OrderLine'.
c that: 'a role refuses an unknown binding'
  is: (errorOf value: [PBRoleDescriptor named: 'x' target: 'acme.x.T' with: { 'binding' -> 'copy' }])
  equals: 'PBValidationError: Role ''x'', binding: ''copy'' is not one of [''identity'', ''lineage'', ''version'']'.
c that: 'a role refuses an unknown on_delete'
  is: (errorOf value: [PBRoleDescriptor named: 'x' target: 'acme.x.T' with: { 'on_delete' -> 'explode' }])
  equals: 'PBValidationError: Role ''x'', on_delete: ''explode'' is not one of [''cascade'', ''restrict'', ''unlink'']'.
c that: 'a target class that is not a type declaration is refused'
  is: (errorOf value: [PBRelationToDescriptor named: 'x' target: Dictionary with: { 'role' -> 'x' }])
  equals: 'PBValidationError: RelationTo ''x'', target: the class Dictionary is not a type declaration (an extension class answering typeName)'.
c that: 'a role''s inverse_cardinality needs an inverse'
  is: (errorOf value: [PBRoleDescriptor named: 'x' target: 'acme.x.T' with: { 'inverse_cardinality' -> '1..*' }])
  equals: 'PBValidationError: Role ''x'', inverse_cardinality: an inverse end is named (inverse=...) to bound it'.
c that: 'a role''s inverse_cardinality is a collection'
  is: (errorOf value: [PBRoleDescriptor named: 'x' target: 'acme.x.T' with: { 'inverse' -> 'y'. 'inverse_cardinality' -> '0..1' }])
  equals: 'PBValidationError: Role ''x'', inverse_cardinality: ''0..1'' holds one target; this end holds a collection (''many'', ''1..*'' or a bound)'.
c that: 'an end answers nil' is: ((PBRoleDescriptor named: 'x' target: 'acme.x.T') valueFor: nil) equals: nil.
c that: 'a computed attribute read off a resolution names no type (fix round 1, M4)'
  is: { errorOf value: [(PBComputedDescriptor named: 'x' expression: 'a * 2') valueFor: nil].
        errorOf value: [(PBAggregateDescriptor named: 't' with: { 'over' -> 'lines'. 'sum' -> 'amount' }) valueFor: nil] }
  equals: #('PBNotSupportedError: The computed attribute ''x'': evaluating an expression is not implemented in this version (not-done.md)'
            'PBNotSupportedError: The computed attribute ''t'': evaluating an expression is not implemented in this version (not-done.md)').
c that: 'a role is a participant' is: (PBRoleDescriptor named: 'x' target: 'acme.x.T') isParticipant equals: true.

"=== test_a_descriptor_declares_one_attribute ==="
c that: 'a descriptor is named when it is built'
  is: (errorOf value: [PBFieldDescriptor named: '' type: 'int'])
  equals: 'PBValidationError: Field: a descriptor is named by named:, a non-empty str, not '''''.
c that: 'a descriptor is built by its constructor'
  is: (errorOf value: [PBFieldDescriptor new])
  equals: 'PBUserError: A descriptor is built by its class-side constructor (PBFieldDescriptor named:type:, ...)'.
c that: 'a descriptor is immutable'
  is: (errorOf value: [(PBFieldDescriptor named: 'x' type: 'int') _setName: 'y' semantic: nil fields: nil extra: nil])
  equals: 'PBUserError: A descriptor is immutable'.
PBExtension subclass: #DeclByMethod.
DeclByMethod class >> extends ^ 'decl.T'.
DeclByMethod class >> b ^ PBFieldDescriptor named: 'b' type: 'int'.
c that: 'a descriptor is declared in descriptors, not by a method of its own'
  is: (errorOf value: [DeclByMethod declarationFor: 'decl_m'])
  equals: 'PBValidationError: Module ''decl_m'', extension of ''decl.T'': definition ''b'': a descriptor, an intent or an invariant is declared in descriptors, not by a class-side method of its own (DeclByMethod class >> b)'.

"=== test_invariant_without_a_name_gets_the_hash_name ==="
c that: 'an unnamed invariant is named by the hash of its tree'
  is: (PBInvariant expression: 'committed <= credit_limit' with: { 'meaning' -> 'Within the credit limit' }) name
  equals: 'invariant_9d9f212a'.
c that: 'the name of a tree invariant'
  is: (PBInvariant expression: #('<=' #('attr' 'committed') #('attr' 'credit_limit')) with: { 'meaning' -> 'm' }) name
  equals: 'invariant_9d9f212a'.
c that: 'another tree, another name'
  is: (PBInvariant expression: 'a < b' with: { 'meaning' -> 'm' }) name equals: 'invariant_e1b7ed08'.
c that: 'a named invariant''s element'
  is: ((PBInvariant expression: 'committed <= credit_limit' with: { 'meaning' -> 'm'. 'name' -> 'credit_limit_respected'.
    'enforced' -> false. 'message' -> 'Over by {excess}' }) element: 'aggregate')
  equals: (dict value: { 'name' -> 'credit_limit_respected'. 'scope' -> 'aggregate'. 'enforced' -> false. 'meaning' -> 'm'.
    'message' -> 'Over by {excess}'. 'expression' -> (dict value: { 'ast' -> #('<=' #('attr' 'committed') #('attr' 'credit_limit')) }) }).
c that: 'an invariant reads its attributes'
  is: ((PBInvariant expression: 'committed <= credit_limit' with: { 'meaning' -> 'm' }) reads asSet)
  equals: #('committed' 'credit_limit') asSet.
c that: 'an invariant has a meaning'
  is: (errorOf value: [PBInvariant expression: 'a < b' with: { 'meaning' -> '' }])
  equals: 'PBValidationError: Invariant, meaning: a non-empty str, not '''''.
c that: 'an enforced invariant has no level'
  is: (errorOf value: [PBInvariant expression: 'a < b' with: { 'meaning' -> 'm'. 'level' -> 'warned' }])
  equals: 'PBValidationError: Invariant, level: a level is the level of an operational rule (enforced=False); an enforced invariant is structural and has no other level'.
c that: 'an operational rule states its level'
  is: (((PBInvariant expression: 'a < b' with: { 'meaning' -> 'm'. 'enforced' -> false. 'level' -> 'warned' }) element: 'entity') at: 'level')
  equals: 'warned'.

"=== test_intent_keeps_the_briefs_signature ==="
"Fix round 1, M8: an intent is its spec and its block; two blocks are two intents."
named := [:this | nil].
c that: 'two intents with different blocks differ'
  is: { (PBIntent named: 'i' with: { 'meaning' -> 'm' } do: named) = (PBIntent named: 'i' with: { 'meaning' -> 'm' } do: named).
        (PBIntent named: 'i' with: { 'meaning' -> 'm' } do: named) = (PBIntent named: 'i' with: { 'meaning' -> 'm' } do: [:this | 1]) }
  equals: #(true false).
"Decision P2-24: an intent an extension class declares is told by the class, since each registry build evaluates the
 class's descriptors again and gets a fresh closure; its hash (the name's) agrees."
c that: 'one extension class, two closures: one intent; two classes: two intents'
  is: [| one two other |
    one := (PBIntent named: 'i' with: { 'meaning' -> 'm' } do: [:this | nil]) _declaredBy: PBExtension.
    two := (PBIntent named: 'i' with: { 'meaning' -> 'm' } do: [:this | nil]) _declaredBy: PBExtension.
    other := (PBIntent named: 'i' with: { 'meaning' -> 'm' } do: [:this | nil]) _declaredBy: PBRelationship.
    { one = two. one hash = two hash. one = other. one origin == PBExtension.
      one = ((PBIntent named: 'i' with: { 'meaning' -> 'n' } do: [:this | nil]) _declaredBy: PBExtension) }] value
  equals: #(true true false true false).
c that: 'an intent an extension class declared never equals one no class declared, even over one block'
  is: { ((PBIntent named: 'i' with: { 'meaning' -> 'm' } do: named) _declaredBy: PBExtension)
      = (PBIntent named: 'i' with: { 'meaning' -> 'm' } do: named).
    (PBIntent named: 'i' with: { 'meaning' -> 'm' } do: named)
      = ((PBIntent named: 'i' with: { 'meaning' -> 'm' } do: named) _declaredBy: PBExtension) }
  equals: #(false false).
"Fix round 1 of P2-24: = is transitive over the mixed cases (x = y and x = z imply y = z, for every triple)."
c that: 'intent equality is transitive over origins and blocks'
  is: [| other intents |
    other := [:this | 1].
    intents := OrderedCollection new.
    { named. other } do: [:aBlock |
      intents add: (PBIntent named: 'i' with: { 'meaning' -> 'm' } do: aBlock).
      { PBExtension. PBRelationship } do: [:aClass |
        intents add: ((PBIntent named: 'i' with: { 'meaning' -> 'm' } do: aBlock) _declaredBy: aClass)]].
    intents anySatisfy: [:x | intents anySatisfy: [:y | intents anySatisfy: [:z |
      (x = y and: [x = z]) and: [(y = z) not or: [y hash ~= z hash]]]]]] value
  equals: false.
c that: 'an intent keeps its meaning, parameters and commutes_with'
  is: (PBIntent named: 'add_line' with: { 'meaning' -> 'Add a product to the order'. 'commutes_with' -> #('add_line' 'remove_line').
    'parameters' -> { 'product' -> 'acme.catalog.Product'. 'quantity' -> 'decimal'. 'price' -> 'decimal' } }
    do: [:this :product :keywords | nil]) element
  equals: (dict value: { 'name' -> 'add_line'. 'meaning' -> 'Add a product to the order'.
    'parameters' -> #(#('product' 'acme.catalog.Product') #('quantity' 'decimal') #('price' 'decimal')).
    'commutes_with' -> #('add_line' 'remove_line') }).
c that: 'an intent keeps its requires tree and an explicit unknown parameter type'
  is: (PBIntent named: 'annotated' with: { 'meaning' -> 'Annotated'. 'requires' -> 'state == ''open'''.
    'parameters' -> { 'count' -> 'int'. 'note' -> 'str'. 'when' -> 'date'. 'anything' -> nil } }
    do: [:this :count :keywords | nil]) element
  equals: (dict value: { 'name' -> 'annotated'. 'meaning' -> 'Annotated'.
    'parameters' -> { #('count' 'int'). #('note' 'str'). #('when' 'date'). { 'anything'. nil } }.
    'requires' -> (dict value: { 'ast' -> #('==' #('attr' 'state') #('const' 'open')) }) }).
c that: 'a parameter type may be a type declaration class'
  is: (((PBIntent named: 'p' with: { 'meaning' -> 'm'. 'parameters' -> { 'line' -> ConformanceCatalogSalesOrderLine } }
    do: [:this :line | nil]) element at: 'parameters') first)
  equals: #('line' 'conformance.sales.OrderLine').

"=== test_refused_intents ==="
c that: 'an intent has a meaning'
  is: (errorOf value: [PBIntent named: 'i' with: { 'meaning' -> '' } do: [:this | nil]])
  equals: 'PBValidationError: intent, meaning: a non-empty str, not '''''.
c that: 'an intent is implemented by a block'
  is: (errorOf value: [PBIntent named: 'i' with: { 'meaning' -> 'm' } do: 3])
  equals: 'PBValidationError: intent ''i'': an intent is implemented by a block, not 3'.
c that: 'an intent of no parameter takes the receiver only'
  is: (errorOf value: [PBIntent named: 'i' with: { 'meaning' -> 'm' } do: [:this :x | nil]])
  equals: 'PBValidationError: intent ''i'': the block takes 2 arguments; an intent of 0 parameters takes [:this | ...]'.
c that: 'an intent of two parameters takes the keywords'
  is: (errorOf value: [PBIntent named: 'i' with: { 'meaning' -> 'm'. 'parameters' -> { 'a' -> 'int'. 'b' -> 'int' } } do: [:this :a | nil]])
  equals: 'PBValidationError: intent ''i'': the block takes 2 arguments; an intent of 2 parameters takes [:this :arg :keywords | ...]'.
c that: 'an intent''s parameter type is a value kind or a type name'
  is: ((errorOf value: [PBIntent named: 'i' with: { 'meaning' -> 'm'. 'parameters' -> { 'x' -> 'Decimal' } } do: [:this :x | nil]])
    beginsWith: 'PBValidationError: intent ''i'', parameter ''x'': ''Decimal'' is neither a value kind')
  equals: true.
c that: 'an intent refuses unknown keywords'
  is: (errorOf value: [PBIntent named: 'i' with: { 'meaning' -> 'm'. 'kind' -> 'x' } do: [:this | nil]])
  equals: 'PBValidationError: intent: unknown keywords [''kind'']; they are [''meaning'', ''requires'', ''commutes_with'', ''parameters'']'.
c that: 'an intent is a method of two arguments'
  is: (PBIntent named: 'i' with: { 'meaning' -> 'm' } do: [:this | nil]) numArgs equals: 2.

"=== test_an_invariant_keeps_its_examples_as_canonical_maps ==="
el := (PBInvariant expression: 'list_price > 0' with: { 'meaning' -> 'Positive'. 'enforced' -> false.
  'examples_conforming' -> { { 'list_price' -> 5 } }. 'examples_violating' -> { { 'list_price' -> (Decimal fromString: '0') } } })
  element: 'entity'.
c that: 'an invariant keeps its conforming examples' is: (el at: 'examples_conforming') equals: { dict value: { 'list_price' -> 5 } }.
c that: 'an invariant keeps its violating examples as canonical values'
  is: ((el at: 'examples_violating') first at: 'list_price') class equals: (PBCodec canonical: (Decimal fromString: '0')) class.
c that: 'an invariant without examples states none'
  is: (((PBInvariant expression: 'list_price > 0' with: { 'meaning' -> 'Positive' }) element: 'entity') includesKey: 'examples_conforming')
  equals: false.

"=== test_an_invariant_refuses_examples_that_are_not_maps_from_an_attribute_name ==="
{ 'list_price'. #(#('list_price' 1)). { { 1 -> 2 } }. { { '' -> 2 } }. 3 } do: [:bad |
  c that: 'an invariant refuses examples that are not maps from an attribute name'
    is: ((errorOf value: [PBInvariant expression: 'list_price > 0' with: { 'meaning' -> 'Positive'. 'examples_violating' -> bad }])
      includesSubstring: 'examples_violating')
    equals: true].

"=== test_unknown_allowed_is_stated_only_when_true ==="
c that: 'unknown_allowed is stated when true'
  is: (PBFieldDescriptor named: 'x' type: 'int' with: { 'unknown_allowed' -> true }) element
  equals: (dict value: { 'name' -> 'x'. 'kind' -> 'field'. 'value_type' -> 'int'. 'unknown_allowed' -> true }).
c that: 'unknown_allowed is not stated when false'
  is: (PBFieldDescriptor named: 'x' type: 'int' with: { 'unknown_allowed' -> false }) element
  equals: (dict value: { 'name' -> 'x'. 'kind' -> 'field'. 'value_type' -> 'int' }).
c that: 'unknown_allowed is a bool'
  is: (errorOf value: [PBFieldDescriptor named: 'x' type: 'int' with: { 'unknown_allowed' -> 1 }])
  equals: 'PBValidationError: Field ''x'', unknown_allowed: a bool, not 1'.
{ PBUnknown default. PBNoValue default } do: [:value |
  c that: 'a default of ' , value printString , ' is refused'
    is: ((errorOf value: [PBFieldDescriptor named: 'x' type: 'int' with: { 'unknown_allowed' -> true. 'default' -> value }])
      beginsWith: 'PBValidationError: Field ''x'', default: a catalogued value is never ')
    equals: true].

"=== PBValidity ==="
c that: 'a validity''s item' is: PBValidity default item
  equals: (dict value: { 'start' -> 'valid_from'. 'end' -> 'valid_to'. 'kind' -> 'date' }).
c that: 'a validity''s kind is date or datetime'
  is: (errorOf value: [PBValidity start: 'a' end: 'b' kind: 'time'])
  equals: 'PBValidationError: Validity, kind: ''date'' or ''datetime'', not ''time'''.
c that: 'a validity has two different fields'
  is: ((errorOf value: [PBValidity start: 'a' end: 'a' kind: 'date']) includesSubstring: 'a period has two different fields')
  equals: true.
c that: 'a validity''s fields are identifiers'
  is: ((errorOf value: [PBValidity start: '_a' end: 'b' kind: 'date']) beginsWith: 'PBValidationError: Validity, start: the name of a field')
  equals: true.

"=== the compiler: test_semantic_elements_move_into_the_registry_chain ==="
registry := Rc6CatalogFixture registry.
order := (registry chainOf: 'conformance.sales.Order') first.
c that: 'a type declaration''s chain' is: ((registry chainOf: 'conformance.sales.Order') collect: [:l | l module])
  equals: #('conformance.catalog_sales').
c that: 'a descriptor moves into the chain'
  is: { (order definitionNamed: 'number') kind. (order definitionNamed: 'number') value class }
  equals: { #descriptor. PBFieldDescriptor }.
c that: 'an intent is a method of the chain'
  is: { (order definitionNamed: 'add_line') kind. (order definitionNamed: 'add_line') isIntent } equals: #(#method true).
c that: 'the definitions are in the descriptors'' order'
  is: (order definitions collect: [:each | each key])
  equals: #('number' 'state' 'date' 'customer' 'lines' 'total' 'add_line' 'confirm').
c that: 'the entity fields move into the semantic declarations'
  is: { (order semantic at: 'meaning') beginsWith: 'A customer''s order'. order semantic at: 'key'. order semantic at: 'kind' }
  equals: #(true #('customer' 'number') 'entity').
c that: 'a relationship''s kind'
  is: ((registry chainOf: 'conformance.sales.OrderLine') first semantic at: 'kind') equals: 'relationship'.
c that: 'supertypes are registry parents'
  is: { registry parentsOf: 'conformance.sales.RushOrder'. (registry chainOf: 'conformance.sales.RushOrder') first semantic at: 'supertypes' }
  equals: #(#('conformance.sales.Order' 'base') #('conformance.sales.Order')).
c that: 'an invariant becomes a constraint'
  is: (((registry chainOf: 'conformance.sales.Customer') first semantic at: 'constraints') collect: [:each | each name])
  equals: #('credit_limit_respected').
c that: 'a plain extension''s semantic is its entity fields and constraints'
  is: ((registry chainOf: 'conformance.sales.Customer') first semantic includesKey: 'kind') equals: false.

"--- the module item: Review Focus 8 ---"
item := PBCatalogItems moduleItem: 'conformance.catalog_sales' in: registry.
c that: 'the elements of a module item are in the descriptors'' order'
  is: ((((item at: 'extensions') detect: [:each | (each at: 'extends') = 'conformance.sales.Order']) at: 'elements')
    collect: [:each | each at: 'name'])
  equals: #('number' 'state' 'date' 'customer' 'lines' 'total' 'add_line' 'confirm').
sales := PBCatalogItems moduleItem: 'conformance.catalog_sales' in: registry.
((sales at: 'extensions') detect: [:each | (each at: 'extends') = 'conformance.sales.Order'])
  at: 'elements' put: (((sales at: 'extensions') detect: [:each | (each at: 'extends') = 'conformance.sales.Order']) at: 'elements') reversed.
c that: 'a module item whose elements are in another order is another item' is: sales = item equals: false.
c that: 'a module item is computed afresh' is: (PBCatalogItems moduleItem: 'conformance.catalog_sales' in: registry) = item equals: true.
c that: 'the extension of a relationship states its kind'
  is: ((((item at: 'extensions') detect: [:each | (each at: 'extends') = 'conformance.sales.OrderLine']) at: 'entity') at: 'kind')
  equals: 'relationship'.
c that: 'a module the registry does not contain'
  is: (errorOf value: [PBCatalogItems moduleItem: 'acme_sales' in: registry])
  equals: 'PBValidationError: Semantic composition: the registry [''base'', ''conformance.catalog_base'', ''conformance.catalog_sales''] does not contain the module ''acme_sales'''.
"compose.py:385-386, the text recorded from rc6 (fix round 1, I1): the two items in Python's repr."
PBModule subclass: #DeclEnumTwiceModule.
DeclEnumTwiceModule class >> moduleName ^ 'prb.m'.
DeclEnumTwiceModule class >> extensions ^ { DeclEnumTwiceA. DeclEnumTwiceB }.
PBExtension subclass: #DeclEnumTwiceA.
DeclEnumTwiceA class >> typeName ^ 'prb.A'.
DeclEnumTwiceA class >> descriptors
  ^ { PBFieldDescriptor named: 's' type: (PBEnum values: #('a') with: { 'name' -> 'prb.S' }) }.
PBExtension subclass: #DeclEnumTwiceB.
DeclEnumTwiceB class >> typeName ^ 'prb.B'.
DeclEnumTwiceB class >> descriptors
  ^ { PBFieldDescriptor named: 's' type: (PBEnum values: #('b') with: { 'name' -> 'prb.S'. 'enforced' -> true. 'meaning' -> 'M' }) }.
c that: 'an enumeration declared twice in a module must agree'
  is: (errorOf value: [PBCatalogItems moduleItem: 'prb.m'
    in: (PBRegistry build: #('base' 'prb.m') from: (PBModuleDirectory modules: { PBBaseModule. DeclEnumTwiceModule }))])
  equals: 'PBValidationError: Semantic composition: module ''prb.m'' declares the enumeration ''prb.S'' twice, as {''name'': ''prb.S'', ''values'': [''a'']} and as {''name'': ''prb.S'', ''values'': [''b''], ''enforced'': True, ''meaning'': ''M''}'.
c that: 'plain: turns canonical collections into Dictionaries and Arrays'
  is: (PBCatalogItems plain: (PBFrozenDict withAssociations: { 'a' -> (PBTuple withAll: { PBFrozenList withAll: #(1 2) }) }))
  equals: (dict value: { 'a' -> #(#(1 2)) }).

"=== the compiler's refusals (classes.py:249-293, S1-D) ==="
PBExtension subclass: #DeclBoth.
DeclBoth class >> typeName ^ 'decl.Both'.
DeclBoth class >> extends ^ 'decl.Both'.
c that: 'typeName and extends together are refused'
  is: (errorOf value: [DeclBoth declarationFor: 'decl_m'])
  equals: 'PBValidationError: Module ''decl_m'', extension class DeclBoth: it answers both typeName (a type declaration) and extends (an extension); declare one'.

PBExtension subclass: #DeclParents.
DeclParents class >> typeName ^ 'decl.P'.
DeclParents class >> parents ^ #('decl.Q').
c that: 'parents on a type declaration are refused'
  is: (errorOf value: [DeclParents declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclParents (module ''decl_m''): parents is refused on a type declaration: its supertypes are its registry parents (declare supertypes)'.

PBExtension subclass: #DeclSupertypes.
DeclSupertypes class >> extends ^ 'decl.S'.
DeclSupertypes class >> supertypes ^ #('decl.T').
c that: 'supertypes on a plain extension are refused'
  is: (errorOf value: [DeclSupertypes declarationFor: 'decl_m'])
  equals: 'PBValidationError: Module ''decl_m'', extension of ''decl.S'': supertypes belong to a type declaration (typeName); an extension declares registry parents with parents'.

PBExtension subclass: #DeclBadType.
DeclBadType class >> typeName ^ 'Order'.
c that: 'a typeName is a type name'
  is: (errorOf value: [DeclBadType declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclBadType (module ''decl_m''): typeName is a type name such as ''acme.sales.Order'', not ''Order'''.

PBRelationship subclass: #DeclRelExtends.
DeclRelExtends class >> extends ^ 'decl.R'.
c that: 'a relationship is a type declaration'
  is: (errorOf value: [DeclRelExtends declarationFor: 'decl_m'])
  equals: 'PBValidationError: Module ''decl_m'', extension class DeclRelExtends: a PBRelationship subclass declares a relationship type: it answers typeName, not extends'.

"test_a_role_outside_a_relationship_is_refused"
PBExtension subclass: #DeclRoleOutside.
DeclRoleOutside class >> typeName ^ 'acme.refused.R'.
DeclRoleOutside class >> descriptors ^ { PBRoleDescriptor named: 'other' target: 'acme.refused.S' }.
c that: 'a role outside a relationship is refused'
  is: (errorOf value: [DeclRoleOutside declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclRoleOutside (module ''decl_m''): a PBRoleDescriptor is a role of a relationship; declare the class as a PBRelationship subclass, or use PBRelationDescriptor'.

PBExtension subclass: #DeclRoleExt.
DeclRoleExt class >> extends ^ 'acme.refused.R'.
DeclRoleExt class >> descriptors ^ { PBRoleDescriptor named: 'other' target: 'acme.refused.S' }.
c that: 'a plain extension that declares a role is of a relationship'
  is: ((DeclRoleExt declarationFor: 'decl_m') semantic at: 'kind') equals: 'relationship'.

PBExtension subclass: #DeclIdentified.
DeclIdentified class >> typeName ^ 'acme.refused.I'.
DeclIdentified class >> entity ^ { 'identified' -> true }.
c that: 'identified on an entity is refused'
  is: (errorOf value: [DeclIdentified declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclIdentified (module ''decl_m''): identified gives the atoms of a relationship a cell of their own, and an entity has one already; declare the class as a PBRelationship subclass, or remove identified'.

PBRelationship subclass: #DeclValidRel.
DeclValidRel class >> typeName ^ 'acme.refused.V'.
DeclValidRel class >> entity ^ { 'validity' -> PBValidity default }.
c that: 'validity on a relationship without identity is refused'
  is: (errorOf value: [DeclValidRel declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclValidRel (module ''decl_m''): validity gives the records of the type a period, and an atom of a relationship without identity never changes, so its period could never end; declare identified as true, so that each atom lives in a cell of its own, or remove validity'.

"classes.py:275-280 (fix round 1, I2): validity without identified is accepted only when a supertype is a relationship
 type; checked in the rc6 venv: class PrbLink(Relationship, Party) with __validity__ is refused, class SubLink(IdLink),
 IdLink a Relationship subclass, is accepted and is a relationship."
PBExtension subclass: #DeclPrbParty.
DeclPrbParty class >> typeName ^ 'prb.Party'.
PBRelationship subclass: #DeclPrbLink.
DeclPrbLink class >> typeName ^ 'prb.Link'.
DeclPrbLink class >> supertypes ^ #('prb.Party').
DeclPrbLink class >> entity ^ { 'validity' -> PBValidity default }.
c that: 'validity on a relationship whose supertypes are entities is refused'
  is: (errorOf value: [DeclPrbLink declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclPrbLink (module ''decl_m''): validity gives the records of the type a period, and an atom of a relationship without identity never changes, so its period could never end; declare identified as true, so that each atom lives in a cell of its own, or remove validity'.
PBRelationship subclass: #DeclPrbIdLink.
DeclPrbIdLink class >> typeName ^ 'prb.IdLink'.
DeclPrbIdLink class >> entity ^ { 'identified' -> true }.
DeclPrbIdLink class >> descriptors ^ { PBRoleDescriptor named: 'a' target: 'prb.Party' }.
PBRelationship subclass: #DeclPrbSubLink.
DeclPrbSubLink class >> typeName ^ 'prb.SubLink'.
DeclPrbSubLink class >> supertypes ^ #('prb.IdLink').
DeclPrbSubLink class >> entity ^ { 'validity' -> PBValidity default }.
c that: 'validity on a relationship whose supertype is a relationship'
  is: ((DeclPrbSubLink declarationFor: 'decl_m') semantic at: 'supertypes') equals: #('prb.IdLink').
PBExtension subclass: #DeclPrbSubLinkExt.
DeclPrbSubLinkExt class >> typeName ^ 'prb.SubLinkExt'.
DeclPrbSubLinkExt class >> supertypes ^ #('prb.SubLink').
DeclPrbSubLinkExt class >> entity ^ { 'validity' -> PBValidity default. 'identified' -> false }.
decl := DeclPrbSubLinkExt declarationFor: 'decl_m'.
c that: 'a type whose supertype is a relationship is a relationship'
  is: { decl semantic at: 'kind'. decl semantic at: 'identified' } equals: #('relationship' false).
PBRelationship subclass: #DeclPrbUnresolved.
DeclPrbUnresolved class >> typeName ^ 'prb.Unresolved'.
DeclPrbUnresolved class >> supertypes ^ #('prb.Nowhere').
DeclPrbUnresolved class >> entity ^ { 'validity' -> PBValidity default }.
c that: 'a supertype no loaded class declares is not a relationship'
  is: ((errorOf value: [DeclPrbUnresolved declarationFor: 'decl_m']) includesSubstring: 'so its period could never end')
  equals: true.

PBRelationship subclass: #DeclValidRelOk.
DeclValidRelOk class >> typeName ^ 'acme.accepted.V'.
DeclValidRelOk class >> entity ^ { 'validity' -> PBValidity default. 'identified' -> true }.
c that: 'validity on an identified relationship'
  is: ((DeclValidRelOk declarationFor: 'decl_m') semantic at: 'identified') equals: true.

"test_validity_is_a_semantic_declaration_in_every_spelling"
PBExtension subclass: #DeclValidityBad.
DeclValidityBad class >> typeName ^ 'acme.refused.Priced'.
DeclValidityBad class >> entity ^ { 'validity' -> 'x' }.
c that: 'validity is a PBValidity on a type declaration'
  is: (errorOf value: [DeclValidityBad declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclValidityBad (module ''decl_m''): validity: a PBValidity (PBValidity start:end:kind:), not ''x'''.
PBExtension subclass: #DeclValidityBadExt.
DeclValidityBadExt class >> extends ^ 'acme.refused.Priced'.
DeclValidityBadExt class >> entity ^ { 'validity' -> 'x' }.
c that: 'validity is a PBValidity on an extension'
  is: (errorOf value: [DeclValidityBadExt declarationFor: 'decl_m'])
  equals: 'PBValidationError: Module ''decl_m'', extension of ''acme.refused.Priced'': validity: a PBValidity (PBValidity start:end:kind:), not ''x'''.
PBExtension subclass: #DeclValidityOk.
DeclValidityOk class >> typeName ^ 'acme.accepted.Priced'.
DeclValidityOk class >> entity ^ { 'validity' -> PBValidity default }.
decl := DeclValidityOk declarationFor: 'decl_m'.
c that: 'validity is stated as its item'
  is: (decl semantic at: 'validity') equals: (dict value: { 'start' -> 'valid_from'. 'end' -> 'valid_to'. 'kind' -> 'date' }).
c that: 'validity adds its two fields'
  is: (decl definitions collect: [:each | each key]) equals: #('valid_from' 'valid_to').
c that: 'validity''s start field is required'
  is: ((decl definitions first value value element) at: 'required') equals: true.

"Fix round 1, M3: the semantic declarations are copied deeply, in and out, by the declaration and by its chain link."
(decl semantic at: 'validity') at: 'kind' put: 'datetime'.
c that: 'a declaration''s semantic answers a deep copy'
  is: ((decl semantic at: 'validity') at: 'kind') equals: 'date'.
named := dict value: { 'validity' -> (dict value: { 'start' -> 'a'. 'end' -> 'b'. 'kind' -> 'date' }) }.
decl := PBExtensionDeclaration registryName: 'acme.x.T' parents: #() definitions: #() qualname: 'T' semantic: named.
(named at: 'validity') at: 'kind' put: 'datetime'.
c that: 'a declaration keeps a deep copy of its semantic'
  is: ((decl semantic at: 'validity') at: 'kind') equals: 'date'.
named := dict value: { 'key' -> (Array with: 'a') }.
field := PBChainLink registryName: 'acme.x.T' module: 'm' position: 1 definitions: #() qualname: 'T' semantic: named.
(named at: 'key') at: 1 put: 'z'.
(field semantic at: 'key') at: 1 put: 'y'.
c that: 'a chain link keeps and answers a deep copy of its semantic'
  is: (field semantic at: 'key') equals: #('a').
PBExtension subclass: #DeclValidityDeclared.
DeclValidityDeclared class >> typeName ^ 'acme.accepted.Declared'.
DeclValidityDeclared class >> entity ^ { 'validity' -> PBValidity default }.
DeclValidityDeclared class >> descriptors ^ { PBFieldDescriptor named: 'valid_from' type: 'date' with: { 'label' -> 'From' } }.
c that: 'validity keeps a declared field'
  is: ((DeclValidityDeclared declarationFor: 'decl_m') definitions collect: [:each | each value value element at: 'label' ifAbsent: [nil]])
  equals: { dict value: { 'und' -> 'From' }. nil }.
PBExtension subclass: #DeclValidityClash.
DeclValidityClash class >> typeName ^ 'acme.refused.Clash'.
DeclValidityClash class >> entity ^ { 'validity' -> PBValidity default }.
DeclValidityClash class >> descriptors ^ { PBFieldDescriptor named: 'valid_to' type: 'datetime' }.
c that: 'validity refuses a bound declared of another kind'
  is: (errorOf value: [DeclValidityClash declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclValidityClash (module ''decl_m''): validity names ''valid_to'' as a bound of its period, a field of kind ''date'' (a date), and the class declares ''valid_to'' otherwise (PBFieldDescriptor(''valid_to'')); declare it as PBFieldDescriptor named: ''valid_to'' type: ''date'', or leave it out and PBValidity declares it'.
PBExtension subclass: #DeclValidityClashData.
DeclValidityClashData class >> typeName ^ 'acme.refused.ClashData'.
DeclValidityClashData class >> entity ^ { 'validity' -> (PBValidity start: 'since' end: 'until' kind: 'datetime') }.
DeclValidityClashData class >> since ^ 'x'.
c that: 'validity refuses a bound that is not a field, in repr'
  is: (errorOf value: [DeclValidityClashData declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclValidityClashData (module ''decl_m''): validity names ''since'' as a bound of its period, a field of kind ''datetime'' (a datetime), and the class declares ''since'' otherwise (''x''); declare it as PBFieldDescriptor named: ''since'' type: ''datetime'', or leave it out and PBValidity declares it'.

"test_malformed_semantic_dunders_are_refused"
PBExtension subclass: #DeclBadLabel.
DeclBadLabel class >> typeName ^ 'acme.refused.Bad'.
DeclBadLabel class >> entity ^ { 'label' -> 3 }.
PBExtension subclass: #DeclBadKey.
DeclBadKey class >> typeName ^ 'acme.refused.Bad'.
DeclBadKey class >> entity ^ { 'key' -> 'name' }.
PBExtension subclass: #DeclBadMeaning.
DeclBadMeaning class >> typeName ^ 'acme.refused.Bad'.
DeclBadMeaning class >> entity ^ { 'meaning' -> '' }.
PBExtension subclass: #DeclBadKeyword.
DeclBadKeyword class >> typeName ^ 'acme.refused.Bad'.
DeclBadKeyword class >> entity ^ { 'colour' -> 'red' }.
c that: 'a malformed entity label is refused'
  is: (errorOf value: [DeclBadLabel declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclBadLabel (module ''decl_m''): label: a str or a dict from language tag to text, not 3'.
c that: 'a malformed entity key is refused'
  is: (errorOf value: [DeclBadKey declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclBadKey (module ''decl_m''): key: a list of names, not ''name'''.
c that: 'an empty entity meaning is refused'
  is: (errorOf value: [DeclBadMeaning declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclBadMeaning (module ''decl_m''): meaning: a non-empty str, not '''''.
c that: 'an unknown entity keyword is refused'
  is: (errorOf value: [DeclBadKeyword declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclBadKeyword (module ''decl_m''): unknown entity keywords [''colour'']; they are [''meaning'', ''label'', ''help'', ''synonyms'', ''key'', ''certification'', ''abstract'', ''disjoint_with'', ''complete'', ''identified'', ''validity'']'.
PBExtension subclass: #DeclBadConstraint.
DeclBadConstraint class >> typeName ^ 'acme.refused.Bad'.
DeclBadConstraint class >> descriptors ^ { 'x' }.
c that: 'descriptors holds descriptors, intents and invariants'
  is: (errorOf value: [DeclBadConstraint declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclBadConstraint (module ''decl_m''): descriptors holds descriptors, intents and invariants, not ''x'''.
PBExtension subclass: #DeclTwoConstraints.
DeclTwoConstraints class >> typeName ^ 'acme.refused.Two'.
DeclTwoConstraints class >> descriptors
  ^ { PBInvariant expression: 'a < b' with: { 'meaning' -> 'm'. 'name' -> 'r' }.
      PBInvariant expression: 'a <= b' with: { 'meaning' -> 'm'. 'name' -> 'r' } }.
c that: 'two constraints are not named alike'
  is: (errorOf value: [DeclTwoConstraints declarationFor: 'decl_m'])
  equals: 'PBValidationError: Semantic class DeclTwoConstraints (module ''decl_m''): constraints: two constraints are named alike ([''r'', ''r''])'.

"Fix round 1, M9: the first refusal of a declaration with several faults is Python's (classes.py prepare_semantic_class:
 the entity fields in their declared order, then the period fields, then the intents' names; checked in the rc6 venv)."
PBExtension subclass: #DeclOrderLabel.
DeclOrderLabel class >> typeName ^ 'prb.A'.
DeclOrderLabel class >> entity ^ { 'label' -> 3. 'meaning' -> '' }.
PBExtension subclass: #DeclOrderMeaning.
DeclOrderMeaning class >> typeName ^ 'prb.B'.
DeclOrderMeaning class >> entity ^ { 'meaning' -> ''. 'label' -> 3 }.
PBExtension subclass: #DeclOrderIntent.
DeclOrderIntent class >> typeName ^ 'prb.C'.
DeclOrderIntent class >> entity ^ { 'meaning' -> '' }.
DeclOrderIntent class >> descriptors ^ { PBIntent named: 'create' with: { 'meaning' -> 'x' } do: [:this | nil] }.
c that: 'the first refusal follows the declared order of the entity fields, before the intents'' names'
  is: ({ DeclOrderLabel. DeclOrderMeaning. DeclOrderIntent } collect: [:each | errorOf value: [each declarationFor: 'decl_m']])
  equals: #('PBValidationError: Semantic class DeclOrderLabel (module ''decl_m''): label: a str or a dict from language tag to text, not 3'
            'PBValidationError: Semantic class DeclOrderMeaning (module ''decl_m''): meaning: a non-empty str, not '''''
            'PBValidationError: Semantic class DeclOrderIntent (module ''decl_m''): meaning: a non-empty str, not ''''').

"test_semantic_elements_need_a_declared_type_name"
PBExtension subclass: #DeclUnnamed.
DeclUnnamed class >> descriptors ^ { PBFieldDescriptor named: 'n' type: 'int' }.
c that: 'semantic elements need a typeName or extends'
  is: ((errorOf value: [DeclUnnamed declarationFor: 'decl_m']) beginsWith: 'PBValidationError: The registry name of an extension in module ''decl_m''')
  equals: true.

"test_an_extension_has_extension_as_its_only_base_and_names_its_type"
PBExtension subclass: #DeclExtOk.
DeclExtOk class >> extends ^ 'acme.x.T'.
DeclExtOk class >> parents ^ #('acme.x.P').
DeclExtOk class >> descriptors ^ { PBFieldDescriptor named: 'n' type: 'int' }.
DeclExtOk class >> kind ^ 'plain data'.
DeclExtOk class >> helper ^ [:this | 1].
decl := DeclExtOk declarationFor: 'decl_m'.
c that: 'an extension states its parents' is: decl parents equals: #('acme.x.P').
c that: 'an extension''s definitions: descriptors first, then the selectors'
  is: (decl definitions collect: [:each | { each key. each value kind }])
  equals: #(#('n' #descriptor) #('helper' #method) #('kind' #data)).
c that: 'an extension''s semantic is empty without entity fields' is: decl semantic isEmpty equals: true.

"test_the_decorator_keeps_its_refusals"
PBExtension subclass: #DeclPrivate.
DeclPrivate class >> extends ^ 'acme.x.T'.
DeclPrivate class >> descriptors ^ { PBFieldDescriptor named: '_private' type: 'int' }.
PBExtension subclass: #DeclPrivateData.
DeclPrivateData class >> extends ^ 'acme.x.T'.
DeclPrivateData class >> _private ^ 1.
PBExtension subclass: #DeclInitData.
DeclInitData class >> extends ^ 'acme.x.T'.
DeclInitData class >> __init__ ^ 1.
PBExtension subclass: #DeclExtendsData.
DeclExtendsData class >> extends ^ 'acme.x.T'.
DeclExtendsData class >> __extends__ ^ 1.
c that: 'a descriptor or a data selector named with a leading underscore is refused'
  is: ({ DeclPrivate. DeclPrivateData } collect: [:each | errorOf value: [each declarationFor: 'decl_m']])
  equals: #('PBValidationError: Module ''decl_m'', extension of ''acme.x.T'': definition ''_private'': a name starting with ''_'' is not a definition'
            'PBValidationError: Module ''decl_m'', extension of ''acme.x.T'': definition ''_private'': a name starting with ''_'' is not a definition').
"protoST does not list a selector starting with two underscores (Behavior >> selectors), so __init__ and __extends__,
 which Python refuses as data names, are never definitions here: not refused, and not declared (deviations.md,
 Declarations)."
c that: 'a selector starting with two underscores is no definition'
  is: { (DeclInitData declarationFor: 'decl_m') definitions. (DeclExtendsData declarationFor: 'decl_m') definitions }
  equals: #(#() #()).
PBExtension subclass: #DeclAccepted.
DeclAccepted class >> extends ^ 'acme.x.T'.
DeclAccepted class >> entity ^ { 'meaning' -> 'A thing' }.
DeclAccepted class >> descriptors ^ { PBFieldDescriptor named: 'n' type: 'int' }.
c that: 'entity fields beside a field are accepted'
  is: ((DeclAccepted declarationFor: 'decl_m') semantic)
  equals: (dict value: { 'meaning' -> 'A thing' }).

"--- reserved names ---"
PBExtension subclass: #DeclReserved.
DeclReserved class >> extends ^ 'acme.x.T'.
DeclReserved class >> descriptors ^ { PBFieldDescriptor named: 'entity' type: 'int' }.
c that: 'a descriptor named as a reserved selector is refused'
  is: (errorOf value: [DeclReserved declarationFor: 'decl_m'])
  equals: 'PBValidationError: Module ''decl_m'', extension of ''acme.x.T'': definition ''entity'': the name is a reserved selector of an extension class [''extends'', ''parents'', ''typeName'', ''supertypes'', ''entity'', ''descriptors'']'.
PBExtension subclass: #DeclPrimitive.
DeclPrimitive class >> extends ^ 'acme.x.T'.
DeclPrimitive class >> descriptors ^ { PBIntent named: 'update' with: { 'meaning' -> 'm' } do: [:this | nil] }.
c that: 'an intent named as a session primitive is refused'
  is: (errorOf value: [DeclPrimitive declarationFor: 'decl_m'])
  equals: 'PBValidationError: Module ''decl_m'', extension of ''acme.x.T'': an intent may not be named ''update'': the intent log records the session operation of that name, and the two would read alike'.
PBExtension subclass: #DeclTwice.
DeclTwice class >> extends ^ 'acme.x.T'.
DeclTwice class >> descriptors ^ { PBFieldDescriptor named: 'n' type: 'int' }.
DeclTwice class >> n ^ 3.
c that: 'a descriptor and a selector of one name are refused'
  is: (errorOf value: [DeclTwice declarationFor: 'decl_m'])
  equals: 'PBValidationError: Module ''decl_m'', extension of ''acme.x.T'': definition ''n'': the name is defined more than once'.
PBExtension subclass: #DeclNotArray.
DeclNotArray class >> extends ^ 'acme.x.T'.
DeclNotArray class >> descriptors ^ 3.
c that: 'descriptors answers an Array'
  is: (errorOf value: [DeclNotArray declarationFor: 'decl_m'])
  equals: 'PBValidationError: Extension class DeclNotArray: descriptors answers an Array of descriptors, intents and invariants, not 3'.

"--- the definitions of a declaration ---"
c that: 'a descriptor definition holds a descriptor'
  is: (errorOf value: [PBDefinition descriptor: 3])
  equals: 'PBValidationError: A descriptor definition is a PBDescriptor (PBFieldDescriptor, ...), not 3'.
c that: 'an intent definition holds an intent'
  is: (errorOf value: [PBDefinition intent: 3])
  equals: 'PBValidationError: An intent definition is a PBIntent, not 3'.
c that: 'two descriptor definitions of equal descriptors are equal'
  is: (PBDefinition descriptor: (PBFieldDescriptor named: 'n' type: 'int')) = (PBDefinition descriptor: (PBFieldDescriptor named: 'n' type: 'int'))
  equals: true.

c report displayNl.
