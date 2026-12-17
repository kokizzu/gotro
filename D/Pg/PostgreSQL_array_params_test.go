package Pg

import (
	"database/sql/driver"
	"reflect"
	"testing"

	"github.com/lib/pq"
)

func TestPQArrayParameterTextOracle(t *testing.T) {
	tests := []struct {
		name  string
		value driver.Valuer
		want  driver.Value
	}{
		{name: "nil int64", value: pq.Array([]int64(nil)), want: nil},
		{name: "empty int64", value: pq.Array([]int64{}), want: "{}"},
		{name: "int64", value: pq.Array([]int64{0, -7, 9223372036854775807}), want: "{0,-7,9223372036854775807}"},
		{name: "int32", value: pq.Array([]int32{0, -7, 2147483647}), want: "{0,-7,2147483647}"},
		{name: "float64", value: pq.Array([]float64{0, 1.5, -2.25}), want: "{0,1.5,-2.25}"},
		{name: "float32", value: pq.Array([]float32{0, 1.5, -2.25}), want: "{0,1.5,-2.25}"},
		{name: "bool", value: pq.Array([]bool{true, false}), want: "{t,f}"},
		{name: "string quoting", value: pq.Array([]string{"", "NULL", "a,b", `a"b`, `a\b`, " leading "}), want: `{"","NULL","a,b","a\"b","a\\b"," leading "}`},
		{name: "bytea", value: pq.Array([][]byte{{}, {0, 1, 255}}), want: `{"\\x","\\x0001ff"}`},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			got, err := test.value.Value()
			if err != nil {
				t.Fatalf("pq.Array.Value(): %v", err)
			}
			if !reflect.DeepEqual(got, test.want) {
				t.Fatalf("pq.Array.Value() = %#v, want %#v", got, test.want)
			}
		})
	}
}
