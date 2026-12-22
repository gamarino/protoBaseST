"""Records what proto_db v2.0.0rc6's semantic session answers when rc6's own tests read entity versions (plan phase 3,
Tasks 12a and 12b; tests/interop/_rc6_entity_reads.sh, tests/unit/entity_read_fields.st and entity_read_roles.st).

    py_rc6_entity_reads.py ROOT OUTDIR [SET]

SET is "fields" (the default: the test functions of Task 12a, TESTS), "roles" (those of Task 12b, ROLE_TESTS),
"lineage" (those of Task 13, LINEAGE_TESTS: valid time, lineage and relationship identity), "query" (those of Task
14a, QUERY_TESTS: the queries, shape checks and planner translations the test functions make), "aggregate" (those
of Task 14b, AGGREGATE_TESTS: the same calls, the queries with an aggregate or a group_by among them), "starting"
(STARTING_TESTS, Task 14b: the get, attribute, navigate and query reads of two tests whose reads no other set
holds, see below), or one of the three sets of Task 15's rows (CHECK_SETS: "checks", "diagnostics" and "enforced",
the session queries and diagnose calls of CHECK_TESTS, DIAGNOSTIC_TESTS and ENFORCED_TESTS), "agent" (Task 18,
below) or "front" (FRONT_TESTS, Task 19: get, attribute and record_attribute reads, below).

ROOT is a directory holding rc6's tests/ and docs/, extracted with the extraction recipe (git archive of the pinned rc6
commit). Each test function of TESTS (below) is run by a minimal stand-in for pytest (fixtures with yield, of the test
module or of tests/unit/conftest.py, raises, monkeypatch and tmp_path: the features these tests use), with the test
module's MemoryStorage replaced by a FileStorage over a new directory OUTDIR/spaces/<n>, so that the spaces the test
writes stay on disk for protoBaseST to read. Every outermost call the test makes into these reads is recorded with
what rc6 answered:

    attribute(cell, name)     Operations.attribute: what reading the attribute name of the version of the entity in
                              cell answers (version.name, version[name])
    navigate(cell, role)      Operations.navigate (session.navigate): what navigating the role answers from the
                              version of the entity in cell, or from the entity's handle
    notes(cell)               SemanticSession.notes: the notes of the entity in cell (session.notes(h), version.notes())
    notes_usage(type_name)    SemanticSession.notes_usage(type_name) (type_name null: every type)
    lineage(cell)             SemanticSession.lineage: the members of the lineage of the entity in cell (given as its
                              handle, or as a version when "version" is true), each {"entity", "start", "end",
                              "predecessors", "successors"} (Task 13)
    size(cell, steps)         len() of the members a path's last step navigated (Task 13)
    includes(cell, steps, item)
                              whether those members hold the version item designates, a path ({"cell", "steps"}):
                              Members.__contains__ (Task 13)
    collection_count(cell, steps)
                              the count of the stored collection of those members (Members.collection.count; null
                              while the end holds nothing) (Task 13)
    valid_at                  SemanticSession.valid_at: the session's valid-time date, or null (Task 13)

In the set query (Task 14a), only these calls are recorded, each when a test function makes it itself:

    query(tree, members)      SemanticSession.query: the tree and the members flag in the typed forms of the corpus
                              recorder (py_rc6_semantic_record.py arg_form), the answer in its answer form (rows,
                              explain, version, query, terms, caveats and members as the session gave them)
    check_query(tree)         entities.check_query: null, or the refusal
    to_planner(ast, defaults) expressions.to_planner: the planner expression's describe() (null for none), defaults
                              the sorted names given

A parametrized test function (pytest.mark.parametrize, combined as pytest combines its marks) runs once per parameter
set, its id suffixed [i]. The sets lineage and query name cells by numbered_cells (below).

The sets aggregate and starting record the calls of the set query the same way. The set starting also records

    get(cell)                 SemanticSession.get, called by a test function itself: the version's row form; and a
                              raw Transaction.get_mutable(cell) a test function makes itself, recorded as the get
                              of that cell through a semantic session over the same transaction (its type_name is
                              the stored record's type, which the test reads as type(record).__name__)
    attribute, navigate       as in the set fields

and, for rc6's test_a_fresh_process_reads_records_of_a_data_type_without_its_code, what its second rc6 process
(run_python of OPEN_AND_READ_VISITS) prints, as the test's "output" (its stdout lines), with the reads that process
makes, repeated by this recorder on the space that process left (at its last version, through a session of this
process, which loads the code modules only, as that process does): the get of the first visit, its attribute
'long' and the extent query that process prints.

The calls of Task 13 (lineage, size, includes, collection_count and valid_at) are recorded in the set lineage only,
and only when a test function makes them itself, never when proto_db makes them while it answers another call. A call of a session opened with a
valid_at (D111) records it as "valid_at": {"date": ISO 8601 text} or {"datetime": ISO 8601 text}; the replay opens
its session at that date.

A version is addressed by a path (Task 12b): the cell of an entity, then "steps", each [role, index], the role
navigated and, for a many end, the position of the member in the members' traversal order (null for a one end). A
version the session gave by get (or a query) is its cell with no steps; a version a role gave (a bound version, a
relationship atom, a member) carries the path it was reached by, kept as the test navigates. A version answers as
the semantic recorder's row form ({"entity", "type_name", "values"}, "bound" for a bound version) and the members of
a many end as {"members": [each member's form, in traversal order], "ordered": bool}. A read whose answer has no
JSON form (an intent bound to a version: Task 19) and a read of a version with no path (a relationship atom reached
otherwise than by navigation) are not recorded; they are counted by kind in the test's "unrecorded". A read through a transaction that holds writes of its own is repeated on a fresh session
over Database.snapshot_at(transaction.snapshot_ref): when the two outcomes differ the read is "pending" (it reads
writes no version holds) and is counted, not recorded; otherwise it is recorded at the transaction's version, which
protoBaseST opens with snapshotAt:.

The set front (Task 19, FRONT_TESTS) records the get and attribute reads of the rc6 tests whose assertions the front
end ports (tests/unit/model_view.st reads them through PBModelView entityAt: and the accessors), and

    record_attribute(cell, name)
                              what reading the attribute name off the record of the version of the entity in cell
                              answers (rc6's version.record.name, DBObject attribute access), when a test function
                              reads the record itself

The set agent (Task 18) records the agent operations of AGENT_OPERATIONS (list_entities, describe, query,
check_query, verified_queries) a test function of AGENT_TESTS calls itself, each with its arguments as the agent receives them, the
current version of its database at the call and rc6's answer or refusal ("fn": "agent_<name>"). A call a test
function makes itself to any other function of the agent's module (history, _caveats, to_json, ...) is a
hold-out, counted in the test's "unrecorded" as "agent <name>". Only module-level functions of the agent's module
are counted: a call of a class-level internal (``_Strictest.rule_withheld``) or of another module's internal
(``describe_operand`` of proto_db.semantic.expressions) is neither recorded nor counted here; the rc6 tests that
make one are ported in tests/unit/agent_fail_closed.st, which records them. The session's query, check_query, to_planner,
diagnose and verified_queries calls these test functions make themselves (the session halves their assertions
compare an agent answer with) are recorded as the sets query and checks record them. A call in raw mode
or of the experiment's baseline is phase 6 and counted in the test's "unrecorded" ("agent raw <name>", "agent
baseline <name>"); a failure not of proto_db a test plants is counted as "agent <name>: <class>". In calls.json a
pager token and a version ref are written "<token>", and the rows of an answer are sorted (their order over a Set
end follows the hash of the random cell names); run.json keeps both as rc6 answered, and the replay compares them so.

An answer is written as rc6's agent JSON writes it (proto_db.agent.operations.to_json: a Decimal as its text, a date
in ISO 8601, UNKNOWN as {"unknown": true}, NO_VALUE as {"no_value": true}, a handle as {"cell": name}); a refusal is
{"class": rc6's class name, "text": str(e)}. A refusal a test's pytest.raises catches is recorded too.

Two files are written:
- OUTDIR/run.json: {"tests": [{"id", "outcome", "unrecorded": {kind: count}, "pending": count, and in the set
  starting "output" when a second process printed some}], "calls": [{"test", "fn", "space", "database", "ref",
  "number", "cell", "steps" (when not empty), "name", "role" or "type_name", "answer" or "refusal"}]}: what the
  replay reads (space a directory under OUTDIR/spaces, ref the version's reference in base64);
- OUTDIR/calls.json: the same calls without what differs between two runs (the space directory, the ref (and the
  ref of a query answer's version, written "<ref>"), the
  random part of a cell name: every cell name '<type>#<32 hex digits>' is numbered per test, '<type>#<n>', in the
  order the test's calls first name it; a statement id 'stmt#<32 hex digits>' likewise; the members of an unordered
  end sorted, since a Set's traversal order follows the hash of the random cell names), one call per line: the form
  whose count and SHA-256 the harness pins. The recording is deterministic in that form.

A test that fails under rc6, or a call that raises an exception not of proto_db, fails the recording (exit 1).
"""
import contextlib
import base64
import datetime
import importlib
import inspect
import json
import os
import re
import shutil
import sys
import tempfile
import types

ROOT, OUTDIR = sys.argv[1:3]
SET = sys.argv[3] if len(sys.argv) > 3 else "fields"

#: The rc6 test functions recorded: the rows of the semantic, statements and migrations checklists that plan Task 12a
#: owns and that read a database a test writes (the in-memory rows of test_semantic_classes.py are checked by
#: tests/unit/entity_read_fields.st on records built in memory, and recorded here only for their outcome).
TESTS = [
    "unit/test_semantic_unknown.py::test_absent_still_reads_none_without_the_opt_in",
    "unit/test_semantic_unknown.py::test_unknown_and_no_value_read_as_themselves",
    "unit/test_semantic_statement_kinds.py::test_a_defined_concept_is_read_on_a_version",
    "unit/test_semantic_statement_kinds.py::test_a_defined_concept_that_reads_itself_is_refused_on_read",
    "unit/test_semantic_data_modules.py::test_a_data_module_adds_a_field_and_a_computed",
    "unit/test_semantic_data_modules.py::test_a_data_field_reads_none_when_absent",
    "unit/test_semantic_data_types.py::test_records_of_a_data_type_are_created_read_updated_and_queried",
    "unit/test_semantic_data_types.py::test_notes_attach_to_a_record_of_a_data_type",
    "unit/test_semantic_data_types.py::test_a_data_type_may_specialize_a_code_type",
    "unit/test_semantic_data_types.py::test_a_data_subtype_of_a_code_type_inherits_its_defaults_and_intents_and_requires_its_own_role",
    "unit/test_semantic_notes.py::test_a_note_is_read_through_notes_and_its_name_reads_none",
    "unit/test_semantic_notes.py::test_notes_usage_counts_by_type_and_name",
    "unit/test_semantic_notes.py::test_a_transaction_reads_its_own_notes_and_a_snapshot_reads_its_version",
    "unit/test_semantic_notes.py::test_version_note_is_a_method_and_an_attribute_named_note_reads_by_item",
    "unit/test_semantic_notes.py::test_notes_live_in_their_own_root",
    "unit/test_semantic_notes.py::test_notes_usage_filters_by_type",
    "unit/test_semantic_migrations.py::test_a_record_written_in_the_old_shape_after_the_migration_converts_on_read",
    "unit/test_semantic_backfill.py::test_a_field_turned_into_a_role_is_refused_naming_its_migration",
    "unit/test_semantic_classes.py::test_absent_field_resolves_to_its_default_or_none",
    "unit/test_semantic_classes.py::test_a_computed_reads_an_rc4_data_default",
    "unit/test_semantic_classes.py::test_a_computed_reading_another_computed_sees_missing",
    "unit/test_semantic_classes.py::test_supertype_extension_reaches_the_subtype",
    "unit/test_semantic_classes.py::test_subclass_presentation_wins_over_supertype_extensions_in_resolution",
    "unit/test_semantic_classes.py::test_multiple_semantic_bases_follow_c3_in_resolution",
    # Task 22: the read-time conversions of a note promotion (migrations.py promote_note) and the kind a migration in
    # force gives a field, rows the checklists left deferred to Tasks 10 and 7.
    "unit/test_semantic_notes.py::test_a_note_is_promoted_to_a_field_by_a_migration",
    "unit/test_semantic_notes.py::test_before_the_promotion_the_declared_field_reads_none",
    "unit/test_semantic_notes.py::test_a_record_that_holds_the_field_is_not_converted",
    "unit/test_semantic_notes.py::test_a_field_written_none_after_the_promotion_stays_none",
    "unit/test_semantic_notes.py::test_a_conversion_reads_the_note_under_its_name",
    "unit/test_semantic_notes.py::test_a_promoted_field_renamed_later_keeps_reading_the_note",
    "unit/test_semantic_expression_kinds.py::test_an_expression_over_a_field_a_migration_retyped_is_judged_by_the_kind_in_force",
]

