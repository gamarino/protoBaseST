"_semantic_serial_model.st: the history verifier and the harness of the semantic concurrency experiment (phase 5,
 Task 18; a helper: the runner never runs files whose name starts with _). The red run of
 semantic_history_verifier.st: the classes exist, every message is refused as not written yet."
Import from: 'protobase'.
Object subclass: #CreditExperiment.
CreditExperiment class >> json ^ (Import from: 'json') JSON.
CreditExperiment >> doesNotUnderstand: aMessage ^ Error signal: 'Task 18: CreditExperiment >> ' , aMessage selector , ' is not written yet'.
Object subclass: #CreditHistoryVerifier.
CreditHistoryVerifier class >> doesNotUnderstand: aMessage ^ Error signal: 'Task 18: CreditHistoryVerifier >> ' , aMessage selector , ' is not written yet'.
Object subclass: #CreditVerifierReport.
Object subclass: #CreditPlannedOrder.
CreditPlannedOrder class >> doesNotUnderstand: aMessage ^ Error signal: 'Task 18: CreditPlannedOrder >> ' , aMessage selector , ' is not written yet'.
Object subclass: #CreditOutcome.
CreditOutcome class >> doesNotUnderstand: aMessage ^ Error signal: 'Task 18: CreditOutcome >> ' , aMessage selector , ' is not written yet'.
Object subclass: #CreditFinalState.
Object subclass: #CreditCommitTiming.
CreditCommitTiming class >> doesNotUnderstand: aMessage ^ Error signal: 'Task 18: CreditCommitTiming >> ' , aMessage selector , ' is not written yet'.
