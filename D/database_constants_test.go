package D

import "testing"

func TestAdapterNameConstants(t *testing.T) {
	tests := []struct {
		name string
		got  string
		want string
	}{
		{name: "REDIS", got: REDIS, want: "Rd"},
		{name: "SCYLLA", got: SCYLLA, want: "Sc"},
		{name: "POSTGRE", got: POSTGRE, want: "Pg"},
		{name: "DUMMY", got: DUMMY, want: "Du"},
		{name: "ARANGO", got: ARANGO, want: "Ar"},
		{name: "AEROSP", got: AEROSP, want: "As"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if test.got != test.want {
				t.Fatalf("%s = %q, want %q", test.name, test.got, test.want)
			}
		})
	}
}

func TestQuoteAliases(t *testing.T) {
	tests := []struct {
		name string
		got  string
		want string
	}{
		{name: "Z", got: Z(" <tag> "), want: "'&lt;tag&gt;'"},
		{name: "ZZ", got: ZZ(` "quoted" `), want: `"&quot;quoted&quot;"`},
		{name: "ZJ", got: ZJ("a\"b\n"), want: `"a\"b\n"`},
		{name: "ZI", got: ZI(-42), want: "'-42'"},
		{name: "ZLIKE", got: ZLIKE(" 50% <x> "), want: "'%50\\% &lt;x&gt;%'"},
		{name: "ZS", got: ZS(" <x> "), want: "' &lt;x&gt; '"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if test.got != test.want {
				t.Fatalf("%s = %q, want %q", test.name, test.got, test.want)
			}
		})
	}
}
