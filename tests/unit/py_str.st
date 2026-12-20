"EXPECT: ok 24"
"PBCodec pyStr: (decision P2-22): Python's str() of a value, the text an f-string makes of it. The expected
 texts are CPython 3's str() of the same values (str(None), str(Decimal('1E+3')), str(1e16), ...), checked by hand
 against the rc6 venv's interpreter; tests/conformance/rc6_method_answers.st compares the module methods that use it
 with proto_db's answers."
Import from: 'protobase'.
Import from: '_check'.

| c str dec |
c := Check new.
str := [:aValue | PBCodec pyStr: aValue].
dec := [:aText | Decimal fromString: aText].

c that: 'nil is None' is: (str value: nil) equals: 'None'.
c that: 'true is True' is: (str value: true) equals: 'True'.
c that: 'false is False' is: (str value: false) equals: 'False'.
c that: 'a String is itself, unquoted' is: (str value: 'Ten desks') equals: 'Ten desks'.
c that: 'a String holding a quote is itself' is: (str value: 'it''s') equals: 'it''s'.
c that: 'an empty String' is: (str value: '') equals: ''.
c that: 'an Integer' is: (str value: 7) equals: '7'.
c that: 'a negative Integer' is: (str value: -3) equals: '-3'.
c that: 'a large Integer' is: (str value: 2 ** 70) equals: '1180591620717411303424'.
c that: 'a Decimal keeps its exponent' is: (str value: (dec value: '1500.00')) equals: '1500.00'.
c that: 'a Decimal 0.1' is: (str value: (dec value: '0.1')) equals: '0.1'.
c that: 'a Decimal with a positive exponent is scientific' is: (str value: (dec value: '1e3')) equals: '1E+3'.
c that: 'a small Decimal is scientific below 1E-6' is: (str value: (dec value: '0.0000001')) equals: '1E-7'.
c that: 'a Decimal at 1E-6 is plain' is: (str value: (dec value: '0.000001')) equals: '0.000001'.
c that: 'a negative zero Decimal' is: (str value: (dec value: '-0')) equals: '-0'.
c that: 'a Decimal normalised to scientific' is: (str value: (dec value: '-12.5E-10')) equals: '-1.25E-9'.
c that: 'a Decimal NaN' is: (str value: (dec value: 'NaN')) equals: 'NaN'.
c that: 'a Decimal infinity' is: (str value: (dec value: '-Infinity')) equals: '-Infinity'.
c that: 'a Float' is: (str value: 1.5) equals: '1.5'.
c that: 'a Float in Python''s exponent form' is: (str value: 1.0e16) equals: '1e+16'.
c that: 'a Float 0.1' is: (str value: 0.1) equals: '0.1'.
c that: 'a list is its repr' is: (str value: #(1 'a')) equals: '[1, ''a'']'.
c that: 'a one-item tuple is its repr' is: (str value: (PBTuple withAll: #(1))) equals: '(1,)'.
c that: 'None inside a list' is: (str value: { nil. true }) equals: '[None, True]'.
c report displayNl.