#: The rc6 test functions of the rows plan Task 12b owns that read a database a test writes (the in-memory rows of
#: test_semantic_classes.py are checked by tests/unit/entity_read_roles.st on records built in memory).
ROLE_TESTS = [
    "unit/test_semantic_relations.py::test_relationship_atom_is_shared_by_both_collections",
    "unit/test_semantic_relations.py::test_version_binding_keeps_the_product_as_sold",
    "unit/test_semantic_relations.py::test_role_typed_by_supertype_accepts_a_subtype",
    "unit/test_semantic_relations.py::test_a_maintained_aggregate_added_to_existing_entities_is_computed_then_maintained",
    "unit/test_semantic_empty_aggregates.py::test_a_maintained_aggregate_of_a_new_entity_reads_in_its_kind",
]

#: The rc6 test functions of the rows plan Task 13 owns that read a database a test writes: a lineage role read at a
#: session date or now, the members of a many end read at a date, lineage(), and an identified relationship atom
#: (its notes, and as the target of another relationship's role).
LINEAGE_TESTS = [
    "unit/test_semantic_lineage.py::test_a_lineage_role_follows_the_member_that_holds_at_the_session_date",
    "unit/test_semantic_lineage.py::test_without_a_date_a_lineage_role_reads_now",
    "unit/test_semantic_lineage.py::test_an_entity_with_a_period_is_its_own_lineage",
    "unit/test_semantic_lineage.py::test_a_lineage_with_two_members_at_the_date_is_refused_naming_them",
    "unit/test_semantic_lineage.py::test_a_relationship_role_bound_by_lineage_and_one_bound_by_identity",
    "unit/test_semantic_lineage.py::test_a_period_of_datetimes_and_a_session_date_of_another_kind",
    "unit/test_semantic_lineage.py::test_the_session_date_filters_navigation_of_a_many_end",
    "unit/test_semantic_lineage.py::test_navigation_of_ends_without_a_period_is_not_filtered",
    "unit/test_semantic_lineage.py::test_lineage_lists_the_members_in_order_of_their_periods",
    "unit/test_semantic_lineage.py::test_lineage_through_a_snapshot_reads_the_version",
    "unit/test_semantic_relationship_identity.py::test_an_identified_atom_carries_notes",
    "unit/test_semantic_relationship_identity.py::test_an_identified_relationship_is_a_role_target",
]

#: The rc6 test functions of the rows plan Task 14a owns that run a query (SemanticSession.query), check a query's
#: shape (entities.check_query) or translate a term for the planner (expressions.to_planner), called by the test
#: function itself; a parametrized one is run once per parameter set, its id suffixed [i] (i from 0).
QUERY_TESTS = [
    "unit/test_semantic_agent_writes.py::test_a_parameter_is_valid_only_in_a_verified_query",
    "unit/test_semantic_expressions.py::test_to_planner_translates_simple_predicates",
    "unit/test_semantic_expressions.py::test_to_planner_returns_none_for_two_attributes",
    "unit/test_semantic_expressions.py::test_a_query_refuses_an_over_deep_tree_before_evaluating_any_of_it",
    "unit/test_semantic_expressions.py::test_a_comparison_with_an_unknown_constant_is_never_given_to_the_planner",
    "unit/test_semantic_migrations.py::test_a_query_reads_converted_records_by_the_new_name_and_the_alias",
    "unit/test_semantic_migrations.py::test_an_index_declared_after_a_rename_reads_every_record",
    "unit/test_semantic_relations.py::test_sales_by_order_date_use_the_index",
    "unit/test_semantic_relations.py::test_a_member_attribute_index_and_a_refused_shape",
    "unit/test_semantic_relations.py::test_a_maintained_aggregate_added_to_existing_entities_is_computed_then_maintained",
    "unit/test_semantic_extent.py::test_the_shape_of_an_extent",
    "unit/test_semantic_extent.py::test_an_extent_is_an_origin_of_the_from_only",
    "unit/test_semantic_extent.py::test_an_extent_of_a_type_the_catalog_does_not_describe_is_refused",
    "unit/test_semantic_extent.py::test_an_extent_is_every_entity_of_the_type_and_its_subtypes_in_cell_name_order",
    "unit/test_semantic_extent.py::test_an_extent_with_where_select_order_and_limit",
    "unit/test_semantic_extent.py::test_an_extent_with_of_type",
    "unit/test_semantic_extent.py::test_an_extent_finds_an_entity_reclassified_into_a_subtype",
    "unit/test_semantic_extent.py::test_an_empty_extent",
    "unit/test_semantic_extent.py::test_a_cell_handle_is_the_entity_an_extent_row_reads",
    "unit/test_semantic_extent.py::test_an_extent_finds_an_entity_in_a_cell_named_for_a_second_supertype",
    "unit/test_semantic_query_keys.py::test_order_by_and_limit_name_the_customer_closest_to_its_limit",
    "unit/test_semantic_query_keys.py::test_a_member_lacking_the_ordered_term_sorts_last_and_never_wins_a_limit",
    "unit/test_semantic_query_keys.py::test_ties_keep_the_scan_order_and_a_second_key_breaks_them",
    "unit/test_semantic_query_keys.py::test_check_query_refuses_malformed_keys",
    "unit/test_semantic_unknown.py::test_a_where_on_unknown_selects_with_is_unknown",
    "unit/test_semantic_valid_time.py::test_valid_at_composes_with_as_of",
    "unit/test_semantic_valid_time.py::test_a_period_of_datetimes",
    "unit/test_semantic_valid_time.py::test_the_valid_at_operator_in_a_defined_concept",
    "unit/test_semantic_lineage.py::test_a_lineage_with_two_members_at_the_date_is_refused_naming_them",
    "unit/test_semantic_relationship_identity.py::test_the_extent_of_an_identified_relationship_reads_its_cells",
    "unit/test_semantic_relationship_identity.py::test_a_via_row_of_an_identified_atom_carries_its_entity",
    "unit/test_semantic_erp_experiment.py::test_the_starting_cells_are_what_the_fixtures_promise",
    "unit/test_semantic_statement_kinds.py::test_a_defined_concept_is_queryable",
    "unit/test_semantic_data_types.py::test_records_of_a_data_type_are_created_read_updated_and_queried",
    "unit/test_semantic_data_types.py::test_a_data_type_may_specialize_a_code_type",
]

#: The rc6 test functions of the rows plan Task 14b owns that run a query with an aggregate or a group_by, called by
#: the test function itself (test_a_verified_query_whose_parameter_matches_nothing_answers_a_decimal runs its query
#: through operations.query only, plan Task 18).
AGGREGATE_TESTS = [
    "unit/test_semantic_relations.py::test_query_select_aggregate_and_residual",
    "unit/test_semantic_extent.py::test_an_extent_with_aggregates_and_groups",
    "unit/test_semantic_query_keys.py::test_group_by_sums_the_orders_of_each_customer",
    "unit/test_semantic_query_keys.py::test_max_of_an_expression",
    "unit/test_semantic_query_keys.py::test_avg_of_the_widget_prices",
    "unit/test_semantic_query_keys.py::test_limit_cuts_grouped_rows_after_the_order",
    "unit/test_semantic_query_keys.py::test_an_aggregate_with_no_contributing_term_is_a_row_without_the_key",
    "unit/test_semantic_query_keys.py::test_members_without_the_group_term_form_one_group_read_as_none",
    "unit/test_semantic_empty_aggregates.py::test_a_decimal_sum_over_no_member_is_the_decimal_zero",
    "unit/test_semantic_empty_aggregates.py::test_an_int_sum_over_no_member_stays_the_int_zero",
    "unit/test_semantic_empty_aggregates.py::test_a_sum_of_a_decimal_expression_over_no_member_is_decimal",
    "unit/test_semantic_empty_aggregates.py::test_a_computed_aggregate_over_no_member_is_decimal",
    "unit/test_semantic_empty_aggregates.py::test_a_grouped_decimal_sum_answers_decimal",
    "unit/test_semantic_unknown.py::test_a_sum_skips_unknown_and_says_how_many",
    "unit/test_semantic_unknown.py::test_aggregates_skip_both_and_count_counts_members",
    "unit/test_semantic_unknown.py::test_no_caveat_when_nothing_unknown_was_skipped",
    "unit/test_semantic_unknown.py::test_a_nested_aggregate_reports_the_path_of_its_term",
    "unit/test_semantic_unknown.py::test_group_by_keeps_each_kind_apart_and_order_by_puts_them_last",
    "unit/test_semantic_valid_time.py::test_valid_at_keeps_the_records_whose_period_holds_the_date",
    "unit/test_semantic_valid_time.py::test_the_valid_at_operator_in_a_where",
    "unit/test_semantic_lineage.py::test_a_query_step_through_a_lineage_role_resolves_at_the_query_date",
    "unit/test_semantic_relationship_identity.py::test_an_identified_relationship_is_a_role_target",
]

#: The rc6 test functions whose reads no other set records (plan Task 14b, routed by Task 14a's fix round 1): the
#: ERP experiment's starting cells (get and navigate reads) and a second rc6 process reading a data type's records.
STARTING_TESTS = [
    "unit/test_semantic_erp_experiment.py::test_the_starting_cells_are_what_the_fixtures_promise",
    "unit/test_semantic_data_types.py::test_a_fresh_process_reads_records_of_a_data_type_without_its_code",
    # Task 22: a version a role binds read through the role and by a query, before and after a note promotion.
    "unit/test_semantic_notes.py::test_a_version_bound_before_the_promotion_reads_no_note_on_both_paths",
    "unit/test_semantic_notes.py::test_a_version_bound_after_the_promotion_keeps_the_promoted_value_on_both_paths",
]

#: The rc6 test functions of the rows plan Task 19 owns that read a database a test writes (the front end: an entity
#: version read through its accessors, the alias a rename left, a read off its record): their get and attribute reads,
#: and each read of an attribute of a version's record a test function makes itself (record_attribute).
FRONT_TESTS = [
    "unit/test_semantic_unknown.py::test_absent_still_reads_none_without_the_opt_in",
    "unit/test_semantic_migrations.py::test_rename_reads_old_records_under_the_new_name",
    "unit/test_semantic_migrations.py::test_a_snapshot_before_a_migration_reads_the_old_values",
]

