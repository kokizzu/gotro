package M

import (
	"bytes"
	"fmt"
	"os"
	"strings"
	"testing"
)

func gooseMapperFixtureSource() []byte {
	return []byte("package example\n" +
		"type Account struct {\n" +
		"ID uint64 `json:\"id\"`\n" +
		"Small int8 `json:\"small\"`\n" +
		"Active bool `json:\"active\"`\n" +
		"Score float32 `json:\"score\"`\n" +
		"Name string `json:\"displayName,omitempty\"`\n" +
		"Data []byte `json:\"data\"`\n" +
		"private string\n" +
		"Omitted string `json:\"-\"`\n" +
		"}\n")
}

func TestGenerateGooseStructMapperSource(t *testing.T) {
	generated, err := GenerateGooseStructMapperSource(gooseMapperFixtureSource(), GooseStructMapperOptions{
		TypeName:      "Account",
		GooseTypeName: "AccountRecord",
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"import std;\nimport binary;\nimport dictionary;\nimport os;\nimport base64;\nimport hash from \"github.com/kaitk/goose-hash@v0.0.4\";\nimport json;\nimport A from \"../A\";\nimport B from \"../B\";\nimport F from \"../F\";\nimport I from \"../I\";\nimport S from \"../S\";\nimport X from \"../X\";",
		"root struct AccountRecord {\n    ID:     u64,\n    Small:  i8,\n    Active: bool,\n    Score:  f32,\n    Name:   u8[>..] = [],\n    Data:   u8[>..] = [],",
		`X::AnyMapAppendString(result, "id", field_0)`,
		`X::AnyUInt(value.ID)`,
		`X::AnyBinary(value.Data)`,
		`if decoded_1 < -128 || decoded_1 > 127 { return false; }`,
		`mapped_4 = str(decoded_4);`,
		`var mapped_4 = copy(out.Name);`,
		`if X::AnyKind(value) != X::AnyKindMap { return false; }`,
		`out.ID = mapped_0;`,
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
	for _, excluded := range []string{"private", "Omitted", `"-"`} {
		if strings.Contains(generated, excluded) {
			t.Errorf("generated mapper unexpectedly contains %q:\n%s", excluded, generated)
		}
	}
	if strings.Index(generated, "ID:") > strings.Index(generated, "Name:") {
		t.Fatal("fixed-size fields must precede resizable fields in the generated root struct")
	}

	fixture, err := os.ReadFile("StructMapper_test.goose")
	if err != nil {
		t.Fatalf("read compiled Goose mapper fixture: %v", err)
	}
	mainStart := bytes.Index(fixture, []byte("fn main() {"))
	if mainStart < 0 || !bytes.Equal(fixture[:mainStart], []byte(generated)) {
		t.Fatalf("compiled Goose mapper fixture is stale; regenerate its generated section\nwant:\n%s\ngot:\n%s", generated, fixture[:max(0, mainStart)])
	}
}

func gooseMapperCollectionsFixtureSource() []byte {
	return []byte("package example\n" +
		"import \"time\"\n" +
		"type LabelKey string\n" +
		"type Address struct {\n" +
		"City string `json:\"city\"`\n" +
		"}\n" +
		"type Account struct {\n" +
		"Profile Address `json:\"profile\"`\n" +
		"Timeout time.Duration `json:\"timeout\"`\n" +
		"OptionalTimeout *time.Duration `json:\"optionalTimeout\"`\n" +
		"Intervals []time.Duration `json:\"intervals\"`\n" +
		"Timeouts map[string]time.Duration `json:\"timeouts\"`\n" +
		"Contacts []Address `json:\"contacts\"`\n" +
		"Tags []string `json:\"tags\"`\n" +
		"Scores []int16 `json:\"scores\"`\n" +
		"Flags map[string]bool `json:\"flags\"`\n" +
		"Aliases map[string][]string `json:\"aliases\"`\n" +
		"ScoreGroups map[string][]int16 `json:\"scoreGroups\"`\n" +
		"Labels map[LabelKey]string `json:\"labels\"`\n" +
		"Nickname *string `json:\"nickname\"`\n" +
		"}\n")
}

func TestGenerateGooseStructMapperSourceNestedCollections(t *testing.T) {
	generated, err := GenerateGooseStructMapperSource(gooseMapperCollectionsFixtureSource(), GooseStructMapperOptions{
		TypeName:      "Account",
		GooseTypeName: "AccountRecord",
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"struct AccountRecord_Address {",
		"Profile:",
		"AccountRecord_Address,",
		"Contacts:",
		"A::StringList",
		"i16[>..]",
		"Flags:",
		"Aliases:",
		"ScoreGroups:",
		"Labels:",
		"hasNickname:",
		"fn AccountRecord_AddressToAny(value: AccountRecord_Address&) -> X::Any {",
		"X::AnyArrayBegin()",
		"copy(value.Contacts)",
		"X::AnyArrayLen(item_",
		"AccountRecord_AddressFromAny(array_item_",
		"X::AnyMapEntry(item_",
		"X::AnyArrayLen(value_any_",
		"X::AnyNull()",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
	fixture, err := os.ReadFile("StructMapperCollections_test.goose")
	if err != nil {
		t.Fatalf("read compiled Goose mapper fixture: %v", err)
	}
	mainStart := bytes.Index(fixture, []byte("fn main() {"))
	if mainStart < 0 || !bytes.Equal(fixture[:mainStart], []byte(generated)) {
		got := fixture[:max(0, mainStart)]
		mismatch := 0
		for mismatch < len(generated) && mismatch < len(got) && generated[mismatch] == got[mismatch] {
			mismatch++
		}
		start := max(0, mismatch-24)
		wantEnd := min(len(generated), mismatch+48)
		gotEnd := min(len(got), mismatch+48)
		t.Fatalf("compiled Goose collection mapper fixture is stale at byte %d; regenerate its generated section\ngenerated: %q\nfixture:   %q", mismatch, generated[start:wantEnd], string(got[start:gotEnd]))
	}
}

func TestGenerateGooseStructMapperSourceRejectsNestedMapSlices(t *testing.T) {
	source := []byte("package example\n" +
		"type Account struct { Values map[string][][]int16 `json:\"values\"` }\n")
	_, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Account"})
	if err == nil || !strings.Contains(err.Error(), "nested collections") {
		t.Fatalf("GenerateGooseStructMapperSource error = %v, want nested map slices rejected", err)
	}
}

func TestGenerateGooseStructMapperSourceTimeDuration(t *testing.T) {
	source := []byte("package example\n" +
		"import clock \"time\"\n" +
		"type RetryPolicy struct {\n" +
		"Timeout clock.Duration `json:\"timeout\"`\n" +
		"Optional *clock.Duration `json:\"optional\"`\n" +
		"Steps []clock.Duration `json:\"steps\"`\n" +
		"ByName map[string]clock.Duration `json:\"byName\"`\n" +
		"}\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "RetryPolicy"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"Timeout:",
		"Optional:",
		"Steps:",
		"ByName:",
		"i64[>..]",
		"X::Any   = X::AnyNull()",
		"X::AnyInt(value.Timeout)",
		"X::AnyAsInt(item_0)",
		"X::AnyInt(element_",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
}

const gooseMapperCollectionsFixtureMain = `fn main() {
    var source = AccountRecord { .. };
    source.Profile.City = "Jakarta";
    source.Timeout = 5000000000;
    source.hasOptionalTimeout = true;
    source.OptionalTimeout = 250000000;
    source.Intervals.push(100000000);
    source.Intervals.push(250000000);
    var timeout_map_builder = X::AnyMapBegin();
    let short_timeout = X::AnyInt(1000000);
    let long_timeout = X::AnyInt(3000000000);
    assert(X::AnyMapAppendString(timeout_map_builder, "short", short_timeout));
    assert(X::AnyMapAppendString(timeout_map_builder, "long", long_timeout));
    source.Timeouts = X::AnyMapFinish(timeout_map_builder);
    let empty_contact_count, empty_contacts_valid = X::AnyArrayLen(source.Contacts);
    assert(empty_contacts_valid && empty_contact_count == 0);
    var contacts_builder = X::AnyArrayBegin();
    var bandung_address = AccountRecord_Address { .. };
    bandung_address.City = "Bandung";
    var surabaya_address = AccountRecord_Address { .. };
    surabaya_address.City = "Surabaya";
    let bandung = AccountRecord_AddressToAny(bandung_address);
    let surabaya = AccountRecord_AddressToAny(surabaya_address);
    assert(X::AnyArrayAppend(contacts_builder, bandung));
    assert(X::AnyArrayAppend(contacts_builder, surabaya));
    source.Contacts = X::AnyArrayFinish(contacts_builder);
    source.Tags = A::NewStringList();
    A::StringListPush(source.Tags, "music");
    A::StringListPush(source.Tags, "code");
    source.Scores.push(-7);
    source.Scores.push(12);
    var flags_builder = X::AnyMapBegin();
    let enabled_flag = X::AnyBool(true);
    let beta_flag = X::AnyBool(false);
    assert(X::AnyMapAppendString(flags_builder, "enabled", enabled_flag));
    assert(X::AnyMapAppendString(flags_builder, "beta", beta_flag));
    source.Flags = X::AnyMapFinish(flags_builder);
    var aliases_builder = X::AnyMapBegin();
    var aliases = X::AnyArrayBegin();
    let alias_kyz = X::AnyString("kyz");
    let alias_kokizzu = X::AnyString("kokizzu");
    assert(X::AnyArrayAppend(aliases, alias_kyz));
    assert(X::AnyArrayAppend(aliases, alias_kokizzu));
    let artist_aliases = X::AnyArrayFinish(aliases);
    assert(X::AnyMapAppendString(aliases_builder, "artist", artist_aliases));
    source.Aliases = X::AnyMapFinish(aliases_builder);
    var score_groups_builder = X::AnyMapBegin();
    var scores_for_jazz = X::AnyArrayBegin();
    let jazz_first_score = X::AnyInt(-12);
    let jazz_last_score = X::AnyInt(32767);
    assert(X::AnyArrayAppend(scores_for_jazz, jazz_first_score));
    assert(X::AnyArrayAppend(scores_for_jazz, jazz_last_score));
    let jazz_score_values = X::AnyArrayFinish(scores_for_jazz);
    assert(X::AnyMapAppendString(score_groups_builder, "jazz", jazz_score_values));
    source.ScoreGroups = X::AnyMapFinish(score_groups_builder);
    var labels_builder = X::AnyMapBegin();
    let primary_label = X::AnyString("music");
    assert(X::AnyMapAppendString(labels_builder, "primary", primary_label));
    source.Labels = X::AnyMapFinish(labels_builder);
    source.hasNickname = true;
    source.Nickname = "Kyz";

    let value = AccountRecordToAny(source);
    assert(X::AnyKind(value) == X::AnyKindMap);
    let profile, profile_found = X::AnyMapGetString(value, "profile");
    assert(profile_found && X::AnyMapGetStringValue(profile, "city") == "Jakarta");
    let timeout, timeout_found = X::AnyMapGetString(value, "timeout");
    let timeout_ns, timeout_valid = X::AnyAsInt(timeout);
    assert(timeout_found && timeout_valid && timeout_ns == 5000000000);
    let intervals, intervals_found = X::AnyMapGetString(value, "intervals");
    let interval_count, intervals_valid = X::AnyArrayLen(intervals);
    assert(intervals_found && intervals_valid && interval_count == 2);
    let contacts, contacts_found = X::AnyMapGetString(value, "contacts");
    let contact_count, contacts_valid = X::AnyArrayLen(contacts);
    assert(contacts_found && contacts_valid && contact_count == 2);
    let first_contact, first_contact_valid = X::AnyArrayAt(contacts, 0);
    let second_contact, second_contact_valid = X::AnyArrayAt(contacts, 1);
    assert(first_contact_valid && second_contact_valid);
    assert(X::AnyMapGetStringValue(first_contact, "city") == "Bandung");
    assert(X::AnyMapGetStringValue(second_contact, "city") == "Surabaya");
    let tags, tags_found = X::AnyMapGetString(value, "tags");
    let tag_count, tags_valid = X::AnyArrayLen(tags);
    assert(tags_found && tags_valid && tag_count == 2);
    let first_tag, first_tag_valid = X::AnyArrayAt(tags, 0);
    assert(first_tag_valid && X::ToS(first_tag) == "music");
    let scores, scores_found = X::AnyMapGetString(value, "scores");
    let score_count, scores_valid = X::AnyArrayLen(scores);
    assert(scores_found && scores_valid && score_count == 2);
    let flags, flags_found = X::AnyMapGetString(value, "flags");
    assert(flags_found && X::AnyMapGetBoolValue(flags, "enabled"));
    assert(!X::AnyMapGetBoolValue(flags, "beta"));
    let aliases, aliases_found = X::AnyMapGetString(value, "aliases");
    let artist_aliases, artist_aliases_found = X::AnyMapGetString(aliases, "artist");
    let alias_count, alias_count_valid = X::AnyArrayLen(artist_aliases);
    let first_alias, first_alias_valid = X::AnyArrayAt(artist_aliases, 0);
    let second_alias, second_alias_valid = X::AnyArrayAt(artist_aliases, 1);
    assert(aliases_found && artist_aliases_found && alias_count_valid && alias_count == 2);
    assert(first_alias_valid && second_alias_valid);
    assert(X::ToS(first_alias) == "kyz" && X::ToS(second_alias) == "kokizzu");
    let score_groups, score_groups_found = X::AnyMapGetString(value, "scoreGroups");
    let jazz_scores, jazz_scores_found = X::AnyMapGetString(score_groups, "jazz");
    let jazz_count, jazz_count_valid = X::AnyArrayLen(jazz_scores);
    let jazz_first_any, jazz_first_valid = X::AnyArrayAt(jazz_scores, 0);
    let jazz_last_any, jazz_last_valid = X::AnyArrayAt(jazz_scores, 1);
    let jazz_first, jazz_first_ok = X::AnyAsInt(jazz_first_any);
    let jazz_last, jazz_last_ok = X::AnyAsInt(jazz_last_any);
    assert(score_groups_found && jazz_scores_found && jazz_count_valid && jazz_count == 2);
    assert(jazz_first_valid && jazz_last_valid && jazz_first_ok && jazz_last_ok);
    assert(jazz_first == -12 && jazz_last == 32767);
    let labels, labels_found = X::AnyMapGetString(value, "labels");
    assert(labels_found && X::AnyMapGetStringValue(labels, "primary") == "music");
    assert(X::AnyMapGetStringValue(value, "nickname") == "Kyz");

    var decoded = AccountRecord { .. };
    assert(AccountRecordFromAny(value, decoded));
    assert(decoded.Profile.City == "Jakarta");
    assert(decoded.Timeout == 5000000000);
    assert(decoded.hasOptionalTimeout && decoded.OptionalTimeout == 250000000);
    assert(decoded.Intervals.len == 2 && decoded.Intervals[0] == 100000000 && decoded.Intervals[1] == 250000000);
    let short_timeout_any, short_timeout_found = X::AnyMapGetString(decoded.Timeouts, "short");
    let short_timeout_ns, short_timeout_valid = X::AnyAsInt(short_timeout_any);
    assert(short_timeout_found && short_timeout_valid && short_timeout_ns == 1000000);
    let decoded_contact_count, decoded_contacts_valid = X::AnyArrayLen(decoded.Contacts);
    assert(decoded_contacts_valid && decoded_contact_count == 2);
    let decoded_contact, decoded_contact_valid = X::AnyArrayAt(decoded.Contacts, 0);
    let decoded_contact_two, decoded_contact_two_valid = X::AnyArrayAt(decoded.Contacts, 1);
    assert(decoded_contact_valid && decoded_contact_two_valid);
    assert(X::AnyMapGetStringValue(decoded_contact, "city") == "Bandung");
    assert(X::AnyMapGetStringValue(decoded_contact_two, "city") == "Surabaya");
    assert(A::StringListLen(decoded.Tags) == 2);
    assert(A::StringListAt(decoded.Tags, 0) == "music" && A::StringListAt(decoded.Tags, 1) == "code");
    assert(decoded.Scores.len == 2 && decoded.Scores[0] == -7 && decoded.Scores[1] == 12);
    assert(X::AnyMapGetBoolValue(decoded.Flags, "enabled") && !X::AnyMapGetBoolValue(decoded.Flags, "beta"));
    let decoded_aliases, decoded_aliases_found = X::AnyMapGetString(decoded.Aliases, "artist");
    let decoded_alias_count, decoded_alias_count_valid = X::AnyArrayLen(decoded_aliases);
    let decoded_first_alias, decoded_first_alias_valid = X::AnyArrayAt(decoded_aliases, 0);
    let decoded_second_alias, decoded_second_alias_valid = X::AnyArrayAt(decoded_aliases, 1);
    assert(decoded_aliases_found && decoded_alias_count_valid && decoded_alias_count == 2);
    assert(decoded_first_alias_valid && decoded_second_alias_valid);
    assert(X::ToS(decoded_first_alias) == "kyz" && X::ToS(decoded_second_alias) == "kokizzu");
    let decoded_jazz_scores, decoded_jazz_scores_found = X::AnyMapGetString(decoded.ScoreGroups, "jazz");
    let decoded_jazz_count, decoded_jazz_count_valid = X::AnyArrayLen(decoded_jazz_scores);
    let decoded_jazz_first_any, decoded_jazz_first_valid = X::AnyArrayAt(decoded_jazz_scores, 0);
    let decoded_jazz_last_any, decoded_jazz_last_valid = X::AnyArrayAt(decoded_jazz_scores, 1);
    let decoded_jazz_first, decoded_jazz_first_ok = X::AnyAsInt(decoded_jazz_first_any);
    let decoded_jazz_last, decoded_jazz_last_ok = X::AnyAsInt(decoded_jazz_last_any);
    assert(decoded_jazz_scores_found && decoded_jazz_count_valid && decoded_jazz_count == 2);
    assert(decoded_jazz_first_valid && decoded_jazz_last_valid && decoded_jazz_first_ok && decoded_jazz_last_ok);
    assert(decoded_jazz_first == -12 && decoded_jazz_last == 32767);
    assert(X::AnyMapGetStringValue(decoded.Labels, "primary") == "music");
    assert(decoded.hasNickname && decoded.Nickname == "Kyz");

    let null_patch, null_valid = X::AnyMapFromJson("{\"nickname\":null}");
    assert(null_valid && AccountRecordFromAny(null_patch, decoded));
    assert(!decoded.hasNickname);
    let null_timeout_patch, null_timeout_valid = X::AnyMapFromJson("{\"optionalTimeout\":null}");
    assert(null_timeout_valid && AccountRecordFromAny(null_timeout_patch, decoded));
    assert(!decoded.hasOptionalTimeout);

    let bad_patch, bad_valid = X::AnyMapFromJson("{\"scores\":[\"bad\"]}");
    assert(bad_valid && !AccountRecordFromAny(bad_patch, decoded));
    assert(decoded.Scores.len == 2 && decoded.Scores[0] == -7 && decoded.Profile.City == "Jakarta");
    let bad_duration, bad_duration_valid = X::AnyMapFromJson("{\"timeout\":\"bad\"}");
    assert(bad_duration_valid && !AccountRecordFromAny(bad_duration, decoded));
    assert(decoded.Timeout == 5000000000 && decoded.Profile.City == "Jakarta");
    let bad_map, bad_map_valid = X::AnyMapFromJson("{\"flags\":{\"enabled\":\"bad\"}}");
    assert(bad_map_valid && !AccountRecordFromAny(bad_map, decoded));
    assert(X::AnyMapGetBoolValue(decoded.Flags, "enabled") && decoded.Profile.City == "Jakarta");
    let bad_alias, bad_alias_valid = X::AnyMapFromJson("{\"aliases\":{\"artist\":[\"ok\",1]}}");
    assert(bad_alias_valid && !AccountRecordFromAny(bad_alias, decoded));
    let retained_aliases, retained_aliases_found = X::AnyMapGetString(decoded.Aliases, "artist");
    let retained_alias, retained_alias_valid = X::AnyArrayAt(retained_aliases, 0);
    assert(retained_aliases_found && retained_alias_valid && X::ToS(retained_alias) == "kyz");
    let bad_score_group, bad_score_group_valid = X::AnyMapFromJson("{\"scoreGroups\":{\"jazz\":[0,32768]}}");
    assert(bad_score_group_valid && !AccountRecordFromAny(bad_score_group, decoded));
    let retained_scores, retained_scores_found = X::AnyMapGetString(decoded.ScoreGroups, "jazz");
    let retained_score, retained_score_valid = X::AnyArrayAt(retained_scores, 1);
    let retained_score_i64, retained_score_i64_valid = X::AnyAsInt(retained_score);
    assert(retained_scores_found && retained_score_valid && retained_score_i64_valid && retained_score_i64 == 32767);
    let bad_contact, bad_contact_valid = X::AnyMapFromJson("{\"contacts\":[{\"city\":1}]}");
    assert(bad_contact_valid && !AccountRecordFromAny(bad_contact, decoded));
    let retained_contact_count, retained_contacts_valid = X::AnyArrayLen(decoded.Contacts);
    let retained_contact, retained_contact_valid = X::AnyArrayAt(decoded.Contacts, 0);
    assert(retained_contacts_valid && retained_contact_count == 2 && retained_contact_valid);
    assert(X::AnyMapGetStringValue(retained_contact, "city") == "Bandung");
    let null_map_patch, null_map_valid = X::AnyMapFromJson("{\"flags\":null}");
    assert(null_map_valid && AccountRecordFromAny(null_map_patch, decoded));
    assert(X::AnyKind(decoded.Flags) == X::AnyKindNil);
    print("Gotro Goose nested mapper tests: ok");
}`

func TestUpdateGooseStructMapperFixtures(t *testing.T) {
	if os.Getenv("UPDATE_GOOSE_MAPPER_FIXTURES") != "1" {
		t.Skip("set UPDATE_GOOSE_MAPPER_FIXTURES=1 through the Makefile target to regenerate fixtures")
	}
	generated, err := GenerateGooseStructMapperSource(gooseMapperFixtureSource(), GooseStructMapperOptions{
		TypeName:      "Account",
		GooseTypeName: "AccountRecord",
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := updateGooseMapperFixture("StructMapper_test.goose", generated, ""); err != nil {
		t.Fatal(err)
	}
	generated, err = GenerateGooseStructMapperSource(gooseMapperCollectionsFixtureSource(), GooseStructMapperOptions{
		TypeName:      "Account",
		GooseTypeName: "AccountRecord",
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := updateGooseMapperFixture("StructMapperCollections_test.goose", generated, gooseMapperCollectionsFixtureMain); err != nil {
		t.Fatal(err)
	}
}

func updateGooseMapperFixture(path, generated, newMain string) error {
	if newMain == "" {
		fixture, err := os.ReadFile(path)
		if err != nil {
			return err
		}
		mainStart := bytes.Index(fixture, []byte("fn main() {"))
		if mainStart < 0 {
			return fmt.Errorf("fixture %s has no main function", path)
		}
		newMain = string(fixture[mainStart:])
	}
	return os.WriteFile(path, []byte(generated+newMain), 0644)
}

func TestGenerateGooseStructMapperSourceRejectsUnsupportedInput(t *testing.T) {
	tests := []struct {
		name      string
		source    string
		typeName  string
		gooseName string
		wantError string
	}{
		{name: "missing type", source: "package p\ntype Other struct { A int }", typeName: "Wanted", wantError: "was not found"},
		{name: "non-struct", source: "package p\ntype Wanted int", typeName: "Wanted", wantError: "not a struct"},
		{name: "generic", source: "package p\ntype Wanted[T any] struct { A T }", typeName: "Wanted", wantError: "generic types"},
		{name: "pointer to pointer", source: "package p\ntype Wanted struct { A **int }", typeName: "Wanted", wantError: "pointer-to-pointer"},
		{name: "non-string map key", source: "package p\ntype Wanted struct { A map[int]string }", typeName: "Wanted", wantError: "only maps with string keys"},
		{name: "JSON number", source: "package p\nimport \"encoding/json\"\ntype Wanted struct { A json.Number }", typeName: "Wanted", wantError: "unsupported Go field type json.Number"},
		{name: "recursive struct", source: "package p\ntype Wanted struct { Child *Wanted }", typeName: "Wanted", wantError: "recursive struct"},
		{name: "duplicate json key", source: "package p\ntype Wanted struct { A int `json:\"same\"`; B string `json:\"same\"` }", typeName: "Wanted", wantError: "duplicate map key"},
		{name: "bad syntax", source: "package p\ntype Wanted struct {", typeName: "Wanted", wantError: "parse Go mapper source"},
		{name: "invalid Goose name", source: "package p\ntype Wanted struct { A int }", typeName: "Wanted", gooseName: "not-valid", wantError: "Goose type name"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			_, err := GenerateGooseStructMapperSource([]byte(test.source), GooseStructMapperOptions{
				TypeName:      test.typeName,
				GooseTypeName: test.gooseName,
			})
			if err == nil || !strings.Contains(err.Error(), test.wantError) {
				t.Fatalf("error = %v, want substring %q", err, test.wantError)
			}
		})
	}
}
