package Pg

import (
	"database/sql/driver"
	"errors"
	"reflect"
	"strings"
	"testing"
)

func TestPostgreSQLNumericText(t *testing.T) {
	tests := []struct {
		name string
		text string
		want PgNumeric
		ok   bool
	}{
		{
			name: "wide positive decimal",
			text: "12345678901234567890123456789012345678901234567890.0012300",
			want: PgNumeric{Kind: PgNumericKindFinite, Coefficient: "123456789012345678901234567890123456789012345678900012300", Scale: 7},
			ok:   true,
		},
		{
			name: "negative decimal",
			text: "-9876543210987654321098765432109876543210.012300",
			want: PgNumeric{Kind: PgNumericKindFinite, Coefficient: "-9876543210987654321098765432109876543210012300", Scale: 6},
			ok:   true,
		},
		{
			name: "negative zero keeps scale",
			text: "-0.0000",
			want: PgNumeric{Kind: PgNumericKindFinite, Coefficient: "0", Scale: 4},
			ok:   true,
		},
		{name: "leading plus and zeros", text: "+00012.30", want: PgNumeric{Kind: PgNumericKindFinite, Coefficient: "1230", Scale: 2}, ok: true},
		{name: "fraction without integer part", text: ".5", want: PgNumeric{Kind: PgNumericKindFinite, Coefficient: "5", Scale: 1}, ok: true},
		{name: "integer without fractional digits", text: "1.", want: PgNumeric{Kind: PgNumericKindFinite, Coefficient: "1", Scale: 0}, ok: true},
		{name: "nan", text: "NaN", want: PgNumeric{Kind: PgNumericKindNaN}, ok: true},
		{name: "positive infinity", text: "Infinity", want: PgNumeric{Kind: PgNumericKindPositiveInfinity}, ok: true},
		{name: "negative infinity", text: "-Infinity", want: PgNumeric{Kind: PgNumericKindNegativeInfinity}, ok: true},
		{name: "unbounded coefficient", text: strings.Repeat("9", 500), want: PgNumeric{Kind: PgNumericKindFinite, Coefficient: strings.Repeat("9", 500)}, ok: true},
		{name: "empty", text: ""},
		{name: "sign only", text: "+"},
		{name: "decimal only", text: "."},
		{name: "multiple decimal points", text: "1.2.3"},
		{name: "exponent is not PostgreSQL numeric text", text: "1e3"},
		{name: "unsupported infinity alias", text: "+Inf"},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			got, ok := NumericText(test.text)
			if ok != test.ok || (ok && !reflect.DeepEqual(got, test.want)) {
				t.Fatalf("NumericText(%q) = (%+v, %t), want (%+v, %t)", test.text, got, ok, test.want, test.ok)
			}
		})
	}
}

func TestPostgreSQLNumericChecked(t *testing.T) {
	const query = "SELECT amount WHERE id = $1"
	const wide = "12345678901234567890123456789012345678901234567890.0012300"
	want := PgNumeric{Kind: PgNumericKindFinite, Coefficient: "123456789012345678901234567890123456789012345678900012300", Scale: 7}

	t.Run("RDBMS preserves exact numeric text and binds params", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"amount"}, rows: [][]driver.Value{{[]byte(wide)}}}
		db := newCheckedArrayDB(t, state)
		got, found, err := db.QNumericChecked(query, int64(42))
		if err != nil || !found || !reflect.DeepEqual(got, want) {
			t.Fatalf("QNumericChecked() = (%+v, %t, %v), want (%+v, true, nil)", got, found, err, want)
		}
		if state.query != query || len(state.args) != 1 || state.args[0].Value != int64(42) {
			t.Fatalf("query/args = %q / %#v, want original query and bound id", state.query, state.args)
		}
	})

	t.Run("Tx handles special values", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"amount"}, rows: [][]driver.Value{{[]byte("Infinity")}}}
		db := newCheckedArrayDB(t, state)
		rawTx, err := db.Adapter.Beginx()
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = rawTx.Rollback() }()
		got, found, err := (&Tx{Trans: rawTx}).QNumericChecked(query, int64(42))
		want := PgNumeric{Kind: PgNumericKindPositiveInfinity}
		if err != nil || !found || !reflect.DeepEqual(got, want) {
			t.Fatalf("Tx.QNumericChecked() = (%+v, %t, %v), want (%+v, true, nil)", got, found, err, want)
		}
	})

	t.Run("NULL, missing, and malformed values are not valid", func(t *testing.T) {
		cases := []struct {
			name  string
			state *checkedArrayState
		}{
			{name: "NULL", state: &checkedArrayState{columns: []string{"amount"}, rows: [][]driver.Value{{nil}}}},
			{name: "missing row", state: &checkedArrayState{columns: []string{"amount"}}},
			{name: "malformed text", state: &checkedArrayState{columns: []string{"amount"}, rows: [][]driver.Value{{[]byte("1.2.3")}}}},
		}
		for _, test := range cases {
			t.Run(test.name, func(t *testing.T) {
				got, found, err := newCheckedArrayDB(t, test.state).QNumericChecked(query)
				if err != nil || found || !reflect.DeepEqual(got, PgNumeric{}) {
					t.Fatalf("QNumericChecked() = (%+v, %t, %v), want zero value, false, nil", got, found, err)
				}
			})
		}
	})

	t.Run("query errors are returned", func(t *testing.T) {
		wantErr := errors.New("numeric query failed")
		got, found, err := newCheckedArrayDB(t, &checkedArrayState{queryErr: wantErr}).QNumericChecked(query)
		if !errors.Is(err, wantErr) || found || !reflect.DeepEqual(got, PgNumeric{}) {
			t.Fatalf("QNumericChecked() = (%+v, %t, %v), want zero value, false, query error", got, found, err)
		}
	})

	t.Run("nil receiver is returned as an error", func(t *testing.T) {
		if got, found, err := (*RDBMS)(nil).QNumericChecked(query); err == nil || found || !reflect.DeepEqual(got, PgNumeric{}) {
			t.Fatalf("nil RDBMS result = (%+v, %t, %v), want zero value, false, error", got, found, err)
		}
		if got, found, err := (*Tx)(nil).QNumericChecked(query); err == nil || found || !reflect.DeepEqual(got, PgNumeric{}) {
			t.Fatalf("nil Tx result = (%+v, %t, %v), want zero value, false, error", got, found, err)
		}
	})
}