#: The rc6 test functions of the rows plan Task 15 owns (the refusals a query makes before reading, its caveats and
#: diagnostics, since): the queries, check_query calls and diagnose calls they make themselves. They are recorded in
#: three sets, so that each replay fits the runner's time (Task 15 fix round 1): checks (every file but
#: test_semantic_diagnostics.py), diagnostics (that file but its two enforced-list tests) and enforced (those two).
TASK15_TESTS = [
    "unit/test_semantic_extent.py::test_a_term_the_type_does_not_declare_is_refused_before_reading",
    "unit/test_semantic_extent.py::test_an_extent_as_of_reads_the_entities_of_that_version",
    "unit/test_semantic_extent.py::test_check_query_knows_an_extent",
    "unit/test_semantic_static_kinds.py::test_check_query_reports_it_as_an_error_whatever_is_stored",
    "unit/test_semantic_static_kinds.py::test_a_program_query_refuses_it_too_and_diagnose_reports_it",
    "unit/test_semantic_static_kinds.py::test_what_one_kind_compares_is_answered",
    "unit/test_semantic_static_kinds.py::test_arithmetic_and_sums_over_a_kind_they_do_not_take_are_refused_over_no_member",
    "unit/test_semantic_diagnostics.py::test_the_codes_are_the_five_of_the_spec_wrong_kind_and_not_computed",
    "unit/test_semantic_diagnostics.py::test_a_sum_across_currencies_is_mixed_units",
    "unit/test_semantic_diagnostics.py::test_a_unit_that_reaches_an_entity_is_not_checked_where_a_group_reaches_more_than_one",
    "unit/test_semantic_diagnostics.py::test_a_unit_whose_source_is_not_a_path_is_stated_as_not_checked",
    "unit/test_semantic_diagnostics.py::test_a_count_reads_no_unit",
    "unit/test_semantic_diagnostics.py::test_an_undeclared_enumeration_value",
    "unit/test_semantic_diagnostics.py::test_a_declared_value_and_an_in_list",
    "unit/test_semantic_diagnostics.py::test_a_role_followed_in_the_wrong_direction",
    "unit/test_semantic_diagnostics.py::test_an_attribute_path_in_the_wrong_direction",
    "unit/test_semantic_diagnostics.py::test_a_path_across_a_many_end",
    "unit/test_semantic_diagnostics.py::test_a_caveat_warns_and_rows_still_come",
    "unit/test_semantic_diagnostics.py::test_a_checked_query_answers_diagnostics_instead_of_rows",
    "unit/test_semantic_diagnostics.py::test_a_clean_checked_query_answers_as_before",
    "unit/test_semantic_diagnostics.py::test_check_query_answers_ok_or_the_diagnostics",
    "unit/test_semantic_diagnostics.py::test_check_query_refuses_what_query_refuses",
    "unit/test_semantic_diagnostics.py::test_diagnose_records_no_reads_in_a_transaction",
    "unit/test_semantic_diagnostics.py::test_the_session_query_refuses_an_undeclared_step",
    "unit/test_semantic_diagnostics.py::test_check_query_refuses_an_undeclared_step",
    "unit/test_semantic_diagnostics.py::test_check_query_refuses_an_undeclared_attribute_as_query_does",
    "unit/test_semantic_diagnostics.py::test_a_step_in_the_wrong_direction_is_refused_and_check_query_still_names_the_inverse",
    "unit/test_semantic_diagnostics.py::test_a_declared_path_still_answers",
    "unit/test_semantic_diagnostics.py::test_the_session_query_refuses_a_step_through_a_many_end",
    "unit/test_semantic_diagnostics.py::test_check_query_and_query_give_the_same_text_for_a_many_step",
    "unit/test_semantic_diagnostics.py::test_a_many_step_over_entities_whose_end_is_empty_is_refused_not_an_empty_answer",
    "unit/test_semantic_diagnostics.py::test_a_many_end_as_the_last_step_or_in_the_from_path_is_not_a_many_step",
    "unit/test_semantic_diagnostics.py::test_a_program_query_outside_described_values_answers_with_a_warning",
    "unit/test_semantic_diagnostics.py::test_a_program_query_outside_enforced_values_is_refused_before_reading",
    "unit/test_semantic_diagnostics.py::test_a_declared_value_or_nil_raises_nothing",
    "unit/test_semantic_diagnostics.py::test_check_query_says_the_same",
    "unit/test_semantic_diagnostics.py::test_an_enforced_list_answers_a_comparison_that_depends_on_the_data_with_a_warning",
    "unit/test_semantic_diagnostics.py::test_the_answers_over_enforced_values_are_the_datas",
    "unit/test_semantic_diagnostics.py::test_an_enforced_list_refuses_a_comparison_that_can_never_hold",
    "unit/test_semantic_diagnostics.py::test_a_comparison_outside_the_filter_is_never_refused",
    "unit/test_semantic_diagnostics.py::test_a_plain_program_query_carries_the_unit_findings_diagnose_gives",
    "unit/test_semantic_diagnostics.py::test_a_unit_not_checked_is_carried_too",
    "unit/test_semantic_diagnostics.py::test_a_query_without_a_unit_aggregate_runs_no_probe",
    "unit/test_semantic_valid_time.py::test_valid_at_leaves_types_without_a_period_alone",
    "unit/test_semantic_valid_time.py::test_a_query_over_a_type_with_a_period_and_no_date_carries_a_caveat",
    "unit/test_semantic_valid_time.py::test_valid_at_of_the_wrong_kind_or_shape_is_refused",
    "unit/test_semantic_valid_time.py::test_the_valid_at_operator_in_a_rule_reads_the_record_own_period",
    "unit/test_semantic_lineage.py::test_a_query_without_a_date_takes_the_session_date_or_now",
    "unit/test_semantic_audits.py::test_query_caveats_name_the_rule_its_level_and_report",
    "unit/test_semantic_audits.py::test_a_query_that_reads_no_attribute_of_a_rule_has_no_caveat",
    "unit/test_semantic_audits.py::test_caveats_point_at_each_term_that_reads_the_attribute",
    "unit/test_semantic_audits.py::test_caveats_never_present_an_unchecked_rule_as_checked",
    "unit/test_semantic_audits.py::test_caveats_follow_aggregates_and_roles_to_the_type_they_read",
    "unit/test_semantic_statement_kinds.py::test_a_query_of_a_stored_qualified_defined_concept_is_refused_saying_why",
    "unit/test_semantic_statement_kinds.py::test_the_explanation_names_only_the_type_that_holds_the_qualified_concept",
    "unit/test_semantic_statement_kinds.py::test_the_explanation_never_joins_a_refusal_of_another_kind",
    "unit/test_semantic_statement_kinds.py::test_diagnose_and_describe_explain_a_stored_qualified_concept",
    "unit/test_semantic_definition_changes.py::test_a_module_install_that_redefines_an_aggregate_is_a_caveat_of_a_later_point",
    "unit/test_semantic_definition_changes.py::test_without_since_or_since_the_version_read_there_is_no_definition_caveat",
    "unit/test_semantic_definition_changes.py::test_a_change_of_an_attribute_the_expression_reads_is_a_caveat_on_that_attribute",
    "unit/test_semantic_definition_changes.py::test_a_redefinition_by_a_statement_names_who_changed_it_when_and_why",
    "unit/test_semantic_definition_changes.py::test_an_element_only_one_catalog_has_is_added_or_removed",
    "unit/test_semantic_definition_changes.py::test_a_selected_path_is_compared_too",
    "unit/test_semantic_definition_changes.py::test_definition_caveats_come_after_the_rule_caveats_in_element_order",
    "unit/test_semantic_definition_changes.py::test_a_since_that_is_no_earlier_version_is_refused",
    "unit/test_semantic_definition_changes.py::test_a_since_later_than_an_as_of_point_is_refused",
    "unit/test_semantic_definition_changes.py::test_a_since_of_another_database_is_refused",
    "unit/test_semantic_definition_changes.py::test_an_as_of_point_compares_its_own_catalog_with_since",
    "unit/test_semantic_definition_changes.py::test_a_version_before_any_catalog_reads_every_element_as_added",
    "unit/test_semantic_definition_changes.py::test_check_query_accepts_since_and_refuses_what_query_refuses",
    "unit/test_semantic_definition_changes.py::test_a_verified_query_reference_takes_since",
    "unit/test_semantic_definition_changes.py::test_c1_a_new_default_and_i1_a_new_python_implementation_are_caveats",
    "unit/test_semantic_definition_changes.py::test_governance_a_promotion_to_required_and_a_new_sensitivity_give_no_caveat",
    "unit/test_semantic_definition_changes.py::test_governance_an_index_and_an_on_delete_give_no_caveat",
    "unit/test_semantic_definition_changes.py::test_c1_a_presentation_change_and_a_rename_give_no_caveat",
    "unit/test_semantic_definition_changes.py::test_i2_a_subtype_s_own_restatement_is_compared_and_named_on_the_subtype",
    "unit/test_semantic_definition_changes.py::test_i3_the_roles_of_a_via_origin_are_compared",
    "unit/test_semantic_definition_changes.py::test_m1_a_value_meaning_is_a_note_not_a_definition",
    "unit/test_semantic_definition_changes.py::test_m3_a_verified_query_does_not_fix_since",
    "unit/test_semantic_definition_changes.py::test_m5_a_qualified_definition_on_a_subtype_s_inherited_copy_is_compared",
    "unit/test_semantic_definition_changes.py::test_rc1_an_empty_subtype_added_gives_no_caveat",
    "unit/test_semantic_definition_changes.py::test_rc1_an_empty_subtype_removed_gives_no_caveat",
    "unit/test_semantic_definition_changes.py::test_rc1_a_subtype_that_restates_amount_gives_a_caveat_on_the_subtype",
    "unit/test_semantic_definition_changes.py::test_ri1_a_label_on_a_python_computed_gives_no_caveat",
    "unit/test_semantic_definition_changes.py::test_ri1_a_python_computed_still_compares_its_module_entries",
    "unit/test_semantic_definition_changes.py::test_r2i1_an_empty_subtype_under_a_restating_parent_gives_no_caveat",
    "unit/test_semantic_definition_changes.py::test_r2i1_a_subtype_that_restates_again_under_a_restating_parent_gives_a_caveat",
    "unit/test_semantic_caveat_dependencies.py::test_a_sum_of_a_computed_attribute_carries_the_caveats_of_what_it_reads",
    "unit/test_semantic_caveat_dependencies.py::test_a_where_over_a_computed_attribute_carries_them_too",
    "unit/test_semantic_caveat_dependencies.py::test_a_computed_attribute_of_the_members_carries_them",
    "unit/test_semantic_caveat_dependencies.py::test_a_computed_attribute_that_reads_no_governed_attribute_has_no_caveat",
    "unit/test_semantic_caveat_dependencies.py::test_a_sum_of_a_computed_attribute_warns_of_the_unit_of_what_it_adds_up",
    "unit/test_semantic_caveat_dependencies.py::test_a_computed_attribute_that_declares_its_own_unit_is_judged_by_it",
    "unit/test_semantic_caveat_dependencies.py::test_a_computed_attribute_that_reads_no_unit_has_no_unit_warning",
    "unit/test_semantic_caveat_dependencies.py::test_a_shared_dependency_is_walked_once_per_query",
    # Task 22: the session's query refuses a comparison across declared kinds (D93), a row the agent checklist left
    # deferred to Task 7 (its evaluate assertion is checked in memory by tests/unit/agent_internals.st).
    "unit/test_agent_operations.py::test_outside_agent_queries_a_comparison_across_kinds_stays_false",
]
ENFORCED_TESTS = [
    "unit/test_semantic_diagnostics.py::test_an_enforced_list_answers_a_comparison_that_depends_on_the_data_with_a_warning",
    "unit/test_semantic_diagnostics.py::test_an_enforced_list_refuses_a_comparison_that_can_never_hold",
]
DIAGNOSTIC_TESTS = [t for t in TASK15_TESTS if t.startswith("unit/test_semantic_diagnostics.py::")
                    and t not in ENFORCED_TESTS]
