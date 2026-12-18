package Pg

import (
	"database/sql"
	"encoding/json"
	"os"
	"strconv"
	"strings"
	"testing"

	"github.com/jmoiron/sqlx"
	"github.com/kokizzu/gotro/M"
	"github.com/kokizzu/gotro/S"
	"github.com/kokizzu/gotro/W"
)

func TestRowStateSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("row_state_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	cases := 0
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 12 {
			t.Fatalf("fixture line %d has %d fields, want 12: %q", lineNumber+1, len(fields), line)
		}
		var id int64
		if id, err = strconv.ParseInt(fields[1], 10, 64); err != nil {
			t.Fatalf("fixture line %d has invalid id: %v", lineNumber+1, err)
		}
		var data M.SX
		if err = json.Unmarshal([]byte(fields[2]), &data); err != nil {
			t.Fatalf("fixture line %d has invalid data: %v", lineNumber+1, err)
		}
		var value any
		if err = json.Unmarshal([]byte(fields[6]), &value); err != nil {
			t.Fatalf("fixture line %d has invalid value: %v", lineNumber+1, err)
		}
		condition, parseErr := strconv.ParseBool(fields[7])
		if parseErr != nil {
			t.Fatalf("fixture line %d has invalid condition: %v", lineNumber+1, parseErr)
		}
		row := &Row{Row: data, NonData: M.SX{}, Id: id, UniqueId: fields[3]}
		switch fields[4] {
		case "set":
			row.SetVal(fields[5], value)
		case "once":
			row.SetValOnce(fields[5], value)
		case "unset":
			row.Unset(fields[5])
		case "unique":
			row.Set_UniqueId(value.(string))
		case "raw":
			row.SetValNoXSS(fields[5], value)
		case "conditional":
			row.SetValIf(condition, fields[5], value)
		case "nondata":
			row.SetNonDataVal(fields[5], value)
		default:
			t.Fatalf("fixture line %d has unknown action %q", lineNumber+1, fields[4])
		}
		gotData, marshalErr := json.Marshal(row.Row)
		if marshalErr != nil {
			t.Fatalf("fixture line %d marshal data: %v", lineNumber+1, marshalErr)
		}
		var wantData any
		if err = json.Unmarshal([]byte(fields[8]), &wantData); err != nil {
			t.Fatalf("fixture line %d has invalid expected data: %v", lineNumber+1, err)
		}
		wantDataJSON, _ := json.Marshal(wantData)
		if string(gotData) != string(wantDataJSON) {
			t.Errorf("fixture %s data = %s, want %s", fields[0], gotData, wantDataJSON)
		}
		gotNonData, marshalErr := json.Marshal(row.NonData)
		if marshalErr != nil {
			t.Fatalf("fixture line %d marshal non-data: %v", lineNumber+1, marshalErr)
		}
		var wantNonData any
		if err = json.Unmarshal([]byte(fields[9]), &wantNonData); err != nil {
			t.Fatalf("fixture line %d has invalid expected non-data: %v", lineNumber+1, err)
		}
		wantNonDataJSON, _ := json.Marshal(wantNonData)
		wantLog := strings.ReplaceAll(fields[11], "@BR@", "\n<br/>")
		if string(gotNonData) != string(wantNonDataJSON) || row.UniqueId != fields[10] || row.Log != wantLog {
			t.Errorf("fixture %s non-data/unique/log = %s/%q/%q, want %s/%q/%q", fields[0], gotNonData, row.UniqueId, row.Log, wantNonDataJSON, fields[10], wantLog)
		}
		cases++
	}
	if cases == 0 {
		t.Fatal("no Row state parity fixture cases")
	}
}

