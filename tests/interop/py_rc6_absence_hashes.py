"""proto_db v2.0.0rc6's hash and order keys of UNKNOWN and NO_VALUE (D83), one line each:

    <name> <hash_key> <rank> <payload>

tests/interop/rc6_absence_hashes.sh compares these lines with protoBaseST's PBKeys hashKey: and
orderKey: of PBUnknown default and PBNoValue default, which tests/unit/absence_values.st pins."""
from proto_db.values import NO_VALUE, UNKNOWN, hash_key, order_key

for name, value in (("unknown", UNKNOWN), ("no_value", NO_VALUE)):
    rank, payload = order_key(value)
    print(name, hash_key(value), rank, payload)