CHECK_TESTS = [t for t in TASK15_TESTS if not t.startswith("unit/test_semantic_diagnostics.py::")]
#: The three sets of the Task 15 rows.
CHECK_SETS = ("checks", "diagnostics", "enforced")

#: The rc6 test functions of the rows plan Task 18 owns (the step-6 agent subset, and the rows earlier tasks routed
#: there): the agent operations they call themselves (set agent; AGENT_OPERATIONS).
AGENT_TESTS = [
    "unit/test_semantic_agent_history.py::test_describe_redacts_the_notes_on_a_withheld_attribute_as_history_does",
    "unit/test_semantic_agent_history.py::test_a_required_fields_rule_is_screened_by_its_field",
    "unit/test_semantic_agent_writes.py::test_a_verified_query_is_reused_by_reference",
    "unit/test_semantic_agent_writes.py::test_only_a_verified_query_in_force_is_listed_or_run",
    "unit/test_semantic_agent_writes.py::test_a_verified_query_runs_on_the_version_it_names",
    "unit/test_semantic_agent_writes.py::test_a_verified_query_that_reads_a_personal_attribute_is_neither_run_nor_listed",
    "unit/test_semantic_agent_writes.py::test_describe_offers_the_verified_queries_of_the_type",
    "unit/test_semantic_agent_writes.py::test_verbalization_follows_the_catalog",
    "unit/test_semantic_agent_writes.py::test_a_rule_is_verbalized_with_its_level",
    "unit/test_semantic_agent_writes.py::test_a_many_role_and_a_relationship_role_are_verbalized",
    "unit/test_semantic_agent_writes.py::test_every_cardinality_has_its_quantity",
    "unit/test_semantic_agent_writes.py::test_a_verified_query_selecting_a_personal_attribute_returns_no_value_for_it",
    "unit/test_semantic_agent_writes.py::test_the_article_follows_the_letter_with_the_regular_exceptions",
    "unit/test_semantic_agent_writes.py::test_a_verified_query_binds_its_parameters",
    "unit/test_semantic_agent_writes.py::test_a_reference_must_bind_every_parameter_and_no_other",
    "unit/test_semantic_agent_writes.py::test_a_parameter_value_is_judged_by_its_declared_kind_and_never_quoted",
    "unit/test_semantic_agent_writes.py::test_a_parameter_is_valid_only_in_a_verified_query",
    "unit/test_semantic_agent_writes.py::test_a_parameterised_query_that_reads_a_personal_attribute_is_neither_run_nor_listed",
    "unit/test_agent_operations.py::test_list_entities_gives_label_and_meaning",
    "unit/test_agent_operations.py::test_list_entities_pages_its_cells",
    "unit/test_agent_operations.py::test_describe_includes_provenance",
    "unit/test_agent_operations.py::test_product_sales_in_june",
    "unit/test_agent_operations.py::test_closest_to_limit",
    "unit/test_agent_operations.py::test_query_as_of_reads_that_version",
    "unit/test_agent_operations.py::test_query_over_orders_includes_subtypes_and_of_type_narrows",
    "unit/test_agent_operations.py::test_entity_rows_are_json_values_of_the_catalogued_attributes",
    "unit/test_agent_operations.py::test_personal_attributes_are_omitted",
    "unit/test_agent_operations.py::test_a_version_bound_role_keeps_the_version_it_binds",
    "unit/test_agent_operations.py::test_a_root_origin_select_agrees_with_the_default_selection",
    "unit/test_agent_operations.py::test_to_json",
    "unit/test_agent_operations.py::test_a_withheld_path_is_never_evaluated",
    "unit/test_agent_operations.py::test_a_failing_selected_path_is_reported_without_its_value",
    "unit/test_agent_operations.py::test_paging_does_not_sort_every_name_per_page",
    "unit/test_agent_operations.py::test_an_evaluation_failure_never_carries_a_value_to_the_agent",
    "unit/test_agent_operations.py::test_the_evaluator_describes_a_record_or_a_collection_by_kind",
    "unit/test_agent_operations.py::test_a_term_carries_its_own_sensitivity_and_why_it_was_withheld",
    "unit/test_agent_operations.py::test_a_storage_failure_during_evaluation_propagates_unchanged",
    "unit/test_agent_operations.py::test_no_agent_operation_shows_a_stored_value_through_an_error_explain_or_terms",
    "unit/test_agent_operations.py::test_a_root_of_strings_fails_the_from_by_type_only",
    "unit/test_agent_operations.py::test_the_engine_describes_a_role_holding_a_scalar_by_its_type",
    "unit/test_agent_operations.py::test_a_scrubbed_failure_names_the_part_the_kind_and_the_operand_type",
    "unit/test_agent_operations.py::test_a_mistake_in_the_agents_own_input_is_still_explained",
    "unit/test_agent_operations.py::test_a_member_that_is_a_stored_collection_is_a_row_without_values",
    "unit/test_agent_operations.py::test_a_malformed_after_token_is_explained",
    "unit/test_agent_operations.py::test_catalog_mode_refuses_a_term_the_entity_does_not_declare",
    "unit/test_agent_operations.py::test_a_declared_attribute_without_a_value_keeps_its_meaning",
    "unit/test_agent_operations.py::test_catalog_mode_reads_an_uncatalogued_record_by_the_raw_rule",
    "unit/test_agent_operations.py::test_as_of_applies_the_stricter_of_then_and_now",
    "unit/test_agent_operations.py::test_an_inherited_intermediate_step_of_an_uncatalogued_row_is_refused_for_what_it_is",
    "unit/test_agent_operations.py::test_a_path_through_an_undeclared_step_is_checked_after_it",
    "unit/test_agent_operations.py::test_an_undeclared_attribute_holding_a_handle_stays_withheld_not_refused",
    "unit/test_agent_operations.py::test_to_json_refuses_a_record",
    "unit/test_agent_operations.py::test_an_agent_query_refuses_a_comparison_across_kinds",
    "unit/test_agent_operations.py::test_an_index_answered_comparison_across_kinds_is_refused_too",
    "unit/test_agent_operations.py::test_a_missing_or_nil_operand_keeps_its_meaning_in_an_agent_query",
    "unit/test_agent_operations.py::test_a_missing_attribute_compared_across_kinds",
    "unit/test_agent_operations.py::test_an_agent_query_refuses_an_absent_root_or_cell",
    "unit/test_agent_operations.py::test_an_origin_absent_from_the_version_read_is_refused_naming_it",
    "unit/test_agent_operations.py::test_a_withheld_attribute_compared_across_kinds_is_refused_as_withheld",
    "unit/test_agent_operations.py::test_a_derived_field_comparing_across_kinds_keeps_d28_in_an_agent_query",
    "unit/test_agent_operations.py::test_an_absent_origin_is_refused_whatever_evaluation_reaches",
    "unit/test_agent_operations.py::test_a_root_holding_nil_exists_and_is_empty",
    "unit/test_agent_operations.py::test_origin_existence_never_scans_the_version_names",
    "unit/test_agent_operations.py::test_the_origin_walk_keeps_tree_order_and_names_each_origin_once",
    "unit/test_agent_operations.py::test_an_absent_origin_refusal_names_the_query_part",
    "unit/test_agent_operations.py::test_a_planned_or_is_checked_on_every_disjunct",
    "unit/test_agent_operations.py::test_a_planned_refusal_names_the_first_mismatching_comparison",
    "unit/test_semantic_extent.py::test_an_extent_as_of_reads_the_entities_of_that_version",
    "unit/test_semantic_extent.py::test_the_raw_engine_refuses_an_extent",
    "unit/test_semantic_extent.py::test_check_query_knows_an_extent",
    "unit/test_semantic_extent.py::test_the_agent_reads_an_extent",
    "unit/test_semantic_extent.py::test_the_agent_never_reads_a_withheld_attribute_through_an_extent",
    "unit/test_semantic_extent.py::test_the_agent_may_not_enumerate_a_type_the_catalog_does_not_describe",
    "unit/test_semantic_query_keys.py::test_a_missing_group_value_is_null_through_the_agent_interface",
    "unit/test_semantic_query_keys.py::test_group_by_on_a_withheld_attribute_is_refused_to_agents",
    "unit/test_semantic_query_keys.py::test_a_grouped_row_is_json_through_the_agent_interface",
    "unit/test_semantic_empty_aggregates.py::test_the_agent_interface_serializes_the_empty_sum_as_every_decimal",
    "unit/test_semantic_empty_aggregates.py::test_a_verified_query_whose_parameter_matches_nothing_answers_a_decimal",
    "unit/test_semantic_static_kinds.py::test_the_agent_refuses_a_date_compared_with_a_text_whatever_is_stored",
    "unit/test_semantic_static_kinds.py::test_check_query_reports_it_as_an_error_whatever_is_stored",
    "unit/test_semantic_static_kinds.py::test_a_program_query_refuses_it_too_and_diagnose_reports_it",
    "unit/test_semantic_static_kinds.py::test_every_declared_cross_kind_comparison_is_refused_over_no_member",
    "unit/test_semantic_static_kinds.py::test_what_one_kind_compares_is_answered",
    "unit/test_semantic_static_kinds.py::test_arithmetic_and_sums_over_a_kind_they_do_not_take_are_refused_over_no_member",
    "unit/test_semantic_static_kinds.py::test_the_withholding_screen_comes_before_the_kind",
    "unit/test_semantic_diagnostics.py::test_a_unit_whose_source_is_not_a_path_is_stated_as_not_checked",
    "unit/test_semantic_diagnostics.py::test_a_count_reads_no_unit",
    "unit/test_semantic_diagnostics.py::test_a_caveat_warns_and_rows_still_come",
    "unit/test_semantic_diagnostics.py::test_a_checked_query_answers_diagnostics_instead_of_rows",
    "unit/test_semantic_diagnostics.py::test_catalog_mode_carries_the_check_every_query_runs_and_the_unit_findings",
    "unit/test_semantic_diagnostics.py::test_a_clean_checked_query_answers_as_before",
    "unit/test_semantic_diagnostics.py::test_check_query_answers_ok_or_the_diagnostics",
    "unit/test_semantic_diagnostics.py::test_a_personal_attribute_is_no_oracle_for_the_diagnostics",
    "unit/test_semantic_diagnostics.py::test_check_query_refuses_what_query_refuses",
    "unit/test_semantic_diagnostics.py::test_the_agent_query_refuses_an_undeclared_step",
    "unit/test_semantic_diagnostics.py::test_check_query_refuses_an_undeclared_step",
    "unit/test_semantic_diagnostics.py::test_check_query_refuses_an_undeclared_attribute_as_query_does",
    "unit/test_semantic_diagnostics.py::test_a_step_in_the_wrong_direction_is_refused_and_check_query_still_names_the_inverse",
    "unit/test_semantic_diagnostics.py::test_a_withheld_step_is_still_refused_as_withheld_not_as_undeclared",
    "unit/test_semantic_diagnostics.py::test_a_declared_path_still_answers",
    "unit/test_semantic_diagnostics.py::test_the_agent_query_refuses_a_step_through_a_many_end",
    "unit/test_semantic_diagnostics.py::test_check_query_and_query_give_the_same_text_for_a_many_step",
    "unit/test_semantic_diagnostics.py::test_a_many_step_over_entities_whose_end_is_empty_is_refused_not_an_empty_answer",
    "unit/test_semantic_diagnostics.py::test_the_agent_query_warns_or_refuses_as_a_program_does",
    "unit/test_semantic_diagnostics.py::test_check_query_says_the_same",
    "unit/test_semantic_diagnostics.py::test_an_enforced_list_answers_a_comparison_that_depends_on_the_data_with_a_warning",
    "unit/test_semantic_diagnostics.py::test_an_enforced_list_refuses_a_comparison_that_can_never_hold",
    "unit/test_semantic_diagnostics.py::test_the_agent_plain_query_carries_them_as_check_query_gives_them",
    "unit/test_semantic_unknown.py::test_the_agent_reads_them_as_json_and_receives_the_skipped_caveat",
    "unit/test_semantic_unknown.py::test_the_agent_keeps_only_the_caveats_it_knows_and_may_read",
    "unit/test_semantic_unknown.py::test_no_skipped_count_over_a_withheld_attribute_reaches_the_agent",
    "unit/test_semantic_valid_time.py::test_validity_declares_a_period_and_its_fields",
    "unit/test_semantic_valid_time.py::test_an_agent_gives_valid_at_as_iso_text",
    "unit/test_semantic_relationship_rules.py::test_describe_and_the_verbalization_call_an_enforced_relationship_rule_structural",
    "unit/test_semantic_audits.py::test_query_caveats_name_the_rule_its_level_and_report",
    "unit/test_semantic_audits.py::test_a_query_that_reads_no_attribute_of_a_rule_has_no_caveat",
    "unit/test_semantic_audits.py::test_an_agent_describe_shows_reports_but_not_those_of_a_rule_over_a_withheld_attribute",
    "unit/test_semantic_audits.py::test_an_agent_query_drops_the_caveat_of_a_rule_that_reads_a_withheld_attribute",
    "unit/test_semantic_audits.py::test_an_agent_never_sees_the_write_report_of_a_rule_over_a_withheld_attribute",
    "unit/test_semantic_uml.py::test_bounds_are_verbalized",
    "unit/test_semantic_uml.py::test_an_open_bound_is_verbalized",
    "unit/test_semantic_uml.py::test_a_lifecycle_is_verbalized",
    "unit/test_semantic_statement_kinds.py::test_operations_describe_takes_qualifiers",
    "unit/test_semantic_statement_kinds.py::test_a_query_of_a_stored_qualified_defined_concept_is_refused_saying_why",
    "unit/test_semantic_statement_kinds.py::test_diagnose_and_describe_explain_a_stored_qualified_concept",
    "unit/test_semantic_definition_changes.py::test_an_as_of_point_compares_its_own_catalog_with_since",
    "unit/test_semantic_definition_changes.py::test_the_agent_query_gives_the_same_caveat",
    "unit/test_semantic_definition_changes.py::test_the_agent_screens_a_withheld_element_and_keeps_what_history_shows",
    "unit/test_semantic_definition_changes.py::test_the_agent_redacts_a_statement_history_redacts",
    "unit/test_semantic_definition_changes.py::test_check_query_accepts_since_and_refuses_what_query_refuses",
    "unit/test_semantic_definition_changes.py::test_a_verified_query_reference_takes_since",
    "unit/test_semantic_definition_changes.py::test_m4_the_agent_judges_a_renamed_element_at_since_by_its_old_name",
    "unit/test_semantic_caveat_dependencies.py::test_the_agent_interface_carries_the_same_caveats",
    "unit/test_semantic_caveat_dependencies.py::test_a_sum_of_a_computed_attribute_warns_of_the_unit_of_what_it_adds_up",
    "unit/test_semantic_caveat_dependencies.py::test_a_computed_attribute_that_declares_its_own_unit_is_judged_by_it",
    "unit/test_semantic_caveat_dependencies.py::test_a_computed_attribute_that_reads_no_unit_has_no_unit_warning",
    "unit/test_semantic_data_modules.py::test_an_agent_never_reads_a_withheld_attribute_through_a_data_computed",
    "unit/test_semantic_data_modules.py::test_a_data_module_never_declassifies_an_element",
    "unit/test_semantic_notes.py::test_an_exemption_from_a_withheld_rule_is_not_shown_to_agents",
    "unit/test_semantic_notes.py::test_an_exemption_is_shown_only_when_its_rule_is_not_withheld",
    "unit/test_semantic_notes.py::test_an_unknown_description_note_kind_is_not_shown_to_agents",
    "unit/test_semantic_migrations.py::test_an_alias_never_lets_an_agent_read_a_secret_attribute",
]
#: The agent operations the set agent records, each called by a test function itself (module docstring).
AGENT_OPERATIONS = ("list_entities", "describe", "query", "check_query", "verified_queries")

