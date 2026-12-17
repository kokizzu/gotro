package Tt

import (
	"errors"
	"fmt"
	"strings"

	"github.com/tarantool/go-iproto"
	"github.com/tarantool/go-tarantool/v2"
)

type tarantoolIndexDefinition struct {
	name     string
	parts    []string
	unique   bool
	sequence string
	typeName string
}

type tarantoolIndexAlterOptions struct {
	Parts    []string `msgpack:"parts"`
	Unique   bool     `msgpack:"unique"`
	Sequence string   `msgpack:"sequence,omitempty"`
	Type     string   `msgpack:"type,omitempty"`
}

// TarantoolValidateIndexReconcile checks that an index-only migration can be
// applied without changing the table format, storage engine, or primary index.
func TarantoolValidateIndexReconcile(previous, desired *TableProp) error {
	if previous == nil || desired == nil {
		return errors.New("Tarantool index reconciliation requires previous and desired properties")
	}
	if err := validateTarantoolIndexFields(previous); err != nil {
		return err
	}
	if err := validateTarantoolIndexFields(desired); err != nil {
		return err
	}
	if !tarantoolFieldsEqual(previous.Fields, desired.Fields) {
		return errors.New("Tarantool index reconciliation requires unchanged fields")
	}
	if effectiveTarantoolEngine(previous.Engine) != effectiveTarantoolEngine(desired.Engine) {
		return errors.New("Tarantool index reconciliation requires an unchanged engine")
	}

	previousIndexes, err := tarantoolIndexDefinitions("gotro_validation", previous)
	if err != nil {
		return err
	}
	desiredIndexes, err := tarantoolIndexDefinitions("gotro_validation", desired)
	if err != nil {
		return err
	}
	previousPrimary := tarantoolPrimaryIndexName(previous)
	desiredPrimary := tarantoolPrimaryIndexName(desired)
	if previousPrimary != desiredPrimary {
		return errors.New("Tarantool primary index changes require a manual migration")
	}
	if previousPrimary != "" {
		previousDefinition, previousFound := findTarantoolIndex(previousIndexes, previousPrimary)
		desiredDefinition, desiredFound := findTarantoolIndex(desiredIndexes, desiredPrimary)
		if !previousFound || !desiredFound || !tarantoolIndexDefinitionsEqual(previousDefinition, desiredDefinition) {
			return errors.New("Tarantool primary index changes require a manual migration")
		}
	}
	return nil
}

// TarantoolReconcileIndexes applies an explicit index-only migration using the
// previous and desired table properties. It never changes or drops the primary
// index; callers should persist desired as the next migration baseline on
// success. Operations run sequentially and are not transactional.
func TarantoolReconcileIndexes(adapter *Adapter, tableName TableName, previous, desired *TableProp) error {
	spaceName := string(tableName)
	if !tarantoolLuaIdentifier(spaceName) {
		return errors.New("Tarantool space name must be a Lua identifier")
	}
	if err := TarantoolValidateIndexReconcile(previous, desired); err != nil {
		return err
	}
	if adapter == nil || adapter.Connection == nil {
		return errors.New("Tarantool index reconciliation requires a connected adapter")
	}
	previousIndexes, err := tarantoolIndexDefinitions(spaceName, previous)
	if err != nil {
		return err
	}
	desiredIndexes, err := tarantoolIndexDefinitions(spaceName, desired)
	if err != nil {
		return err
	}

	for _, desiredIndex := range desiredIndexes {
		previousIndex, found := findTarantoolIndex(previousIndexes, desiredIndex.name)
		if !found {
			if err := adapter.reconcileTarantoolCall(spaceName+`:create_index`, tarantoolCreateIndexArgs(desiredIndex)); err != nil {
				return fmt.Errorf("create Tarantool index %q: %w", desiredIndex.name, err)
			}
			continue
		}
		if tarantoolIndexDefinitionsEqual(previousIndex, desiredIndex) {
			continue
		}

		alterFunction := spaceName + `.index.` + desiredIndex.name + `:alter`
		alterArgs := []any{tarantoolIndexAlterOptions{
			Parts: desiredIndex.parts, Unique: desiredIndex.unique,
			Sequence: desiredIndex.sequence, Type: desiredIndex.typeName,
		}}
		if err := adapter.reconcileTarantoolCall(alterFunction, alterArgs); isNoSuchTarantoolIndex(err) {
			if createErr := adapter.reconcileTarantoolCall(spaceName+`:create_index`, tarantoolCreateIndexArgs(desiredIndex)); createErr != nil {
				return fmt.Errorf("create missing Tarantool index %q: %w", desiredIndex.name, createErr)
			}
		} else if err != nil {
			return fmt.Errorf("alter Tarantool index %q: %w", desiredIndex.name, err)
		}
	}

	for _, previousIndex := range previousIndexes {
		if _, found := findTarantoolIndex(desiredIndexes, previousIndex.name); found {
			continue
		}
		dropFunction := spaceName + `.index.` + previousIndex.name + `:drop`
		if err := adapter.reconcileTarantoolCall(dropFunction, []any{}); err != nil && !isNoSuchTarantoolIndex(err) {
			return fmt.Errorf("drop Tarantool index %q: %w", previousIndex.name, err)
		}
	}
	return nil
}

