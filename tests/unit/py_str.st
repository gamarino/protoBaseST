"EXPECT: ok 41"
"PBCodec pyStr: (decision P2-22): Python's str() of a value, the text an f-string makes of it. The expected
 texts are CPython 3's str() of the same values (str(None), str(Decimal('1E+3')), str(1e16), ...), checked by hand
 against the rc6 venv's interpreter; tests/conformance/rc6_method_answers.st compares the module methods that use it
 with proto_db's answers, and pyStr: itself with rc6's str() of every leaf kind (its pyStr cases)."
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
c that: 'a Decimal 1E+2 keeps its exponent' is: (str value: (dec value: '1E+2')) equals: '1E+2'.
c that: 'a zero Decimal with an exponent' is: (str value: (dec value: '0E+2')) equals: '0E+2'.
c that: 'a negative zero Float' is: (str value: -0.0) equals: '-0.0'.
c that: 'a small Float in Python''s exponent form' is: (str value: 1.0e-5) equals: '1e-05'.
c that: 'a date is its ISO form' is: (str value: (CalendarDate year: 2026 month: 12 day: 19)) equals: '2026-12-19'.
c that: 'a date pads its year' is: (str value: (CalendarDate year: 5 month: 1 day: 2)) equals: '0005-01-02'.
c that: 'a naive time' is: (str value: (TimeOfDay hour: 10 minute: 20 second: 30 microsecond: 5 fold: 1 zone: nil))
  equals: '10:20:30.000005'.
c that: 'a time at a fixed offset' is: (str value: (TimeOfDay hour: 1 minute: 2 second: 0 microsecond: 0 fold: 0
  zone: (ZoneOffset microseconds: -10807000000))) equals: '01:02:00-03:00:07'.
c that: 'a time in an IANA zone shows no offset' is: (str value: (TimeOfDay hour: 12 minute: 30 second: 0
  microsecond: 0 fold: 0 zone: (ZoneName key: 'Europe/Rome'))) equals: '12:30:00'.
c that: 'a naive datetime' is: (str value: (DateTime year: 2026 month: 12 day: 19 hour: 10 minute: 20 second: 30
  microsecond: 0 fold: 0 zone: nil)) equals: '2026-12-19 10:20:30'.
c that: 'a datetime in UTC' is: (str value: (DateTime year: 2026 month: 1 day: 1 hour: 9 minute: 0 second: 5
  microsecond: 123 fold: 0 zone: ZoneOffset utc)) equals: '2026-01-01 09:00:05.000123+00:00'.
c that: 'a datetime in an IANA zone is refused' is: ([str value: (PBLegacyZoneDateTime wallClockFields: #(2026 1 1 1 2 0 0)
  fold: 0 zoneName: (ZoneName key: 'Europe/Rome'))] on: PBNotSupportedError do: [:e | e return: #refused]) equals: #refused.
c that: 'an instant-form datetime in an IANA zone is refused' is: ([str value: (DateTime utcFields: #(2026 1 1 1 2 0 0)
  zoneName: (ZoneName key: 'Europe/Rome'))] on: PBNotSupportedError do: [:e | e return: #refused]) equals: #refused.
c that: 'a zero timedelta' is: (str value: (TimeSpan days: 0 seconds: 0 microseconds: 0)) equals: '0:00:00'.
c that: 'a negative timedelta' is: (str value: (TimeSpan days: 0 seconds: -1 microseconds: 0)) equals: '-1 day, 23:59:59'.
c that: 'a timedelta of days' is: (str value: (TimeSpan days: 2 seconds: 3661 microseconds: 7)) equals: '2 days, 1:01:01.000007'.
c that: 'a UUID is its bare hex form' is: (str value: (UUID fromString: '12345678-1234-5678-1234-56781234ABCD'))
  equals: '12345678-1234-5678-1234-56781234abcd'.
c report displayNl.