#: The sets that record queries (and keep the spaces a fixture builds under tmp_path).
QUERY_SETS = ("query", "aggregate", "starting", "agent") + CHECK_SETS

CURRENT = {"test": None, "depth": 0, "tmp": None, "run": None}
CALLS = []
FOREIGN = []
SPACES = {}             # id(storage) -> directory
PATHS = {}              # id(version or members) -> (the object, its path {"cell", "steps"})


# --- a minimal pytest -----------------------------------------------------------------------------------------------

class _Raises:
    def __init__(self, expected, match=None):
        self.expected, self.match = expected, match

    def __enter__(self):
        return self

    def __exit__(self, kind, value, tb):
        if kind is None:
            raise AssertionError(f"DID NOT RAISE {self.expected}")
        if not issubclass(kind, self.expected):
            return False
        self.value = value          # pytest's ExceptionInfo.value
        if self.match is not None and not re.search(self.match, str(value)):
            raise AssertionError(f"Regex pattern did not match: {self.match!r} in {str(value)!r}")
        return True


class _MonkeyPatch:
    _absent = object()

    def __init__(self):
        self._undo = []

    def setattr(self, target, name, value=_absent, raising=True):
        if value is self._absent:
            module, _, attr = target.rpartition(".")
            target, name, value = importlib.import_module(module), attr, name
        old = getattr(target, name, self._absent)
        if old is self._absent and raising:
            raise AttributeError(name)
        self._undo.append(lambda: delattr(target, name) if old is self._absent else setattr(target, name, old))
        setattr(target, name, value)

    def undo(self):
        while self._undo:
            self._undo.pop()()

    @contextlib.contextmanager
    def context(self):
        """pytest's MonkeyPatch.context(): a patcher whose changes are undone when the block ends."""
        inner = _MonkeyPatch()
        try:
            yield inner
        finally:
            inner.undo()


class _Mark:
    def parametrize(self, names, values, ids=None, **_):
        def mark(fn):
            fn.__dict__.setdefault("_params", []).insert(0, (names, list(values)))
            return fn
        return mark

    def timeout(self, *_, **__):
        return lambda fn: fn

    def __getattr__(self, name):
        raise AssertionError(f"the pytest stand-in has no mark {name!r}: support it before recording such a test")


def _fixture(fn=None, *, autouse=False, scope="function", **_):
    def mark(f):
        f._fixture = True
        f._autouse = autouse
        return f
    return mark(fn) if fn is not None else mark


pytest = types.ModuleType("pytest")
pytest.raises = lambda expected, match=None: _Raises(expected, match)
pytest.fixture = _fixture
pytest.mark = _Mark()
pytest.fail = lambda reason="", **_: (_ for _ in ()).throw(AssertionError(reason))
sys.modules["pytest"] = pytest
sys.path.insert(0, ROOT)

from proto_db.agent import operations as agent_operations  # noqa: E402
from proto_db.agent.operations import to_json  # noqa: E402
from proto_db.errors import (ProtoDBError, ProtoCorruptionError, ProtoNotSupportedError,  # noqa: E402
                             ProtoUserError, ProtoValidationError)
from proto_db.semantic import entities as entities_module  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402
from proto_db.semantic import session as session_module  # noqa: E402
from proto_db.storage.file import FileStorage  # noqa: E402
from proto_db.transactions import Snapshot  # noqa: E402
from proto_db.values import MutableObject  # noqa: E402

ERROR_CLASSES = (ProtoValidationError, ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError)


def refusal(e):
    for cls in ERROR_CLASSES:
        if isinstance(e, cls):
            return {"class": cls.__name__, "text": str(e)}
    return {"class": type(e).__name__, "text": str(e)}


class _Unrecordable(Exception):
    pass


def answer_form(value):
    """A version in the semantic recorder's row form, the members of a many end as their forms in traversal order,
    anything else as the agent interface's to_json writes it."""
    if isinstance(value, entities_module.Version):
        record = value.record
        form = {"entity": None if value.entity is None else {"cell": value.entity.name},
                "type_name": agent_operations._stored_type(record),
                "values": {agent_operations._key(name, agent_operations._flat): row_form(item)
                           for name, item in agent_operations._own(record).items()}}
        if value._bound:
            form["bound"] = True
        return form
    if isinstance(value, entities_module.Members):
        return {"members": [answer_form(member) for member in value], "ordered": value.ordered}
    if agent_operations._bound(value):
        return agent_operations._flat(value)
    try:
        return to_json(value)
    except ProtoValidationError:
        raise _Unrecordable(type(value).__name__) from None


def row_form(value):
    """A stored value of a version's record, as the semantic recorder's row form writes it (py_rc6_semantic_record.py
    answer_form): a bound reference and a scalar flat (a collection as {"collection", "count"}), a map or a list
    item by item."""
    if agent_operations._bound(value):
        return agent_operations._flat(value)
    if isinstance(value, dict):
        return {agent_operations._key(key, agent_operations._flat): row_form(item) for key, item in value.items()}
    if isinstance(value, (list, tuple)):
        return [row_form(item) for item in value]
    return agent_operations._flat(value)


def path_of(value):
    """The path of a version (or of the members of a many end), or of an entity's handle; None when it has none."""
    if isinstance(value, MutableObject):
        return {"cell": value.name, "steps": []}
    found = PATHS.get(id(value))
    if found is not None and found[0] is value:
        return found[1]
    if isinstance(value, entities_module.Version) and value.entity is not None:
        return {"cell": value.entity.name, "steps": []}
    return None


def tag(value, path) -> None:
    if path is not None and isinstance(value, (entities_module.Version, entities_module.Members)):
        PATHS[id(value)] = (value, path)


def walk(fresh, path):
    """The version path designates, read again through the session fresh."""
    ops = fresh._operations()
    current = ops.get(MutableObject(path["cell"]))
    for role, index in path["steps"]:
        found = ops.navigate(current, role)
        current = found if index is None else list(found)[index]
    return current


def outcome(fn, form_of=None):
    try:
        return {"answer": (answer_form if form_of is None else form_of)(fn())}
    except _Unrecordable:
        raise
    except ProtoDBError as e:
        return {"refusal": refusal(e)}


def source_of(session):
    origin = session._source
    db = origin.database
    storage = db.space.storage
    if id(storage) not in SPACES:
        raise AssertionError(f"a read of a storage this recorder did not make ({db.name!r})")
    if isinstance(origin, Snapshot):
        return db, SPACES[id(storage)], origin.version, origin.ref, False
    return db, SPACES[id(storage)], origin._db_root.version, origin.snapshot_ref, True


def instant_form(instant) -> dict:
    """A session's valid_at as the record holds it: {"date": ISO text} or {"datetime": ISO text}."""
    return {"datetime" if isinstance(instant, datetime.datetime) else "date": instant.isoformat()}


def _from_a_test() -> bool:
    """Whether the frame that called the wrapper (two frames up) is a test module's: a call proto_db makes while it
    answers another one is not recorded."""
    caller = sys._getframe(2).f_code.co_filename
    return os.sep + os.path.join("tests", "unit") + os.sep in caller


