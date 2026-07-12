from parser import parse_report
from metrics import mean_latency

try:
    parse_report("")
    raise AssertionError("expected ValueError on empty report")
except ValueError:
    pass

try:
    parse_report("\n  \n")
    raise AssertionError("expected ValueError on blank report")
except ValueError:
    pass

samples = parse_report("10\n20\n30\n")
assert mean_latency(samples) == 20.0
print("ok")