func TestRowNonDataSQLNullBindings(t *testing.T) {
	capture := &queryCapture{
		countResult:     int64(0),
		countResultSet:  true,
		scalarQuery:     "SELECT id FROM row_records WHERE unique_id = $1",
		scalarResultSet: false,
	}
	db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "row-null-parity")
	t.Cleanup(func() { _ = db.Close() })
	tx, err := db.Beginx()
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = tx.Rollback() })

	row := &Row{
		NonData:  M.SX{"nullable_value": nil},
		Ajax:     W.NewAjax(),
		Table:    "row_records",
		Tx:       &Tx{Trans: tx},
		DbActor:  7,
		UniqueId: "row-null-go",
	}
	if id := row.InsertRow(); id != 7 {
		t.Fatalf("insert id = %d, want 7", id)
	}
	assertNullBind := func(operation string) {
		t.Helper()
		if !strings.Contains(capture.query, "nullable_value") {
			t.Fatalf("%s query does not include nullable_value: %s", operation, capture.query)
		}
		for _, arg := range capture.args {
			if arg.Value == nil {
				return
			}
		}
		t.Fatalf("%s query did not bind SQL NULL: query=%s args=%#v", operation, capture.query, capture.args)
	}
	assertNullBind("insert")

	row.Id = 7
	row.Log = "update nullable value"
	row.UpdateRow()
	assertNullBind("update")
}

func TestRowPostFieldsSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("row_posts_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	cases := 0
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 9 {
			t.Fatalf("fixture line %d has %d fields, want 9: %q", lineNumber+1, len(fields), line)
		}
		var id int64
		if id, err = strconv.ParseInt(fields[1], 10, 64); err != nil {
			t.Fatalf("fixture line %d has invalid id: %v", lineNumber+1, err)
		}
		var data M.SX
		if err = json.Unmarshal([]byte(fields[5]), &data); err != nil {
			t.Fatalf("fixture line %d has invalid data: %v", lineNumber+1, err)
		}
		postValue := fields[4]
		if postValue == "@empty@" {
			postValue = ""
		} else if postValue == "@spaces@" {
			postValue = "  "
		}
		posts := &W.Posts{SS: M.SS{fields[3]: postValue}}
		row := &Row{Row: data, NonData: M.SX{}, Posts: posts, Ajax: W.NewAjax(), Id: id}
		var gotReturn string
		switch fields[2] {
		case "str":
			row.SetStr(fields[3])
		case "int":
			row.SetInt(fields[3])
		case "float":
			row.SetFloat(fields[3])
		case "bool":
			row.SetBool(fields[3])
		case "phone":
			row.SetStrPhone(fields[3])
		case "intl-phone":
			gotReturn = row.SetIntlPhone(fields[3])
		case "clock":
			row.SetUnsetClock(fields[3])
		case "json-int":
			row.SetJsonIntArr(fields[3])
		case "json-str":
			row.SetJsonStrArr(fields[3])
		case "json-obj":
			row.SetJsonObjArr(fields[3])
		case "json-map":
			row.SetJsonMap(fields[3])
		default:
			t.Fatalf("fixture line %d has unknown action %q", lineNumber+1, fields[2])
		}
		gotData, marshalErr := json.Marshal(row.Row)
		if marshalErr != nil {
			t.Fatalf("fixture line %d marshal data: %v", lineNumber+1, marshalErr)
		}
		var wantData any
		if err = json.Unmarshal([]byte(fields[6]), &wantData); err != nil {
			t.Fatalf("fixture line %d has invalid expected data: %v", lineNumber+1, err)
		}
		wantDataJSON, _ := json.Marshal(wantData)
		if fields[2] == "intl-phone" {
			wantReturn := ""
			if values, ok := wantData.(map[string]any); ok {
				wantReturn, _ = values[fields[3]].(string)
			}
			if gotReturn != wantReturn {
				t.Errorf("fixture %s return = %q, want %q", fields[0], gotReturn, wantReturn)
			}
		}
		wantLog := strings.ReplaceAll(fields[7], "@BR@", "\n<br/>")
		wantError, parseErr := strconv.ParseBool(fields[8])
		if parseErr != nil {
			t.Fatalf("fixture line %d has invalid error flag: %v", lineNumber+1, parseErr)
		}
		if string(gotData) != string(wantDataJSON) || row.Log != wantLog || row.Ajax.HasError() != wantError {
			t.Errorf("fixture %s data/log/error = %s/%q/%t, want %s/%q/%t", fields[0], gotData, row.Log, row.Ajax.HasError(), wantDataJSON, wantLog, wantError)
		}
		cases++
	}
	if cases == 0 {
		t.Fatal("no Row post-fields parity fixture cases")
	}
}

func TestRowUserEmailsSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("row_emails_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	oldOfficeSuffix := OFFICE_MAIL_SUFFIX
	t.Cleanup(func() { InitOfficeMail(oldOfficeSuffix) })
	cases := 0
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 12 {
			t.Fatalf("fixture line %d has %d fields, want 12: %q", lineNumber+1, len(fields), line)
		}
		id, parseErr := strconv.ParseInt(fields[1], 10, 64)
		if parseErr != nil {
			t.Fatalf("fixture line %d has invalid id: %v", lineNumber+1, parseErr)
		}
		var data M.SX
		if err = json.Unmarshal([]byte(fields[2]), &data); err != nil {
			t.Fatalf("fixture line %d has invalid initial data: %v", lineNumber+1, err)
		}
		emails := fields[3]
		if emails == "@empty@" {
			emails = ""
		}
		duplicateID, parseErr := strconv.ParseInt(fields[5], 10, 64)
		if parseErr != nil {
			t.Fatalf("fixture line %d has invalid duplicate id: %v", lineNumber+1, parseErr)
		}
		wantOK, parseErr := strconv.ParseBool(fields[6])
		if parseErr != nil {
			t.Fatalf("fixture line %d has invalid expected result: %v", lineNumber+1, parseErr)
		}
		wantError, parseErr := strconv.ParseBool(fields[10])
		if parseErr != nil {
			t.Fatalf("fixture line %d has invalid expected error flag: %v", lineNumber+1, parseErr)
		}
		wantQueryCount, parseErr := strconv.Atoi(fields[11])
		if parseErr != nil {
			t.Fatalf("fixture line %d has invalid query count: %v", lineNumber+1, parseErr)
		}
		var wantData any
		if err = json.Unmarshal([]byte(fields[8]), &wantData); err != nil {
			t.Fatalf("fixture line %d has invalid expected data: %v", lineNumber+1, err)
		}
		wantDataJSON, _ := json.Marshal(wantData)
		capture := &queryCapture{countResult: duplicateID, countResultSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "row-email-parity")
		tx, beginErr := db.Beginx()
		if beginErr != nil {
			t.Fatalf("fixture %s begin transaction: %v", fields[0], beginErr)
		}
		row := &Row{Row: data, NonData: M.SX{}, Ajax: W.NewAjax(), Id: id, Tx: &Tx{Trans: tx}}
		InitOfficeMail(fields[4])
		gotOK := row.Set_UserEmails_ByTable(emails, "users")
		_ = tx.Rollback()
		_ = db.Close()
		gotData, marshalErr := json.Marshal(row.Row)
		if marshalErr != nil {
			t.Fatalf("fixture %s marshal data: %v", fields[0], marshalErr)
		}
		wantLog := strings.ReplaceAll(fields[9], "@BR@", "\n<br/>")
		if string(gotData) != string(wantDataJSON) || row.Log != wantLog || gotOK != wantOK || row.Ajax.HasError() != wantError || len(capture.queries) != wantQueryCount {
			t.Errorf("fixture %s data/log/ok/error/queries = %s/%q/%t/%t/%d, want %s/%q/%t/%t/%d", fields[0], gotData, row.Log, gotOK, row.Ajax.HasError(), len(capture.queries), wantDataJSON, wantLog, wantOK, wantError, wantQueryCount)
		}
		cases++
	}
	if cases == 0 {
		t.Fatal("no Row email parity fixture cases")
	}
}

func TestRowPasswordAndEpochFields(t *testing.T) {
	row := &Row{Row: M.SX{}}
	row.Set_UserPassword("abc")
	if !row.Check_UserPassword("abc") || row.Check_UserPassword("wrong") {
		t.Fatal("password hash check mismatch")
	}
	if got := row.Row.GetStr("password"); got != S.HashPassword("abc") {
		t.Fatalf("password hash = %q, want %q", got, S.HashPassword("abc"))
	}
	if row.Row.GetInt("last_reset_password_at") <= 0 || row.Log != `"password" changed`+"\n<br/>" {
		t.Fatalf("password fields/log = %#v/%q", row.Row, row.Log)
	}
	epoch := row.SetValEpoch("updated_at")
	if epoch <= 0 || row.Row.GetInt("updated_at") != int64(epoch) {
		t.Fatalf("epoch value/type = %.0f/%#v", epoch, row.Row["updated_at"])
	}
	oldLog := row.Log
	if got := row.SetValEpochOnce("updated_at"); got != epoch || row.Log != oldLog {
		t.Fatalf("epoch once = %.0f with log %q, want %.0f with unchanged log", got, row.Log, epoch)
	}
}