def pure_recorder(fn_name, original, describe):
    """Wrap a function that reads no database (check_query, to_planner): a call the test function makes itself is
    recorded with its outcome, ``describe(args)`` giving the call's arguments in the record (no space, no ref)."""
    def wrapped(*args, **kwargs):
        if CURRENT["test"] is None or CURRENT["depth"] or not _from_a_test():
            return original(*args, **kwargs)
        CURRENT["depth"] += 1
        try:
            try:
                result, error = original(*args, **kwargs), None
            except BaseException as e:      # noqa: BLE001 - recorded, then raised again
                result, error = None, e
        finally:
            CURRENT["depth"] -= 1
        test = CURRENT["test"]
        if error is None:
            form = {"answer": None if result is None or fn_name != "to_planner" else to_json(result.describe())}
        elif isinstance(error, ProtoDBError):
            form = {"refusal": refusal(error)}
        else:
            FOREIGN.append(f"{test['id']}: {fn_name}: {type(error).__name__}: {error}")
            form = None
        if form is not None:
            CALLS.append({"test": test["id"], "fn": fn_name, **describe(*args, **kwargs), **form})
        if error is not None:
            raise error
        return result
    return wrapped


def query_form(answer):
    """A query's answer in the corpus recorder's form (py_rc6_semantic_record.answer_form), its members kept."""
    import py_rc6_semantic_record
    return py_rc6_semantic_record.answer_form(answer)


def recorder(fn_name, original, describe, replay, direct=False, shape=None, form_of=None, when=None):
    """Wrap ``original``: an outermost call is recorded with its outcome; ``describe(args)`` gives the session and the
    call's arguments in the record, ``replay(fresh_session, args)`` repeats it on a fresh snapshot session (at the
    session's valid_at). With ``direct``, only a call a test function makes itself is recorded; with ``shape``, the
    answer recorded is ``shape(result)`` (the wrapper still returns the result); with ``form_of``, the answer is
    written by it instead of answer_form; with ``when``, only a call for which ``when(args)`` is true is recorded
    (the other calls are not of the set)."""
    written = answer_form if form_of is None else form_of
    def wrapped(*args, **kwargs):
        if CURRENT["test"] is None or CURRENT["depth"] or (direct and not _from_a_test()) \
                or (when is not None and not when(*args, **kwargs)):
            return original(*args, **kwargs)
        CURRENT["depth"] += 1
        try:
            try:
                result, error = original(*args, **kwargs), None
            except BaseException as e:      # noqa: BLE001 - recorded, then raised again
                result, error = None, e
        finally:
            CURRENT["depth"] -= 1
        test = CURRENT["test"]
        try:
            session, fields = describe(*args, **kwargs)
            if fields is None:
                test["unrecorded"]["atom"] = test["unrecorded"].get("atom", 0) + 1
            else:
                db, space, number, ref, through_transaction = source_of(session)
                if error is None:
                    form = {"answer": written(result if shape is None else shape(result))}
                elif isinstance(error, ProtoDBError):
                    form = {"refusal": refusal(error)}
                else:
                    FOREIGN.append(f"{test['id']}: {fn_name}: {type(error).__name__}: {error}")
                    form = None
                if form is not None:
                    pending = False
                    if through_transaction:
                        CURRENT["depth"] += 1
                        try:
                            again = outcome(lambda: replay(semantic(db.snapshot_at(ref), valid_at=session.valid_at),
                                                           *args, **kwargs), written)
                        except _Unrecordable:
                            again = None
                        finally:
                            CURRENT["depth"] -= 1
                        pending = again != form
                    if pending:
                        test["pending"] += 1
                    else:
                        dated = {} if session.valid_at is None else {"valid_at": instant_form(session.valid_at)}
                        CALLS.append({"test": test["id"], "fn": fn_name, "space": space, "database": db.name,
                                      "ref": base64.b64encode(ref).decode("ascii"), "number": number,
                                      **dated, **fields, **form})
        except _Unrecordable as e:
            kind = f"{fn_name}: {e}"
            test["unrecorded"][kind] = test["unrecorded"].get(kind, 0) + 1
        if error is not None:
            raise error
        return result
    return wrapped


def _path_fields(path) -> dict:
    return {"cell": path["cell"], **({"steps": path["steps"]} if path["steps"] else {})}


def _attribute_args(self, version, name):
    path = path_of(version)
    if path is None:
        return self.session, None
    return self.session, {**_path_fields(path), "name": name}


def _attribute_replay(fresh, self, version, name):
    return fresh._operations().attribute(walk(fresh, path_of(version)), name)


def _navigate_args(self, source, role):
    path = path_of(source)
    if path is None:
        return self.session, None
    return self.session, {**_path_fields(path), "role": role}


def _navigate_replay(fresh, self, source, role):
    return fresh._operations().navigate(walk(fresh, path_of(source)), role)


def tagging(original):
    """Wrap Operations.attribute or navigate: a version or the members it answers carries the path of its source
    and the step it took, also when the call is not the outermost."""
    def wrapped(self, source, name):
        result = original(self, source, name)
        path = path_of(source)
        if path is not None:
            tag(result, {"cell": path["cell"], "steps": path["steps"] + [[name, None]]})
        return result
    return wrapped


def members_tagging(members_class):
    """Members.__iter__ and __getitem__: each member carries the path of the members with its position."""
    iterate, item = members_class.__iter__, members_class.__getitem__

    def member_path(members, index):
        path = path_of(members)
        if path is None:
            return None
        role = path["steps"][-1][0]
        return {"cell": path["cell"], "steps": path["steps"][:-1] + [[role, index]]}

    def iter_wrapped(self):
        for index, member in enumerate(iterate(self)):
            tag(member, member_path(self, index))
            yield member

    def item_wrapped(self, index):
        member = item(self, index)
        if isinstance(index, int) and index >= 0:
            tag(member, member_path(self, index))
        return member
    members_class.__iter__ = iter_wrapped
    members_class.__getitem__ = item_wrapped


def _notes_args(self, handle):
    cell = handle.entity.name if isinstance(handle, entities_module.Version) else handle.name
    return self, {"cell": cell}


def _notes_replay(fresh, self, handle):
    return fresh.notes(MutableObject(_notes_args(self, handle)[1]["cell"]))


def _usage_args(self, type_name=None):
    return self, {"type_name": type_name}


def _usage_replay(fresh, self, type_name=None):
    return fresh.notes_usage(type_name)


def _lineage_args(self, handle):
    if isinstance(handle, entities_module.Version):
        return self, ({"cell": handle.entity.name, "version": True} if handle.entity is not None else None)
    if isinstance(handle, MutableObject):
        return self, {"cell": handle.name}
    return self, None


def _lineage_replay(fresh, self, handle):
    fields = _lineage_args(self, handle)[1]
    found = MutableObject(fields["cell"])
    return fresh.lineage(fresh.get(found) if fields.get("version") else found)


def _members_args(self, *_):
    path = path_of(self)
    if path is None:
        return self._session, None
    return self._session, _path_fields(path)


def _includes_args(self, item):
    path, wanted = path_of(self), path_of(item)
    if path is None or wanted is None:
        return self._session, None
    return self._session, {**_path_fields(path), "item": wanted}


def _members_replay(read):
    def replay(fresh, self, *args):
        return read(walk_members(fresh, path_of(self)), fresh, *args)
    return replay


def walk_members(fresh, path):
    """The members path designates (its last step a many end), navigated again through the session fresh."""
    ops = fresh._operations()
    *steps, (role, _) = path["steps"]
    return ops.navigate(walk(fresh, {"cell": path["cell"], "steps": steps}), role)


def _count_of(members):
    """What the test reads as members.collection.count: the stored collection's count, None while it holds nothing."""
    found = members.collection
    return None if found is None else found.count


def _query_args(self, tree, *, members=False, selection=None):
    if selection is not None:
        raise AssertionError("a query given a selection callable: support it before recording it")
    import py_rc6_semantic_record
    return self, {"tree": py_rc6_semantic_record.arg_form(tree), "members": members}


def _query_replay(fresh, self, tree, *, members=False, selection=None):
    return fresh.query(tree, members=members)


def _ast_fields(ast, defaults=()):
    import py_rc6_semantic_record
    return {"ast": py_rc6_semantic_record.arg_form(ast), "defaults": sorted(defaults)}


def _tree_fields(tree):
    import py_rc6_semantic_record
    return {"tree": py_rc6_semantic_record.arg_form(tree)}


QUERY_WRAPPERS = {}


def patch_query():
    """The set query: SemanticSession.query, entities.check_query and expressions.to_planner, each called by a test
    function itself (the test modules' own names for them are patched when a module is loaded, patch_module)."""
    from proto_db.semantic import expressions as expressions_module
    cls = session_module.SemanticSession
    cls.query = recorder("query", cls.query, _query_args, _query_replay, direct=True, form_of=query_form)
    QUERY_WRAPPERS["check_query"] = pure_recorder("check_query", entities_module.check_query, _tree_fields)
    QUERY_WRAPPERS["to_planner"] = pure_recorder("to_planner", expressions_module.to_planner, _ast_fields)
    entities_module.check_query = QUERY_WRAPPERS["check_query"]
    expressions_module.to_planner = QUERY_WRAPPERS["to_planner"]


def _diagnose_args(session, tree):
    import py_rc6_semantic_record
    return session, {"tree": py_rc6_semantic_record.arg_form(tree)}


def _diagnose_replay(fresh, session, tree):
    from proto_db.semantic import diagnostics
    return diagnostics.diagnose(fresh, tree)


def agent_counter(name, original):
    """An agent operation (operations.query, operations.check_query) a test function calls itself: not recorded (the
    agent surface is plan Task 18's), counted in the test's "unrecorded" as "agent <name>"."""
    def wrapped(*args, **kwargs):
        test = CURRENT["test"]
        if test is not None and not CURRENT["depth"] and _from_a_test():
            kind = f"agent {name}"
            test["unrecorded"][kind] = test["unrecorded"].get(kind, 0) + 1
        return original(*args, **kwargs)
    return wrapped


def patch_checks():
    """The set checks (plan Task 15): beside the set query's calls, diagnostics.diagnose(session, tree) called by a
    test function itself (fn diagnose, its answer the findings); the agent's query and check_query are counted."""
    from proto_db.semantic import diagnostics as diagnostics_module
    QUERY_WRAPPERS["diagnose"] = recorder("diagnose", diagnostics_module.diagnose, _diagnose_args, _diagnose_replay,
                                          direct=True)
    diagnostics_module.diagnose = QUERY_WRAPPERS["diagnose"]
    for name in ("query", "check_query"):
        setattr(agent_operations, name, agent_counter(name, getattr(agent_operations, name)))


def patch_module(module):
    """A test module's own imported names for the functions the set query records; in the set agent, a name bound to
    an agent operation (AGENT_ORIGINALS) is bound to its recorder."""
    for name, wrapped in QUERY_WRAPPERS.items():
        if name in vars(module):
            setattr(module, name, wrapped)
    for name, value in list(vars(module).items()):
        for original, wrapped in AGENT_ORIGINALS.values():
            if value is original:
                setattr(module, name, wrapped)


#: The set agent: operation name -> (rc6's function, its recorder).
AGENT_ORIGINALS = {}


def _agent_fields(name, original, args, kwargs):
    """``(database, fields)`` of an agent call: the database it reads and its arguments in the typed forms (the
    database argument left out). ``None`` fields: the call is not recorded (raw mode or the experiment's baseline:
    the agent beyond the step-6 subset, phase 6)."""
    import inspect
    import py_rc6_semantic_record
    bound = inspect.signature(original).bind(*args, **kwargs)
    given = dict(bound.arguments)
    db = given.pop("db")
    if given.get("raw") or given.get("baseline"):
        return db, None
    return db, {name: py_rc6_semantic_record.arg_form(value) for name, value in given.items()}