func (a *Adapter) reconcileTarantoolCall(functionName string, args []any) error {
	_, err := a.RetryDo(tarantool.NewCallRequest(BoxSpacePrefix + functionName).Args(args))
	return err
}

func tarantoolCreateIndexArgs(index tarantoolIndexDefinition) []any {
	return []any{index.name, Index{
		Parts: index.parts, IfNotExists: true, Unique: index.unique,
		Sequence: index.sequence, Type: index.typeName,
	}}
}

func validateTarantoolIndexFields(props *TableProp) error {
	if props == nil {
		return errors.New("Tarantool index reconciliation requires table properties")
	}
	if props.AutoIncrementId && (len(props.Fields) == 0 || props.Fields[0].Name != IdCol || props.Fields[0].Type != Unsigned) {
		return errors.New("Tarantool auto-increment requires unsigned id as the first field")
	}
	if props.Spatial != "" && props.Engine != Memtx {
		return errors.New("Tarantool spatial indexes require memtx")
	}
	unique1IsID := props.AutoIncrementId && props.Unique1 == IdCol
	unique2IsID := props.AutoIncrementId && props.Unique2 == IdCol
	if props.Unique1 != "" && !unique1IsID && (props.Unique1 == props.Unique2 || props.Unique1 == props.Unique3) ||
		props.Unique2 != "" && !unique2IsID && props.Unique2 == props.Unique3 {
		return errors.New("Tarantool unique indexes must have distinct fields")
	}
	fieldExists := func(name string) bool {
		for _, field := range props.Fields {
			if field.Name == name {
				return true
			}
		}
		return false
	}
	if props.Unique1 != "" && !fieldExists(props.Unique1) ||
		props.Unique2 != "" && !fieldExists(props.Unique2) ||
		props.Unique3 != "" && !fieldExists(props.Unique3) ||
		props.Spatial != "" && !fieldExists(props.Spatial) {
		return errors.New("Tarantool index references an unknown field")
	}
	for _, field := range props.Uniques {
		if !fieldExists(field) {
			return errors.New("Tarantool compound index references an unknown field")
		}
	}
	for _, field := range props.Indexes {
		if !fieldExists(field) {
			return errors.New("Tarantool index references an unknown field")
		}
	}
	return nil
}

func tarantoolFieldsEqual(left, right []Field) bool {
	if len(left) != len(right) {
		return false
	}
	for index := range left {
		if left[index].Name != right[index].Name || left[index].Type != right[index].Type {
			return false
		}
	}
	return true
}

func effectiveTarantoolEngine(engine EngineType) EngineType {
	if engine == "" {
		return Vinyl
	}
	return engine
}

