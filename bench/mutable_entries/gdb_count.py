# gdb -batch -x gdb_count.py --args protost count_mutables.st ...
# Counts proto::generate_mutable_ref calls per phase; phases are announced by getenv("PBMARK_<phase>").
# Prints one 'PHASE <name> <count>' line per announced phase, a count of 0 included, so that a phase with no
# line was never announced. Run gdb with LC_ALL=C.
import gdb
phase = [None]
ref = [None]
counts = {}
class Mark(gdb.Breakpoint):
    def stop(self):
        try:
            s = gdb.parse_and_eval("(const char*)$rdi").string()
        except Exception:
            return False
        if s.startswith("PBMARK_"):
            phase[0] = s[7:]
            if phase[0] == "9end":
                phase[0] = None
            else:
                counts.setdefault(phase[0], 0)
            ref[0].enabled = phase[0] is not None
        return False
class Ref(gdb.Breakpoint):
    def stop(self):
        p = phase[0]
        if p is not None:
            counts[p] = counts.get(p, 0) + 1
        return False
gdb.execute("set pagination off")
gdb.execute("set breakpoint pending on")
gdb.execute("handle SIGSEGV SIGUSR1 SIGUSR2 SIGPIPE nostop noprint pass")
Mark("getenv")
ref[0] = Ref("proto::generate_mutable_ref")
ref[0].enabled = False
gdb.execute("run")
for k in sorted(counts):
    print("PHASE %s %d" % (k, counts[k]))