def agent_recorder(name, original):
    """An agent operation a test function calls itself (the set agent): recorded with the current version of its
    database at the call (the version an operation reads unless its arguments name another: an as_of, an after
    token), its arguments and rc6's answer (JSON-ready already) or refusal. A call in raw mode or of the baseline is
    counted as unrecorded ("agent raw <name>", "agent baseline <name>"); a failure that is not of proto_db (a test's
    planted failure) as "agent <name>: <class>"."""
    def wrapped(*args, **kwargs):
        if CURRENT["test"] is None or CURRENT["depth"] or not _from_a_test():
            return original(*args, **kwargs)
        test = CURRENT["test"]
        db, fields = _agent_fields(name, original, args, kwargs)
        ref = number = None
        if fields is not None:
            try:
                tr = db.new_transaction()
                ref, number = tr.snapshot_ref, tr._db_root.version
                tr.abort()
            except Exception:        # noqa: BLE001 -- a closed or damaged space: the call answers for itself
                fields = None
        CURRENT["depth"] += 1
        try:
            try:
                result, error = original(*args, **kwargs), None
            except BaseException as e:      # noqa: BLE001 - recorded, then raised again
                result, error = None, e
        finally:
            CURRENT["depth"] -= 1
        if fields is None:
            given = _agent_given(original, args, kwargs)
            kind = f"agent {'baseline' if given.get('baseline') else 'raw' if given.get('raw') else 'unopened'} {name}"
            test["unrecorded"][kind] = test["unrecorded"].get(kind, 0) + 1
        elif error is not None and not isinstance(error, ProtoDBError):
            kind = f"agent {name}: {type(error).__name__}"
            test["unrecorded"][kind] = test["unrecorded"].get(kind, 0) + 1
        else:
            storage = db.space.storage
            if id(storage) not in SPACES:
                raise AssertionError(f"an agent read of a storage this recorder did not make ({db.name!r})")
            form = {"refusal": refusal(error)} if error is not None else {"answer": json.loads(json.dumps(result))}
            CALLS.append({"test": test["id"], "fn": "agent_" + name, "space": SPACES[id(storage)],
                          "database": db.name, "ref": base64.b64encode(ref).decode("ascii"), "number": number,
                          "args": fields, **form})
        if error is not None:
            raise error
        return result
    return wrapped


def _agent_given(original, args, kwargs) -> dict:
    import inspect
    return dict(inspect.signature(original).bind(*args, **kwargs).arguments)


def _qualified(self, type_name, *, qualifiers=None):
    return qualifiers is not None


def _describe_args(self, type_name, *, qualifiers=None):
    import py_rc6_semantic_record
    return self, {"type_name": type_name, "qualifiers": py_rc6_semantic_record.arg_form(qualifiers)}


def _describe_replay(fresh, self, type_name, *, qualifiers=None):
    return fresh.describe(type_name, qualifiers=qualifiers)


def patch_agent():
    """The set agent (plan Task 18): the agent operations of AGENT_OPERATIONS, in their module and in every test
    module that imported them by name (patch_module); and the session's describe with qualifiers a test function
    calls itself (fn describe; final fix wave, finding L230: the qualified describe of
    test_diagnose_and_describe_explain_a_stored_qualified_concept)."""
    cls = session_module.SemanticSession
    cls.describe = recorder("describe", cls.describe, _describe_args, _describe_replay, direct=True,
                            when=_qualified)
    for name in AGENT_OPERATIONS:
        original = getattr(agent_operations, name)
        wrapped = agent_recorder(name, original)
        AGENT_ORIGINALS[name] = (original, wrapped)
        setattr(agent_operations, name, wrapped)
    # Every other function of the agent's module (history, _caveats, to_json, ...) a test function calls
    # itself is a hold-out: counted in the test's "unrecorded" as "agent <name>", never silent.
    import inspect
    for name, original in list(vars(agent_operations).items()):
        if (name not in AGENT_OPERATIONS and inspect.isfunction(original)
                and original.__module__ == agent_operations.__name__):
            wrapped = agent_counter(name, original)
            AGENT_ORIGINALS[name] = (original, wrapped)
            setattr(agent_operations, name, wrapped)


def _get_args(self, handle):
    return self, {"cell": handle.name}


def _get_replay(fresh, self, handle):
    return fresh.get(MutableObject(handle.name))


def _stored_get(session, name):
    return session.get(MutableObject(name))


def _stored_get_args(session, name):
    return session, {"cell": name}


def _stored_get_replay(fresh, session, name):
    return fresh.get(MutableObject(name))


def patch_starting():
    """The set starting: SemanticSession.get and a raw Transaction.get_mutable, each called by a test function
    itself (the second recorded as a get, see the module docstring)."""
    from proto_db.transactions import Transaction
    cls = session_module.SemanticSession
    cls.get = recorder("get", cls.get, _get_args, _get_replay, direct=True)
    stored = recorder("get", _stored_get, _stored_get_args, _stored_get_replay)
    original = Transaction.get_mutable

    def get_mutable(self, name):
        result = original(self, name)
        if CURRENT["test"] is not None and not CURRENT["depth"] and _from_a_test():
            stored(semantic(self), name)
        return result
    Transaction.get_mutable = get_mutable


#: The second process of test_a_fresh_process_reads_records_of_a_data_type_without_its_code prints this query's rows
#: (the test module's OPEN_AND_READ_VISITS).
VISITS_QUERY = {"from": ["extent", "acme.service.Visit"], "order_by": [[["attr", "minutes"], "asc"]],
                "select": ["minutes"]}


def record_now(fn_name, session, fields, produce, form_of=None):
    """Record a read this recorder makes itself on a test's behalf (the reads of a second rc6 process)."""
    test = CURRENT["test"]
    db, space, number, ref, _ = source_of(session)
    CURRENT["depth"] += 1
    try:
        form = outcome(produce, form_of)
    finally:
        CURRENT["depth"] -= 1
    CALLS.append({"test": test["id"], "fn": fn_name, "space": space, "database": db.name,
                  "ref": base64.b64encode(ref).decode("ascii"), "number": number, **fields, **form})


def patch_fresh_process(module):
    """The set starting: the test module's run_python, so that the output of the second process that reads the
    visits is kept and the reads it prints are recorded (module docstring)."""
    original = getattr(module, "run_python", None)
    if original is None or getattr(original, "_wrapped", False) or not hasattr(module, "OPEN_AND_READ_VISITS"):
        return

    def run_python(args, *rest, **kwargs):
        # rc6's run_python, but the fresh interpreter's PYTHONPATH keeps the venv's proto_db after the extracted
        # tests (rc6's sets it to the repository root, which holds proto_db there; the extraction holds none).
        import subprocess
        root = sys.modules[original.__module__].ROOT
        flag = ["-X", f"gil={int(sys._is_gil_enabled())}"] if hasattr(sys, "_is_gil_enabled") else []
        out = subprocess.run([sys.executable, *flag, *args], cwd=root, capture_output=True, text=True, timeout=60,
                             env={**os.environ, "PYTHONPATH": os.pathsep.join(
                                 [str(root)] + [p for p in os.environ.get("PYTHONPATH", "").split(os.pathsep) if p])})
        if CURRENT["test"] is not None and len(args) == 4 and args[:2] == ["-c", module.OPEN_AND_READ_VISITS]:
            record_second_process(args[2], args[3], out)
        return out
    run_python._wrapped = True
    module.run_python = run_python


def record_second_process(path, cell, out):
    import py_rc6_semantic_record
    from proto_db.transactions import ObjectSpace
    from tests.unit.semantic_modules import MAPPING
    CURRENT["test"]["output"] = out.stdout.splitlines()
    storage = FileStorage(path)
    SPACES[id(storage)] = os.path.abspath(path)
    space = ObjectSpace(storage, modules_mapping=MAPPING)
    try:
        db = space.open_database("db")
        tr = db.new_transaction()
        ref = tr.snapshot_ref
        tr.abort()
        s = semantic(db.snapshot_at(ref))
        record_now("get", s, {"cell": cell}, lambda: s.get(MutableObject(cell)))
        record_now("attribute", s, {"cell": cell, "name": "long"},
                   lambda: s._operations().attribute(s.get(MutableObject(cell)), "long"))
        record_now("query", s, {"tree": py_rc6_semantic_record.arg_form(VISITS_QUERY), "members": False},
                   lambda: s.query(VISITS_QUERY), query_form)
    finally:
        space.close()


def patch_reads():
    ops = entities_module.Operations
    ops.attribute = recorder("attribute", tagging(ops.attribute), _attribute_args, _attribute_replay)
    ops.navigate = recorder("navigate", tagging(ops.navigate), _navigate_args, _navigate_replay)
    members_tagging(entities_module.Members)


class _RecordProbe:
    """The record of a version, as the set front gives it to a test function that reads it itself: reading one of its
    attributes is recorded as record_attribute(cell, name), the read rc6's DBObject answers (version.record.name)."""

    def __init__(self, version, record):
        object.__setattr__(self, "_version", version)
        object.__setattr__(self, "_real", record)

    def __getattr__(self, name):
        return _record_attribute(self, name)


def _record_read(probe, name):
    return getattr(probe._real, name)


def _record_args(probe, name):
    version = probe._version
    if version.entity is None:
        return version._session, None
    return version._session, {"cell": version.entity.name, "name": name}


def _record_replay(fresh, probe, name):
    return getattr(fresh.get(MutableObject(probe._version.entity.name)).record, name)


_record_attribute = recorder("record_attribute", _record_read, _record_args, _record_replay)


def patch_front():
    """The set front (Task 19): get and attribute reads, and a read of an attribute off a version's record."""
    cls = session_module.SemanticSession
    cls.get = recorder("get", cls.get, _get_args, _get_replay, direct=True)
    version = entities_module.Version
    original = version.record.fget

    def record(self):
        found = original(self)
        if CURRENT["test"] is None or CURRENT["depth"] or not _from_a_test():
            return found
        return _RecordProbe(self, found)
    version.record = property(record, doc=version.record.__doc__)


def patch_all():
    if SET == "front":
        patch_reads()
        patch_front()
        return
    if SET == "agent":
        # The session's query, check_query, to_planner and diagnose calls these tests make themselves are their
        # session halves (an agent answer compared with the session's): recorded and replayed as the set checks'.
        from proto_db.semantic import diagnostics as diagnostics_module
        patch_query()
        QUERY_WRAPPERS["diagnose"] = recorder("diagnose", diagnostics_module.diagnose, _diagnose_args,
                                              _diagnose_replay, direct=True)
        diagnostics_module.diagnose = QUERY_WRAPPERS["diagnose"]
        cls = session_module.SemanticSession
        cls.verified_queries = recorder("verified_queries", cls.verified_queries,
                                        lambda self, type_name: (self, {"type_name": type_name}),
                                        lambda fresh, self, type_name: fresh.verified_queries(type_name), direct=True)
        patch_agent()
        return
    if SET in ("query", "aggregate"):
        patch_query()
        return
    if SET in CHECK_SETS:
        patch_query()
        patch_checks()
        return
    if SET == "starting":
        patch_query()
        patch_reads()
        patch_starting()
        return
    patch_reads()
    cls = session_module.SemanticSession
    cls.notes = recorder("notes", cls.notes, _notes_args, _notes_replay)
    cls.notes_usage = recorder("notes_usage", cls.notes_usage, _usage_args, _usage_replay)
    if SET != "lineage":
        return
    cls.lineage = recorder("lineage", cls.lineage, _lineage_args, _lineage_replay, direct=True)
    valid_at = cls.valid_at.fget
    cls.valid_at = property(recorder("valid_at", valid_at, lambda self: (self, {}),
                                     lambda fresh, self: fresh.valid_at, direct=True))
    members = entities_module.Members
    length, contains, collection = members.__len__, members.__contains__, members.collection.fget
    members.__len__ = recorder("size", length, _members_args,
                               _members_replay(lambda m, fresh: len(m)), direct=True)
    members.__contains__ = recorder("includes", contains, _includes_args,
                                    _members_replay(lambda m, fresh, item: walk(fresh, path_of(item)) in m),
                                    direct=True)
    members.collection = property(recorder("collection_count", collection, _members_args,
                                           _members_replay(lambda m, fresh: _count_of(m)), direct=True,
                                           shape=lambda found: None if found is None else found.count))