func tarantoolIndexDefinitions(tableName string, props *TableProp) ([]tarantoolIndexDefinition, error) {
	if err := validateTarantoolIndexFields(props); err != nil {
		return nil, err
	}
	var definitions []tarantoolIndexDefinition
	appendIndex := func(index tarantoolIndexDefinition) error {
		if !tarantoolLuaIdentifier(index.name) {
			return errors.New("Tarantool index names must be unique Lua identifiers")
		}
		if _, found := findTarantoolIndex(definitions, index.name); found {
			return errors.New("Tarantool index names must be unique Lua identifiers")
		}
		definitions = append(definitions, index)
		return nil
	}
	if props.AutoIncrementId {
		if err := appendIndex(tarantoolIndexDefinition{
			name: IdCol, parts: []string{IdCol}, unique: true, sequence: tableName + `_id`,
		}); err != nil {
			return nil, err
		}
	}
	uniqueFields := []string{props.Unique1, props.Unique2, props.Unique3}
	for _, field := range uniqueFields {
		if field == "" || props.AutoIncrementId && field == IdCol {
			continue
		}
		if err := appendIndex(tarantoolIndexDefinition{name: field, parts: []string{field}, unique: true}); err != nil {
			return nil, err
		}
	}
	if len(props.Uniques) > 1 {
		if err := appendIndex(tarantoolIndexDefinition{
			name: strings.Join(props.Uniques, `__`), parts: append([]string(nil), props.Uniques...), unique: true,
		}); err != nil {
			return nil, err
		}
	}
	if props.Spatial != "" {
		if err := appendIndex(tarantoolIndexDefinition{
			name: props.Spatial, parts: []string{props.Spatial}, typeName: `RTREE`,
		}); err != nil {
			return nil, err
		}
	}
	for _, field := range props.Indexes {
		if err := appendIndex(tarantoolIndexDefinition{name: field, parts: []string{field}}); err != nil {
			return nil, err
		}
	}
	return definitions, nil
}

func tarantoolPrimaryIndexName(props *TableProp) string {
	if props.AutoIncrementId {
		return IdCol
	}
	for _, field := range []string{props.Unique1, props.Unique2, props.Unique3} {
		if field != "" {
			return field
		}
	}
	if len(props.Uniques) > 1 {
		return strings.Join(props.Uniques, `__`)
	}
	if props.Spatial != "" {
		return props.Spatial
	}
	if len(props.Indexes) > 0 {
		return props.Indexes[0]
	}
	return ""
}

func findTarantoolIndex(definitions []tarantoolIndexDefinition, name string) (tarantoolIndexDefinition, bool) {
	for _, definition := range definitions {
		if definition.name == name {
			return definition, true
		}
	}
	return tarantoolIndexDefinition{}, false
}

func tarantoolIndexDefinitionsEqual(left, right tarantoolIndexDefinition) bool {
	if left.name != right.name || left.unique != right.unique || left.sequence != right.sequence || left.typeName != right.typeName || len(left.parts) != len(right.parts) {
		return false
	}
	for index := range left.parts {
		if left.parts[index] != right.parts[index] {
			return false
		}
	}
	return true
}

func tarantoolLuaIdentifier(value string) bool {
	if value == "" {
		return false
	}
	for index, char := range []byte(value) {
		letter := char >= 'A' && char <= 'Z' || char >= 'a' && char <= 'z'
		if index == 0 {
			if !letter && char != '_' {
				return false
			}
		} else if !letter && (char < '0' || char > '9') && char != '_' {
			return false
		}
	}
	return true
}

func isNoSuchTarantoolIndex(err error) bool {
	var tarantoolError tarantool.Error
	if !errors.As(err, &tarantoolError) {
		return false
	}
	return tarantoolError.Code == iproto.ER_NO_SUCH_INDEX_ID ||
		tarantoolError.Code == iproto.ER_NO_SUCH_INDEX_NAME ||
		tarantoolError.Code == iproto.ER_NO_SUCH_PROC
}
