package Pg

// PgNumericKind identifies the finite and special values accepted by
// PostgreSQL's NUMERIC text representation.
type PgNumericKind uint8

const (
	PgNumericKindFinite PgNumericKind = iota
	PgNumericKindNaN
	PgNumericKindPositiveInfinity
	PgNumericKindNegativeInfinity
)

// PgNumeric represents a finite NUMERIC value as coefficient / 10^Scale.
// Coefficient is decimal text so values wider than any fixed-width integer
// retain their exact digits. NaN and infinities have an empty coefficient.
type PgNumeric struct {
	Kind        PgNumericKind
	Scale       int64
	Coefficient string
}

// NumericText parses PostgreSQL NUMERIC text without imposing a coefficient
// length limit. It preserves the number of fractional digits and normalizes
// leading zeroes and negative zero like the Goose Pg::NumericText helper.
func NumericText(text string) (PgNumeric, bool) {
	switch text {
	case "NaN":
		return PgNumeric{Kind: PgNumericKindNaN}, true
	case "Infinity":
		return PgNumeric{Kind: PgNumericKindPositiveInfinity}, true
	case "-Infinity":
		return PgNumeric{Kind: PgNumericKindNegativeInfinity}, true
	case "":
		return PgNumeric{}, false
	}

	position := 0
	negative := false
	if text[position] == '-' || text[position] == '+' {
		negative = text[position] == '-'
		position++
	}
	if position == len(text) {
		return PgNumeric{}, false
	}

	digits := make([]byte, 0, len(text)-position)
	var scale int64
	decimalSeen := false
	for index := position; index < len(text); index++ {
		value := text[index]
		if value == '.' {
			if decimalSeen {
				return PgNumeric{}, false
			}
			decimalSeen = true
			continue
		}
		if value < '0' || value > '9' {
			return PgNumeric{}, false
		}
		digits = append(digits, value)
		if decimalSeen {
			scale++
		}
	}
	if len(digits) == 0 {
		return PgNumeric{}, false
	}

	firstSignificant := 0
	for firstSignificant+1 < len(digits) && digits[firstSignificant] == '0' {
		firstSignificant++
	}
	nonzero := false
	for _, digit := range digits {
		if digit != '0' {
			nonzero = true
			break
		}
	}
	coefficient := string(digits[firstSignificant:])
	if negative && nonzero {
		coefficient = "-" + coefficient
	}
	return PgNumeric{Kind: PgNumericKindFinite, Scale: scale, Coefficient: coefficient}, true
}

func postgresCheckedNumeric(text string, found bool, err error) (PgNumeric, bool, error) {
	if !found {
		return PgNumeric{}, false, err
	}
	value, valid := NumericText(text)
	if !valid {
		return PgNumeric{}, false, err
	}
	return value, true, err
}

// QNumericChecked reads the first column of the first row as an exact
// PostgreSQL NUMERIC value. Missing rows, NULL, and malformed text return
// found=false; query and row errors are returned separately.
func (db *RDBMS) QNumericChecked(query string, params ...any) (PgNumeric, bool, error) {
	text, found, err := db.qFirstTextChecked(query, params...)
	return postgresCheckedNumeric(text, found, err)
}

// QNumericChecked reads the first column of the first row as an exact
// PostgreSQL NUMERIC value within the current transaction.
func (tx *Tx) QNumericChecked(query string, params ...any) (PgNumeric, bool, error) {
	text, found, err := tx.qFirstTextChecked(query, params...)
	return postgresCheckedNumeric(text, found, err)
}