def registered_file_storage(module):
    """The set query: the FileStorage a test module (or conftest) builds a space with, registered as a space of the
    recording (its directory is kept, under OUTDIR/tmp)."""
    original = getattr(module, "FileStorage", None)
    if original is None or getattr(original, "_registered", False):
        return

    def make(path, *args, **kwargs):
        storage = original(path, *args, **kwargs)
        SPACES[id(storage)] = os.path.abspath(str(path))
        return storage
    make._registered = True
    module.FileStorage = make


def file_storage_factory(spaces_dir):
    """What a test module's MemoryStorage() makes while it is recorded: a FileStorage over a new directory (numbered by
    a count of its own: SPACES is keyed by id(), which a closed storage's successor may reuse)."""
    made = [0]

    def make(*args, **kwargs):
        if args or kwargs:
            raise AssertionError(f"MemoryStorage called with {args} {kwargs}: support it before recording")
        made[0] += 1
        path = os.path.join(spaces_dir, str(made[0]))
        storage = FileStorage(path)
        SPACES[id(storage)] = path
        return storage
    return make


def parameter_sets(fn):
    """The keyword arguments of each run of a parametrized test function (its parametrize marks, outermost first,
    combined as pytest combines them), or [{}] for one that is not."""
    sets = [{}]
    for names, values in getattr(fn, "_params", ()):
        names = [n.strip() for n in names.split(",")] if isinstance(names, str) else list(names)
        rows = [dict(zip(names, v if len(names) > 1 else (v,))) for v in values]
        sets = [{**done, **row} for done in sets for row in rows]
    return sets


def run(fn, module, test, given=None):
    if getattr(fn, "_params", None) and given is None:
        raise AssertionError(f"{test['id']} is parametrized: support it before recording it")
    given = given or {}
    CURRENT["run"] = test
    autouse = [f for f in vars(module).values() if getattr(f, "_fixture", False) and f._autouse]
    with contextlib.ExitStack() as stack:
        cache = {}
        if SET in QUERY_SETS:
            # A fixture may build its space under tmp_path with a FileStorage of its own (conftest's erp_db): the
            # directory is kept under OUTDIR for the replay (registered_file_storage), never removed here.
            tmp = os.path.join(OUTDIR, "tmp", str(len(os.listdir(os.path.join(OUTDIR, "tmp"))) + 1))
            os.makedirs(tmp)
        else:
            tmp = tempfile.mkdtemp()
            stack.callback(shutil.rmtree, tmp, True)
        monkeypatch = _MonkeyPatch()
        stack.callback(monkeypatch.undo)

        def resolve(name):
            if name in cache:
                return cache[name]
            if name == "tmp_path":
                from pathlib import Path
                value = Path(tmp)
            elif name == "monkeypatch":
                value = monkeypatch
            elif name == "request":
                # pytest's request, as far as fixtures use it: the test function's fixture names, and any fixture.
                value = types.SimpleNamespace(fixturenames=list(inspect.signature(fn).parameters),
                                              getfixturevalue=resolve)
            else:
                factory = getattr(module, name, None) or getattr(importlib.import_module("tests.unit.conftest"), name)
                value = call(factory)
            cache[name] = value
            return value

        def call(factory):
            kwargs = {p: resolve(p) for p in inspect.signature(factory).parameters}
            if inspect.isgeneratorfunction(factory):
                gen = factory(**kwargs)
                value = next(gen)
                stack.callback(lambda: next(gen, None))
                return value
            return factory(**kwargs)

        for f in autouse:
            call(f)
        arguments = {p: given[p] if p in given else resolve(p) for p in inspect.signature(fn).parameters}
        CURRENT["test"] = test
        try:
            fn(**arguments)
        finally:
            CURRENT["test"] = None


CELL = re.compile(r"\b([A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)+)#([0-9a-f]{32})\b")
STATEMENT = re.compile(r"\bstmt#([0-9a-f]{32})\b")


def normalized(calls):
    """The calls without what differs between runs (see the module docstring): one JSON text per call."""
    lines, numbers = [], {}
    for call in calls:
        table = numbers.setdefault(call["test"], {})

        def cell(m, table=table):
            key = m.group(0)
            if key not in table:
                table[key] = sum(1 for k in table if k.startswith(m.group(1) + "#")) + 1
            return f"{m.group(1)}#{table[key]}"

        def statement(m, table=table):
            key = m.group(0)
            if key not in table:
                table[key] = sum(1 for k in table if k.startswith("stmt#")) + 1
            return f"stmt#{table[key]}"
        form = {k: v for k, v in call.items() if k not in ("space", "ref")}
        answer = form.get("answer")
        if isinstance(answer, dict) and isinstance(answer.get("version"), dict) and "ref" in answer["version"]:
            # A query answer names its version's ref, which holds the space's random origin id.
            form["answer"] = {**answer, "version": {**answer["version"], "ref": "<ref>"}}
        if SET in CHECK_SETS + ("agent",):
            form = without_refs(form)
        if SET == "agent" and isinstance(form.get("answer"), dict) and isinstance(form["answer"].get("rows"), list):
            # The rows over a Set end follow the hash keys of its members, which a relationship atom takes from a
            # random identity: their order differs between two recordings. The pinned form sorts them; the replay
            # compares the order run.json holds, which is the space's own.
            form["answer"] = {**form["answer"], "rows": sorted(
                form["answer"]["rows"], key=lambda row: json.dumps(row, ensure_ascii=False, sort_keys=True))}
        text = json.dumps(form, ensure_ascii=False)
        lines.append(json.dumps(unordered_sorted(json.loads(STATEMENT.sub(statement, CELL.sub(cell, text)))),
                                ensure_ascii=False))
    return lines


def without_refs(value, key=None):
    if SET == "agent" and key in ("next", "after") and isinstance(value, str):
        return "<token>"        # a list_entities page token: base64 of a version ref
    """The set checks: every version ref written "<ref>", at any depth (a since, an as_of, and the since and version
    of a definition_changed caveat name refs, which hold the space's random origin id)."""
    if isinstance(value, dict):
        return {k: without_refs(v, k) for k, v in value.items()}
    if isinstance(value, list):
        return [without_refs(v) for v in value]
    if key in ("ref", "since", "as_of") and isinstance(value, str):
        return "<ref>"
    return value


def unordered_sorted(value):
    """value with the members of every unordered end sorted by their JSON text: a Set's traversal order follows the
    hash of its members' random cell names, so it differs between two recordings (the replay compares the order
    run.json holds, which is the space's own; only the pinned form drops it)."""
    if isinstance(value, dict):
        out = {key: unordered_sorted(item) for key, item in value.items()}
        if out.get("ordered") is False and isinstance(out.get("members"), list):
            out["members"] = sorted(out["members"], key=lambda m: json.dumps(m, ensure_ascii=False, sort_keys=True))
        return out
    if isinstance(value, list):
        return [unordered_sorted(item) for item in value]
    return value


def numbered_cells():
    """The set lineage only: SemanticSession._new_cell names a cell '<type>#<n as 32 hex digits>', n counted per test
    from 1, where rc6 takes uuid4's random hex. The members of an unordered end (a Set, here the price lists' prices)
    are traversed in the order of their hash keys, which follow the cell names: random names would make the position
    a test reads a member at, and so the recording, differ between two runs. A name stays a valid cell name of the
    same shape, and protoBaseST reads the space as stored."""
    counter = {"test": None, "n": 0}

    def new_cell(self, type_name):
        # The set checks counts from the start of each run, its fixtures included: a test may build entities again
        # in a space a fixture built them in (test_agent_operations' _load twice).
        current = CURRENT["run"] if SET in CHECK_SETS + ("agent",) else CURRENT["test"]
        if counter["test"] is not current:
            counter["test"], counter["n"] = current, 0
        counter["n"] += 1
        return f"{type_name}#{counter['n']:032x}"
    session_module.SemanticSession._new_cell = new_cell


def main():
    spaces_dir = os.path.join(OUTDIR, "spaces")
    os.makedirs(spaces_dir)
    os.makedirs(os.path.join(OUTDIR, "tmp"))
    patch_all()
    if SET in ("lineage",) + QUERY_SETS:
        numbered_cells()
    factory = file_storage_factory(spaces_dir)
    tests = []
    if SET in QUERY_SETS:
        importlib.import_module("tests.unit.conftest")      # its fixtures' FileStorage registered with the modules
    for line in {"fields": TESTS, "roles": ROLE_TESTS, "lineage": LINEAGE_TESTS, "query": QUERY_TESTS,
                 "aggregate": AGGREGATE_TESTS, "starting": STARTING_TESTS, "checks": CHECK_TESTS,
                 "diagnostics": DIAGNOSTIC_TESTS, "enforced": ENFORCED_TESTS, "agent": AGENT_TESTS,
                 "front": FRONT_TESTS}[SET]:
        path, function = line.split("::")
        module = importlib.import_module("tests." + path[:-3].replace("/", "."))
        # Every test module loaded so far: a fixture may come from another one (test_agent_operations' db).
        for loaded in list(sys.modules.values()):
            if getattr(loaded, "__name__", "").startswith("tests.") and hasattr(loaded, "MemoryStorage"):
                loaded.MemoryStorage = factory
            if getattr(loaded, "__name__", "").startswith("tests."):
                patch_module(loaded)
                if SET in QUERY_SETS:
                    registered_file_storage(loaded)
                if SET == "starting":
                    patch_fresh_process(loaded)
        fn = getattr(module, function)
        parametrized = bool(getattr(fn, "_params", None))
        for index, given in enumerate(parameter_sets(fn)):
            test = {"id": f"{line}[{index}]" if parametrized else line, "unrecorded": {}, "pending": 0}
            try:
                run(fn, module, test, given if parametrized else None)
                test["outcome"] = "passed"
            except BaseException as e:  # noqa: BLE001 - the failure is recorded, and fails the run
                test["outcome"] = f"failed: {type(e).__name__}: {e}"
            tests.append(test)
    with open(os.path.join(OUTDIR, "run.json"), "w", encoding="utf-8") as f:
        json.dump({"tests": tests, "calls": CALLS}, f, ensure_ascii=False, indent=1)
    with open(os.path.join(OUTDIR, "calls.json"), "w", encoding="utf-8") as f:
        f.write("".join(text + "\n" for text in normalized(CALLS)))
        f.write("".join(json.dumps({k: t[k] for k in ("id", "outcome", "unrecorded", "pending", "output") if k in t})
                        + "\n" for t in tests))
    failed = [t["id"] + " " + t["outcome"] for t in tests if t["outcome"] != "passed"]
    print(f"{len(tests)} tests, {len(CALLS)} calls, {len(failed)} not passed, {len(FOREIGN)} exceptions not of proto_db")
    for text in failed + FOREIGN:
        print(text)
    return 1 if failed or FOREIGN else 0


if __name__ == "__main__":
    sys.exit(main())
