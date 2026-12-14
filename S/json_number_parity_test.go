package S

import (
	"bytes"
	"encoding/json"
	"io"
	"os"
	"reflect"
	"testing"
)

func TestJsonTreeNumberTokenParity(t *testing.T) {
	text, err := os.ReadFile("testdata/json_number_parity.json")
	if err != nil {
		t.Fatalf("read shared Go/Goose fixture: %v", err)
	}
	decoder := json.NewDecoder(bytes.NewReader(text))
	decoder.UseNumber()

	var got []string
	for {
		token, err := decoder.Token()
		if err == io.EOF {
			break
		}
		if err != nil {
			t.Fatalf("read JSON token: %v", err)
		}
		if number, ok := token.(json.Number); ok {
			got = append(got, number.String())
		}
	}
	want := []string{
		"0",
		"-9223372036854775808",
		"9223372036854775807",
		"18446744073709551615",
		"18446744073709551616",
		"1.2300",
		"1e+03",
		"-0",
		"0.0000000000000000000001",
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("Go preserved number tokens %q, want %q", got, want)
	}
}
