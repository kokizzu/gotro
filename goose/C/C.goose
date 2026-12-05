namespace C;

// IsDigit reports whether a byte or Unicode code point is an ASCII decimal digit.
fn IsDigit<T>(character: T) -> bool {
    return character >= '0' && character <= '9';
}

// IsAlpha reports whether a byte or Unicode code point is an ASCII letter.
fn IsAlpha<T>(character: T) -> bool {
    return (character >= 'a' && character <= 'z') || (character >= 'A' && character <= 'Z');
}

// IsIdentStart reports whether a character can start an ASCII identifier.
fn IsIdentStart<T>(character: T) -> bool {
    return IsAlpha(character) || character == '_';
}

// IsIdent reports whether a character can continue an ASCII identifier.
fn IsIdent<T>(character: T) -> bool {
    return IsDigit(character) || IsIdentStart(character);
}

// IsValidFilename reports whether a character is allowed by gotro's filename filter.
fn IsValidFilename<T>(character: T) -> bool {
    return character == ' ' || IsIdent(character) || character == ',' || character == '.' || character == '-';
}
