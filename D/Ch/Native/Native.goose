import std;
import F from "../../../F";
import S from "../../../S";
import T from "../../../T";
import X from "../../../X";
import NativeCompression from "./Compression";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import tls from "github.com/kaitk/goose-tls@v0.0.6";

namespace Native;

const ClickHouseNativeProtocolRevision:            u64 = 54460;
const ClickHouseNativeMinClientInfoRevision:       u64 = 54032;
const ClickHouseNativeServerTimezoneRevision:      u64 = 54058;
const ClickHouseNativeQuotaKeyRevision:            u64 = 54060;
const ClickHouseNativeDisplayNameRevision:         u64 = 54372;
const ClickHouseNativeVersionPatchRevision:        u64 = 54401;
const ClickHouseNativeInterserverSecretRevision:   u64 = 54441;
const ClickHouseNativeOpenTelemetryRevision:       u64 = 54442;
const ClickHouseNativeDistributedDepthRevision:    u64 = 54448;
const ClickHouseNativeQueryStartTimeRevision:      u64 = 54449;
const ClickHouseNativeParallelReplicasRevision:    u64 = 54453;
const ClickHouseNativeCustomSerializationRevision: u64 = 54454;
const ClickHouseNativeAddendumRevision:            u64 = 54458;
const ClickHouseNativeParametersRevision:          u64 = 54459;
const ClickHouseNativeClientWriteInfoRevision:     u64 = 54420;

fn clickhouse_native_decompress_frame(frame: const u8[:]) -> u8[>..], bool {
    return NativeCompression::ClickHouseNativeDecompressFrame(frame);
}

struct ClickHouseNativeClient {
    socket:              http::Socket,
    tls_ctx:             tls::Context = tls::Context { .. },
    tls_conn:            tls::Conn    = tls::Conn { .. },
    tls_enabled:         bool         = false,
    tls_pending:         u8[16384]    = [0; 16384],
    tls_pending_len:     i64          = 0,
    tls_pending_offset:  i64          = 0,
    timeout_ms:          i64          = 5000,
    revision:            u64          = 0,
    server_timezone_utc: bool         = false,
    server_timezone:     u8[128]      = [0; 128],
    server_timezone_len: i64          = 0,
    compression_enabled: bool         = false,
    compression_zstd:    bool         = false,
    compression_active:  bool         = false,
    compressed_offset:   i64          = 0,
    // last_error also serves as temporary decompressed-block storage while a
    // query is active; it is cleared when each block finishes.
    last_error: u8[>..] = [],
}

const ClickHouseNativeCellSigned:               u8 = 1;
const ClickHouseNativeCellUnsigned:             u8 = 2;
const ClickHouseNativeCellBool:                 u8 = 3;
const ClickHouseNativeCellString:               u8 = 4;
const ClickHouseNativeCellFloat32Bits:          u8 = 5;
const ClickHouseNativeCellFloat64Bits:          u8 = 6;
const ClickHouseNativeCellNull:                 u8 = 7;
const ClickHouseNativeCellDecimalBig:           u8 = 8;
const ClickHouseNativeCellJson:                 u8 = 9;
const ClickHouseNativeCellUUID:                 u8 = 10;
const ClickHouseNativeCellIPv4:                 u8 = 11;
const ClickHouseNativeCellIPv6:                 u8 = 12;
const ClickHouseNativeInputKindInt64:           u8 = 1;
const ClickHouseNativeInputKindUInt64:          u8 = 2;
const ClickHouseNativeInputKindBool:            u8 = 3;
const ClickHouseNativeInputKindString:          u8 = 4;
const ClickHouseNativeInputKindInt32:           u8 = 5;
const ClickHouseNativeInputKindUInt32:          u8 = 6;
const ClickHouseNativeInputKindInt16:           u8 = 7;
const ClickHouseNativeInputKindUInt16:          u8 = 8;
const ClickHouseNativeInputKindInt8:            u8 = 9;
const ClickHouseNativeInputKindUInt8:           u8 = 10;
const ClickHouseNativeInputKindFloat32:         u8 = 11;
const ClickHouseNativeInputKindFloat64:         u8 = 12;
const ClickHouseNativeInputKindDate:            u8 = 13;
const ClickHouseNativeInputKindDate32:          u8 = 14;
const ClickHouseNativeInputKindDateTime:        u8 = 15;
const ClickHouseNativeInputKindDateTime64:      u8 = 16;
const ClickHouseNativeInputKindUUID:            u8 = 17;
const ClickHouseNativeInputKindIPv4:            u8 = 18;
const ClickHouseNativeInputKindIPv6:            u8 = 19;
const ClickHouseNativeInputKindFixedString:     u8 = 20;
const ClickHouseNativeInputKindDecimal:         u8 = 21;
const ClickHouseNativeInputKindArrayInt64:      u8 = 22;
const ClickHouseNativeInputKindArrayString:     u8 = 23;
const ClickHouseNativeInputKindArrayUInt64:     u8 = 24;
const ClickHouseNativeInputKindArrayBool:       u8 = 25;
const ClickHouseNativeInputKindArrayInt32:      u8 = 26;
const ClickHouseNativeInputKindArrayUInt32:     u8 = 27;
const ClickHouseNativeInputKindArrayFloat32:    u8 = 28;
const ClickHouseNativeInputKindArrayFloat64:    u8 = 29;
const ClickHouseNativeInputKindArrayInt8:       u8 = 30;
const ClickHouseNativeInputKindArrayUInt8:      u8 = 31;
const ClickHouseNativeInputKindArrayInt16:      u8 = 32;
const ClickHouseNativeInputKindArrayUInt16:     u8 = 33;
const ClickHouseNativeInputKindArrayDate:       u8 = 34;
const ClickHouseNativeInputKindArrayDate32:     u8 = 35;
const ClickHouseNativeInputKindArrayDateTime:   u8 = 36;
const ClickHouseNativeInputKindArrayDateTime64: u8 = 37;
const ClickHouseNativeInputKindArrayUUID:       u8 = 38;
const ClickHouseNativeDateTime64TypeNames: const u8[:][10] = [
    "DateTime64(0)", "DateTime64(1)", "DateTime64(2)", "DateTime64(3)", "DateTime64(4)",
    "DateTime64(5)", "DateTime64(6)", "DateTime64(7)", "DateTime64(8)", "DateTime64(9)",
];
const ClickHouseNativeMaxResultCells:                u64                                 = 10000000;
const ClickHouseNativeMaxResultText:                 u64                                 = 67108864;
const ClickHouseNativeMaxArrayDepth:                 i64                                 = 128;
const ClickHouseNativeMaxTypeDepth:                  i64                                 = 64;
const ClickHouseNativeSettingFlagImportant:          u64                                 = 1;
const ClickHouseNativeSettingFlagCustom:             u64                                 = 2;
const ClickHouseNativeParameterKindString:           u8                                  = 0;
const ClickHouseNativeParameterKindInt64:            u8                                  = 1;
const ClickHouseNativeParameterKindUInt64:           u8                                  = 2;
const ClickHouseNativeParameterKindBool:             u8                                  = 3;
const ClickHouseNativeParameterKindFloat64:          u8                                  = 4;
const ClickHouseNativeParameterKindDateTimeUTC:      u8                                  = 5;
const ClickHouseNativeParameterKindInt64Array:       u8                                  = 6;
const ClickHouseNativeParameterKindUInt64Array:      u8                                  = 7;
const ClickHouseNativeParameterKindBoolArray:        u8                                  = 8;
const ClickHouseNativeParameterKindFloat64Array:     u8                                  = 9;
const ClickHouseNativeParameterKindStringArray:      u8                                  = 10;
const ClickHouseNativeParameterKindStringMap:        u8                                  = 11;
const ClickHouseNativeParameterKindDateTimeUTCArray: u8                                  = 12;
const ClickHouseNativeParameterKindInt32Array:       u8                                  = 13;
const ClickHouseNativeParameterKindUInt32Array:      u8                                  = 14;
const ClickHouseNativeParameterKindInt8Array:        u8                                  = 15;
const ClickHouseNativeParameterKindUInt8Array:       u8                                  = 16;
const ClickHouseNativeParameterKindInt16Array:       u8                                  = 17;
const ClickHouseNativeParameterKindUInt16Array:      u8                                  = 18;
const ClickHouseNativeParameterKindInt64Map:         u8                                  = 19;
const ClickHouseNativeParameterKindUInt64Map:        u8                                  = 20;
const ClickHouseNativeParameterKindBoolMap:          u8                                  = 21;
const ClickHouseNativeParameterKindFloat64Map:       u8                                  = 22;
const ClickHouseNativeParameterKindInt32Map:         u8                                  = 23;
const ClickHouseNativeParameterKindUInt32Map:        u8                                  = 24;
const ClickHouseNativeParameterKindInt8Map:          u8                                  = 25;
const ClickHouseNativeParameterKindUInt8Map:         u8                                  = 26;
const ClickHouseNativeParameterKindInt16Map:         u8                                  = 27;
const ClickHouseNativeParameterKindUInt16Map:        u8                                  = 28;
const ClickHouseNativeParameterKindFloat32Map:       u8                                  = 29;
const ClickHouseNativeParameterKindDateTimeUTCMap:   u8                                  = 30;
const ClickHouseNativeParameterKindFloat32Array:     u8                                  = 31;
const ClickHouseNativeParameterKindFloat32:          u8                                  = 32;
const ClickHouseNativeParameterKindDecimal:          u8                                  = 33;
const ClickHouseNativeParameterKindDecimalArray:     u8                                  = 34;
const ClickHouseNativeParameterKindDecimalMap:       u8                                  = 35;
const ClickHouseNativeParameterKindNullableMap:      u8                                  = 36;
const ClickHouseNativeParameterKindDateMap:          u8                                  = 37;
const ClickHouseNativeParameterKindDate32Map:        u8                                  = 38;
const ClickHouseNativeParameterKindUUIDMap:          u8                                  = 39;
const ClickHouseNativeParameterKindU64ArrayMap:      u8                                  = 40;
const ClickHouseNativeParameterKindStringArrayMap:   u8                                  = 41;
const ClickHouseNativeParameterKindAny:              u8                                  = 42;
const ClickHouseNativeEmptyAnyMsgp:                  u8[0]                               = [];
const ClickHouseNativeEmptyInt64Values:              i64[0]                              = [];
const ClickHouseNativeEmptyInt64ArrayValues:         const i64[:][0]                     = [];
const ClickHouseNativeEmptyUInt64ArrayValues:        const u64[:][0]                     = [];
const ClickHouseNativeEmptyBoolArrayValues:          const bool[:][0]                    = [];
const ClickHouseNativeEmptyInt32ArrayValues:         const i32[:][0]                     = [];
const ClickHouseNativeEmptyUInt32ArrayValues:        const u32[:][0]                     = [];
const ClickHouseNativeEmptyFloat32ArrayValues:       const f32[:][0]                     = [];
const ClickHouseNativeEmptyFloat64ArrayValues:       const f64[:][0]                     = [];
const ClickHouseNativeEmptyInt8ArrayValues:          const i8[:][0]                      = [];
const ClickHouseNativeEmptyUInt8ArrayValues:         const u8[:][0]                      = [];
const ClickHouseNativeEmptyInt16ArrayValues:         const i16[:][0]                     = [];
const ClickHouseNativeEmptyUInt16ArrayValues:        const u16[:][0]                     = [];
const ClickHouseNativeEmptyUInt64Values:             u64[0]                              = [];
const ClickHouseNativeEmptyInt32Values:              i32[0]                              = [];
const ClickHouseNativeEmptyUInt32Values:             u32[0]                              = [];
const ClickHouseNativeEmptyInt8Values:               i8[0]                               = [];
const ClickHouseNativeEmptyUInt8Values:              u8[0]                               = [];
const ClickHouseNativeEmptyInt16Values:              i16[0]                              = [];
const ClickHouseNativeEmptyUInt16Values:             u16[0]                              = [];
const ClickHouseNativeEmptyBoolValues:               bool[0]                             = [];
const ClickHouseNativeEmptyFloat64Values:            f64[0]                              = [];
const ClickHouseNativeEmptyFloat32Values:            f32[0]                              = [];
const ClickHouseNativeEmptyStringValues:             const u8[:][0]                      = [];
const ClickHouseNativeEmptyStringArrayValues:        const u8[:][:][0]                   = [];
const ClickHouseNativeEmptyDecimalValues:            const u8[:][0]                      = [];
const ClickHouseNativeEmptyInt64MapEntries:          ClickHouseNativeInt64MapEntry[0]    = [];
const ClickHouseNativeEmptyUInt64MapEntries:         ClickHouseNativeUInt64MapEntry[0]   = [];
const ClickHouseNativeEmptyU64ArrayMapEntries:       ClickHouseNativeU64ArrayEntry[0]    = [];
const ClickHouseNativeEmptyStrArrayMaps:             ClickHouseNativeStringArrayEntry[0] = [];
const ClickHouseNativeEmptyBoolMapEntries:           ClickHouseNativeBoolMapEntry[0]     = [];
const ClickHouseNativeEmptyFloat64MapEntries:        ClickHouseNativeFloat64MapEntry[0]  = [];
const ClickHouseNativeEmptyInt32MapEntries:          ClickHouseNativeInt32MapEntry[0]    = [];
const ClickHouseNativeEmptyUInt32MapEntries:         ClickHouseNativeUInt32MapEntry[0]   = [];
const ClickHouseNativeEmptyInt8MapEntries:           ClickHouseNativeInt8MapEntry[0]     = [];
const ClickHouseNativeEmptyUInt8MapEntries:          ClickHouseNativeUInt8MapEntry[0]    = [];
const ClickHouseNativeEmptyInt16MapEntries:          ClickHouseNativeInt16MapEntry[0]    = [];
const ClickHouseNativeEmptyUInt16MapEntries:         ClickHouseNativeUInt16MapEntry[0]   = [];
const ClickHouseNativeEmptyFloat32MapEntries:        ClickHouseNativeFloat32MapEntry[0]  = [];
const ClickHouseNativeEmptyDateTimeMapEntries:       ClickHouseNativeDateTimeMapEntry[0] = [];

struct ClickHouseNativeDateTimeValue {
    unix_seconds: i64,
    nanoseconds:  i64,
    scale:        u8,
}

const ClickHouseNativeEmptyDateTimeValues: ClickHouseNativeDateTimeValue[0] = [];

// Set an entry's is_null marker to encode SQL NULL and use a Nullable(T)
// value type in the corresponding Map(String, T) query placeholder.
struct ClickHouseNativeDateTimeMapEntry {
    key:          const u8[:],
    unix_seconds: i64,
    nanoseconds:  i64,
    is_null:      bool = false,
}

struct ClickHouseNativeMapEntry {
    key:     const u8[:],
    value:   const u8[:],
    is_null: bool = false,
}

// UUID map values use the canonical/network-order 16 bytes accepted by the
// UUID insert constructors. Set is_null and use Nullable(UUID) for SQL NULL.
struct ClickHouseNativeUUIDMapEntry {
    key:     const u8[:],
    value:   const u8[:],
    is_null: bool = false,
}

struct ClickHouseNativeInt64MapEntry {
    key:     const u8[:],
    value:   i64,
    is_null: bool = false,
}

struct ClickHouseNativeUInt64MapEntry {
    key:     const u8[:],
    value:   u64,
    is_null: bool = false,
}

// UInt64 array map values are borrowed until the query request is encoded.
struct ClickHouseNativeU64ArrayEntry {
    key:   const u8[:],
    value: const u64[:],
}

// String array map values are borrowed until the query request is encoded.
struct ClickHouseNativeStringArrayEntry {
    key:   const u8[:],
    value: const u8[:][:],
}

struct ClickHouseNativeBoolMapEntry {
    key:     const u8[:],
    value:   bool,
    is_null: bool = false,
}

struct ClickHouseNativeFloat64MapEntry {
    key:     const u8[:],
    value:   f64,
    is_null: bool = false,
}

struct ClickHouseNativeFloat32MapEntry {
    key:     const u8[:],
    value:   f32,
    is_null: bool = false,
}

struct ClickHouseNativeInt32MapEntry {
    key:     const u8[:],
    value:   i32,
    is_null: bool = false,
}

struct ClickHouseNativeUInt32MapEntry {
    key:     const u8[:],
    value:   u32,
    is_null: bool = false,
}

struct ClickHouseNativeInt8MapEntry {
    key:     const u8[:],
    value:   i8,
    is_null: bool = false,
}

struct ClickHouseNativeUInt8MapEntry {
    key:     const u8[:],
    value:   u8,
    is_null: bool = false,
}

struct ClickHouseNativeInt16MapEntry {
    key:     const u8[:],
    value:   i16,
    is_null: bool = false,
}

struct ClickHouseNativeUInt16MapEntry {
    key:     const u8[:],
    value:   u16,
    is_null: bool = false,
}

const ClickHouseNativeEmptyMapEntries:     ClickHouseNativeMapEntry[0]     = [];
const ClickHouseNativeEmptyUUIDMapEntries: ClickHouseNativeUUIDMapEntry[0] = [];

struct ClickHouseNativeDecimalMapEntry {
    key:     const u8[:],
    value:   const u8[:],
    is_null: bool = false,
}

const ClickHouseNativeEmptyDecimalMapEntries: ClickHouseNativeDecimalMapEntry[0] = [];

// ClickHouseNativeSetting carries a text value and Go driver protocol flags.
// Custom values use ClickHouse's quoted string field-dump encoding.
struct ClickHouseNativeSetting {
    key:       const u8[:],
    value:     const u8[:],
    important: bool = true,
    custom:    bool = false,
}

// ClickHouseNativeParameter is a named query parameter. Its zero-value kind
// retains the string behavior; scalar constructors format values the way
// clickhouse-go does before the native protocol encodes them as field dumps.
struct ClickHouseNativeParameter {
    key:            const u8[:],
    value:          const u8[:] = "",
    kind:           u8          = ClickHouseNativeParameterKindString,
    signed_value:   i64         = 0,
    unsigned_value: u64         = 0,
    bool_value:     bool        = false,
    float_value:    f64         = 0.0,
    float32_value:  f32         = 0.0,
    const any_value_msgp: const u8[:] = ClickHouseNativeEmptyAnyMsgp,
    datetime_seconds:     i64           = 0,
    datetime_nanoseconds: i64           = 0,
    datetime_scale:       u8            = 0,
    int64_values:         const i64[:]  = ClickHouseNativeEmptyInt64Values,
    uint64_values:        const u64[:]  = ClickHouseNativeEmptyUInt64Values,
    int32_values:         const i32[:]  = ClickHouseNativeEmptyInt32Values,
    uint32_values:        const u32[:]  = ClickHouseNativeEmptyUInt32Values,
    int8_values:          const i8[:]   = ClickHouseNativeEmptyInt8Values,
    uint8_values:         const u8[:]   = ClickHouseNativeEmptyUInt8Values,
    int16_values:         const i16[:]  = ClickHouseNativeEmptyInt16Values,
    uint16_values:        const u16[:]  = ClickHouseNativeEmptyUInt16Values,
    bool_values:          const bool[:] = ClickHouseNativeEmptyBoolValues,
    float64_values:       const f64[:]  = ClickHouseNativeEmptyFloat64Values,
    float32_values:       const f32[:]  = ClickHouseNativeEmptyFloat32Values,
    const string_values:        const u8[:][:]                            = ClickHouseNativeEmptyStringValues,
    const decimal_values:       const u8[:][:]                            = ClickHouseNativeEmptyDecimalValues,
    const decimal_map_entries:  const ClickHouseNativeDecimalMapEntry[:]  = ClickHouseNativeEmptyDecimalMapEntries,
    const map_entries:          const ClickHouseNativeMapEntry[:]         = ClickHouseNativeEmptyMapEntries,
    const int64_map_entries:    const ClickHouseNativeInt64MapEntry[:]    = ClickHouseNativeEmptyInt64MapEntries,
    const uint64_map_entries:   const ClickHouseNativeUInt64MapEntry[:]   = ClickHouseNativeEmptyUInt64MapEntries,
    const u64_array_maps:       const ClickHouseNativeU64ArrayEntry[:]    = ClickHouseNativeEmptyU64ArrayMapEntries,
    const string_array_maps:    const ClickHouseNativeStringArrayEntry[:] = ClickHouseNativeEmptyStrArrayMaps,
    const bool_map_entries:     const ClickHouseNativeBoolMapEntry[:]     = ClickHouseNativeEmptyBoolMapEntries,
    const float64_map_entries:  const ClickHouseNativeFloat64MapEntry[:]  = ClickHouseNativeEmptyFloat64MapEntries,
    const int32_map_entries:    const ClickHouseNativeInt32MapEntry[:]    = ClickHouseNativeEmptyInt32MapEntries,
    const uint32_map_entries:   const ClickHouseNativeUInt32MapEntry[:]   = ClickHouseNativeEmptyUInt32MapEntries,
    const int8_map_entries:     const ClickHouseNativeInt8MapEntry[:]     = ClickHouseNativeEmptyInt8MapEntries,
    const uint8_map_entries:    const ClickHouseNativeUInt8MapEntry[:]    = ClickHouseNativeEmptyUInt8MapEntries,
    const int16_map_entries:    const ClickHouseNativeInt16MapEntry[:]    = ClickHouseNativeEmptyInt16MapEntries,
    const uint16_map_entries:   const ClickHouseNativeUInt16MapEntry[:]   = ClickHouseNativeEmptyUInt16MapEntries,
    const float32_map_entries:  const ClickHouseNativeFloat32MapEntry[:]  = ClickHouseNativeEmptyFloat32MapEntries,
    const datetime_map_entries: const ClickHouseNativeDateTimeMapEntry[:] = ClickHouseNativeEmptyDateTimeMapEntries,
    const uuid_map_entries:     const ClickHouseNativeUUIDMapEntry[:]     = ClickHouseNativeEmptyUUIDMapEntries,
    datetime_map_scale: u8 = 0,
    const datetime_values: const ClickHouseNativeDateTimeValue[:] = ClickHouseNativeEmptyDateTimeValues,
}

fn ClickHouseNativeParameterInt64(key: const u8[:], value: i64) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:          key, kind: ClickHouseNativeParameterKindInt64, signed_value: value,
        int64_values: ClickHouseNativeEmptyInt64Values, uint64_values: ClickHouseNativeEmptyUInt64Values,
    };
}

fn ClickHouseNativeParameterUInt64(key: const u8[:], value: u64) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:          key, kind: ClickHouseNativeParameterKindUInt64, unsigned_value: value,
        int64_values: ClickHouseNativeEmptyInt64Values, uint64_values: ClickHouseNativeEmptyUInt64Values,
    };
}

// Narrow integer parameters use the same exact decimal encoding as the
// 64-bit constructors; the query placeholder selects the ClickHouse width.
fn ClickHouseNativeParameterInt8(key: const u8[:], value: i8) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameterInt64(key, value);
}

fn ClickHouseNativeParameterUInt8(key: const u8[:], value: u8) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameterUInt64(key, value);
}

fn ClickHouseNativeParameterInt16(key: const u8[:], value: i16) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameterInt64(key, value);
}

fn ClickHouseNativeParameterUInt16(key: const u8[:], value: u16) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameterUInt64(key, value);
}

fn ClickHouseNativeParameterInt32(key: const u8[:], value: i32) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameterInt64(key, value);
}

fn ClickHouseNativeParameterUInt32(key: const u8[:], value: u32) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameterUInt64(key, value);
}

fn ClickHouseNativeParameterBool(key: const u8[:], value: bool) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:          key, kind: ClickHouseNativeParameterKindBool, bool_value: value,
        int64_values: ClickHouseNativeEmptyInt64Values, uint64_values: ClickHouseNativeEmptyUInt64Values,
    };
}

fn ClickHouseNativeParameterFloat64(key: const u8[:], value: f64) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:          key, kind: ClickHouseNativeParameterKindFloat64, float_value: value,
        int64_values: ClickHouseNativeEmptyInt64Values, uint64_values: ClickHouseNativeEmptyUInt64Values,
    };
}

fn ClickHouseNativeParameterFloat32(key: const u8[:], value: f32) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:           key,
        kind:          ClickHouseNativeParameterKindFloat32,
        float32_value: value,
    };
}

// ClickHouseNativeParameterAny formats an explicitly represented X::Any value
// as a native named-parameter expression. Nested arrays and maps are supported;
// MessagePack extensions and non-comparable map keys are rejected at encoding.
fn ClickHouseNativeParameterAny(
    key: const u8[:], value: X::Any&, backing: u8[>..]&,
) -> ClickHouseNativeParameter {
    backing.clear();
    if !X::AnyIsValid(value) {
        return ClickHouseNativeParameter { key: key, kind: ClickHouseNativeParameterKindAny, .. };
    }
    let encoded = X::AnyToMsgp(value);
    backing.append(encoded);
    return ClickHouseNativeParameter {
        key: key, kind: ClickHouseNativeParameterKindAny, any_value_msgp: backing,
    };
}

// Decimal parameters keep their exact base-10 text. The SQL placeholder
// supplies ClickHouse's Decimal precision and scale, for example
// {amount:Decimal(18, 4)}; no binary floating-point conversion is used. The
// caller-owned text must stay alive through request encoding.
fn ClickHouseNativeParameterDecimal(key: const u8[:], value: const u8[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key: key, value: value, kind: ClickHouseNativeParameterKindDecimal,
    };
}

// Decimal array elements are exact text and remain caller-owned through
// request encoding. The typed SQL placeholder supplies their precision/scale.
fn ClickHouseNativeParameterDecimalArray(
    key: const u8[:], values: const u8[:][:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key: key, kind: ClickHouseNativeParameterKindDecimalArray, decimal_values: values,
    };
}

// Decimal map values are exact text and remain caller-owned through request
// encoding. The typed SQL placeholder supplies their precision and scale.
fn ClickHouseNativeParameterDecimalMap(
    key: const u8[:], entries: const ClickHouseNativeDecimalMapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key: key, kind: ClickHouseNativeParameterKindDecimalMap, decimal_map_entries: entries,
    };
}

// The array constructors borrow caller-owned slices through request encoding.
fn ClickHouseNativeParameterInt64Array(key: const u8[:], values: const i64[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:           key,
        kind:          ClickHouseNativeParameterKindInt64Array,
        int64_values:  values,
        uint64_values: ClickHouseNativeEmptyUInt64Values,
    };
}

fn ClickHouseNativeParameterUInt64Array(key: const u8[:], values: const u64[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:           key,
        kind:          ClickHouseNativeParameterKindUInt64Array,
        int64_values:  ClickHouseNativeEmptyInt64Values,
        uint64_values: values,
    };
}

fn ClickHouseNativeParameterInt32Array(key: const u8[:], values: const i32[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:          key,
        kind:         ClickHouseNativeParameterKindInt32Array,
        int32_values: values,
    };
}

fn ClickHouseNativeParameterUInt32Array(key: const u8[:], values: const u32[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:           key,
        kind:          ClickHouseNativeParameterKindUInt32Array,
        uint32_values: values,
    };
}

fn ClickHouseNativeParameterInt8Array(key: const u8[:], values: const i8[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:         key,
        kind:        ClickHouseNativeParameterKindInt8Array,
        int8_values: values,
    };
}

fn ClickHouseNativeParameterUInt8Array(key: const u8[:], values: const u8[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:          key,
        kind:         ClickHouseNativeParameterKindUInt8Array,
        uint8_values: values,
    };
}

fn ClickHouseNativeParameterInt16Array(key: const u8[:], values: const i16[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:          key,
        kind:         ClickHouseNativeParameterKindInt16Array,
        int16_values: values,
    };
}

fn ClickHouseNativeParameterUInt16Array(key: const u8[:], values: const u16[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:           key,
        kind:          ClickHouseNativeParameterKindUInt16Array,
        uint16_values: values,
    };
}

fn ClickHouseNativeParameterBoolArray(key: const u8[:], values: const bool[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:         key,
        kind:        ClickHouseNativeParameterKindBoolArray,
        bool_values: values,
    };
}

fn ClickHouseNativeParameterFloat64Array(key: const u8[:], values: const f64[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:            key,
        kind:           ClickHouseNativeParameterKindFloat64Array,
        float64_values: values,
    };
}

fn ClickHouseNativeParameterFloat32Array(key: const u8[:], values: const f32[:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:            key,
        kind:           ClickHouseNativeParameterKindFloat32Array,
        float32_values: values,
    };
}

fn ClickHouseNativeParameterStringArray(key: const u8[:], values: const u8[:][:]) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:           key,
        kind:          ClickHouseNativeParameterKindStringArray,
        string_values: values,
    };
}

fn ClickHouseNativeParameterStringMap(
    key: const u8[:], entries: const ClickHouseNativeMapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:         key,
        kind:        ClickHouseNativeParameterKindStringMap,
        map_entries: entries,
    };
}

// ClickHouseNativeParameterNullableStringMap formats a Map(String,
// Nullable(String)) named parameter. A null entry is emitted as the SQL NULL
// literal; non-null keys and values use the string field-dump escaping rules.
fn ClickHouseNativeParameterNullableStringMap(
    key: const u8[:], entries: const ClickHouseNativeMapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:         key,
        kind:        ClickHouseNativeParameterKindNullableMap,
        map_entries: entries,
    };
}

// ClickHouseNativeParameterInt64Map formats a Map(String, Int64) named
// parameter. Keys are quoted using the same field-dump rules as string maps.
fn ClickHouseNativeParameterInt64Map(
    key: const u8[:], entries: const ClickHouseNativeInt64MapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:               key,
        kind:              ClickHouseNativeParameterKindInt64Map,
        int64_map_entries: entries,
    };
}

// ClickHouseNativeParameterUInt64Map formats a Map(String, UInt64) parameter.
fn ClickHouseNativeParameterUInt64Map(
    key: const u8[:], entries: const ClickHouseNativeUInt64MapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:                key,
        kind:               ClickHouseNativeParameterKindUInt64Map,
        uint64_map_entries: entries,
    };
}

// ClickHouseNativeParameterUInt64ArrayMap formats Map(String, Array(UInt64)).
// The keys and arrays are borrowed until request encoding completes.
fn ClickHouseNativeParameterUInt64ArrayMap(
    key: const u8[:], entries: const ClickHouseNativeU64ArrayEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:            key,
        kind:           ClickHouseNativeParameterKindU64ArrayMap,
        u64_array_maps: entries,
    };
}

// ClickHouseNativeParameterStringArrayMap formats Map(String, Array(String)).
// The keys and string arrays are borrowed until request encoding completes.
fn ClickHouseNativeParameterStringArrayMap(
    key: const u8[:], entries: const ClickHouseNativeStringArrayEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:               key,
        kind:              ClickHouseNativeParameterKindStringArrayMap,
        string_array_maps: entries,
    };
}

// ClickHouseNativeParameterBoolMap formats a Map(String, Bool) parameter.
fn ClickHouseNativeParameterBoolMap(
    key: const u8[:], entries: const ClickHouseNativeBoolMapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:              key,
        kind:             ClickHouseNativeParameterKindBoolMap,
        bool_map_entries: entries,
    };
}

// ClickHouseNativeParameterFloat64Map formats a Map(String, Float64) parameter.
fn ClickHouseNativeParameterFloat64Map(
    key: const u8[:], entries: const ClickHouseNativeFloat64MapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:                 key,
        kind:                ClickHouseNativeParameterKindFloat64Map,
        float64_map_entries: entries,
    };
}

// ClickHouseNativeParameterFloat32Map formats a Map(String, Float32) parameter.
fn ClickHouseNativeParameterFloat32Map(
    key: const u8[:], entries: const ClickHouseNativeFloat32MapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:                 key,
        kind:                ClickHouseNativeParameterKindFloat32Map,
        float32_map_entries: entries,
    };
}

// ClickHouseNativeParameterInt32Map formats a Map(String, Int32) parameter.
fn ClickHouseNativeParameterInt32Map(
    key: const u8[:], entries: const ClickHouseNativeInt32MapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:               key,
        kind:              ClickHouseNativeParameterKindInt32Map,
        int32_map_entries: entries,
    };
}

// ClickHouseNativeParameterUInt32Map formats a Map(String, UInt32) parameter.
fn ClickHouseNativeParameterUInt32Map(
    key: const u8[:], entries: const ClickHouseNativeUInt32MapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:                key,
        kind:               ClickHouseNativeParameterKindUInt32Map,
        uint32_map_entries: entries,
    };
}

// ClickHouseNativeParameterInt8Map formats a Map(String, Int8) parameter.
fn ClickHouseNativeParameterInt8Map(
    key: const u8[:], entries: const ClickHouseNativeInt8MapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:              key,
        kind:             ClickHouseNativeParameterKindInt8Map,
        int8_map_entries: entries,
    };
}

// ClickHouseNativeParameterUInt8Map formats a Map(String, UInt8) parameter.
fn ClickHouseNativeParameterUInt8Map(
    key: const u8[:], entries: const ClickHouseNativeUInt8MapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:               key,
        kind:              ClickHouseNativeParameterKindUInt8Map,
        uint8_map_entries: entries,
    };
}

// ClickHouseNativeParameterInt16Map formats a Map(String, Int16) parameter.
fn ClickHouseNativeParameterInt16Map(
    key: const u8[:], entries: const ClickHouseNativeInt16MapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:               key,
        kind:              ClickHouseNativeParameterKindInt16Map,
        int16_map_entries: entries,
    };
}

// ClickHouseNativeParameterUInt16Map formats a Map(String, UInt16) parameter.
fn ClickHouseNativeParameterUInt16Map(
    key: const u8[:], entries: const ClickHouseNativeUInt16MapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:                key,
        kind:               ClickHouseNativeParameterKindUInt16Map,
        uint16_map_entries: entries,
    };
}

// ClickHouseNativeParameterDateTimeUTC converts a UTC Unix timestamp to the
// textual value used by clickhouse-go's DateNamed query parameters. Use scale
// 0 for seconds, or 3, 6, or 9 for DateTime64 precision. Nanoseconds must use
// Go's canonical range [0, 1_000_000_000); fractional digits are truncated to
// the selected scale, as time.Time.Format does.
fn ClickHouseNativeParameterDateTimeUTC(
    key: const u8[:], unix_seconds: i64, nanoseconds: i64, scale: u8,
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:                  key,
        kind:                 ClickHouseNativeParameterKindDateTimeUTC,
        datetime_seconds:     unix_seconds,
        datetime_nanoseconds: nanoseconds,
        datetime_scale:       scale,
        int64_values:         ClickHouseNativeEmptyInt64Values,
        uint64_values:        ClickHouseNativeEmptyUInt64Values,
    };
}

fn ClickHouseNativeParameterDateTimeUTCArray(
    key: const u8[:], values: const ClickHouseNativeDateTimeValue[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:             key,
        kind:            ClickHouseNativeParameterKindDateTimeUTCArray,
        datetime_values: values,
    };
}

// ClickHouseNativeParameterDateTimeUTCMap formats a UTC Map(String, DateTime64)
// parameter. Use scale 0 for DateTime or 3, 6, or 9 for DateTime64 values.
fn ClickHouseNativeParameterDateTimeUTCMap(
    key: const u8[:], entries: const ClickHouseNativeDateTimeMapEntry[:], scale: u8,
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key:                  key,
        kind:                 ClickHouseNativeParameterKindDateTimeUTCMap,
        datetime_map_entries: entries,
        datetime_map_scale:   scale,
    };
}

// Date map values use strict YYYY-MM-DD text and are borrowed through request
// encoding. Set is_null and use Nullable(Date) for SQL NULL entries.
fn ClickHouseNativeParameterDateMap(
    key: const u8[:], entries: const ClickHouseNativeMapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key: key, kind: ClickHouseNativeParameterKindDateMap, map_entries: entries,
    };
}

// Date32 map values use strict YYYY-MM-DD text and are borrowed through
// request encoding. Set is_null and use Nullable(Date32) for SQL NULL entries.
fn ClickHouseNativeParameterDate32Map(
    key: const u8[:], entries: const ClickHouseNativeMapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key: key, kind: ClickHouseNativeParameterKindDate32Map, map_entries: entries,
    };
}

// ClickHouseNativeParameterUUIDMap formats Map(String, UUID). Each non-null
// value must be exactly 16 bytes in canonical/network order and is emitted as
// toUUID('...'). Set is_null and use Nullable(UUID) for SQL NULL entries.
fn ClickHouseNativeParameterUUIDMap(
    key: const u8[:], entries: const ClickHouseNativeUUIDMapEntry[:],
) -> ClickHouseNativeParameter {
    return ClickHouseNativeParameter {
        key: key, kind: ClickHouseNativeParameterKindUUIDMap, uuid_map_entries: entries,
    };
}

// clickhouse_native_float_text follows fmt.Sprint's general-format exponent
// thresholds after F::ToS provides the shortest decimal digits.
fn clickhouse_native_float_text(value: f64) -> u8[>..] {
    let plain = F::ToS(value);
    var output: u8[>..] = [];
    if plain == "NaN" || plain == "+Inf" || plain == "-Inf" {
        output.append(plain);
        return output;
    }

    let negative = plain.len > 0 && plain[0] == '-';
    let body = if negative { plain[1..] } else { plain };
    let decimal = find(body, ".");
    let integer_digits = if decimal < 0 { body.len } else { decimal };
    var digits: u8[>..] = [];
    for byte in body { if byte != '.' { digits.push(byte); } }

    var first = 0;
    while first < digits.len && digits[first] == '0' { first += 1; }
    if first == digits.len {
        output.append(plain);
        return output;
    }
    let exponent = integer_digits - first - 1;
    if exponent >= -4 && exponent < 6 {
        output.append(plain);
        return output;
    }

    var last = digits.len;
    while last > first + 1 && digits[last - 1] == '0' { last -= 1; }
    if negative { output.push('-'); }
    output.push(digits[first]);
    if last > first + 1 {
        output.push('.');
        output.append(digits[first + 1..last]);
    }
    output.push('e');
    if exponent >= 0 {
        output.push('+');
        format_int(output, exponent, 10, 2, '0');
    } else {
        output.push('-');
        format_int(output, -exponent, 10, 2, '0');
    }
    return output;
}

// clickhouse_native_float32_text keeps Goose's shortest f32 decimal spelling,
// then matches fmt.Sprint's fixed/scientific threshold and exponent width.
fn clickhouse_native_float32_text(value: f32) -> u8[>..] {
    let plain = str(value);
    if plain == "NaN" || plain == "+Inf" || plain == "-Inf" {
        var special: u8[>..] = [];
        special.append(plain);
        return special;
    }

    let negative = plain.len > 0 && plain[0] == '-';
    let body = if negative { plain[1..] } else { plain };
    var explicit_exponent = 0;
    var mantissa = body;
    var exponent_mark = find(body, "e");
    if exponent_mark < 0 { exponent_mark = find(body, "E"); }
    if exponent_mark >= 0 {
        let parsed_exponent, exponent_ok = parse_int(body[exponent_mark + 1..]);
        if !exponent_ok {
            var unchanged: u8[>..] = [];
            unchanged.append(plain);
            return unchanged;
        }
        explicit_exponent = parsed_exponent;
        mantissa = body[..exponent_mark];
    }

    let decimal = find(mantissa, ".");
    let integer_digits = if decimal < 0 { mantissa.len } else { decimal };
    var digits: u8[>..] = [];
    for byte in mantissa { if byte != '.' { digits.push(byte); } }
    var first = 0;
    while first < digits.len && digits[first] == '0' { first += 1; }
    if first == digits.len {
        var zero: u8[>..] = [];
        if negative { zero.push('-'); }
        zero.push('0');
        return zero;
    }

    var last = digits.len;
    while last > first + 1 && digits[last - 1] == '0' { last -= 1; }
    let significant = digits[first..last];
    let decimal_position = integer_digits + explicit_exponent - first;
    let exponent = decimal_position - 1;
    var output: u8[>..] = [];
    if negative { output.push('-'); }
    if exponent >= -4 && exponent < 6 {
        if decimal_position <= 0 {
            output.append("0.");
            for _ in 0..(0 - decimal_position) { output.push('0'); }
            output.append(significant);
        } else if decimal_position >= significant.len {
            output.append(significant);
            for _ in significant.len..decimal_position { output.push('0'); }
        } else {
            output.append(significant[..decimal_position]);
            output.push('.');
            output.append(significant[decimal_position..]);
        }
        return output;
    }

    output.push(significant[0]);
    if significant.len > 1 {
        output.push('.');
        output.append(significant[1..]);
    }
    output.push('e');
    if exponent >= 0 {
        output.push('+');
        format_int(output, exponent, 10, 2, '0');
    } else {
        output.push('-');
        format_int(output, -exponent, 10, 2, '0');
    }
    return output;
}

fn clickhouse_native_append_parameter_string(output: u8[>..]&, value: const u8[:]) {
    output.push('\'');
    for byte in value {
        if byte == '\\' || byte == '\'' { output.push('\\'); }
        output.push(byte);
    }
    output.push('\'');
}

fn clickhouse_native_any_parameter_key(source: const u8[:], offset: i64, output: u8[>..]&) -> i64, bool {
    let key, valid = S::MsgpReadValue(source, offset);
    if !valid { return offset, false; }
    if key.kind == X::AnyKindString {
        if key.bytes_start < 0 || key.bytes_len < 0
            || key.bytes_start > source.len || key.bytes_len > source.len - key.bytes_start { return offset, false; }
        clickhouse_native_append_parameter_string(
            output, source[key.bytes_start..key.bytes_start + key.bytes_len],
        );
    } else if key.kind == X::AnyKindInt { format_int(output, key.signed); }
    else if key.kind == X::AnyKindUInt { format_uint(output, key.unsigned); }
    else if key.kind == X::AnyKindBool { output.append(if key.boolean { "true" } else { "false" }); }
    else if key.kind == X::AnyKindFloat {
        if source[offset] == 0xCA { output.append(clickhouse_native_float32_text(key.floating as! f32)); }
        else { output.append(clickhouse_native_float_text(key.floating)); }
    } else { return offset, false; }
    return key.next, true;
}

recursive fn clickhouse_native_any_parameter_value(
    source: const u8[:], offset: i64, output: u8[>..]&, depth: i64,
) -> i64, bool {
    if depth > ClickHouseNativeMaxTypeDepth { return offset, false; }
    let value, valid = S::MsgpReadValue(source, offset);
    if !valid { return offset, false; }
    if value.kind == X::AnyKindNil { output.append("NULL"); return value.next, true; }
    if value.kind == X::AnyKindBool {
        output.append(if value.boolean { "1" } else { "0" });
        return value.next, true;
    }
    if value.kind == X::AnyKindInt { format_int(output, value.signed); return value.next, true; }
    if value.kind == X::AnyKindUInt { format_uint(output, value.unsigned); return value.next, true; }
    if value.kind == X::AnyKindFloat {
        if source[offset] == 0xCA { output.append(clickhouse_native_float32_text(value.floating as! f32)); }
        else { output.append(clickhouse_native_float_text(value.floating)); }
        return value.next, true;
    }
    if value.kind == X::AnyKindString {
        if value.bytes_start < 0 || value.bytes_len < 0
            || value.bytes_start > source.len || value.bytes_len > source.len - value.bytes_start { return offset, false; }
        clickhouse_native_append_parameter_string(
            output, source[value.bytes_start..value.bytes_start + value.bytes_len],
        );
        return value.next, true;
    }
    if value.kind == X::AnyKindBinary {
        if value.bytes_start < 0 || value.bytes_len < 0
            || value.bytes_start > source.len || value.bytes_len > source.len - value.bytes_start { return offset, false; }
        output.push('[');
        for index in value.bytes_len {
            if index > 0 { output.append(", "); }
            format_uint(output, source[value.bytes_start + index]);
        }
        output.push(']');
        return value.next, true;
    }
    if value.kind == X::AnyKindArray {
        var count, cursor, header_ok = S::MsgpArrayHeaderAt(source, offset);
        if !header_ok || count > ClickHouseNativeMaxResultCells as! i64 { return offset, false; }
        output.push('[');
        for index in count {
            let child, child_ok = S::MsgpReadValue(source, cursor);
            if !child_ok { return offset, false; }
            if index > 0 { output.append(", "); }
            let child_end, rendered = clickhouse_native_any_parameter_value(
                source, cursor, output, depth + 1,
            );
            if !rendered || child_end != child.next { return offset, false; }
            cursor = child_end;
        }
        output.push(']');
        return value.next, cursor == value.next;
    }
    if value.kind == X::AnyKindMap {
        var count, cursor, header_ok = S::MsgpMapHeaderAt(source, offset);
        if !header_ok || count > ClickHouseNativeMaxResultCells as! i64 { return offset, false; }
        output.append("map(");
        for index in count {
            let key_end, key_ok = clickhouse_native_any_parameter_key(source, cursor, output);
            if !key_ok { return offset, false; }
            let child, child_ok = S::MsgpReadValue(source, key_end);
            if !child_ok { return offset, false; }
            output.append(", ");
            let child_end, rendered = clickhouse_native_any_parameter_value(
                source, key_end, output, depth + 1,
            );
            if !rendered || child_end != child.next { return offset, false; }
            cursor = child_end;
            if index + 1 < count { output.append(", "); }
        }
        output.push(')');
        return value.next, cursor == value.next;
    }
    return offset, false;
}

fn clickhouse_native_datetime_text(unix_seconds: i64, nanos: i64, scale: u8) -> u8[>..], bool {
    if nanos < 0 || nanos >= 1000000000 || (scale != 0 && scale != 3 && scale != 6 && scale != 9) {
        return [], false;
    }
    var output: u8[>..] = [];
    output.append(T::ToDateTimeStr(unix_seconds));
    if scale == 3 {
        output.push('.');
        format_int(output, nanos / 1000000, 10, 3, '0');
    } else if scale == 6 {
        output.push('.');
        format_int(output, nanos / 1000, 10, 6, '0');
    } else if scale == 9 {
        output.push('.');
        format_int(output, nanos, 10, 9, '0');
    }
    return output, true;
}

fn clickhouse_native_date_valid(value: const u8[:], date32: bool) -> bool {
    if value.len != 10 || value[4] != '-' || value[7] != '-' { return false; }
    let unix_seconds = T::ToEpoch(value);
    if T::ToDateStr(unix_seconds) != value { return false; }
    if date32 {
        let minimum = T::ToEpoch("1900-01-01");
        let maximum_exclusive = T::ToEpoch("2300-01-01");
        return unix_seconds >= minimum && unix_seconds < maximum_exclusive;
    }
    let maximum_exclusive = T::ToEpoch("2149-06-07");
    return unix_seconds >= 0 && unix_seconds < maximum_exclusive;
}

fn clickhouse_native_date_map_text(
    output: u8[>..]&, entries: const ClickHouseNativeMapEntry[:], date32: bool,
) -> bool {
    output.append("map(");
    for index in entries.len {
        if index > 0 { output.append(", "); }
        let entry = entries[index];
        clickhouse_native_append_parameter_string(output, entry.key);
        output.append(", ");
        if entry.is_null {
            output.append("NULL");
        } else {
            if !clickhouse_native_date_valid(entry.value, date32) { return false; }
            output.append(if date32 { "toDate32(" } else { "toDate(" });
            clickhouse_native_append_parameter_string(output, entry.value);
            output.push(')');
        }
    }
    output.push(')');
    return true;
}

fn clickhouse_native_decimal_text_valid(value: const u8[:]) -> bool {
    if value.len == 0 { return false; }
    var index = 0;
    if value[0] == '-' { index = 1; }
    if index == value.len { return false; }
    var integer_digits = 0;
    var fractional_digits = 0;
    var decimal_point = false;
    while index < value.len {
        let byte = value[index];
        if byte >= '0' && byte <= '9' {
            if decimal_point { fractional_digits++; }
            else { integer_digits++; }
        } else if byte == '.' && !decimal_point && integer_digits > 0 {
            decimal_point = true;
        } else {
            return false;
        }
        index++;
    }
    return integer_digits > 0 && (!decimal_point || fractional_digits > 0)
        && integer_digits + fractional_digits <= 76;
}

fn clickhouse_native_uuid_parameter_text(value: const u8[:]) -> u8[>..], bool {
    if value.len != 16 { return [], false; }
    let hex = "0123456789abcdef";
    var text: u8[>..] = [];
    for index in 16 {
        if index == 4 || index == 6 || index == 8 || index == 10 { text.push('-'); }
        let byte = value[index];
        text.push(hex[(byte >> 4) as! i64]);
        text.push(hex[(byte & 0x0f) as! i64]);
    }
    return text, true;
}

fn clickhouse_native_parameter_text(parameter: ClickHouseNativeParameter) -> u8[>..], bool {
    var output: u8[>..] = [];
    if parameter.kind == ClickHouseNativeParameterKindString { output.append(parameter.value); }
    else if parameter.kind == ClickHouseNativeParameterKindAny {
        let end, valid = clickhouse_native_any_parameter_value(parameter.any_value_msgp, 0, output, 0);
        if !valid || end != parameter.any_value_msgp.len { return [], false; }
    }
    else if parameter.kind == ClickHouseNativeParameterKindInt64 { format_int(output, parameter.signed_value); }
    else if parameter.kind == ClickHouseNativeParameterKindUInt64 { format_uint(output, parameter.unsigned_value); }
    else if parameter.kind == ClickHouseNativeParameterKindBool { output.append(if parameter.bool_value { "1" } else { "0" }); }
    else if parameter.kind == ClickHouseNativeParameterKindFloat64 { output.append(clickhouse_native_float_text(parameter.float_value)); }
    else if parameter.kind == ClickHouseNativeParameterKindFloat32 { output.append(clickhouse_native_float32_text(parameter.float32_value)); }
    else if parameter.kind == ClickHouseNativeParameterKindDecimal {
        if !clickhouse_native_decimal_text_valid(parameter.value) { return [], false; }
        output.append(parameter.value);
    } else if parameter.kind == ClickHouseNativeParameterKindDecimalArray {
        output.push('[');
        for index in parameter.decimal_values.len {
            if index > 0 { output.append(", "); }
            let value = parameter.decimal_values[index];
            if !clickhouse_native_decimal_text_valid(value) { return [], false; }
            output.append(value);
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindDecimalMap {
        output.append("map(");
        for index in parameter.decimal_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.decimal_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null {
                output.append("NULL");
            } else {
                if !clickhouse_native_decimal_text_valid(entry.value) { return [], false; }
                output.append(entry.value);
            }
        }
        output.push(')');
    }
    else if parameter.kind == ClickHouseNativeParameterKindInt64Array {
        output.push('[');
        for index in parameter.int64_values.len {
            if index > 0 { output.append(", "); }
            format_int(output, parameter.int64_values[index]);
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindUInt64Array {
        output.push('[');
        for index in parameter.uint64_values.len {
            if index > 0 { output.append(", "); }
            format_uint(output, parameter.uint64_values[index]);
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindInt32Array {
        output.push('[');
        for index in parameter.int32_values.len {
            if index > 0 { output.append(", "); }
            format_int(output, parameter.int32_values[index]);
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindUInt32Array {
        output.push('[');
        for index in parameter.uint32_values.len {
            if index > 0 { output.append(", "); }
            format_uint(output, parameter.uint32_values[index]);
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindInt8Array {
        output.push('[');
        for index in parameter.int8_values.len {
            if index > 0 { output.append(", "); }
            format_int(output, parameter.int8_values[index]);
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindUInt8Array {
        output.push('[');
        for index in parameter.uint8_values.len {
            if index > 0 { output.append(", "); }
            format_uint(output, parameter.uint8_values[index]);
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindInt16Array {
        output.push('[');
        for index in parameter.int16_values.len {
            if index > 0 { output.append(", "); }
            format_int(output, parameter.int16_values[index]);
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindUInt16Array {
        output.push('[');
        for index in parameter.uint16_values.len {
            if index > 0 { output.append(", "); }
            format_uint(output, parameter.uint16_values[index]);
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindBoolArray {
        output.push('[');
        for index in parameter.bool_values.len {
            if index > 0 { output.append(", "); }
            output.append(if parameter.bool_values[index] { "1" } else { "0" });
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindFloat64Array {
        output.push('[');
        for index in parameter.float64_values.len {
            if index > 0 { output.append(", "); }
            output.append(clickhouse_native_float_text(parameter.float64_values[index]));
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindFloat32Array {
        output.push('[');
        for index in parameter.float32_values.len {
            if index > 0 { output.append(", "); }
            output.append(clickhouse_native_float32_text(parameter.float32_values[index]));
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindStringArray {
        output.push('[');
        for index in parameter.string_values.len {
            if index > 0 { output.append(", "); }
            clickhouse_native_append_parameter_string(output, parameter.string_values[index]);
        }
        output.push(']');
    } else if parameter.kind == ClickHouseNativeParameterKindStringMap {
        output.append("map(");
        for index in parameter.map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { clickhouse_native_append_parameter_string(output, entry.value); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindUUIDMap {
        output.append("map(");
        for index in parameter.uuid_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.uuid_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null {
                output.append("NULL");
            } else {
                let uuid, uuid_ok = clickhouse_native_uuid_parameter_text(entry.value);
                if !uuid_ok { return [], false; }
                output.append("toUUID(");
                clickhouse_native_append_parameter_string(output, uuid);
                output.push(')');
            }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindNullableMap {
        output.append("map(");
        for index in parameter.map_entries.len {
            if index > 0 { output.append(", "); }
            clickhouse_native_append_parameter_string(output, parameter.map_entries[index].key);
            output.append(", ");
            if parameter.map_entries[index].is_null {
                output.append("NULL");
            } else {
                clickhouse_native_append_parameter_string(output, parameter.map_entries[index].value);
            }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindInt64Map {
        output.append("map(");
        for index in parameter.int64_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.int64_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { format_int(output, entry.value); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindUInt64Map {
        output.append("map(");
        for index in parameter.uint64_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.uint64_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { format_uint(output, entry.value); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindInt32Map {
        output.append("map(");
        for index in parameter.int32_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.int32_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { format_int(output, entry.value); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindUInt32Map {
        output.append("map(");
        for index in parameter.uint32_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.uint32_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { format_uint(output, entry.value); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindInt8Map {
        output.append("map(");
        for index in parameter.int8_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.int8_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { format_int(output, entry.value); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindUInt8Map {
        output.append("map(");
        for index in parameter.uint8_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.uint8_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { format_uint(output, entry.value); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindInt16Map {
        output.append("map(");
        for index in parameter.int16_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.int16_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { format_int(output, entry.value); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindUInt16Map {
        output.append("map(");
        for index in parameter.uint16_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.uint16_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { format_uint(output, entry.value); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindFloat32Map {
        output.append("map(");
        for index in parameter.float32_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.float32_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { output.append(clickhouse_native_float32_text(entry.value)); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindU64ArrayMap {
        output.append("map(");
        for index in parameter.u64_array_maps.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.u64_array_maps[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            output.push('[');
            for value_index in entry.value.len {
                if value_index > 0 { output.append(", "); }
                format_uint(output, entry.value[value_index]);
            }
            output.push(']');
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindStringArrayMap {
        output.append("map(");
        for index in parameter.string_array_maps.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.string_array_maps[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", [");
            for value_index in entry.value.len {
                if value_index > 0 { output.append(", "); }
                clickhouse_native_append_parameter_string(output, entry.value[value_index]);
            }
            output.push(']');
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindBoolMap {
        output.append("map(");
        for index in parameter.bool_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.bool_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { output.append(if entry.value { "1" } else { "0" }); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindFloat64Map {
        output.append("map(");
        for index in parameter.float64_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.float64_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null { output.append("NULL"); }
            else { output.append(clickhouse_native_float_text(entry.value)); }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindDateTimeUTCMap {
        let scale = parameter.datetime_map_scale;
        if scale != 0 && scale != 3 && scale != 6 && scale != 9 { return [], false; }
        output.append("map(");
        for index in parameter.datetime_map_entries.len {
            if index > 0 { output.append(", "); }
            let entry = parameter.datetime_map_entries[index];
            clickhouse_native_append_parameter_string(output, entry.key);
            output.append(", ");
            if entry.is_null {
                output.append("NULL");
            } else {
                let datetime, datetime_ok = clickhouse_native_datetime_text(
                    entry.unix_seconds, entry.nanoseconds, scale,
                );
                if !datetime_ok { return [], false; }
                if scale == 0 {
                    output.append("toDateTime(");
                    clickhouse_native_append_parameter_string(output, datetime);
                    output.push(')');
                } else {
                    output.append("toDateTime64(");
                    clickhouse_native_append_parameter_string(output, datetime);
                    output.append(", ");
                    format_int(output, scale);
                    output.push(')');
                }
            }
        }
        output.push(')');
    } else if parameter.kind == ClickHouseNativeParameterKindDateMap
        || parameter.kind == ClickHouseNativeParameterKindDate32Map {
        let date32 = parameter.kind == ClickHouseNativeParameterKindDate32Map;
        if !clickhouse_native_date_map_text(output, parameter.map_entries, date32) { return [], false; }
    } else if parameter.kind == ClickHouseNativeParameterKindDateTimeUTCArray {
        output.push('[');
        var array_scale: u8 = 0;
        for index in parameter.datetime_values.len {
            let item = parameter.datetime_values[index];
            let datetime, ok = clickhouse_native_datetime_text(item.unix_seconds, item.nanoseconds, item.scale);
            if !ok || (index > 0 && item.scale != array_scale) { return [], false; }
            if index == 0 { array_scale = item.scale; }
            if index > 0 { output.append(", "); }
            clickhouse_native_append_parameter_string(output, datetime);
        }
        output.push(']');
    }
    else if parameter.kind == ClickHouseNativeParameterKindDateTimeUTC {
        let datetime, ok = clickhouse_native_datetime_text(
            parameter.datetime_seconds, parameter.datetime_nanoseconds, parameter.datetime_scale,
        );
        if !ok { return [], false; }
        output.append(datetime);
    }
    else { return [], false; }
    return output, true;
}

struct ClickHouseNativeColumn {
    name_offset: i64 = 0,
    name_length: i64 = 0,
    type_offset: i64 = 0,
    type_length: i64 = 0,
    kind:        u8  = 0,
}

struct ClickHouseNativeCell {
    kind:           u8  = 0,
    signed_value:   i64 = 0,
    unsigned_value: u64 = 0,
    float_bits:     u64 = 0,
    text_offset:    i64 = 0,
    text_length:    i64 = 0,
}

// ClickHouseNativeInputColumn stores a typed column for a native insert block.
struct ClickHouseNativeInputColumn {
    name:             const u8[:],
    kind:             u8,
    signed_values:    const i64[:] = ClickHouseNativeEmptyInt64Values,
    unsigned_values:  const u64[:] = ClickHouseNativeEmptyUInt64Values,
    int32_values:     const i32[:] = ClickHouseNativeEmptyInt32Values,
    uint32_values:    const u32[:] = ClickHouseNativeEmptyUInt32Values,
    int16_values:     const i16[:] = ClickHouseNativeEmptyInt16Values,
    uint16_values:    const u16[:] = ClickHouseNativeEmptyUInt16Values,
    int8_values:      const i8[:]  = ClickHouseNativeEmptyInt8Values,
    uint8_values:     const u8[:]  = ClickHouseNativeEmptyUInt8Values,
    float32_values:   const f32[:] = ClickHouseNativeEmptyFloat32Values,
    float64_values:   const f64[:] = ClickHouseNativeEmptyFloat64Values,
    date_days:        const u16[:] = ClickHouseNativeEmptyUInt16Values,
    date32_days:      const i32[:] = ClickHouseNativeEmptyInt32Values,
    datetime_seconds: const u32[:] = ClickHouseNativeEmptyUInt32Values,
    datetime64_ticks: const i64[:] = ClickHouseNativeEmptyInt64Values,
    datetime_scale:   u8           = 0,
    const uuid_values: const u8[:][:] = ClickHouseNativeEmptyStringValues,
    ipv4_values: const u32[:] = ClickHouseNativeEmptyUInt32Values,
    const ipv6_values: const u8[:][:] = ClickHouseNativeEmptyStringValues,
    fixed_string_width: u16 = 0,
    const fixed_string_values: const u8[:][:] = ClickHouseNativeEmptyStringValues,
    decimal_precision: u8 = 0,
    decimal_scale:     u8 = 0,
    const decimal_values:       const u8[:][:]    = ClickHouseNativeEmptyStringValues,
    const array_int64_values:   const i64[:][:]   = ClickHouseNativeEmptyInt64ArrayValues,
    const array_string_values:  const u8[:][:][:] = ClickHouseNativeEmptyStringArrayValues,
    const array_uuid_values:    const u8[:][:][:] = ClickHouseNativeEmptyStringArrayValues,
    const array_uint64_values:  const u64[:][:]   = ClickHouseNativeEmptyUInt64ArrayValues,
    const array_bool_values:    const bool[:][:]  = ClickHouseNativeEmptyBoolArrayValues,
    const array_int32_values:   const i32[:][:]   = ClickHouseNativeEmptyInt32ArrayValues,
    const array_uint32_values:  const u32[:][:]   = ClickHouseNativeEmptyUInt32ArrayValues,
    const array_float32_values: const f32[:][:]   = ClickHouseNativeEmptyFloat32ArrayValues,
    const array_float64_values: const f64[:][:]   = ClickHouseNativeEmptyFloat64ArrayValues,
    const array_int8_values:    const i8[:][:]    = ClickHouseNativeEmptyInt8ArrayValues,
    const array_uint8_values:   const u8[:][:]    = ClickHouseNativeEmptyUInt8ArrayValues,
    const array_int16_values:   const i16[:][:]   = ClickHouseNativeEmptyInt16ArrayValues,
    const array_uint16_values:  const u16[:][:]   = ClickHouseNativeEmptyUInt16ArrayValues,
    bool_values: const bool[:] = ClickHouseNativeEmptyBoolValues,
    const string_values: const u8[:][:] = ClickHouseNativeEmptyStringValues,
}

struct ClickHouseNativeTupleField {
    type_offset: i64  = 0,
    type_length: i64  = 0,
    name_offset: i64  = 0,
    name_length: i64  = 0,
    name_quoted: bool = false,
}

struct ClickHouseNativeTupleValue {
    text_offset: i64 = 0,
    text_length: i64 = 0,
}

// ClickHouseNativeResult stores one row-major cell matrix and owned text for
// metadata and String values. Float accessors expose the IEEE bits because
// Goose currently has no supported bit-cast operation for floats.
root struct ClickHouseNativeResult {
    columns:                ClickHouseNativeColumn[>..]     = [],
    cells:                  ClickHouseNativeCell[>..]       = [],
    text:                   u8[>..]                         = [],
    map_json_cells:         ClickHouseNativeCell[>..]       = [],
    map_json_offsets:       u64[>..]                        = [],
    map_json_key_text:      u8[>..]                         = [],
    map_json_key_offsets:   i64[>..]                        = [],
    map_json_key_lengths:   i64[>..]                        = [],
    map_json_null_map:      u8[>..]                         = [],
    tuple_json_text:        u8[>..]                         = [],
    tuple_json_values:      ClickHouseNativeTupleValue[>..] = [],
    tuple_json_field_bases: i64[>..]                        = [],
    tuple_json_null_map:    u8[>..]                         = [],
    rows:                   i64                             = 0,
    server_timezone_utc:    bool                            = false,
    server_timezone:        u8[>..]                         = [],
}

struct ClickHouseNativeTupleMapLevel {
    rows:            u64 = 0,
    entries:         u64 = 0,
    offsets_base:    i64 = 0,
    keys_base:       i64 = 0,
    value_null_base: i64 = -1,
    outer_null_base: i64 = -1,
}

fn clickhouse_native_reset_result(result: ClickHouseNativeResult&) {
    result.columns = [];
    result.cells = [];
    result.text = [];
    result.map_json_cells = [];
    result.map_json_offsets = [];
    result.map_json_key_text = [];
    result.map_json_key_offsets = [];
    result.map_json_key_lengths = [];
    result.map_json_null_map = [];
    result.tuple_json_text = [];
    result.tuple_json_values = [];
    result.tuple_json_field_bases = [];
    result.tuple_json_null_map = [];
    result.rows = 0;
    result.server_timezone_utc = false;
    result.server_timezone.clear();
}

fn clickhouse_native_cell_layout(column_type: const u8[:]) -> u8, i64 {
    let nullable_inner = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_inner.len > 0 { nullable_inner } else { column_type };
    if effective_type == "Int8" || effective_type == "Int16" || effective_type == "Int32" || effective_type == "Int64" {
        return ClickHouseNativeCellSigned, if effective_type == "Int8" { 1 } else if effective_type == "Int16" { 2 } else if effective_type == "Int32" { 4 } else { 8 };
    }
    if effective_type == "UInt8" || effective_type == "UInt16" || effective_type == "UInt32" || effective_type == "UInt64" {
        return ClickHouseNativeCellUnsigned, if effective_type == "UInt8" { 1 } else if effective_type == "UInt16" { 2 } else if effective_type == "UInt32" { 4 } else { 8 };
    }
    if effective_type == "Date" { return ClickHouseNativeCellUnsigned, 2; }
    if effective_type == "Date32" { return ClickHouseNativeCellSigned, 4; }
    if effective_type == "UUID" { return ClickHouseNativeCellUUID, 16; }
    if effective_type == "IPv4" { return ClickHouseNativeCellIPv4, 4; }
    if effective_type == "IPv6" { return ClickHouseNativeCellIPv6, 16; }
    if effective_type == "DateTime" || clickhouse_native_type_parameters(effective_type, "DateTime").len > 0 {
        return ClickHouseNativeCellUnsigned, 4;
    }
    if clickhouse_native_datetime64_scale(effective_type) >= 0 { return ClickHouseNativeCellSigned, 8; }
    let _, decimal_width = clickhouse_native_decimal_layout(effective_type);
    if decimal_width > 0 {
        return if decimal_width > 8 { ClickHouseNativeCellDecimalBig } else { ClickHouseNativeCellSigned }, decimal_width;
    }
    if effective_type == "Bool" { return ClickHouseNativeCellBool, 1; }
    if effective_type == "Float32" { return ClickHouseNativeCellFloat32Bits, 4; }
    if effective_type == "Float64" { return ClickHouseNativeCellFloat64Bits, 8; }
    if effective_type == "String" { return ClickHouseNativeCellString, 0; }
    let fixed_width = clickhouse_native_fixed_string_width(effective_type);
    if fixed_width > 0 { return ClickHouseNativeCellString, fixed_width; }
    if clickhouse_native_array_json_element_type(effective_type).len > 0 { return ClickHouseNativeCellJson, 0; }
    let _, array_map_supported = clickhouse_native_array_map_json_type(effective_type);
    if array_map_supported { return ClickHouseNativeCellJson, 0; }
    let _, _, array_tuple_supported = clickhouse_native_array_tuple_json_type(effective_type);
    if array_tuple_supported && clickhouse_native_nested_json_type_supported(effective_type, 0) {
        return ClickHouseNativeCellJson, 0;
    }
    let _, _, tuple_supported = clickhouse_native_tuple_json_fields(effective_type);
    if tuple_supported { return ClickHouseNativeCellJson, 0; }
    let map_key_type, map_value_type = clickhouse_native_map_json_types(effective_type);
    if map_key_type.len > 0 && map_value_type.len > 0 { return ClickHouseNativeCellJson, 0; }
    return 0, 0;
}

// clickhouse_native_decimal_layout returns a fixed-width signed coefficient
// layout and decimal scale for ClickHouse's Decimal32/64/128/256 family.
fn clickhouse_native_decimal_layout(column_type: const u8[:]) -> i64, i64 {
    let decimal32 = clickhouse_native_type_parameters(column_type, "Decimal32");
    if decimal32.len > 0 {
        let scale, valid = parse_int(S::Trim(decimal32));
        if valid && scale >= 0 && scale <= 9 { return scale, 4; }
        return -1, 0;
    }

    let decimal64 = clickhouse_native_type_parameters(column_type, "Decimal64");
    if decimal64.len > 0 {
        let scale, valid = parse_int(S::Trim(decimal64));
        if valid && scale >= 0 && scale <= 18 { return scale, 8; }
        return -1, 0;
    }

    let decimal128 = clickhouse_native_type_parameters(column_type, "Decimal128");
    if decimal128.len > 0 {
        let scale, valid = parse_int(S::Trim(decimal128));
        if valid && scale >= 0 && scale <= 38 { return scale, 16; }
        return -1, 0;
    }

    let decimal256 = clickhouse_native_type_parameters(column_type, "Decimal256");
    if decimal256.len > 0 {
        let scale, valid = parse_int(S::Trim(decimal256));
        if valid && scale >= 0 && scale <= 76 { return scale, 32; }
        return -1, 0;
    }

    let parameters = clickhouse_native_type_parameters(column_type, "Decimal");
    if parameters.len == 0 { return -1, 0; }
    let comma = find(parameters, ",");
    if comma <= 0 || comma + 1 >= parameters.len { return -1, 0; }
    let precision, precision_ok = parse_int(S::Trim(parameters[..comma]));
    let scale, scale_ok = parse_int(S::Trim(parameters[comma + 1..]));
    if !precision_ok || !scale_ok || precision < 1 || precision > 76 || scale < 0 || scale > precision {
        return -1, 0;
    }
    if precision <= 9 { return scale, 4; }
    if precision <= 18 { return scale, 8; }
    if precision <= 38 { return scale, 16; }
    return scale, 32;
}

fn clickhouse_native_type_parameters(column_type: const u8[:], type_name: const u8[:]) -> const u8[:] {
    if column_type.len <= type_name.len + 2 || find(column_type, type_name) != 0 { return ""; }
    if column_type[type_name.len] != '(' || column_type[column_type.len - 1] != ')' { return ""; }
    return column_type[type_name.len + 1..column_type.len - 1];
}

fn clickhouse_native_trim_bounds(value: const u8[:], initial_start: i64, initial_end: i64) -> i64, i64 {
    var start = initial_start;
    var end = initial_end;
    while start < end && value[start] == ' ' { start++; }
    while end > start && value[end - 1] == ' ' { end--; }
    return start, end;
}

fn clickhouse_native_tuple_identifier(value: const u8[:]) -> bool {
    if value.len == 0 { return false; }
    for i in value.len {
        let ch = value[i];
        let letter = (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z');
        let digit = ch >= '0' && ch <= '9';
        if !(letter || ch == '_' || (i > 0 && digit)) { return false; }
    }
    return true;
}

recursive fn clickhouse_native_nested_json_type_supported(column_type: const u8[:], depth: i64) -> bool {
    if depth > ClickHouseNativeMaxTypeDepth { return false; }
    let nullable_inner = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_inner.len > 0 { nullable_inner } else { column_type };
    let _, _, array_supported = clickhouse_native_array_json_type(effective_type);
    if clickhouse_native_array_json_scalar_type(effective_type) || array_supported { return true; }
    let _, array_map_supported = clickhouse_native_array_map_json_type(effective_type);
    if array_map_supported { return true; }
    let array_tuple_type, _, array_tuple_supported = clickhouse_native_array_tuple_json_type(effective_type);
    var tuple_parameters: const u8[:] = clickhouse_native_type_parameters(effective_type, "Tuple");
    let tuple_depth = depth;
    if tuple_parameters.len == 0 && array_tuple_supported {
        let nullable_tuple = clickhouse_native_type_parameters(array_tuple_type, "Nullable");
        let effective_tuple = if nullable_tuple.len > 0 { nullable_tuple } else { array_tuple_type };
        tuple_parameters = clickhouse_native_type_parameters(effective_tuple, "Tuple");
    }
    if tuple_parameters.len > 0 {
        if tuple_depth >= ClickHouseNativeMaxTypeDepth { return false; }
        var start:       i64  = 0;
        var nesting:     i64  = 0;
        var cursor:      i64  = 0;
        var named:       bool = false;
        var named_known: bool = false;
        while cursor < tuple_parameters.len {
            if tuple_parameters[cursor] == '(' { nesting++; }
            else if tuple_parameters[cursor] == ')' {
                nesting--;
                if nesting < 0 { return false; }
            } else if tuple_parameters[cursor] == ',' && nesting == 0 {
                let _, field_named, field_ok = clickhouse_native_tuple_field_segment(
                    tuple_parameters, start, cursor, tuple_depth + 1,
                );
                if !field_ok || (named_known && field_named != named) { return false; }
                named = if named_known { named } else { field_named };
                named_known = true;
                start = cursor + 1;
            }
            cursor++;
        }
        if nesting != 0 { return false; }
        let _, field_named, field_ok = clickhouse_native_tuple_field_segment(
            tuple_parameters, start, tuple_parameters.len, tuple_depth + 1,
        );
        return field_ok && (!named_known || field_named == named);
    }

    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(effective_type);
    if key_start < 0 || !clickhouse_native_map_json_key_supported(effective_type[key_start..key_end]) {
        return false;
    }
    let value_type = effective_type[value_start..value_end];
    let nullable_value = clickhouse_native_type_parameters(value_type, "Nullable");
    let effective_value = if nullable_value.len > 0 { nullable_value } else { value_type };
    let _, _, array_value_supported = clickhouse_native_array_json_type(effective_value);
    return clickhouse_native_array_json_scalar_type(effective_value)
        || array_value_supported || clickhouse_native_tuple_map_fields_supported(effective_value)
        || clickhouse_native_tuple_map_nested_supported(effective_type, depth);
}

recursive fn clickhouse_native_tuple_field_segment(
    parameters: const u8[:], initial_start: i64, initial_end: i64, depth: i64,
) -> ClickHouseNativeTupleField, bool, bool {
    let start, end = clickhouse_native_trim_bounds(parameters, initial_start, initial_end);
    if start >= end { return ClickHouseNativeTupleField { .. }, false, false; }

    var nesting:   i64 = 0;
    var delimiter: i64 = -1;
    var cursor = start;
    while cursor < end {
        if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return ClickHouseNativeTupleField { .. }, false, false; }
        } else if parameters[cursor] == ' ' && nesting == 0 {
            delimiter = cursor;
            break;
        }
        cursor++;
    }
    if nesting != 0 { return ClickHouseNativeTupleField { .. }, false, false; }

    var type_start = start;
    var name_start:  i64 = -1;
    var name_length: i64 = 0;
    var name_quoted = false;
    if delimiter >= 0 {
        let _, name_end = clickhouse_native_trim_bounds(parameters, start, delimiter);
        let name = parameters[start..name_end];
        name_quoted = name.len >= 2 && name[0] == '`' && name[name.len - 1] == '`';
        if name_end <= start || (name_quoted && name.len <= 2)
            || (!name_quoted && !clickhouse_native_tuple_identifier(name)) {
            return ClickHouseNativeTupleField { .. }, false, false;
        }
        type_start = delimiter + 1;
        while type_start < end && parameters[type_start] == ' ' { type_start++; }
        if type_start >= end { return ClickHouseNativeTupleField { .. }, false, false; }
        name_start = start;
        name_length = name_end - start;
    }
    let field_type = parameters[type_start..end];
    let _, _, array_tuple_field = clickhouse_native_array_tuple_json_type(field_type);
    if array_tuple_field && !clickhouse_native_array_tuple_fields_supported(field_type) {
        return ClickHouseNativeTupleField { .. }, false, false;
    }
    if !clickhouse_native_nested_json_type_supported(field_type, depth) {
        return ClickHouseNativeTupleField { .. }, false, false;
    }
    return ClickHouseNativeTupleField {
        type_offset: type_start,
        type_length: end - type_start,
        name_offset: name_start,
        name_length: name_length,
        name_quoted: name_quoted,
    }, delimiter >= 0, true;
}

fn clickhouse_native_tuple_json_fields(
    column_type: const u8[:],
) -> ClickHouseNativeTupleField[>..], bool, bool {
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let parameters = clickhouse_native_type_parameters(effective_type, "Tuple");
    if parameters.len == 0 { return [], false, false; }

    var fields:  ClickHouseNativeTupleField[>..] = [];
    var start:   i64                             = 0;
    var nesting: i64                             = 0;
    var cursor:  i64                             = 0;
    var named = false;
    var named_known = false;
    while cursor < parameters.len {
        if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return [], false, false; }
        } else if parameters[cursor] == ',' && nesting == 0 {
            let field, field_named, field_ok = clickhouse_native_tuple_field_segment(parameters, start, cursor, 0);
            if !field_ok || (named_known && field_named != named) { return [], false, false; }
            named = if named_known { named } else { field_named };
            named_known = true;
            fields.push(field);
            start = cursor + 1;
        }
        cursor++;
    }
    if nesting != 0 { return [], false, false; }
    let field, field_named, field_ok = clickhouse_native_tuple_field_segment(parameters, start, parameters.len, 0);
    if !field_ok || (named_known && field_named != named) { return [], false, false; }
    named = if named_known { named } else { field_named };
    fields.push(field);
    return fields, named, true;
}

fn clickhouse_native_tuple_json_field_count(column_type: const u8[:]) -> i64, bool, bool {
    let fields, named, supported = clickhouse_native_tuple_json_fields(column_type);
    return fields.len, named, supported;
}

fn clickhouse_native_tuple_json_field_at(
    column_type: const u8[:], index: i64,
) -> ClickHouseNativeTupleField, bool, bool {
    let fields, named, supported = clickhouse_native_tuple_json_fields(column_type);
    if !supported || index < 0 || index >= fields.len {
        return ClickHouseNativeTupleField { .. }, named, false;
    }
    return fields[index], named, true;
}

fn clickhouse_native_tuple_name(parameters: const u8[:], field: ClickHouseNativeTupleField) -> u8[>..] {
    let encoded_name = parameters[field.name_offset..field.name_offset + field.name_length];
    var name: u8[>..] = [];
    if !field.name_quoted {
        name.append(encoded_name);
        return name;
    }
    var cursor: i64 = 1;
    let end = encoded_name.len - 1;
    while cursor < end {
        if encoded_name[cursor] == '\\' && cursor + 1 < end
            && (encoded_name[cursor + 1] == '\\' || encoded_name[cursor + 1] == '`') {
            name.push(encoded_name[cursor + 1]);
            cursor += 2;
        } else {
            name.push(encoded_name[cursor]);
            cursor++;
        }
    }
    return name;
}

fn clickhouse_native_array_json_type(column_type: const u8[:]) -> const u8[:], i64, bool {
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    var element_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    var depth = 0;
    while depth < ClickHouseNativeMaxArrayDepth {
        let nested_type = clickhouse_native_type_parameters(element_type, "Array");
        if nested_type.len == 0 { break; }
        element_type = nested_type;
        depth++;
    }
    if depth == 0 || clickhouse_native_type_parameters(element_type, "Array").len > 0
        || !clickhouse_native_array_json_scalar_type(element_type) { return "", 0, false; }
    return element_type, depth, true;
}

fn clickhouse_native_array_tuple_json_type(column_type: const u8[:]) -> const u8[:], i64, bool {
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    var element_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    var depth = 0;
    while depth < ClickHouseNativeMaxArrayDepth {
        let nested_type = clickhouse_native_type_parameters(element_type, "Array");
        if nested_type.len == 0 { break; }
        element_type = nested_type;
        depth++;
    }
    if depth == 0 || clickhouse_native_type_parameters(element_type, "Array").len > 0 { return "", 0, false; }
    let nullable_element = clickhouse_native_type_parameters(element_type, "Nullable");
    let effective_element = if nullable_element.len > 0 { nullable_element } else { element_type };
    if clickhouse_native_type_parameters(effective_element, "Tuple").len == 0 { return "", 0, false; }
    return element_type, depth, true;
}

fn clickhouse_native_tuple_scalar_array_field_segment(
    parameters: const u8[:], initial_start: i64, initial_end: i64,
) -> ClickHouseNativeTupleField, bool, bool {
    let start, end = clickhouse_native_trim_bounds(parameters, initial_start, initial_end);
    if start >= end { return ClickHouseNativeTupleField { .. }, false, false; }
    var nesting:   i64 = 0;
    var delimiter: i64 = -1;
    var cursor = start;
    while cursor < end {
        if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return ClickHouseNativeTupleField { .. }, false, false; }
        } else if parameters[cursor] == ' ' && nesting == 0 {
            delimiter = cursor;
            break;
        }
        cursor++;
    }
    if nesting != 0 { return ClickHouseNativeTupleField { .. }, false, false; }

    var type_start = start;
    var name_start:  i64  = 0;
    var name_length: i64  = 0;
    var name_quoted: bool = false;
    let named = delimiter >= 0;
    if named {
        let _, name_end = clickhouse_native_trim_bounds(parameters, start, delimiter);
        let name = parameters[start..name_end];
        name_quoted = name.len >= 2 && name[0] == '`' && name[name.len - 1] == '`';
        if name_end <= start || (name_quoted && name.len <= 2)
            || (!name_quoted && !clickhouse_native_tuple_identifier(name)) {
            return ClickHouseNativeTupleField { .. }, false, false;
        }
        name_start = start;
        name_length = name_end - start;
        type_start = delimiter + 1;
        while type_start < end && parameters[type_start] == ' ' { type_start++; }
        if type_start >= end { return ClickHouseNativeTupleField { .. }, false, false; }
    }
    let field_type = parameters[type_start..end];
    let _, _, array_supported = clickhouse_native_array_json_type(field_type);
    if !clickhouse_native_array_json_scalar_type(field_type) && !array_supported {
        return ClickHouseNativeTupleField { .. }, named, false;
    }
    return ClickHouseNativeTupleField {
        type_offset: type_start, type_length: end - type_start,
        name_offset: name_start, name_length: name_length, name_quoted: name_quoted,
    }, named, true;
}

fn clickhouse_native_tuple_scalar_array_fields(
    column_type: const u8[:],
) -> ClickHouseNativeTupleField[>..], bool, bool {
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let tuple_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let parameters = clickhouse_native_type_parameters(tuple_type, "Tuple");
    if parameters.len == 0 { return [], false, false; }

    var fields:  ClickHouseNativeTupleField[>..] = [];
    var start:   i64                             = 0;
    var nesting: i64                             = 0;
    var cursor:  i64                             = 0;
    var named = false;
    var named_known = false;
    while cursor < parameters.len {
        if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return [], false, false; }
        } else if parameters[cursor] == ',' && nesting == 0 {
            let field, field_named, field_ok = clickhouse_native_tuple_scalar_array_field_segment(
                parameters, start, cursor,
            );
            if !field_ok || (named_known && field_named != named) { return [], false, false; }
            named = if named_known { named } else { field_named };
            named_known = true;
            fields.push(field);
            start = cursor + 1;
        }
        cursor++;
    }
    if nesting != 0 { return [], false, false; }
    let field, field_named, field_ok = clickhouse_native_tuple_scalar_array_field_segment(
        parameters, start, parameters.len,
    );
    if !field_ok || (named_known && field_named != named) { return [], false, false; }
    named = if named_known { named } else { field_named };
    fields.push(field);
    return fields, named, true;
}

fn clickhouse_native_array_tuple_scalar_array_leaf_supported(column_type: const u8[:]) -> bool {
    let tuple_type, _, supported = clickhouse_native_array_tuple_json_type(column_type);
    if !supported { return false; }
    let _, _, fields_supported = clickhouse_native_tuple_scalar_array_fields(tuple_type);
    return fields_supported;
}

// One nested Array(Tuple(...)) layer is supported when its own fields are
// scalar/scalar-array values or Array(Tuple(...)) scalar leaves. This bounded
// shape can be decoded without recursive calls while growable scratch is live.
fn clickhouse_native_array_tuple_nested_leaf_supported(column_type: const u8[:]) -> bool {
    let tuple_type, _, supported = clickhouse_native_array_tuple_json_type(column_type);
    if !supported { return false; }
    let nullable_tuple = clickhouse_native_type_parameters(tuple_type, "Nullable");
    let effective_tuple = if nullable_tuple.len > 0 { nullable_tuple } else { tuple_type };
    let parameters = clickhouse_native_type_parameters(effective_tuple, "Tuple");
    if parameters.len == 0 { return false; }
    var start:       i64 = 0;
    var nesting:     i64 = 0;
    var cursor:      i64 = 0;
    var field_count: i64 = 0;
    while cursor <= parameters.len {
        if cursor == parameters.len || (parameters[cursor] == ',' && nesting == 0) {
            let field_type, type_ok = clickhouse_native_tuple_field_type_segment(parameters, start, cursor);
            if !type_ok { return false; }
            let _, _, array_supported = clickhouse_native_array_json_type(field_type);
            if !clickhouse_native_array_json_scalar_type(field_type) && !array_supported
                && !clickhouse_native_array_tuple_scalar_array_leaf_supported(field_type) { return false; }
            field_count++;
            start = cursor + 1;
        } else if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return false; }
        }
        cursor++;
    }
    return field_count > 0 && nesting == 0;
}

fn clickhouse_native_array_tuple_two_nested_leaf_supported(column_type: const u8[:]) -> bool {
    let tuple_type, _, supported = clickhouse_native_array_tuple_json_type(column_type);
    if !supported { return false; }
    let nullable_tuple = clickhouse_native_type_parameters(tuple_type, "Nullable");
    let effective_tuple = if nullable_tuple.len > 0 { nullable_tuple } else { tuple_type };
    let parameters = clickhouse_native_type_parameters(effective_tuple, "Tuple");
    if parameters.len == 0 { return false; }
    var start:       i64 = 0;
    var nesting:     i64 = 0;
    var cursor:      i64 = 0;
    var field_count: i64 = 0;
    while cursor <= parameters.len {
        if cursor == parameters.len || (parameters[cursor] == ',' && nesting == 0) {
            let field_type, type_ok = clickhouse_native_tuple_field_type_segment(parameters, start, cursor);
            if !type_ok { return false; }
            let _, _, array_supported = clickhouse_native_array_json_type(field_type);
            if !clickhouse_native_array_json_scalar_type(field_type) && !array_supported
                && !clickhouse_native_array_tuple_scalar_array_leaf_supported(field_type)
                && !clickhouse_native_array_tuple_nested_leaf_supported(field_type) { return false; }
            field_count++;
            start = cursor + 1;
        } else if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return false; }
        }
        cursor++;
    }
    return field_count > 0 && nesting == 0;
}

recursive fn clickhouse_native_array_tuple_scalar_nested_tuple_supported(
    column_type: const u8[:], depth: i64,
) -> bool {
    if depth >= ClickHouseNativeMaxTypeDepth { return false; }
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let parameters = clickhouse_native_type_parameters(effective_type, "Tuple");
    if parameters.len == 0 { return false; }
    var start:       i64 = 0;
    var nesting:     i64 = 0;
    var cursor:      i64 = 0;
    var field_count: i64 = 0;
    while cursor <= parameters.len {
        if cursor == parameters.len || (parameters[cursor] == ',' && nesting == 0) {
            let field_type, type_ok = clickhouse_native_tuple_field_type_segment(parameters, start, cursor);
            if !type_ok { return false; }
            let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
            let effective_field = if nullable_field.len > 0 { nullable_field } else { field_type };
            let _, _, array_supported = clickhouse_native_array_json_type(effective_field);
            let array_tuple_supported = clickhouse_native_array_tuple_scalar_array_leaf_supported(effective_field);
            let array_tuple_nested_leaf_supported = clickhouse_native_array_tuple_nested_leaf_supported(effective_field);
            let map_chain_supported = clickhouse_native_array_tuple_map_chain_field_supported(
                effective_field, depth + 1,
            );
            if clickhouse_native_type_parameters(effective_field, "Tuple").len > 0 {
                if !clickhouse_native_array_tuple_scalar_nested_tuple_supported(effective_field, depth + 1) {
                    return false;
                }
            } else if !clickhouse_native_array_json_scalar_type(effective_field)
                && !array_supported
                && !array_tuple_supported
                && !array_tuple_nested_leaf_supported
                && !clickhouse_native_array_tuple_map_field_supported(effective_field)
                && !map_chain_supported {
                return false;
            }
            field_count++;
            start = cursor + 1;
        } else if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return false; }
        }
        cursor++;
    }
    return field_count > 0 && nesting == 0;
}

fn clickhouse_native_array_tuple_map_field_supported(column_type: const u8[:]) -> bool {
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 || !clickhouse_native_map_json_key_supported(column_type[key_start..key_end]) {
        return false;
    }
    let nullable_value = clickhouse_native_type_parameters(column_type[value_start..value_end], "Nullable");
    let value_type = if nullable_value.len > 0 { nullable_value } else { column_type[value_start..value_end] };
    let _, _, array_value_supported = clickhouse_native_array_json_type(value_type);
    return clickhouse_native_array_json_scalar_type(value_type) || array_value_supported;
}

fn clickhouse_native_array_tuple_map_chain_field_supported(
    column_type: const u8[:], depth: i64,
) -> bool {
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 || !clickhouse_native_map_json_key_supported(column_type[key_start..key_end]) {
        return false;
    }
    let raw_value_type = column_type[value_start..value_end];
    let nullable_value = clickhouse_native_type_parameters(raw_value_type, "Nullable");
    let value_type = if nullable_value.len > 0 { nullable_value } else { raw_value_type };
    let nested_key_start, _, _, _ = clickhouse_native_map_json_layout(value_type);
    return nested_key_start >= 0 && clickhouse_native_tuple_map_nested_supported(column_type, depth);
}

fn clickhouse_native_map_scalar_field_supported(column_type: const u8[:]) -> bool {
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(effective_type);
    if key_start < 0 || !clickhouse_native_map_json_key_supported(effective_type[key_start..key_end]) {
        return false;
    }
    let value_type = effective_type[value_start..value_end];
    return clickhouse_native_array_json_scalar_type(value_type);
}

fn clickhouse_native_array_tuple_field_segment(
    parameters: const u8[:], initial_start: i64, initial_end: i64,
) -> ClickHouseNativeTupleField, bool, bool {
    let start, end = clickhouse_native_trim_bounds(parameters, initial_start, initial_end);
    if start >= end { return ClickHouseNativeTupleField { .. }, false, false; }
    var nesting:   i64 = 0;
    var delimiter: i64 = -1;
    var cursor = start;
    while cursor < end {
        if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return ClickHouseNativeTupleField { .. }, false, false; }
        } else if parameters[cursor] == ' ' && nesting == 0 {
            delimiter = cursor;
            break;
        }
        cursor++;
    }
    if nesting != 0 { return ClickHouseNativeTupleField { .. }, false, false; }

    var type_start:  i64 = start;
    var name_start:  i64 = 0;
    var name_length: i64 = 0;
    var name_quoted = false;
    let named = delimiter >= 0;
    if named {
        let _, name_end = clickhouse_native_trim_bounds(parameters, start, delimiter);
        let name = parameters[start..name_end];
        name_quoted = name.len >= 2 && name[0] == '`' && name[name.len - 1] == '`';
        if name_end <= start || (name_quoted && name.len <= 2)
            || (!name_quoted && !clickhouse_native_tuple_identifier(name)) {
            return ClickHouseNativeTupleField { .. }, false, false;
        }
        name_start = start;
        name_length = name_end - start;
        type_start = delimiter + 1;
        while type_start < end && parameters[type_start] == ' ' { type_start++; }
        if type_start >= end { return ClickHouseNativeTupleField { .. }, false, false; }
    }
    let field_type = parameters[type_start..end];
    let scalar_type = clickhouse_native_array_json_scalar_type(field_type);
    let _, _, array_supported = clickhouse_native_array_json_type(field_type);
    let array_tuple_supported = clickhouse_native_array_tuple_scalar_array_leaf_supported(field_type);
    let array_tuple_nested_leaf_supported = clickhouse_native_array_tuple_nested_leaf_supported(field_type);
    let array_tuple_two_nested_leaf_supported = clickhouse_native_array_tuple_two_nested_leaf_supported(field_type);
    let nested_tuple_supported = clickhouse_native_type_parameters(field_type, "Tuple").len > 0
        && clickhouse_native_array_tuple_scalar_nested_tuple_supported(field_type, 0);
    let nested_map_supported = clickhouse_native_array_tuple_map_field_supported(field_type);
    if !scalar_type && !array_supported && !array_tuple_supported && !array_tuple_nested_leaf_supported
        && !array_tuple_two_nested_leaf_supported
        && !nested_tuple_supported && !nested_map_supported {
        return ClickHouseNativeTupleField { .. }, named, false;
    }
    return ClickHouseNativeTupleField {
        type_offset: type_start, type_length: end - type_start,
        name_offset: name_start, name_length: name_length, name_quoted: name_quoted,
    }, named, true;
}

fn clickhouse_native_array_tuple_supported_fields(
    column_type: const u8[:],
) -> ClickHouseNativeTupleField[>..], bool, bool {
    let tuple_type, _, supported = clickhouse_native_array_tuple_json_type(column_type);
    if !supported { return [], false, false; }
    let nullable_tuple = clickhouse_native_type_parameters(tuple_type, "Nullable");
    let effective_tuple = if nullable_tuple.len > 0 { nullable_tuple } else { tuple_type };
    let parameters = clickhouse_native_type_parameters(effective_tuple, "Tuple");
    if parameters.len == 0 { return [], false, false; }

    var fields:  ClickHouseNativeTupleField[>..] = [];
    var start:   i64                             = 0;
    var nesting: i64                             = 0;
    var cursor:  i64                             = 0;
    var named = false;
    var named_known = false;
    while cursor < parameters.len {
        if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return [], false, false; }
        } else if parameters[cursor] == ',' && nesting == 0 {
            let field, field_named, field_ok = clickhouse_native_array_tuple_field_segment(
                parameters, start, cursor,
            );
            if !field_ok || (named_known && field_named != named) { return [], false, false; }
            named = if named_known { named } else { field_named };
            named_known = true;
            fields.push(field);
            start = cursor + 1;
        }
        cursor++;
    }
    if nesting != 0 { return [], false, false; }
    let field, field_named, field_ok = clickhouse_native_array_tuple_field_segment(
        parameters, start, parameters.len,
    );
    if !field_ok || (named_known && field_named != named) { return [], false, false; }
    named = if named_known { named } else { field_named };
    fields.push(field);
    return fields, named, true;
}

fn clickhouse_native_array_map_json_type(column_type: const u8[:]) -> const u8[:], bool {
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let raw_map_type = clickhouse_native_type_parameters(effective_type, "Array");
    if raw_map_type.len == 0 || clickhouse_native_type_parameters(raw_map_type, "Array").len > 0 {
        return "", false;
    }
    let nullable_map = clickhouse_native_type_parameters(raw_map_type, "Nullable");
    let map_type = if nullable_map.len > 0 { nullable_map } else { raw_map_type };
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(map_type);
    if key_start < 0 || !clickhouse_native_map_json_key_supported(map_type[key_start..key_end]) {
        return "", false;
    }
    let raw_value_type = map_type[value_start..value_end];
    let nullable_value = clickhouse_native_type_parameters(raw_value_type, "Nullable");
    let value_type = if nullable_value.len > 0 { nullable_value } else { raw_value_type };
    let _, _, array_supported = clickhouse_native_array_json_type(value_type);
    let _, _, array_tuple_supported = clickhouse_native_array_tuple_supported_fields(value_type);
    if clickhouse_native_array_json_scalar_type(value_type) || array_supported {
        return map_type, true;
    }
    if array_tuple_supported {
        return map_type, true;
    }
    if clickhouse_native_tuple_map_nested_supported(value_type, 0) {
        return map_type, true;
    }
    if clickhouse_native_tuple_map_fields_supported(value_type) {
        return map_type, true;
    }
    return "", false;
}

fn clickhouse_native_array_tuple_fields_supported(column_type: const u8[:]) -> bool {
    let _, _, direct_fields_supported = clickhouse_native_array_tuple_supported_fields(column_type);
    if direct_fields_supported { return true; }
    let tuple_type, _, supported = clickhouse_native_array_tuple_json_type(column_type);
    if !supported { return false; }
    let nullable_tuple = clickhouse_native_type_parameters(tuple_type, "Nullable");
    let effective_tuple = if nullable_tuple.len > 0 { nullable_tuple } else { tuple_type };
    let tuple_parameters = clickhouse_native_type_parameters(effective_tuple, "Tuple");
    if tuple_parameters.len == 0 { return false; }
    var start:   i64 = 0;
    var nesting: i64 = 0;
    var cursor:  i64 = 0;
    while cursor < tuple_parameters.len {
        if tuple_parameters[cursor] == '(' { nesting++; }
        else if tuple_parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return false; }
        } else if tuple_parameters[cursor] == ',' && nesting == 0 {
            if !clickhouse_native_array_tuple_member_supported(tuple_parameters, start, cursor) {
                return false;
            }
            start = cursor + 1;
        }
        cursor++;
    }
    if nesting != 0 { return false; }
    return clickhouse_native_array_tuple_member_supported(
        tuple_parameters, start, tuple_parameters.len,
    );
}

recursive fn clickhouse_native_array_tuple_nested_tuple_supported(
    column_type: const u8[:], depth: i64,
) -> bool {
    if depth >= ClickHouseNativeMaxTypeDepth { return false; }
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let parameters = clickhouse_native_type_parameters(effective_type, "Tuple");
    if parameters.len == 0 { return false; }
    var start:   i64 = 0;
    var nesting: i64 = 0;
    var cursor:  i64 = 0;
    while cursor < parameters.len {
        if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return false; }
        } else if parameters[cursor] == ',' && nesting == 0 {
            if !clickhouse_native_array_tuple_nested_tuple_member_supported(
                parameters, start, cursor, depth + 1,
            ) { return false; }
            start = cursor + 1;
        }
        cursor++;
    }
    return nesting == 0 && clickhouse_native_array_tuple_nested_tuple_member_supported(
        parameters, start, parameters.len, depth + 1,
    );
}

fn clickhouse_native_array_tuple_nested_tuple_member_supported(
    parameters: const u8[:], initial_start: i64, initial_end: i64, depth: i64,
) -> bool {
    if clickhouse_native_array_tuple_map_segment_supported(parameters, initial_start, initial_end) {
        return true;
    }
    let field_type, type_ok = clickhouse_native_tuple_field_type_segment(
        parameters, initial_start, initial_end,
    );
    if !type_ok { return false; }
    let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
    let effective_field = if nullable_field.len > 0 { nullable_field } else { field_type };
    return clickhouse_native_type_parameters(effective_field, "Tuple").len > 0
        && clickhouse_native_array_tuple_nested_tuple_supported(effective_field, depth);
}

fn clickhouse_native_array_tuple_member_supported(
    parameters: const u8[:], initial_start: i64, initial_end: i64,
) -> bool {
    if clickhouse_native_array_tuple_map_segment_supported(parameters, initial_start, initial_end) {
        return true;
    }
    let field_type, type_ok = clickhouse_native_tuple_field_type_segment(
        parameters, initial_start, initial_end,
    );
    if !type_ok { return false; }
    let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
    let effective_field = if nullable_field.len > 0 { nullable_field } else { field_type };
    return (clickhouse_native_type_parameters(effective_field, "Tuple").len > 0
        && clickhouse_native_array_tuple_nested_tuple_supported(effective_field, 0))
        || clickhouse_native_array_tuple_nested_leaf_supported(effective_field)
        || clickhouse_native_array_tuple_two_nested_leaf_supported(effective_field);
}

fn clickhouse_native_tuple_field_type_segment(
    parameters: const u8[:], initial_start: i64, initial_end: i64,
) -> const u8[:], bool {
    let start, end = clickhouse_native_trim_bounds(parameters, initial_start, initial_end);
    if start >= end { return "", false; }
    var nesting:   i64 = 0;
    var delimiter: i64 = -1;
    var cursor = start;
    while cursor < end {
        if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return "", false; }
        } else if parameters[cursor] == ' ' && nesting == 0 {
            delimiter = cursor;
            break;
        }
        cursor++;
    }
    if nesting != 0 { return "", false; }
    var type_start = start;
    if delimiter >= 0 {
        let _, name_end = clickhouse_native_trim_bounds(parameters, start, delimiter);
        let name = parameters[start..name_end];
        let quoted = name.len >= 2 && name[0] == '`' && name[name.len - 1] == '`';
        if name_end <= start || (quoted && name.len <= 2) || (!quoted && !clickhouse_native_tuple_identifier(name)) {
            return "", false;
        }
        type_start = delimiter + 1;
        while type_start < end && parameters[type_start] == ' ' { type_start++; }
    }
    if type_start >= end { return "", false; }
    return parameters[type_start..end], true;
}

fn clickhouse_native_tuple_segment_scalar_or_array(
    parameters: const u8[:], initial_start: i64, initial_end: i64,
) -> bool {
    let start, end = clickhouse_native_trim_bounds(parameters, initial_start, initial_end);
    if start >= end { return false; }
    var nesting:   i64 = 0;
    var delimiter: i64 = -1;
    var cursor = start;
    while cursor < end {
        if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return false; }
        } else if parameters[cursor] == ' ' && nesting == 0 {
            delimiter = cursor;
            break;
        }
        cursor++;
    }
    if nesting != 0 { return false; }
    var type_start = start;
    if delimiter >= 0 {
        type_start = delimiter + 1;
        while type_start < end && parameters[type_start] == ' ' { type_start++; }
    }
    if type_start >= end { return false; }
    let field_type = parameters[type_start..end];
    let _, _, array_supported = clickhouse_native_array_json_type(field_type);
    return clickhouse_native_array_json_scalar_type(field_type) || array_supported;
}

fn clickhouse_native_tuple_map_nested_supported(column_type: const u8[:], depth: i64) -> bool {
    var current_type: const u8[:] = column_type;
    for map_depth in ClickHouseNativeMaxTypeDepth {
        let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(current_type);
        if key_start < 0 || depth + map_depth + 2 > ClickHouseNativeMaxTypeDepth
            || !clickhouse_native_map_json_key_supported(current_type[key_start..key_end]) { return false; }
        let raw_value_type = current_type[value_start..value_end];
        let nullable_value = clickhouse_native_type_parameters(raw_value_type, "Nullable");
        let value_type = if nullable_value.len > 0 { nullable_value } else { raw_value_type };
        let _, _, array_supported = clickhouse_native_array_json_type(value_type);
        if clickhouse_native_array_json_scalar_type(value_type) || array_supported { return true; }
        let nested_key_start, _, _, _ = clickhouse_native_map_json_layout(value_type);
        if nested_key_start < 0 { return false; }
        current_type = value_type;
    }
    return false;
}

fn clickhouse_native_array_tuple_map_supported(column_type: const u8[:]) -> bool {
    if clickhouse_native_tuple_map_nested_supported(column_type, 0) { return true; }
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 || !clickhouse_native_map_json_key_supported(column_type[key_start..key_end]) {
        return false;
    }
    let raw_value_type = column_type[value_start..value_end];
    let nullable_value = clickhouse_native_type_parameters(raw_value_type, "Nullable");
    let tuple_type = if nullable_value.len > 0 { nullable_value } else { raw_value_type };
    return clickhouse_native_tuple_map_fields_supported(tuple_type);
}

fn clickhouse_native_tuple_map_segment_supported(
    parameters: const u8[:], initial_start: i64, initial_end: i64,
) -> bool {
    if clickhouse_native_tuple_segment_scalar_or_array(parameters, initial_start, initial_end) {
        return true;
    }
    let start, end = clickhouse_native_trim_bounds(parameters, initial_start, initial_end);
    if start >= end { return false; }
    var nesting:   i64 = 0;
    var delimiter: i64 = -1;
    var cursor = start;
    while cursor < end {
        if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return false; }
        } else if parameters[cursor] == ' ' && nesting == 0 {
            delimiter = cursor;
            break;
        }
        cursor++;
    }
    if nesting != 0 { return false; }
    var type_start = start;
    if delimiter >= 0 {
        type_start = delimiter + 1;
        while type_start < end && parameters[type_start] == ' ' { type_start++; }
    }
    if type_start >= end { return false; }
    let raw_field_type = parameters[type_start..end];
    let nullable_field = clickhouse_native_type_parameters(raw_field_type, "Nullable");
    let field_type = if nullable_field.len > 0 { nullable_field } else { raw_field_type };
    return clickhouse_native_tuple_map_nested_supported(field_type, 0);
}

fn clickhouse_native_array_tuple_map_segment_supported(
    parameters: const u8[:], initial_start: i64, initial_end: i64,
) -> bool {
    if clickhouse_native_tuple_map_segment_supported(parameters, initial_start, initial_end) {
        return true;
    }
    let field_type, type_ok = clickhouse_native_tuple_field_type_segment(
        parameters, initial_start, initial_end,
    );
    if !type_ok { return false; }
    let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
    let effective_field = if nullable_field.len > 0 { nullable_field } else { field_type };
    return clickhouse_native_array_tuple_map_supported(effective_field);
}

fn clickhouse_native_tuple_map_fields_supported(column_type: const u8[:]) -> bool {
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let parameters = clickhouse_native_type_parameters(effective_type, "Tuple");
    if parameters.len == 0 { return false; }
    var start:   i64 = 0;
    var nesting: i64 = 0;
    var cursor:  i64 = 0;
    while cursor < parameters.len {
        if parameters[cursor] == '(' { nesting++; }
        else if parameters[cursor] == ')' {
            nesting--;
            if nesting < 0 { return false; }
        } else if parameters[cursor] == ',' && nesting == 0 {
            if !clickhouse_native_tuple_map_segment_supported(parameters, start, cursor) { return false; }
            start = cursor + 1;
        }
        cursor++;
    }
    return nesting == 0
        && clickhouse_native_tuple_map_segment_supported(parameters, start, parameters.len);
}

fn clickhouse_native_array_json_element_type(column_type: const u8[:]) -> const u8[:] {
    let _, _, supported = clickhouse_native_array_json_type(column_type);
    if !supported { return ""; }
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    return clickhouse_native_type_parameters(effective_type, "Array");
}

fn clickhouse_native_array_json_scalar_type(element_type: const u8[:]) -> bool {
    let nullable_element = clickhouse_native_type_parameters(element_type, "Nullable");
    let effective_element = if nullable_element.len > 0 { nullable_element } else { element_type };
    if effective_element == "Int8" || effective_element == "Int16" || effective_element == "Int32" || effective_element == "Int64"
        || effective_element == "UInt8" || effective_element == "UInt16" || effective_element == "UInt32" || effective_element == "UInt64"
        || effective_element == "Date" || effective_element == "Date32"
        || effective_element == "Bool" || effective_element == "Float32" || effective_element == "Float64"
        || effective_element == "String" || effective_element == "UUID"
        || effective_element == "IPv4" || effective_element == "IPv6" { return true; }
    if clickhouse_native_datetime_scalar_type(effective_element) { return true; }
    let _, decimal_width = clickhouse_native_decimal_layout(effective_element);
    if decimal_width > 0 { return true; }
    if clickhouse_native_fixed_string_width(effective_element) > 0 { return true; }
    return false;
}

fn clickhouse_native_map_json_types(column_type: const u8[:]) -> const u8[:], const u8[:] {
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 || !clickhouse_native_map_json_key_supported(column_type[key_start..key_end]) { return "", ""; }
    if clickhouse_native_map_json_value_supported(column_type[value_start..value_end])
        || clickhouse_native_map_json_nested_supported(column_type[value_start..value_end], 1) {
        return column_type[key_start..key_end], column_type[value_start..value_end];
    }
    return "", "";
}

fn clickhouse_native_map_json_layout(column_type: const u8[:]) -> i64, i64, i64, i64 {
    var start, end = clickhouse_native_trim_bounds(column_type, 0, column_type.len);
    if end - start >= 10 && column_type[start..start + 9] == "Nullable(" && column_type[end - 1] == ')' {
        start += 9;
        end--;
        start, end = clickhouse_native_trim_bounds(column_type, start, end);
    }
    if end - start < 5 || column_type[start..start + 4] != "Map(" || column_type[end - 1] != ')' {
        return -1, -1, -1, -1;
    }

    let parameters_start = start + 4;
    let parameters_end = end - 1;
    var nesting: i64 = 0;
    var comma:   i64 = -1;
    for i in parameters_start..parameters_end {
        if column_type[i] == '(' { nesting++; }
        else if column_type[i] == ')' { nesting--; }
        else if column_type[i] == ',' && nesting == 0 { comma = i; break; }
    }
    if comma < 0 { return -1, -1, -1, -1; }
    let key_start, key_end = clickhouse_native_trim_bounds(column_type, parameters_start, comma);
    let value_start, value_end = clickhouse_native_trim_bounds(column_type, comma + 1, parameters_end);
    if key_start >= key_end || value_start >= value_end { return -1, -1, -1, -1; }
    return key_start, key_end, value_start, value_end;
}

recursive fn clickhouse_native_map_json_nested_supported(column_type: const u8[:], depth: i64) -> bool {
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 || depth >= ClickHouseNativeMaxTypeDepth { return false; }
    if !clickhouse_native_map_json_key_supported(column_type[key_start..key_end]) { return false; }
    if clickhouse_native_map_json_value_supported(column_type[value_start..value_end]) { return true; }
    return clickhouse_native_map_json_nested_supported(column_type[value_start..value_end], depth + 1);
}

fn clickhouse_native_map_json_key_supported(key_type: const u8[:]) -> bool {
    let key_check = S::Trim(key_type);
    return key_check == "String" || key_check == "UUID"
        || clickhouse_native_fixed_string_width(key_check) > 0
        || clickhouse_native_integer_key_type(key_check);
}

fn clickhouse_native_map_json_value_supported(value_type: const u8[:]) -> bool {
    let nullable_value = clickhouse_native_type_parameters(value_type, "Nullable");
    let effective_value = if nullable_value.len > 0 { nullable_value } else { value_type };
    if effective_value == "Int8" || effective_value == "Int16" || effective_value == "Int32" || effective_value == "Int64"
        || effective_value == "UInt8" || effective_value == "UInt16" || effective_value == "UInt32" || effective_value == "UInt64"
        || effective_value == "Bool" || effective_value == "Float32" || effective_value == "Float64"
        || effective_value == "String" || effective_value == "UUID"
        || effective_value == "IPv4" || effective_value == "IPv6"
        || effective_value == "Date" || effective_value == "Date32"
        || clickhouse_native_datetime_scalar_type(effective_value) { return true; }
    let _, decimal_width = clickhouse_native_decimal_layout(effective_value);
    if decimal_width > 0 || clickhouse_native_fixed_string_width(effective_value) > 0 { return true; }
    let _, _, array_supported = clickhouse_native_array_json_type(effective_value);
    if array_supported { return true; }
    let _, _, array_tuple_supported = clickhouse_native_array_tuple_json_type(effective_value);
    if array_tuple_supported { return clickhouse_native_nested_json_type_supported(effective_value, 0); }
    let _, _, tuple_supported = clickhouse_native_tuple_json_fields(effective_value);
    return tuple_supported;
}

struct ClickHouseNativeMapJsonTypeInfo {
    valid:                 bool = false,
    key_start:             i64  = 0,
    key_end:               i64  = 0,
    value_start:           i64  = 0,
    value_end:             i64  = 0,
    nullable_value:        bool = false,
    array_depth:           i64  = 0,
    array_supported:       bool = false,
    array_tuple_supported: bool = false,
    tuple_supported:       bool = false,
    nested_map_supported:  bool = false,
}

fn clickhouse_native_map_json_type_info(column_type: const u8[:]) -> ClickHouseNativeMapJsonTypeInfo {
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 { return ClickHouseNativeMapJsonTypeInfo { .. }; }
    let raw_key_type, raw_value_type = clickhouse_native_map_json_types(column_type);
    if raw_key_type.len == 0 || raw_value_type.len == 0 { return ClickHouseNativeMapJsonTypeInfo { .. }; }
    let nullable_value = clickhouse_native_type_parameters(raw_value_type, "Nullable");
    let _, array_depth, array_supported = clickhouse_native_array_json_type(raw_value_type);
    let _, _, array_tuple_supported = clickhouse_native_array_tuple_json_type(raw_value_type);
    let _, _, tuple_supported = clickhouse_native_tuple_json_fields(raw_value_type);
    let nested_key_type, nested_value_type = clickhouse_native_map_json_types(raw_value_type);
    return ClickHouseNativeMapJsonTypeInfo {
        valid:                 true, key_start: key_start, key_end: key_end,
        value_start:           value_start, value_end: value_end,
        nullable_value:        nullable_value.len > 0,
        array_depth:           array_depth, array_supported: array_supported,
        array_tuple_supported: array_tuple_supported,
        tuple_supported:       tuple_supported,
        nested_map_supported:  nested_key_type.len > 0 && nested_value_type.len > 0,
    };
}

fn clickhouse_native_map_json_element_type(value_type: const u8[:]) -> const u8[:] {
    let nullable_value = clickhouse_native_type_parameters(value_type, "Nullable");
    return if nullable_value.len > 0 { nullable_value } else { value_type };
}

fn clickhouse_native_integer_key_type(value: const u8[:]) -> bool {
    return value == "Int8" || value == "Int16" || value == "Int32" || value == "Int64"
        || value == "UInt8" || value == "UInt16" || value == "UInt32" || value == "UInt64";
}

fn clickhouse_native_datetime64_scale(column_type: const u8[:]) -> i64 {
    let parameters = clickhouse_native_type_parameters(column_type, "DateTime64");
    if parameters.len == 0 { return -1; }
    let comma = find(parameters, ",");
    let scale_text = if comma < 0 { parameters } else { parameters[0..comma] };
    let scale, valid = parse_int(scale_text);
    if !valid || scale < 0 || scale > 9 { return -1; }
    return scale;
}

fn clickhouse_native_timezone_is_utc(value: const u8[:]) -> bool {
    let timezone = S::Trim(value);
    return timezone == "'UTC'" || timezone == "'Etc/UTC'" || timezone == "\"UTC\"" || timezone == "\"Etc/UTC\"";
}

fn clickhouse_native_datetime_type_is_utc(column_type: const u8[:], server_timezone_utc: bool) -> bool {
    if column_type == "DateTime" { return server_timezone_utc; }
    let datetime_parameters = clickhouse_native_type_parameters(column_type, "DateTime");
    if datetime_parameters.len > 0 { return clickhouse_native_timezone_is_utc(datetime_parameters); }

    let datetime64_parameters = clickhouse_native_type_parameters(column_type, "DateTime64");
    let scale = clickhouse_native_datetime64_scale(column_type);
    if datetime64_parameters.len == 0 || scale < 0 { return false; }
    let comma = find(datetime64_parameters, ",");
    if comma < 0 { return server_timezone_utc; }
    return clickhouse_native_timezone_is_utc(datetime64_parameters[comma + 1..]);
}

fn clickhouse_native_datetime_scalar_type(column_type: const u8[:]) -> bool {
    let nullable_inner = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_inner.len > 0 { nullable_inner } else { column_type };
    return effective_type == "DateTime"
        || clickhouse_native_type_parameters(effective_type, "DateTime").len > 0
        || clickhouse_native_datetime64_scale(effective_type) >= 0;
}

fn clickhouse_native_datetime_json_needs_location(column_type: const u8[:], server_timezone_utc: bool) -> bool {
    return clickhouse_native_datetime_scalar_type(column_type)
        && !clickhouse_native_datetime_type_is_utc(column_type, server_timezone_utc);
}

fn clickhouse_native_datetime_timezone_name(
    column_type: const u8[:], server_timezone: const u8[:],
) -> u8[>..], bool {
    let nullable_inner = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_inner.len > 0 { nullable_inner } else { column_type };
    var timezone_text: u8[>..] = [];
    let datetime_parameters = clickhouse_native_type_parameters(effective_type, "DateTime");
    if datetime_parameters.len > 0 {
        timezone_text.append(datetime_parameters);
    } else if effective_type == "DateTime" {
        timezone_text.append(server_timezone);
    } else {
        let datetime64_parameters = clickhouse_native_type_parameters(effective_type, "DateTime64");
        if datetime64_parameters.len == 0 || clickhouse_native_datetime64_scale(effective_type) < 0 {
            return [], false;
        }
        let comma = find(datetime64_parameters, ",");
        if comma < 0 { timezone_text.append(server_timezone); }
        else { timezone_text.append(datetime64_parameters[comma + 1..]); }
    }

    let trimmed_timezone = S::Trim(timezone_text);
    if trimmed_timezone.len == 0 { return [], false; }
    var timezone: u8[>..] = [];
    if trimmed_timezone[0] == '\'' || trimmed_timezone[0] == '"' {
        if trimmed_timezone.len < 2 || trimmed_timezone[trimmed_timezone.len - 1] != trimmed_timezone[0] {
            return [], false;
        }
        timezone.append(trimmed_timezone[1..trimmed_timezone.len - 1]);
    } else {
        timezone.append(trimmed_timezone);
    }
    if timezone.len == 0 { return [], false; }
    return timezone, true;
}

fn clickhouse_native_result_timezone(
    result: ClickHouseNativeResult&, column: i64, location: T::Location&,
) -> bool {
    let column_type = ClickHouseNativeResultColumnType(result, column);
    let timezone, timezone_ok = clickhouse_native_datetime_timezone_name(column_type, result.server_timezone);
    if !timezone_ok { return false; }
    return T::LoadLocation(timezone, location);
}

fn clickhouse_native_result_timezone_matches(
    result: ClickHouseNativeResult&, column: i64, location: T::Location&,
) -> bool {
    let column_type = ClickHouseNativeResultColumnType(result, column);
    let timezone, timezone_ok = clickhouse_native_datetime_timezone_name(column_type, result.server_timezone);
    return timezone_ok && location.Name == timezone;
}

fn clickhouse_native_fixed_string_width(column_type: const u8[:]) -> i64 {
    if column_type.len < 14 || find(column_type, "FixedString(") != 0 || column_type[column_type.len - 1] != ')' {
        return 0;
    }
    let width, valid = parse_int(column_type[12..column_type.len - 1]);
    if !valid || width <= 0 || width > ClickHouseNativeMaxResultText as! i64 { return 0; }
    return width;
}

fn clickhouse_native_little_endian(input: const u8[:], offset: i64, width: i64) -> u64, bool {
    if offset < 0 || width < 1 || width > 8 || offset + width < offset || offset + width > input.len { return 0, false; }
    var value: u64 = 0;
    for i in width { value |= (input[offset + i] as! u64) << (i * 8); }
    return value, true;
}

fn clickhouse_native_sign_extend(value: u64, width: i64) -> i64 {
    if width == 8 { return value as! i64; }
    let bits = width * 8;
    let sign = (1 as! u64) << (bits - 1);
    if (value & sign) != 0 {
        let magnitude = ((1 as! u64) << bits) - value;
        return -(magnitude as! i64);
    }
    return value as! i64;
}

// clickhouse_native_big_decimal_text converts a signed little-endian
// two's-complement coefficient to exact base-10 text without floating point.
fn clickhouse_native_big_decimal_text(value: const u8[:]) -> u8[>..], bool {
    if value.len != 16 && value.len != 32 { return [], false; }
    var magnitude: u8[>..] = [];
    magnitude.append(value);
    let negative = (magnitude[magnitude.len - 1] & 0x80) != 0;
    if negative {
        var carry: i64 = 1;
        for index in magnitude.len {
            let inverted = 255 - (magnitude[index] as! i64) + carry;
            magnitude[index] = (inverted % 256) as! u8;
            carry = inverted / 256;
        }
    }

    var digits: u8[>..] = [];
    while true {
        var nonzero = false;
        for byte in magnitude { if byte != 0 { nonzero = true; } }
        if !nonzero { break; }

        var remainder: i64 = 0;
        var position = magnitude.len - 1;
        while position >= 0 {
            let current = remainder * 256 + magnitude[position];
            magnitude[position] = (current / 10) as! u8;
            remainder = current % 10;
            position -= 1;
        }
        digits.push('0' + (remainder as! u8));
    }
    if digits.len == 0 { digits.push('0'); }

    let is_zero = digits.len == 1 && digits[0] == '0';
    var output: u8[>..] = [];
    if negative && !is_zero { output.push('-'); }
    var digit = digits.len - 1;
    while digit >= 0 {
        output.push(digits[digit]);
        digit -= 1;
    }
    return output, true;
}

fn clickhouse_native_decimal_json_text(coefficient: const u8[:], scale: i64) -> u8[>..], bool {
    if coefficient.len == 0 || scale < 0 || scale > 76 { return [], false; }
    let negative = coefficient[0] == '-';
    let digits = if negative { coefficient[1..] } else { coefficient };
    if digits.len == 0 { return [], false; }

    var output: u8[>..] = [];
    if negative { output.push('-'); }
    if scale == 0 {
        output.append(digits);
    } else if scale >= digits.len {
        output.append("0.");
        for _ in 0..(scale - digits.len) { output.push('0'); }
        output.append(digits);
    } else {
        let decimal_position = digits.len - scale;
        output.append(digits[..decimal_position]);
        output.push('.');
        output.append(digits[decimal_position..]);
    }
    return output, true;
}

fn clickhouse_native_append_text(result: ClickHouseNativeResult&, value: const u8[:]) -> i64, i64, bool {
    if result.text.len as! u64 + value.len as! u64 > ClickHouseNativeMaxResultText { return 0, 0, false; }
    let offset = result.text.len;
    result.text.append(value);
    return offset, value.len, true;
}

fn clickhouse_native_result_cell(result: ClickHouseNativeResult&, column: i64, row: i64) -> ClickHouseNativeCell, bool {
    if column < 0 || column >= result.columns.len || row < 0 || row >= result.rows { return ClickHouseNativeCell { .. }, false; }
    let index = row * result.columns.len + column;
    if index < 0 || index >= result.cells.len { return ClickHouseNativeCell { .. }, false; }
    return result.cells[index], true;
}

fn ClickHouseNativeResultColumnCount(result: ClickHouseNativeResult&) -> i64 {
    return result.columns.len;
}

fn ClickHouseNativeResultColumnName(result: ClickHouseNativeResult&, column: i64) -> const u8[:] {
    if column < 0 || column >= result.columns.len { return ""; }
    let item = result.columns[column];
    return result.text[item.name_offset..item.name_offset + item.name_length];
}

fn ClickHouseNativeResultColumnType(result: ClickHouseNativeResult&, column: i64) -> const u8[:] {
    if column < 0 || column >= result.columns.len { return ""; }
    let item = result.columns[column];
    return result.text[item.type_offset..item.type_offset + item.type_length];
}

fn ClickHouseNativeResultInt64(result: ClickHouseNativeResult&, column: i64, row: i64) -> i64, bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found || cell.kind != ClickHouseNativeCellSigned { return 0, false; }
    return cell.signed_value, true;
}

// ClickHouseNativeResultDecimal returns the exact signed coefficient and
// scale. The represented value is coefficient / (10 ^ scale).
fn ClickHouseNativeResultDecimal(result: ClickHouseNativeResult&, column: i64, row: i64) -> i64, i64, bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found || cell.kind != ClickHouseNativeCellSigned { return 0, 0, false; }
    let item = result.columns[column];
    let column_type = result.text[item.type_offset..item.type_offset + item.type_length];
    let nullable_inner = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_inner.len > 0 { nullable_inner } else { column_type };
    let scale, width = clickhouse_native_decimal_layout(effective_type);
    if width == 0 { return 0, 0, false; }
    return cell.signed_value, scale, true;
}

// ClickHouseNativeResultDecimalText returns an exact decimal coefficient as
// base-10 text plus its scale, including Decimal128 and Decimal256 values.
// The represented decimal is coefficient / (10 ^ scale).
fn ClickHouseNativeResultDecimalText(result: ClickHouseNativeResult&, column: i64, row: i64) -> u8[>..], i64, bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found { return [], 0, false; }
    let item = result.columns[column];
    let column_type = result.text[item.type_offset..item.type_offset + item.type_length];
    let nullable_inner = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_inner.len > 0 { nullable_inner } else { column_type };
    let scale, width = clickhouse_native_decimal_layout(effective_type);
    if width == 0 { return [], 0, false; }
    if width <= 8 {
        if cell.kind != ClickHouseNativeCellSigned { return [], 0, false; }
        return str(cell.signed_value), scale, true;
    }
    if cell.kind != ClickHouseNativeCellDecimalBig || cell.text_length != width { return [], 0, false; }
    let coefficient, ok = clickhouse_native_big_decimal_text(result.text[cell.text_offset..cell.text_offset + cell.text_length]);
    if !ok { return [], 0, false; }
    return coefficient, scale, true;
}

fn ClickHouseNativeResultUInt64(result: ClickHouseNativeResult&, column: i64, row: i64) -> u64, bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found || cell.kind != ClickHouseNativeCellUnsigned { return 0, false; }
    return cell.unsigned_value, true;
}

fn clickhouse_native_result_date_days(
    result: ClickHouseNativeResult&, column: i64, row: i64, expected_type: const u8[:],
) -> i64, bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found { return 0, false; }
    let column_type = ClickHouseNativeResultColumnType(result, column);
    let nullable_inner = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_inner.len > 0 { nullable_inner } else { column_type };
    if effective_type != expected_type { return 0, false; }
    if expected_type == "Date" {
        if cell.kind != ClickHouseNativeCellUnsigned || cell.unsigned_value > 65535 { return 0, false; }
        return cell.unsigned_value as! i64, true;
    }
    if expected_type == "Date32" {
        if cell.kind != ClickHouseNativeCellSigned || cell.signed_value < -25567 || cell.signed_value > 120529 {
            return 0, false;
        }
        return cell.signed_value, true;
    }
    return 0, false;
}

// ClickHouseNativeResultDateText formats a Date column as YYYY-MM-DD. The
// underlying day offset remains available through ClickHouseNativeResultUInt64.
fn ClickHouseNativeResultDateText(result: ClickHouseNativeResult&, column: i64, row: i64) -> u8[>..], bool {
    let days, ok = clickhouse_native_result_date_days(result, column, row, "Date");
    if !ok { return [], false; }
    return T::ToDateStr(days * 86400), true;
}

// ClickHouseNativeResultDate32Text formats a Date32 column as YYYY-MM-DD.
// The signed day offset remains available through ClickHouseNativeResultInt64.
fn ClickHouseNativeResultDate32Text(result: ClickHouseNativeResult&, column: i64, row: i64) -> u8[>..], bool {
    let days, ok = clickhouse_native_result_date_days(result, column, row, "Date32");
    if !ok { return [], false; }
    return T::ToDateStr(days * 86400), true;
}

fn clickhouse_native_result_datetime_cell(
    result: ClickHouseNativeResult&, column: i64, row: i64, expected_type: const u8[:], require_utc: bool,
) -> ClickHouseNativeCell, i64, bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found { return ClickHouseNativeCell { .. }, 0, false; }
    let column_type = ClickHouseNativeResultColumnType(result, column);
    let nullable_inner = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_inner.len > 0 { nullable_inner } else { column_type };
    if require_utc && !clickhouse_native_datetime_type_is_utc(effective_type, result.server_timezone_utc) {
        return ClickHouseNativeCell { .. }, 0, false;
    }
    if expected_type == "DateTime" {
        if effective_type != "DateTime" && clickhouse_native_type_parameters(effective_type, "DateTime").len == 0 {
            return ClickHouseNativeCell { .. }, 0, false;
        }
        if cell.kind != ClickHouseNativeCellUnsigned { return ClickHouseNativeCell { .. }, 0, false; }
        return cell, 0, true;
    }
    if expected_type == "DateTime64" {
        let scale = clickhouse_native_datetime64_scale(effective_type);
        if scale < 0 || cell.kind != ClickHouseNativeCellSigned { return ClickHouseNativeCell { .. }, 0, false; }
        return cell, scale, true;
    }
    return ClickHouseNativeCell { .. }, 0, false;
}

// ClickHouseNativeResultDateTimeUTCText formats UTC DateTime cells as
// YYYY-MM-DD HH:mm:ss. Raw epoch seconds remain available via ResultUInt64.
fn ClickHouseNativeResultDateTimeUTCText(result: ClickHouseNativeResult&, column: i64, row: i64) -> u8[>..], bool {
    let cell, _, ok = clickhouse_native_result_datetime_cell(result, column, row, "DateTime", true);
    if !ok { return [], false; }
    return T::ToDateTimeStr(cell.unsigned_value as! i64), true;
}

// ClickHouseNativeResultDateTime64UTCText formats UTC DateTime64 cells with
// exactly the fractional precision declared by the ClickHouse column type.
fn clickhouse_native_datetime64_text(ticks: i64, scale: i64) -> u8[>..], bool {
    return clickhouse_native_datetime64_offset_text(ticks, scale, 0);
}

fn clickhouse_native_apply_offset(seconds: i64, offset_seconds: i64) -> i64, bool {
    if offset_seconds < -86400 || offset_seconds > 86400 { return 0, false; }
    if offset_seconds > 0 && seconds > 9223372036854775807 - offset_seconds { return 0, false; }
    if offset_seconds < 0 && seconds < -9223372036854775807 - 1 - offset_seconds { return 0, false; }
    return seconds + offset_seconds, true;
}

fn clickhouse_native_datetime64_offset_text(ticks: i64, scale: i64, offset_seconds: i64) -> u8[>..], bool {
    if scale < 0 || scale > 9 { return [], false; }
    var divisor: i64 = 1;
    for _ in scale { divisor *= 10; }
    var seconds = ticks / divisor;
    var fraction = ticks - seconds * divisor;
    if fraction < 0 { seconds -= 1; fraction += divisor; }
    let adjusted_seconds, offset_ok = clickhouse_native_apply_offset(seconds, offset_seconds);
    if !offset_ok { return [], false; }
    var output = T::ToDateTimeStr(adjusted_seconds);
    if scale > 0 {
        output.push('.');
        format_int(output, fraction, 10, scale, '0');
    }
    return output, true;
}

fn ClickHouseNativeResultDateTime64UTCText(result: ClickHouseNativeResult&, column: i64, row: i64) -> u8[>..], bool {
    let cell, scale, ok = clickhouse_native_result_datetime_cell(result, column, row, "DateTime64", true);
    if !ok { return [], false; }
    return clickhouse_native_datetime64_text(cell.signed_value, scale);
}

// ClickHouseNativeResultLoadTimezone loads the timezone declared by a scalar
// DateTime column, or the server Hello timezone when the column is unqualified.
// Reuse the returned location across rows to avoid rereading the zone file.
fn ClickHouseNativeResultLoadTimezone(
    result: ClickHouseNativeResult&, column: i64, location: T::Location&,
) -> bool {
    return clickhouse_native_result_timezone(result, column, location);
}

fn ClickHouseNativeResultDateTimeAtLocationText(
    result: ClickHouseNativeResult&, column: i64, row: i64, location: T::Location&,
) -> u8[>..], bool {
    let cell, _, ok = clickhouse_native_result_datetime_cell(result, column, row, "DateTime", false);
    if !ok { return [], false; }
    if !clickhouse_native_result_timezone_matches(result, column, location) { return [], false; }
    let local_seconds, location_ok = T::UnixAtLocation(cell.unsigned_value as! i64, location);
    if !location_ok { return [], false; }
    return T::ToDateTimeStr(local_seconds), true;
}

// ClickHouseNativeResultDateTimeText formats a DateTime in its declared IANA
// timezone, falling back to the server timezone for an unqualified type.
fn ClickHouseNativeResultDateTimeText(result: ClickHouseNativeResult&, column: i64, row: i64) -> u8[>..], bool {
    var location = T::Location { .. };
    if !ClickHouseNativeResultLoadTimezone(result, column, location) { return [], false; }
    return ClickHouseNativeResultDateTimeAtLocationText(result, column, row, location);
}

fn clickhouse_native_datetime64_location_text(
    ticks: i64, scale: i64, location: T::Location&,
) -> u8[>..], bool {
    if scale < 0 || scale > 9 { return [], false; }
    var divisor: i64 = 1;
    for _ in scale { divisor *= 10; }
    var seconds = ticks / divisor;
    var fraction = ticks - seconds * divisor;
    if fraction < 0 { seconds -= 1; fraction += divisor; }
    let local_seconds, location_ok = T::UnixAtLocation(seconds, location);
    if !location_ok { return [], false; }
    var output = T::ToDateTimeStr(local_seconds);
    if scale > 0 {
        output.push('.');
        format_int(output, fraction, 10, scale, '0');
    }
    return output, true;
}

fn ClickHouseNativeResultDateTime64AtLocationText(
    result: ClickHouseNativeResult&, column: i64, row: i64, location: T::Location&,
) -> u8[>..], bool {
    let cell, scale, ok = clickhouse_native_result_datetime_cell(result, column, row, "DateTime64", false);
    if !ok { return [], false; }
    if !clickhouse_native_result_timezone_matches(result, column, location) { return [], false; }
    return clickhouse_native_datetime64_location_text(cell.signed_value, scale, location);
}

fn ClickHouseNativeResultDateTime64Text(result: ClickHouseNativeResult&, column: i64, row: i64) -> u8[>..], bool {
    var location = T::Location { .. };
    if !ClickHouseNativeResultLoadTimezone(result, column, location) { return [], false; }
    return ClickHouseNativeResultDateTime64AtLocationText(result, column, row, location);
}

// The offset accessors format an instant using an explicit fixed offset in
// seconds. They do not look up IANA timezone or daylight-saving transitions.
fn ClickHouseNativeResultDateTimeOffsetText(
    result: ClickHouseNativeResult&, column: i64, row: i64, offset_seconds: i64,
) -> u8[>..], bool {
    let cell, _, ok = clickhouse_native_result_datetime_cell(result, column, row, "DateTime", false);
    if !ok { return [], false; }
    let seconds, offset_ok = clickhouse_native_apply_offset(cell.unsigned_value as! i64, offset_seconds);
    if !offset_ok { return [], false; }
    return T::ToDateTimeStr(seconds), true;
}

fn ClickHouseNativeResultDateTime64OffsetText(
    result: ClickHouseNativeResult&, column: i64, row: i64, offset_seconds: i64,
) -> u8[>..], bool {
    let cell, scale, ok = clickhouse_native_result_datetime_cell(result, column, row, "DateTime64", false);
    if !ok { return [], false; }
    return clickhouse_native_datetime64_offset_text(cell.signed_value, scale, offset_seconds);
}

fn ClickHouseNativeResultIsNull(result: ClickHouseNativeResult&, column: i64, row: i64) -> bool, bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found { return false, false; }
    return cell.kind == ClickHouseNativeCellNull, true;
}

fn ClickHouseNativeResultBool(result: ClickHouseNativeResult&, column: i64, row: i64) -> bool, bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found || cell.kind != ClickHouseNativeCellBool { return false, false; }
    return cell.unsigned_value != 0, true;
}

fn ClickHouseNativeResultString(result: ClickHouseNativeResult&, column: i64, row: i64) -> const u8[:], bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found || cell.kind != ClickHouseNativeCellString { return "", false; }
    return result.text[cell.text_offset..cell.text_offset + cell.text_length], true;
}

// ClickHouseNativeResultJson returns supported Array, Map, and Tuple values as
// compact JSON. Unnamed tuples become arrays; named tuples become objects.
// Tuple fields, Array elements, and Map values may be integers, booleans, floats,
// decimals, UUIDs, strings, or FixedString; Map keys may be String, FixedString,
// UUID, or integers. Nullable elements/values are preserved as null and decimal
// scale is retained.
fn ClickHouseNativeResultJson(result: ClickHouseNativeResult&, column: i64, row: i64) -> const u8[:], bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found || cell.kind != ClickHouseNativeCellJson { return "", false; }
    return result.text[cell.text_offset..cell.text_offset + cell.text_length], true;
}

fn ClickHouseNativeResultFloat32Bits(result: ClickHouseNativeResult&, column: i64, row: i64) -> u32, bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found || cell.kind != ClickHouseNativeCellFloat32Bits { return 0, false; }
    return cell.float_bits as! u32, true;
}

fn ClickHouseNativeResultFloat64Bits(result: ClickHouseNativeResult&, column: i64, row: i64) -> u64, bool {
    let cell, found = clickhouse_native_result_cell(result, column, row);
    if !found || cell.kind != ClickHouseNativeCellFloat64Bits { return 0, false; }
    return cell.float_bits, true;
}

fn ClickHouseVarUInt(value: u64) -> u8[>..] {
    var output: u8[>..] = [];
    var remaining = value;
    while remaining >= 0x80 {
        output.push(((remaining & 0x7F) | 0x80) as! u8);
        remaining >>= 7;
    }
    output.push(remaining as! u8);
    return output;
}

fn ClickHouseReadVarUInt(input: const u8[:], offset: i64) -> u64, i64, bool {
    if offset < 0 || offset >= input.len { return 0, offset, false; }
    var value: u64 = 0;
    var shift = 0;
    var cursor = offset;
    while cursor < input.len && shift < 70 {
        let byte = input[cursor];
        let part = (byte & 0x7F) as! u64;
        if shift == 63 && part > 1 { return 0, cursor, false; }
        value |= part << shift;
        cursor += 1;
        if (byte & 0x80) == 0 { return value, cursor, true; }
        shift += 7;
    }
    return 0, cursor, false;
}

fn clickhouse_native_append_string(output: u8[>..]&, value: const u8[:]) {
    output.append(ClickHouseVarUInt(value.len as! u64));
    output.append(value);
}

// ClickHouseNativeInsertInt64Column wraps values as an Int64 input column.
fn ClickHouseNativeInsertInt64Column(name: const u8[:], values: const i64[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindInt64, signed_values: values,
    };
}

// ClickHouseNativeInsertUInt64Column wraps values as a UInt64 input column.
fn ClickHouseNativeInsertUInt64Column(name: const u8[:], values: const u64[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindUInt64, unsigned_values: values,
    };
}

// ClickHouseNativeInsertInt32Column wraps values as an Int32 input column.
fn ClickHouseNativeInsertInt32Column(name: const u8[:], values: const i32[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindInt32, int32_values: values,
    };
}

// ClickHouseNativeInsertUInt32Column wraps values as a UInt32 input column.
fn ClickHouseNativeInsertUInt32Column(name: const u8[:], values: const u32[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindUInt32, uint32_values: values,
    };
}

// ClickHouseNativeInsertInt16Column wraps values as an Int16 input column.
fn ClickHouseNativeInsertInt16Column(name: const u8[:], values: const i16[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindInt16, int16_values: values,
    };
}

// ClickHouseNativeInsertUInt16Column wraps values as a UInt16 input column.
fn ClickHouseNativeInsertUInt16Column(name: const u8[:], values: const u16[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindUInt16, uint16_values: values,
    };
}

// ClickHouseNativeInsertInt8Column wraps values as an Int8 input column.
fn ClickHouseNativeInsertInt8Column(name: const u8[:], values: const i8[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindInt8, int8_values: values,
    };
}

// ClickHouseNativeInsertUInt8Column wraps values as a UInt8 input column.
fn ClickHouseNativeInsertUInt8Column(name: const u8[:], values: const u8[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindUInt8, uint8_values: values,
    };
}

// ClickHouseNativeInsertFloat32Column wraps values as a Float32 input column.
fn ClickHouseNativeInsertFloat32Column(name: const u8[:], values: const f32[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindFloat32, float32_values: values,
    };
}

// ClickHouseNativeInsertFloat64Column wraps values as a Float64 input column.
fn ClickHouseNativeInsertFloat64Column(name: const u8[:], values: const f64[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindFloat64, float64_values: values,
    };
}

// ClickHouseNativeInsertDateColumn accepts unsigned days since the Unix epoch.
fn ClickHouseNativeInsertDateColumn(name: const u8[:], days_since_epoch: const u16[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindDate, date_days: days_since_epoch,
    };
}

// ClickHouseNativeInsertDate32Column accepts signed days since the Unix epoch.
fn ClickHouseNativeInsertDate32Column(name: const u8[:], days_since_epoch: const i32[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindDate32, date32_days: days_since_epoch,
    };
}

// ClickHouseNativeInsertDateTimeColumn accepts Unix seconds as UInt32 values.
fn ClickHouseNativeInsertDateTimeColumn(name: const u8[:], unix_seconds: const u32[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindDateTime, datetime_seconds: unix_seconds,
    };
}

// ClickHouseNativeInsertDateTime64Column accepts scaled Unix ticks, where scale
// is the fractional precision from 0 through 9 in DateTime64(scale).
fn ClickHouseNativeInsertDateTime64Column(
    name: const u8[:], ticks: const i64[:], scale: u8,
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name:             name, kind: ClickHouseNativeInputKindDateTime64,
        datetime64_ticks: ticks, datetime_scale: scale,
    };
}

// UUID values are exactly 16 bytes in canonical/network byte order. The
// native ClickHouse wire format swaps each 64-bit half to little-endian.
fn ClickHouseNativeInsertUUIDColumn(name: const u8[:], values: const u8[:][:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindUUID, uuid_values: values,
    };
}

// IPv4 values use the usual big-endian numeric address (192.0.2.1 is
// 0xC0000201); ClickHouse writes that UInt32 in little-endian order.
fn ClickHouseNativeInsertIPv4Column(name: const u8[:], values: const u32[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindIPv4, ipv4_values: values,
    };
}

// IPv6 values are exactly 16 address bytes in network order.
fn ClickHouseNativeInsertIPv6Column(name: const u8[:], values: const u8[:][:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindIPv6, ipv6_values: values,
    };
}

// FixedString values are zero-padded to width bytes; values longer than width
// are invalid, matching clickhouse-go's FixedString column encoder.
fn ClickHouseNativeInsertFixedStringColumn(
    name: const u8[:], values: const u8[:][:], width: u16,
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name:                name, kind: ClickHouseNativeInputKindFixedString,
        fixed_string_values: values, fixed_string_width: width,
    };
}

// Decimal values use exact decimal text and are serialized as signed
// little-endian coefficients at the declared precision and scale.
fn ClickHouseNativeInsertDecimalColumn(
    name: const u8[:], values: const u8[:][:], precision: u8, scale: u8,
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name:           name, kind: ClickHouseNativeInputKindDecimal,
        decimal_values: values, decimal_precision: precision, decimal_scale: scale,
    };
}

// Each outer item is one row; inner Int64 slices may be empty or ragged.
fn ClickHouseNativeInsertArrayInt64Column(
    name: const u8[:], values: const i64[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayInt64, array_int64_values: values,
    };
}

// Each outer item is one row; inner String slices may be empty or ragged.
fn ClickHouseNativeInsertArrayStringColumn(
    name: const u8[:], values: const u8[:][:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayString, array_string_values: values,
    };
}

// Each outer item is one row; each inner UUID is exactly 16 canonical bytes.
fn ClickHouseNativeInsertArrayUUIDColumn(
    name: const u8[:], values: const u8[:][:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayUUID, array_uuid_values: values,
    };
}

// Each outer item is one row; inner UInt64 slices may be empty or ragged.
fn ClickHouseNativeInsertArrayUInt64Column(
    name: const u8[:], values: const u64[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayUInt64, array_uint64_values: values,
    };
}

// Each outer item is one row; inner Bool slices may be empty or ragged.
fn ClickHouseNativeInsertArrayBoolColumn(
    name: const u8[:], values: const bool[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayBool, array_bool_values: values,
    };
}

// Each outer item is one row; inner Int32 slices may be empty or ragged.
fn ClickHouseNativeInsertArrayInt32Column(
    name: const u8[:], values: const i32[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayInt32, array_int32_values: values,
    };
}

// Each outer item is one row; inner UInt32 slices may be empty or ragged.
fn ClickHouseNativeInsertArrayUInt32Column(
    name: const u8[:], values: const u32[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayUInt32, array_uint32_values: values,
    };
}

// Each outer item is one row; inner Float32 slices may be empty or ragged.
fn ClickHouseNativeInsertArrayFloat32Column(
    name: const u8[:], values: const f32[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayFloat32, array_float32_values: values,
    };
}

// Each outer item is one row; inner Float64 slices may be empty or ragged.
fn ClickHouseNativeInsertArrayFloat64Column(
    name: const u8[:], values: const f64[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayFloat64, array_float64_values: values,
    };
}

// Each outer item is one row; inner Int8 slices may be empty or ragged.
fn ClickHouseNativeInsertArrayInt8Column(
    name: const u8[:], values: const i8[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayInt8, array_int8_values: values,
    };
}

// Each outer item is one row; inner UInt8 slices may be empty or ragged.
fn ClickHouseNativeInsertArrayUInt8Column(
    name: const u8[:], values: const u8[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayUInt8, array_uint8_values: values,
    };
}

// Each outer item is one row; inner Int16 slices may be empty or ragged.
fn ClickHouseNativeInsertArrayInt16Column(
    name: const u8[:], values: const i16[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayInt16, array_int16_values: values,
    };
}

// Each outer item is one row; inner UInt16 slices may be empty or ragged.
fn ClickHouseNativeInsertArrayUInt16Column(
    name: const u8[:], values: const u16[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayUInt16, array_uint16_values: values,
    };
}

// Date arrays use unsigned days since the Unix epoch, matching Date columns.
fn ClickHouseNativeInsertArrayDateColumn(
    name: const u8[:], values: const u16[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayDate, array_uint16_values: values,
    };
}

// Date32 arrays use signed days since the Unix epoch, matching Date32 columns.
fn ClickHouseNativeInsertArrayDate32Column(
    name: const u8[:], values: const i32[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayDate32, array_int32_values: values,
    };
}

// DateTime arrays use UInt32 Unix seconds, matching DateTime columns.
fn ClickHouseNativeInsertArrayDateTimeColumn(
    name: const u8[:], values: const u32[:][:],
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindArrayDateTime, array_uint32_values: values,
    };
}

// DateTime64 arrays use signed Unix ticks at the declared scale (0 through 9).
fn ClickHouseNativeInsertArrayDateTime64Column(
    name: const u8[:], values: const i64[:][:], scale: u8,
) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name:               name, kind: ClickHouseNativeInputKindArrayDateTime64,
        array_int64_values: values, datetime_scale: scale,
    };
}

// ClickHouseNativeInsertBoolColumn wraps values as a Bool input column.
fn ClickHouseNativeInsertBoolColumn(name: const u8[:], values: const bool[:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindBool, bool_values: values,
    };
}

// ClickHouseNativeInsertStringColumn wraps values as a String input column.
fn ClickHouseNativeInsertStringColumn(name: const u8[:], values: const u8[:][:]) -> ClickHouseNativeInputColumn {
    return ClickHouseNativeInputColumn {
        name: name, kind: ClickHouseNativeInputKindString, string_values: values,
    };
}

fn clickhouse_native_insert_decimal_type(column: ClickHouseNativeInputColumn) -> u8[>..] {
    let precision = column.decimal_precision as! i64;
    let scale = column.decimal_scale as! i64;
    if precision < 1 || precision > 76 || scale > precision { return []; }
    var type_name: u8[>..] = "Decimal(";
    format(type_name, precision);
    type_name.append(", ");
    format(type_name, scale);
    type_name.push(')');
    return type_name;
}

fn clickhouse_native_insert_decimal_coefficient(
    value: const u8[:], precision: u8, scale: i64, width: i64,
) -> u8[>..], bool {
    let precision_value = precision as! i64;
    if precision_value < 1 || precision_value > 76 || scale < 0 || scale > precision_value
        || (width != 4 && width != 8 && width != 16 && width != 32)
        || value.len == 0 || value.len > 4096 {
        return [], false;
    }

    let lower_exponent = find(value, "e");
    let upper_exponent = find(value, "E");
    if lower_exponent >= 0 && upper_exponent >= 0 { return [], false; }
    let exponent_mark = if lower_exponent >= 0 { lower_exponent } else { upper_exponent };
    var mantissa_end = value.len;
    var exponent: i64 = 0;
    if exponent_mark >= 0 {
        if exponent_mark == 0 || exponent_mark + 1 >= value.len { return [], false; }
        let parsed_exponent, exponent_ok = parse_int(value[exponent_mark + 1..]);
        if !exponent_ok || parsed_exponent < -2147483648 || parsed_exponent > 2147483647 { return [], false; }
        exponent = parsed_exponent;
        mantissa_end = exponent_mark;
    }

    var start = 0;
    var negative = false;
    if value[0] == '-' { negative = true; start++; }
    else if value[0] == '+' { start++; }
    if start >= mantissa_end { return [], false; }
    var digits:            u8[>..] = [];
    var fractional_digits: i64     = 0;
    var decimal_seen = false;
    for index in start..mantissa_end {
        let byte = value[index];
        if byte >= '0' && byte <= '9' {
            digits.push(byte);
            if decimal_seen { fractional_digits++; }
        } else if byte == '.' && !decimal_seen {
            decimal_seen = true;
        } else {
            return [], false;
        }
    }
    if digits.len == 0 { return [], false; }

    let shift = exponent - fractional_digits + scale;
    var effective_end = digits.len;
    if shift < 0 {
        let truncate = -shift;
        if truncate >= effective_end { effective_end = 0; }
        else { effective_end -= truncate; }
    }
    var first_significant = 0;
    while first_significant < effective_end && digits[first_significant] == '0' { first_significant++; }
    let significant_digits = if first_significant == effective_end {
        0
    } else {
        effective_end - first_significant + max(shift, 0)
    };
    if significant_digits > precision_value { return [], false; }

    var coefficient: u8[>..] = [];
    for _ in width { coefficient.push(0); }

    for digit_index in first_significant..effective_end {
        var carry: i64 = digits[digit_index] - '0';
        for byte_index in width {
            let current = (coefficient[byte_index] as! i64) * 10 + carry;
            coefficient[byte_index] = (current % 256) as! u8;
            carry = current / 256;
        }
        if carry > 0 { return [], false; }
    }

    if significant_digits > 0 {
        for _ in max(shift, 0) {
            var carry: i64 = 0;
            for byte_index in width {
                let current = (coefficient[byte_index] as! i64) * 10 + carry;
                coefficient[byte_index] = (current % 256) as! u8;
                carry = current / 256;
            }
            if carry > 0 { return [], false; }
        }
    }

    let high = coefficient[width - 1];
    if negative {
        if high > 0x80 { return [], false; }
        if high == 0x80 {
            for byte_index in (width - 1) { if coefficient[byte_index] != 0 { return [], false; } }
        }
        var carry: i64 = 1;
        for byte_index in width {
            let inverted = 255 - (coefficient[byte_index] as! i64) + carry;
            coefficient[byte_index] = (inverted % 256) as! u8;
            carry = inverted / 256;
        }
    } else if high >= 0x80 {
        return [], false;
    }
    return coefficient, true;
}

fn clickhouse_native_insert_array_int64_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_int64_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_array_string_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_string_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_array_uuid_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_uuid_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
        for value in row { if value.len != 16 { return -1; } }
    }
    return count;
}

fn clickhouse_native_insert_array_uint64_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_uint64_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_array_bool_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_bool_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_array_int32_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_int32_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_array_uint32_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_uint32_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_array_float32_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_float32_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_array_float64_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_float64_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_array_int8_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_int8_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_array_uint8_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_uint8_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_array_int16_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_int16_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_array_uint16_value_count(column: ClickHouseNativeInputColumn) -> i64 {
    var count: i64 = 0;
    for row in column.array_uint16_values {
        count += row.len;
        if (count as! u64) > ClickHouseNativeMaxResultCells { return -1; }
    }
    return count;
}

fn clickhouse_native_insert_column_rows(column: ClickHouseNativeInputColumn) -> i64 {
    if column.name.len == 0 { return -1; }
    if column.kind < ClickHouseNativeInputKindInt64 || column.kind > ClickHouseNativeInputKindArrayUUID { return -1; }
    if column.kind == ClickHouseNativeInputKindDateTime64 && column.datetime_scale > 9 { return -1; }
    if column.kind == ClickHouseNativeInputKindArrayDateTime64 && column.datetime_scale > 9 { return -1; }
    if column.kind == ClickHouseNativeInputKindFixedString {
        if column.fixed_string_width == 0 { return -1; }
        for value in column.fixed_string_values { if value.len > column.fixed_string_width { return -1; } }
    }
    if column.kind == ClickHouseNativeInputKindDecimal {
        let type_name = clickhouse_native_insert_decimal_type(column);
        if type_name.len == 0 { return -1; }
        let _, width = clickhouse_native_decimal_layout(type_name);
        if width == 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayInt64 || column.kind == ClickHouseNativeInputKindArrayDateTime64 {
        if clickhouse_native_insert_array_int64_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayString {
        if clickhouse_native_insert_array_string_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayUUID {
        if clickhouse_native_insert_array_uuid_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayUInt64 {
        if clickhouse_native_insert_array_uint64_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayBool {
        if clickhouse_native_insert_array_bool_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayInt32 || column.kind == ClickHouseNativeInputKindArrayDate32 {
        if clickhouse_native_insert_array_int32_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayUInt32 || column.kind == ClickHouseNativeInputKindArrayDateTime {
        if clickhouse_native_insert_array_uint32_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayFloat32 {
        if clickhouse_native_insert_array_float32_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayFloat64 {
        if clickhouse_native_insert_array_float64_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayInt8 {
        if clickhouse_native_insert_array_int8_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayUInt8 {
        if clickhouse_native_insert_array_uint8_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayInt16 {
        if clickhouse_native_insert_array_int16_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindArrayUInt16 || column.kind == ClickHouseNativeInputKindArrayDate {
        if clickhouse_native_insert_array_uint16_value_count(column) < 0 { return -1; }
    }
    if column.kind == ClickHouseNativeInputKindUUID {
        for value in column.uuid_values { if value.len != 16 { return -1; } }
    }
    if column.kind == ClickHouseNativeInputKindIPv6 {
        for value in column.ipv6_values { if value.len != 16 { return -1; } }
    }
    var payload_kind: u8  = 0;
    var rows:         i64 = 0;
    if column.signed_values.len > 0 { payload_kind = ClickHouseNativeInputKindInt64; rows = column.signed_values.len; }
    if column.unsigned_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindUInt64; rows = column.unsigned_values.len;
    }
    if column.int32_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindInt32; rows = column.int32_values.len;
    }
    if column.uint32_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindUInt32; rows = column.uint32_values.len;
    }
    if column.int16_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindInt16; rows = column.int16_values.len;
    }
    if column.uint16_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindUInt16; rows = column.uint16_values.len;
    }
    if column.int8_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindInt8; rows = column.int8_values.len;
    }
    if column.uint8_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindUInt8; rows = column.uint8_values.len;
    }
    if column.float32_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindFloat32; rows = column.float32_values.len;
    }
    if column.float64_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindFloat64; rows = column.float64_values.len;
    }
    if column.date_days.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindDate; rows = column.date_days.len;
    }
    if column.date32_days.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindDate32; rows = column.date32_days.len;
    }
    if column.datetime_seconds.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindDateTime; rows = column.datetime_seconds.len;
    }
    if column.datetime64_ticks.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindDateTime64; rows = column.datetime64_ticks.len;
    }
    if column.uuid_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindUUID; rows = column.uuid_values.len;
    }
    if column.ipv4_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindIPv4; rows = column.ipv4_values.len;
    }
    if column.ipv6_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindIPv6; rows = column.ipv6_values.len;
    }
    if column.fixed_string_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindFixedString; rows = column.fixed_string_values.len;
    }
    if column.decimal_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindDecimal; rows = column.decimal_values.len;
    }
    if column.array_int64_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = if column.kind == ClickHouseNativeInputKindArrayDateTime64
            { ClickHouseNativeInputKindArrayDateTime64 } else { ClickHouseNativeInputKindArrayInt64 };
        rows = column.array_int64_values.len;
    }
    if column.array_string_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindArrayString; rows = column.array_string_values.len;
    }
    if column.array_uuid_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindArrayUUID; rows = column.array_uuid_values.len;
    }
    if column.array_uint64_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindArrayUInt64; rows = column.array_uint64_values.len;
    }
    if column.array_bool_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindArrayBool; rows = column.array_bool_values.len;
    }
    if column.array_int32_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = if column.kind == ClickHouseNativeInputKindArrayDate32
            { ClickHouseNativeInputKindArrayDate32 } else { ClickHouseNativeInputKindArrayInt32 };
        rows = column.array_int32_values.len;
    }
    if column.array_uint32_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = if column.kind == ClickHouseNativeInputKindArrayDateTime
            { ClickHouseNativeInputKindArrayDateTime } else { ClickHouseNativeInputKindArrayUInt32 };
        rows = column.array_uint32_values.len;
    }
    if column.array_float32_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindArrayFloat32; rows = column.array_float32_values.len;
    }
    if column.array_float64_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindArrayFloat64; rows = column.array_float64_values.len;
    }
    if column.array_int8_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindArrayInt8; rows = column.array_int8_values.len;
    }
    if column.array_uint8_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindArrayUInt8; rows = column.array_uint8_values.len;
    }
    if column.array_int16_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindArrayInt16; rows = column.array_int16_values.len;
    }
    if column.array_uint16_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = if column.kind == ClickHouseNativeInputKindArrayDate
            { ClickHouseNativeInputKindArrayDate } else { ClickHouseNativeInputKindArrayUInt16 };
        rows = column.array_uint16_values.len;
    }
    if column.bool_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindBool; rows = column.bool_values.len;
    }
    if column.string_values.len > 0 {
        if payload_kind != 0 { return -1; }
        payload_kind = ClickHouseNativeInputKindString; rows = column.string_values.len;
    }
    if payload_kind == 0 { payload_kind = column.kind; }
    if payload_kind != column.kind { return -1; }
    return rows;
}

fn clickhouse_native_insert_column_type(column: ClickHouseNativeInputColumn) -> u8[>..] {
    if column.kind == ClickHouseNativeInputKindInt64 { return "Int64"; }
    if column.kind == ClickHouseNativeInputKindUInt64 { return "UInt64"; }
    if column.kind == ClickHouseNativeInputKindInt32 { return "Int32"; }
    if column.kind == ClickHouseNativeInputKindUInt32 { return "UInt32"; }
    if column.kind == ClickHouseNativeInputKindInt16 { return "Int16"; }
    if column.kind == ClickHouseNativeInputKindUInt16 { return "UInt16"; }
    if column.kind == ClickHouseNativeInputKindInt8 { return "Int8"; }
    if column.kind == ClickHouseNativeInputKindUInt8 { return "UInt8"; }
    if column.kind == ClickHouseNativeInputKindFloat32 { return "Float32"; }
    if column.kind == ClickHouseNativeInputKindFloat64 { return "Float64"; }
    if column.kind == ClickHouseNativeInputKindDate { return "Date"; }
    if column.kind == ClickHouseNativeInputKindDate32 { return "Date32"; }
    if column.kind == ClickHouseNativeInputKindDateTime { return "DateTime"; }
    if column.kind == ClickHouseNativeInputKindDateTime64 {
        if column.datetime_scale > 9 { return ""; }
        return ClickHouseNativeDateTime64TypeNames[column.datetime_scale];
    }
    if column.kind == ClickHouseNativeInputKindUUID { return "UUID"; }
    if column.kind == ClickHouseNativeInputKindIPv4 { return "IPv4"; }
    if column.kind == ClickHouseNativeInputKindIPv6 { return "IPv6"; }
    if column.kind == ClickHouseNativeInputKindFixedString {
        var type_name: u8[>..] = "FixedString(";
        format(type_name, column.fixed_string_width);
        type_name.push(')');
        return type_name;
    }
    if column.kind == ClickHouseNativeInputKindDecimal { return clickhouse_native_insert_decimal_type(column); }
    if column.kind == ClickHouseNativeInputKindArrayInt64 { return "Array(Int64)"; }
    if column.kind == ClickHouseNativeInputKindArrayString { return "Array(String)"; }
    if column.kind == ClickHouseNativeInputKindArrayUUID { return "Array(UUID)"; }
    if column.kind == ClickHouseNativeInputKindArrayUInt64 { return "Array(UInt64)"; }
    if column.kind == ClickHouseNativeInputKindArrayBool { return "Array(Bool)"; }
    if column.kind == ClickHouseNativeInputKindArrayInt32 { return "Array(Int32)"; }
    if column.kind == ClickHouseNativeInputKindArrayUInt32 { return "Array(UInt32)"; }
    if column.kind == ClickHouseNativeInputKindArrayFloat32 { return "Array(Float32)"; }
    if column.kind == ClickHouseNativeInputKindArrayFloat64 { return "Array(Float64)"; }
    if column.kind == ClickHouseNativeInputKindArrayInt8 { return "Array(Int8)"; }
    if column.kind == ClickHouseNativeInputKindArrayUInt8 { return "Array(UInt8)"; }
    if column.kind == ClickHouseNativeInputKindArrayInt16 { return "Array(Int16)"; }
    if column.kind == ClickHouseNativeInputKindArrayUInt16 { return "Array(UInt16)"; }
    if column.kind == ClickHouseNativeInputKindArrayDate { return "Array(Date)"; }
    if column.kind == ClickHouseNativeInputKindArrayDate32 { return "Array(Date32)"; }
    if column.kind == ClickHouseNativeInputKindArrayDateTime { return "Array(DateTime)"; }
    if column.kind == ClickHouseNativeInputKindArrayDateTime64 {
        if column.datetime_scale > 9 { return ""; }
        var type_name: u8[>..] = "Array(";
        type_name.append(ClickHouseNativeDateTime64TypeNames[column.datetime_scale]);
        type_name.push(')');
        return type_name;
    }
    if column.kind == ClickHouseNativeInputKindBool { return "Bool"; }
    if column.kind == ClickHouseNativeInputKindString { return "String"; }
    return "";
}

fn clickhouse_native_append_u64_le(output: u8[>..]&, value: u64) {
    for byte_index in 8 { output.push(((value >> (byte_index * 8)) & 0xFF) as! u8); }
}

fn clickhouse_native_append_u32_le(output: u8[>..]&, value: u32) {
    for byte_index in 4 { output.push(((value >> (byte_index * 8)) & 0xFF) as! u8); }
}

fn clickhouse_native_append_u16_le(output: u8[>..]&, value: u16) {
    for byte_index in 2 { output.push(((value >> (byte_index * 8)) & 0xFF) as! u8); }
}

// ClickHouseNativeInputBlock serializes primitive typed columns using the
// native columnar block format used by clickhouse-go's Batch.Send.
fn ClickHouseNativeInputBlock(revision: u64, columns: const ClickHouseNativeInputColumn[:]) -> u8[>..], bool {
    if columns.len == 0 || columns.len > 100000 { return [], false; }
    let rows = clickhouse_native_insert_column_rows(columns[0]);
    if rows < 0 || rows > 1000000 || (rows > 0 && columns.len as! u64 > ClickHouseNativeMaxResultCells / (rows as! u64)) {
        return [], false;
    }
    for column_index in columns.len {
        let column = columns[column_index];
        if clickhouse_native_insert_column_rows(column) != rows { return [], false; }
    }

    var output: u8[>..] = [];
    if revision > 0 { output.append([1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0]); }
    output.append(ClickHouseVarUInt(columns.len as! u64));
    output.append(ClickHouseVarUInt(rows as! u64));
    for column in columns {
        clickhouse_native_append_string(output, column.name);
        clickhouse_native_append_string(output, clickhouse_native_insert_column_type(column));
        if revision >= ClickHouseNativeCustomSerializationRevision { output.push(0); }
        if column.kind == ClickHouseNativeInputKindInt64 {
            for value in column.signed_values { clickhouse_native_append_u64_le(output, value as! u64); }
        } else if column.kind == ClickHouseNativeInputKindUInt64 {
            for value in column.unsigned_values { clickhouse_native_append_u64_le(output, value); }
        } else if column.kind == ClickHouseNativeInputKindInt32 {
            for value in column.int32_values { clickhouse_native_append_u32_le(output, value as! u32); }
        } else if column.kind == ClickHouseNativeInputKindUInt32 {
            for value in column.uint32_values { clickhouse_native_append_u32_le(output, value); }
        } else if column.kind == ClickHouseNativeInputKindInt16 {
            for value in column.int16_values { clickhouse_native_append_u16_le(output, value as! u16); }
        } else if column.kind == ClickHouseNativeInputKindUInt16 {
            for value in column.uint16_values { clickhouse_native_append_u16_le(output, value); }
        } else if column.kind == ClickHouseNativeInputKindInt8 {
            for value in column.int8_values { output.push(value as! u8); }
        } else if column.kind == ClickHouseNativeInputKindUInt8 {
            for value in column.uint8_values { output.push(value); }
        } else if column.kind == ClickHouseNativeInputKindFloat32 {
            for value in column.float32_values { binary::write_f32le(output, value); }
        } else if column.kind == ClickHouseNativeInputKindFloat64 {
            for value in column.float64_values { binary::write_f64le(output, value); }
        } else if column.kind == ClickHouseNativeInputKindDate {
            for value in column.date_days { clickhouse_native_append_u16_le(output, value); }
        } else if column.kind == ClickHouseNativeInputKindDate32 {
            for value in column.date32_days { clickhouse_native_append_u32_le(output, value as! u32); }
        } else if column.kind == ClickHouseNativeInputKindDateTime {
            for value in column.datetime_seconds { clickhouse_native_append_u32_le(output, value); }
        } else if column.kind == ClickHouseNativeInputKindDateTime64 {
            for value in column.datetime64_ticks { clickhouse_native_append_u64_le(output, value as! u64); }
        } else if column.kind == ClickHouseNativeInputKindUUID {
            for value in column.uuid_values {
                for half in 2 {
                    for byte_index in 8 { output.push(value[half * 8 + 7 - byte_index]); }
                }
            }
        } else if column.kind == ClickHouseNativeInputKindIPv4 {
            for value in column.ipv4_values { clickhouse_native_append_u32_le(output, value); }
        } else if column.kind == ClickHouseNativeInputKindIPv6 {
            for value in column.ipv6_values { output.append(value); }
        } else if column.kind == ClickHouseNativeInputKindFixedString {
            for value in column.fixed_string_values {
                if output.len + column.fixed_string_width > 16777207 { return [], false; }
                output.append(value);
                var padding = column.fixed_string_width - value.len;
                while padding > 0 { output.push(0); padding--; }
            }
        } else if column.kind == ClickHouseNativeInputKindDecimal {
            let type_name = clickhouse_native_insert_decimal_type(column);
            let scale, width = clickhouse_native_decimal_layout(type_name);
            if output.len + width * column.decimal_values.len > 16777207 { return [], false; }
            for value in column.decimal_values {
                let coefficient, value_ok = clickhouse_native_insert_decimal_coefficient(
                    value, column.decimal_precision, scale, width,
                );
                if !value_ok { return [], false; }
                output.append(coefficient);
            }
        } else if column.kind == ClickHouseNativeInputKindArrayInt64 || column.kind == ClickHouseNativeInputKindArrayDateTime64 {
            let value_count = clickhouse_native_insert_array_int64_value_count(column);
            if value_count < 0 || output.len + (column.array_int64_values.len + value_count) * 8 > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_int64_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_int64_values {
                for value in row { clickhouse_native_append_u64_le(output, value as! u64); }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayString {
            var needed_bytes = column.array_string_values.len * 8;
            if needed_bytes > 16777207 - output.len { return [], false; }
            for row in column.array_string_values {
                for value in row {
                    var prefix_size = 1;
                    var remaining = value.len;
                    while remaining >= 0x80 { prefix_size++; remaining >>= 7; }
                    if value.len > 16777207 - output.len - needed_bytes - prefix_size { return [], false; }
                    needed_bytes += prefix_size + value.len;
                }
            }
            var offset: u64 = 0;
            for row in column.array_string_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_string_values {
                for value in row { clickhouse_native_append_string(output, value); }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayUUID {
            let value_count = clickhouse_native_insert_array_uuid_value_count(column);
            if value_count < 0 || output.len + column.array_uuid_values.len * 8 + value_count * 16 > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_uuid_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_uuid_values {
                for value in row {
                    for half in 2 {
                        for byte_index in 8 { output.push(value[half * 8 + 7 - byte_index]); }
                    }
                }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayUInt64 {
            let value_count = clickhouse_native_insert_array_uint64_value_count(column);
            if value_count < 0 || output.len + (column.array_uint64_values.len + value_count) * 8 > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_uint64_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_uint64_values {
                for value in row { clickhouse_native_append_u64_le(output, value); }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayBool {
            let value_count = clickhouse_native_insert_array_bool_value_count(column);
            if value_count < 0 || output.len + column.array_bool_values.len + value_count > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_bool_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_bool_values {
                for value in row { if value { output.push(1); } else { output.push(0); } }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayInt32 || column.kind == ClickHouseNativeInputKindArrayDate32 {
            let value_count = clickhouse_native_insert_array_int32_value_count(column);
            if value_count < 0 || output.len + column.array_int32_values.len * 8 + value_count * 4 > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_int32_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_int32_values {
                for value in row { clickhouse_native_append_u32_le(output, value as! u32); }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayUInt32 || column.kind == ClickHouseNativeInputKindArrayDateTime {
            let value_count = clickhouse_native_insert_array_uint32_value_count(column);
            if value_count < 0 || output.len + column.array_uint32_values.len * 8 + value_count * 4 > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_uint32_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_uint32_values {
                for value in row { clickhouse_native_append_u32_le(output, value); }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayFloat32 {
            let value_count = clickhouse_native_insert_array_float32_value_count(column);
            if value_count < 0 || output.len + column.array_float32_values.len * 8 + value_count * 4 > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_float32_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_float32_values {
                for value in row { binary::write_f32le(output, value); }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayFloat64 {
            let value_count = clickhouse_native_insert_array_float64_value_count(column);
            if value_count < 0 || output.len + column.array_float64_values.len * 8 + value_count * 8 > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_float64_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_float64_values {
                for value in row { binary::write_f64le(output, value); }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayInt8 {
            let value_count = clickhouse_native_insert_array_int8_value_count(column);
            if value_count < 0 || output.len + column.array_int8_values.len * 8 + value_count > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_int8_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_int8_values {
                for value in row { output.push(value as! u8); }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayUInt8 {
            let value_count = clickhouse_native_insert_array_uint8_value_count(column);
            if value_count < 0 || output.len + column.array_uint8_values.len * 8 + value_count > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_uint8_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_uint8_values {
                for value in row { output.push(value); }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayInt16 {
            let value_count = clickhouse_native_insert_array_int16_value_count(column);
            if value_count < 0 || output.len + column.array_int16_values.len * 8 + value_count * 2 > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_int16_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_int16_values {
                for value in row { clickhouse_native_append_u16_le(output, value as! u16); }
            }
        } else if column.kind == ClickHouseNativeInputKindArrayUInt16 || column.kind == ClickHouseNativeInputKindArrayDate {
            let value_count = clickhouse_native_insert_array_uint16_value_count(column);
            if value_count < 0 || output.len + column.array_uint16_values.len * 8 + value_count * 2 > 16777207 {
                return [], false;
            }
            var offset: u64 = 0;
            for row in column.array_uint16_values {
                offset += row.len as! u64;
                clickhouse_native_append_u64_le(output, offset);
            }
            for row in column.array_uint16_values {
                for value in row { clickhouse_native_append_u16_le(output, value); }
            }
        } else if column.kind == ClickHouseNativeInputKindBool {
            for value in column.bool_values { if value { output.push(1); } else { output.push(0); } }
        } else if column.kind == ClickHouseNativeInputKindString {
            for value in column.string_values {
                if output.len + value.len + 10 > 16777207 { return [], false; }
                clickhouse_native_append_string(output, value);
            }
        } else { return [], false; }
        if output.len > 16777207 { return [], false; }
    }
    return output, true;
}

fn clickhouse_native_append_field_string(output: u8[>..]&, value: const u8[:]) {
    output.push('\'');
    for byte in value {
        if byte == '\'' { output.push('\\'); }
        output.push(byte);
    }
    output.push('\'');
}

fn clickhouse_native_read_string(input: const u8[:], offset: i64) -> const u8[:], i64, bool {
    let length, start, length_ok = ClickHouseReadVarUInt(input, offset);
    if !length_ok || length > 16777216 { return "", offset, false; }
    let end = start + (length as! i64);
    if end < start || end > input.len { return "", offset, false; }
    return input[start..end], end, true;
}

// ClickHouseNativeHello encodes the native TCP client hello and credentials.
fn ClickHouseNativeHello(database: const u8[:], username: const u8[:], password: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    output.append(ClickHouseVarUInt(0));
    clickhouse_native_append_string(output, "gotro-goose/1.0.0");
    output.append(ClickHouseVarUInt(1));
    output.append(ClickHouseVarUInt(0));
    output.append(ClickHouseVarUInt(ClickHouseNativeProtocolRevision));
    clickhouse_native_append_string(output, database);
    clickhouse_native_append_string(output, username);
    clickhouse_native_append_string(output, password);
    return output;
}

// ClickHouseNativeServerRevision validates a complete server Hello packet.
fn ClickHouseNativeServerRevision(input: const u8[:]) -> u64, bool {
    let packet_type, packet_end, packet_ok = ClickHouseReadVarUInt(input, 0);
    if !packet_ok || packet_type != 0 { return 0, false; }
    let _, name_end, name_ok = clickhouse_native_read_string(input, packet_end);
    if !name_ok { return 0, false; }
    let _, major_end, major_ok = ClickHouseReadVarUInt(input, name_end);
    if !major_ok { return 0, false; }
    let _, minor_end, minor_ok = ClickHouseReadVarUInt(input, major_end);
    if !minor_ok { return 0, false; }
    let revision, revision_end, revision_ok = ClickHouseReadVarUInt(input, minor_end);
    if !revision_ok { return 0, false; }
    var cursor = revision_end;
    if revision >= ClickHouseNativeServerTimezoneRevision {
        let _, next, valid = clickhouse_native_read_string(input, cursor);
        if !valid { return 0, false; }
        cursor = next;
    }
    if revision >= ClickHouseNativeDisplayNameRevision {
        let _, next, valid = clickhouse_native_read_string(input, cursor);
        if !valid { return 0, false; }
        cursor = next;
    }
    if revision >= ClickHouseNativeVersionPatchRevision {
        let _, next, valid = ClickHouseReadVarUInt(input, cursor);
        if !valid { return 0, false; }
        cursor = next;
    }
    return revision, cursor == input.len;
}

fn ClickHouseNativeAddendum(revision: u64) -> u8[>..] {
    if revision >= ClickHouseNativeAddendumRevision { return ClickHouseVarUInt(0); }
    return [];
}

// ClickHouseNativeQueryRequestWithOptions follows clickhouse-go's native query
// encoding for string settings and string query parameters.
fn clickhouse_native_query_request_with_options_compression(
    query:               const u8[:], revision: u64,
    settings:            const ClickHouseNativeSetting[:], parameters: const ClickHouseNativeParameter[:],
    compression_enabled: bool,
) -> u8[>..], bool {
    if parameters.len > 0 && revision < ClickHouseNativeParametersRevision { return [], false; }
    var output: u8[>..] = [];
    output.append(ClickHouseVarUInt(1));
    clickhouse_native_append_string(output, ""); // query id

    output.push(1); // initial query
    clickhouse_native_append_string(output, ""); // initial user
    clickhouse_native_append_string(output, ""); // initial query id
    clickhouse_native_append_string(output, ""); // initial address
    if revision >= ClickHouseNativeQueryStartTimeRevision {
        for _ in 8 { output.push(0); } // little-endian start time in microseconds
    }
    output.push(1); // TCP interface
    clickhouse_native_append_string(output, ""); // OS user
    clickhouse_native_append_string(output, ""); // hostname
    clickhouse_native_append_string(output, "gotro-goose");
    output.append(ClickHouseVarUInt(1)); // client major
    output.append(ClickHouseVarUInt(0)); // client minor
    output.append(ClickHouseVarUInt(ClickHouseNativeProtocolRevision));
    if revision >= ClickHouseNativeQuotaKeyRevision { clickhouse_native_append_string(output, ""); }
    if revision >= ClickHouseNativeDistributedDepthRevision { output.append(ClickHouseVarUInt(0)); }
    if revision >= ClickHouseNativeVersionPatchRevision { output.append(ClickHouseVarUInt(0)); }
    if revision >= ClickHouseNativeOpenTelemetryRevision { output.push(0); }
    if revision >= ClickHouseNativeParallelReplicasRevision {
        output.append(ClickHouseVarUInt(0));
        output.append(ClickHouseVarUInt(0));
        output.append(ClickHouseVarUInt(0));
    }

    for setting in settings {
        if setting.key.len == 0 { return [], false; }
        clickhouse_native_append_string(output, setting.key);
        if revision <= 54429 {
            var value: u64 = 0;
            if setting.value == "true" { value = 1; }
            else if setting.value == "false" { value = 0; }
            else {
                let parsed, valid = parse_int(setting.value);
                if !valid { return [], false; }
                value = parsed as! u64;
            }
            output.append(ClickHouseVarUInt(value));
        } else {
            var flags: u64 = 0;
            if setting.important { flags |= ClickHouseNativeSettingFlagImportant; }
            if setting.custom { flags |= ClickHouseNativeSettingFlagCustom; }
            output.append(ClickHouseVarUInt(flags));
            if setting.custom {
                var field_dump: u8[>..] = [];
                clickhouse_native_append_field_string(field_dump, setting.value);
                clickhouse_native_append_string(output, field_dump);
            } else {
                clickhouse_native_append_string(output, setting.value);
            }
        }
    }
    clickhouse_native_append_string(output, ""); // settings terminator
    if revision >= ClickHouseNativeInterserverSecretRevision { clickhouse_native_append_string(output, ""); }
    output.push(2); // complete query stage
    output.push(if compression_enabled { 1 } else { 0 });
    clickhouse_native_append_string(output, query);
    if revision >= ClickHouseNativeParametersRevision {
        for parameter in parameters {
            if parameter.key.len == 0 { return [], false; }
            let parameter_text, parameter_ok = clickhouse_native_parameter_text(parameter);
            if !parameter_ok { return [], false; }
            clickhouse_native_append_string(output, parameter.key);
            output.append(ClickHouseVarUInt(ClickHouseNativeSettingFlagCustom));
            var field_dump: u8[>..] = [];
            clickhouse_native_append_field_string(field_dump, parameter_text);
            clickhouse_native_append_string(output, field_dump);
        }
        clickhouse_native_append_string(output, ""); // parameters terminator
    }
    return output, true;
}

fn ClickHouseNativeQueryRequestWithOptions(
    query:    const u8[:], revision: u64,
    settings: const ClickHouseNativeSetting[:], parameters: const ClickHouseNativeParameter[:],
) -> u8[>..], bool {
    return clickhouse_native_query_request_with_options_compression(query, revision, settings, parameters, false);
}

// ClickHouseNativeQueryRequest keeps the simple parameter-free request API.
fn ClickHouseNativeQueryRequest(query: const u8[:], revision: u64) -> u8[>..] {
    var no_settings:   ClickHouseNativeSetting[>..]   = [];
    var no_parameters: ClickHouseNativeParameter[>..] = [];
    let request, _ = ClickHouseNativeQueryRequestWithOptions(query, revision, no_settings, no_parameters);
    return request;
}

fn clickhouse_native_error(call: const u8[:]) -> http::Error {
    return http::Error { call: call, code: 22 };
}

fn clickhouse_native_tls_flush(client: ClickHouseNativeClient&) -> bool {
    var wire: u8[16384] = [0; 16384];
    loop {
        let count = tls::drain(client.tls_conn, wire);
        if count <= 0 { return count == 0; }
        if http::send_all(client.socket, wire[..count], client.timeout_ms).code != 0 { return false; }
    }
}

fn clickhouse_native_send(client: ClickHouseNativeClient&, bytes: const u8[:]) -> http::Error {
    if !client.tls_enabled { return http::send_all(client.socket, bytes, client.timeout_ms); }
    let written = tls::write(client.tls_conn, bytes);
    if written != bytes.len || !clickhouse_native_tls_flush(client) {
        return http::Error { call: "ClickHouse native TLS write", code: 5 };
    }
    return http::Error { call: "", code: 0 };
}

fn clickhouse_native_tls_receive(client: ClickHouseNativeClient&, max_length: i64) -> u8[>..], i64 {
    if max_length <= 0 { return [], 0; }
    if client.tls_pending_offset < client.tls_pending_len {
        let count = if client.tls_pending_len - client.tls_pending_offset < max_length
            { client.tls_pending_len - client.tls_pending_offset } else { max_length };
        var output: u8[>..] = [];
        output.append(client.tls_pending[client.tls_pending_offset..client.tls_pending_offset + count]);
        client.tls_pending_offset += count;
        if client.tls_pending_offset == client.tls_pending_len {
            client.tls_pending_len = 0;
            client.tls_pending_offset = 0;
        }
        return output, count;
    }
    var cleartext: u8[16384] = [0; 16384];
    var wire:      u8[16384] = [0; 16384];
    loop {
        let count = tls::read(client.tls_conn, cleartext);
        if count > 0 {
            for index in count { client.tls_pending[index] = cleartext[index]; }
            client.tls_pending_len = count;
            client.tls_pending_offset = 0;
            let take = if count < max_length { count } else { max_length };
            var output: u8[>..] = [];
            output.append(client.tls_pending[..take]);
            client.tls_pending_offset = take;
            if client.tls_pending_offset == client.tls_pending_len {
                client.tls_pending_len = 0;
                client.tls_pending_offset = 0;
            }
            return output, take;
        }
        if count != tls::WANT_INPUT { return [], count; }
        let wire_count = http::recv(client.socket, wire, client.timeout_ms);
        if wire_count <= 0 || tls::feed(client.tls_conn, wire[..wire_count]) != wire_count { return [], wire_count; }
    }
}

fn clickhouse_native_read_transport_exact(client: ClickHouseNativeClient&, length: i64) -> u8[>..], i64 {
    if length < 0 || length > 16777216 { return [], -22; }
    var output:  u8[>..]  = [];
    var scratch: u8[4096] = [0; 4096];
    while output.len < length {
        let remaining = length - output.len;
        let request_size = if remaining > scratch.len { scratch.len } else { remaining };
        if client.tls_enabled {
            let bytes, received = clickhouse_native_tls_receive(client, request_size);
            if received <= 0 { return [], received; }
            output.append(bytes);
        } else {
            let received = http::recv(client.socket, scratch[..request_size], client.timeout_ms);
            if received <= 0 { return [], received; }
            output.append(scratch[..received]);
        }
    }
    return output, 0;
}

fn clickhouse_native_load_compressed_frame(client: ClickHouseNativeClient&) -> bool {
    let checksum, checksum_code = clickhouse_native_read_transport_exact(client, 16);
    if checksum_code != 0 { return false; }
    let header, header_code = clickhouse_native_read_transport_exact(client, 9);
    if header_code != 0 { return false; }
    var compressed_size: u64 = 0;
    for byte_index in 4 {
        compressed_size |= (header[1 + byte_index] as! u64) << (byte_index * 8);
    }
    if compressed_size < 9 || compressed_size > 16777216 { return false; }
    let payload, payload_code = clickhouse_native_read_transport_exact(client, (compressed_size - 9) as! i64);
    if payload_code != 0 { return false; }
    var frame: u8[>..] = [];
    frame.append(checksum);
    frame.append(header);
    frame.append(payload);
    let decoded, decoded_ok = NativeCompression::ClickHouseNativeDecompressFrame(frame);
    if !decoded_ok || decoded.len == 0 { return false; }
    client.last_error = copy(decoded);
    client.compressed_offset = 0;
    return true;
}

fn clickhouse_native_read_exact(client: ClickHouseNativeClient&, length: i64) -> u8[>..], i64 {
    if !client.compression_active {
        let output, code = clickhouse_native_read_transport_exact(client, length);
        return output, code;
    }
    if length < 0 || length > 16777216 { return [], -22; }
    var output: u8[>..] = [];
    while output.len < length {
        if client.compressed_offset >= client.last_error.len {
            if !clickhouse_native_load_compressed_frame(client) { return [], -22; }
        }
        let remaining = length - output.len;
        let available = client.last_error.len - client.compressed_offset;
        let take = if remaining < available { remaining } else { available };
        if take <= 0 { return [], -22; }
        output.append(client.last_error[client.compressed_offset..client.compressed_offset + take]);
        client.compressed_offset += take;
    }
    return output, 0;
}

fn clickhouse_native_begin_compressed_block(client: ClickHouseNativeClient&) -> bool {
    if client.compression_active { return false; }
    client.last_error = [];
    client.compressed_offset = 0;
    client.compression_active = client.compression_enabled;
    return true;
}

fn clickhouse_native_end_compressed_block(client: ClickHouseNativeClient&) -> bool {
    if !client.compression_active {
        client.compressed_offset = 0;
        return true;
    }
    let complete = client.compressed_offset == client.last_error.len;
    client.compression_active = false;
    client.last_error = [];
    client.compressed_offset = 0;
    return complete;
}

fn clickhouse_native_begin_server_data_block(client: ClickHouseNativeClient&) -> bool {
    if !clickhouse_native_read_string(client) { return false; }
    return clickhouse_native_begin_compressed_block(client);
}

fn clickhouse_native_read_varuint(client: ClickHouseNativeClient&) -> u64, bool {
    var value: u64 = 0;
    var shift = 0;
    for _ in 10 {
        let byte, code = clickhouse_native_read_exact(client, 1);
        if code != 0 { return 0, false; }
        let part = (byte[0] & 0x7F) as! u64;
        if shift == 63 && part > 1 { return 0, false; }
        value |= part << shift;
        if (byte[0] & 0x80) == 0 { return value, true; }
        shift += 7;
    }
    return 0, false;
}

fn clickhouse_native_read_string(client: ClickHouseNativeClient&) -> bool {
    let length, length_ok = clickhouse_native_read_varuint(client);
    if !length_ok || length > 16777216 { return false; }
    let _, code = clickhouse_native_read_exact(client, length as! i64);
    return code == 0;
}

fn clickhouse_native_read_string_value(client: ClickHouseNativeClient&) -> u8[>..], bool {
    let length, length_ok = clickhouse_native_read_varuint(client);
    if !length_ok || length > 16777216 { return [], false; }
    let value, code = clickhouse_native_read_exact(client, length as! i64);
    if code != 0 { return [], false; }
    return value, true;
}

fn clickhouse_native_read_bool(client: ClickHouseNativeClient&) -> bool, bool {
    let value, code = clickhouse_native_read_exact(client, 1);
    if code != 0 { return false, false; }
    return value[0] != 0, true;
}

fn clickhouse_native_read_int32(client: ClickHouseNativeClient&) -> i32, bool {
    let value, code = clickhouse_native_read_exact(client, 4);
    if code != 0 { return 0, false; }
    let raw = value[0] | ((value[1] as! u32) << 8)
        | ((value[2] as! u32) << 16) | ((value[3] as! u32) << 24);
    return raw as! i32, true;
}

fn clickhouse_native_server_error(client: ClickHouseNativeClient&, code: i32, name: const u8[:], message: const u8[:]) -> http::Error {
    client.last_error = [];
    client.last_error.append(name);
    client.last_error.append(": ");
    client.last_error.append(message);
    return http::Error { call: "ClickHouse native server exception", code: code };
}

fn clickhouse_native_skip_progress(client: ClickHouseNativeClient&) -> bool {
    let _, rows_ok = clickhouse_native_read_varuint(client);
    let _, bytes_ok = clickhouse_native_read_varuint(client);
    let _, total_ok = clickhouse_native_read_varuint(client);
    if !rows_ok || !bytes_ok || !total_ok { return false; }
    if client.revision >= ClickHouseNativeClientWriteInfoRevision {
        let _, wrote_rows_ok = clickhouse_native_read_varuint(client);
        let _, wrote_bytes_ok = clickhouse_native_read_varuint(client);
        if !wrote_rows_ok || !wrote_bytes_ok { return false; }
    }
    if client.revision >= ClickHouseNativeProtocolRevision {
        let _, elapsed_ok = clickhouse_native_read_varuint(client);
        if !elapsed_ok { return false; }
    }
    return true;
}

fn clickhouse_native_skip_profile_info(client: ClickHouseNativeClient&) -> bool {
    let _, rows_ok = clickhouse_native_read_varuint(client);
    let _, blocks_ok = clickhouse_native_read_varuint(client);
    let _, bytes_ok = clickhouse_native_read_varuint(client);
    let _, applied_ok = clickhouse_native_read_bool(client);
    let _, rows_before_ok = clickhouse_native_read_varuint(client);
    let _, calculated_ok = clickhouse_native_read_bool(client);
    return rows_ok && blocks_ok && bytes_ok && applied_ok && rows_before_ok && calculated_ok;
}

// This no-row execution path decodes the block header and column descriptors,
// but deliberately refuses non-empty result blocks. Closing on that case
// prevents leaving unread column bytes on a connection that could be reused.
fn clickhouse_native_skip_empty_block(client: ClickHouseNativeClient&) -> bool {
    if client.revision > 0 {
        let _, overflow_mode_ok = clickhouse_native_read_varuint(client);
        let _, bucket_overflow_ok = clickhouse_native_read_bool(client);
        let _, bucket_num_ok = clickhouse_native_read_varuint(client);
        let _, bucket_value_ok = clickhouse_native_read_int32(client);
        let _, block_info_end_ok = clickhouse_native_read_varuint(client);
        if !overflow_mode_ok || !bucket_overflow_ok || !bucket_num_ok || !bucket_value_ok || !block_info_end_ok {
            return false;
        }
    }
    let columns, columns_ok = clickhouse_native_read_varuint(client);
    let rows, rows_ok = clickhouse_native_read_varuint(client);
    if !columns_ok || !rows_ok || columns > 100000 || rows > 1000000000 { return false; }
    for _ in columns {
        if !clickhouse_native_read_string(client)
            || !clickhouse_native_read_string(client) { return false; }
        if client.revision >= ClickHouseNativeCustomSerializationRevision {
            let has_custom_serialization, custom_flag_ok = clickhouse_native_read_bool(client);
            if !custom_flag_ok || has_custom_serialization { return false; }
        }
    }
    return rows == 0;
}

fn clickhouse_native_read_block_info(client: ClickHouseNativeClient&) -> bool {
    if client.revision == 0 { return true; }
    for _ in 64 {
        let field, field_ok = clickhouse_native_read_varuint(client);
        if !field_ok { return false; }
        if field == 0 { return true; }
        if field == 1 {
            let _, overflow_ok = clickhouse_native_read_bool(client);
            if !overflow_ok { return false; }
        } else if field == 2 {
            let _, bucket_ok = clickhouse_native_read_int32(client);
            if !bucket_ok { return false; }
        } else { return false; }
    }
    return false;
}

fn clickhouse_native_read_string_cell(client: ClickHouseNativeClient&, result: ClickHouseNativeResult&, index: i64, fixed_width: i64) -> bool {
    var value: u8[>..] = [];
    if fixed_width == 0 {
        let string_value, value_ok = clickhouse_native_read_string_value(client);
        if !value_ok { return false; }
        value.append(string_value);
    } else {
        let fixed_value, read_code = clickhouse_native_read_exact(client, fixed_width);
        if read_code != 0 { return false; }
        value.append(fixed_value);
    }
    let text_offset, text_length, text_stored = clickhouse_native_append_text(result, value);
    if !text_stored { return false; }
    result.cells[index] = ClickHouseNativeCell { kind: ClickHouseNativeCellString, text_offset: text_offset, text_length: text_length };
    return true;
}

fn clickhouse_native_uuid_text(wire_value: const u8[:]) -> u8[>..], bool {
    if wire_value.len != 16 { return [], false; }
    let hex = "0123456789abcdef";
    var text: u8[>..] = [];
    for index in 16 {
        if index == 4 || index == 6 || index == 8 || index == 10 { text.push('-'); }
        let wire_index = if index < 8 { 7 - index } else { 23 - index };
        let byte = wire_value[wire_index];
        text.push(hex[(byte >> 4) as! i64]);
        text.push(hex[(byte & 0x0f) as! i64]);
    }
    return text, true;
}

fn clickhouse_native_read_uuid_cell(
    client: ClickHouseNativeClient&, result: ClickHouseNativeResult&, index: i64,
) -> bool {
    let wire_value, read_code = clickhouse_native_read_exact(client, 16);
    if read_code != 0 { return false; }
    let text, text_ok = clickhouse_native_uuid_text(wire_value);
    if !text_ok { return false; }
    let text_offset, text_length, text_stored = clickhouse_native_append_text(result, text);
    if !text_stored { return false; }
    result.cells[index] = ClickHouseNativeCell {
        kind: ClickHouseNativeCellString, text_offset: text_offset, text_length: text_length,
    };
    return true;
}

fn clickhouse_native_ipv4_text(wire_value: const u8[:]) -> u8[>..], bool {
    if wire_value.len != 4 { return [], false; }
    return str(wire_value[3], ".", wire_value[2], ".", wire_value[1], ".", wire_value[0]), true;
}

// IPv6 output uses valid lowercase hexadecimal groups without zero compression.
fn clickhouse_native_ipv6_text(wire_value: const u8[:]) -> u8[>..], bool {
    if wire_value.len != 16 { return [], false; }
    let hex = "0123456789abcdef";
    var text: u8[>..] = [];
    for group in 8 {
        if group > 0 { text.push(':'); }
        let value = ((wire_value[group * 2] as! u64) << 8) | wire_value[group * 2 + 1];
        var started = false;
        for nibble in 4 {
            let shift = (3 - nibble) * 4;
            let digit = ((value >> shift) & 0x0F) as! i64;
            if digit != 0 || started || nibble == 3 {
                text.push(hex[digit]);
                started = true;
            }
        }
    }
    return text, true;
}

fn clickhouse_native_read_ipv4_cell(
    client: ClickHouseNativeClient&, result: ClickHouseNativeResult&, index: i64,
) -> bool {
    let wire_value, read_code = clickhouse_native_read_exact(client, 4);
    if read_code != 0 { return false; }
    let text, text_ok = clickhouse_native_ipv4_text(wire_value);
    if !text_ok { return false; }
    let text_offset, text_length, text_stored = clickhouse_native_append_text(result, text);
    if !text_stored { return false; }
    result.cells[index] = ClickHouseNativeCell {
        kind: ClickHouseNativeCellString, text_offset: text_offset, text_length: text_length,
    };
    return true;
}

fn clickhouse_native_read_ipv6_cell(
    client: ClickHouseNativeClient&, result: ClickHouseNativeResult&, index: i64,
) -> bool {
    let wire_value, read_code = clickhouse_native_read_exact(client, 16);
    if read_code != 0 { return false; }
    let text, text_ok = clickhouse_native_ipv6_text(wire_value);
    if !text_ok { return false; }
    let text_offset, text_length, text_stored = clickhouse_native_append_text(result, text);
    if !text_stored { return false; }
    result.cells[index] = ClickHouseNativeCell {
        kind: ClickHouseNativeCellString, text_offset: text_offset, text_length: text_length,
    };
    return true;
}

fn clickhouse_native_read_array_json_value(
    client: ClickHouseNativeClient&, element_type: const u8[:], output: u8[>..]&, server_timezone_utc: bool,
) -> bool {
    let nullable_inner = clickhouse_native_type_parameters(element_type, "Nullable");
    let effective_type = if nullable_inner.len > 0 { nullable_inner } else { element_type };
    if effective_type == "UUID" {
        let wire_value, read_code = clickhouse_native_read_exact(client, 16);
        if read_code != 0 { return false; }
        let text, text_ok = clickhouse_native_uuid_text(wire_value);
        if !text_ok { return false; }
        json::format_string(output, text);
        return true;
    }
    if effective_type == "IPv4" || effective_type == "IPv6" {
        let width = if effective_type == "IPv4" { 4 } else { 16 };
        let wire_value, read_code = clickhouse_native_read_exact(client, width);
        if read_code != 0 { return false; }
        var text: u8[>..] = [];
        var text_ok = false;
        if effective_type == "IPv4" {
            let ipv4, ipv4_ok = clickhouse_native_ipv4_text(wire_value);
            text.append(ipv4);
            text_ok = ipv4_ok;
        } else {
            let ipv6, ipv6_ok = clickhouse_native_ipv6_text(wire_value);
            text.append(ipv6);
            text_ok = ipv6_ok;
        }
        if !text_ok { return false; }
        json::format_string(output, text);
        return true;
    }
    let kind, width = clickhouse_native_cell_layout(effective_type);
    if kind == ClickHouseNativeCellString {
        if width == 0 {
            let value, value_ok = clickhouse_native_read_string_value(client);
            if !value_ok { return false; }
            json::format_string(output, value);
        } else {
            let value, read_code = clickhouse_native_read_exact(client, width);
            if read_code != 0 { return false; }
            json::format_string(output, value);
        }
        return true;
    }

    let bytes, read_code = clickhouse_native_read_exact(client, width);
    if read_code != 0 { return false; }
    let decimal_scale, decimal_width = clickhouse_native_decimal_layout(effective_type);
    if decimal_width > 8 {
        if decimal_width != width { return false; }
        let coefficient, coefficient_ok = clickhouse_native_big_decimal_text(bytes);
        if !coefficient_ok { return false; }
        let decimal_value, decimal_ok = clickhouse_native_decimal_json_text(coefficient, decimal_scale);
        if !decimal_ok { return false; }
        output.append(decimal_value);
        return true;
    }
    let raw, raw_ok = clickhouse_native_little_endian(bytes, 0, width);
    if !raw_ok { return false; }
    if effective_type == "Date" {
        if raw > 65535 { return false; }
        let date = T::ToDateStr((raw as! i64) * 86400);
        json::format_string(output, date);
        return true;
    }
    if effective_type == "Date32" {
        let days = clickhouse_native_sign_extend(raw, width);
        if days < -25567 || days > 120529 { return false; }
        let date = T::ToDateStr(days * 86400);
        json::format_string(output, date);
        return true;
    }
    if clickhouse_native_datetime_type_is_utc(effective_type, server_timezone_utc) {
        let datetime_parameters = clickhouse_native_type_parameters(effective_type, "DateTime");
        if effective_type == "DateTime" || datetime_parameters.len > 0 {
            if kind != ClickHouseNativeCellUnsigned { return false; }
            json::format_string(output, T::ToDateTimeStr(raw as! i64));
            return true;
        }
        let scale = clickhouse_native_datetime64_scale(effective_type);
        if scale < 0 || kind != ClickHouseNativeCellSigned { return false; }
        let datetime, datetime_ok = clickhouse_native_datetime64_text(clickhouse_native_sign_extend(raw, width), scale);
        if !datetime_ok { return false; }
        json::format_string(output, datetime);
        return true;
    }
    if kind == ClickHouseNativeCellSigned {
        let signed_value = clickhouse_native_sign_extend(raw, width);
        if decimal_width > 0 {
            let decimal_value, decimal_ok = clickhouse_native_decimal_json_text(str(signed_value), decimal_scale);
            if !decimal_ok { return false; }
            output.append(decimal_value);
        } else {
            json::format_int(output, signed_value);
        }
    } else if kind == ClickHouseNativeCellUnsigned {
        format_uint(output, raw);
    } else if kind == ClickHouseNativeCellBool {
        if raw > 1 { return false; }
        json::format_bool(output, raw == 1);
    } else if kind == ClickHouseNativeCellFloat32Bits {
        var big_endian: u8[4] = [0; 4];
        for i in 4 { big_endian[i] = bytes[3 - i]; }
        let value, value_ok = binary::read_f32be(big_endian, 0);
        if !value_ok { return false; }
        output.append(str(value));
    } else if kind == ClickHouseNativeCellFloat64Bits {
        var big_endian: u8[8] = [0; 8];
        for i in 8 { big_endian[i] = bytes[7 - i]; }
        let value, value_ok = binary::read_f64be(big_endian, 0);
        if !value_ok { return false; }
        output.append(str(value));
    } else {
        return false;
    }
    return true;
}

fn clickhouse_native_load_json_datetime_location(
    column_type: const u8[:], server_timezone: const u8[:], location: T::Location&,
) -> bool {
    let timezone, timezone_ok = clickhouse_native_datetime_timezone_name(column_type, server_timezone);
    return timezone_ok && T::LoadLocation(timezone, location);
}

fn clickhouse_native_read_array_json_datetime_value_at_location(
    client:   ClickHouseNativeClient&, element_type: const u8[:], output: u8[>..]&,
    location: T::Location&,
) -> bool {
    let nullable_inner = clickhouse_native_type_parameters(element_type, "Nullable");
    let effective_type = if nullable_inner.len > 0 { nullable_inner } else { element_type };
    let kind, width = clickhouse_native_cell_layout(effective_type);
    let bytes, read_code = clickhouse_native_read_exact(client, width);
    if read_code != 0 { return false; }
    let raw, raw_ok = clickhouse_native_little_endian(bytes, 0, width);
    if !raw_ok { return false; }
    let datetime_parameters = clickhouse_native_type_parameters(effective_type, "DateTime");
    if effective_type == "DateTime" || datetime_parameters.len > 0 {
        if kind != ClickHouseNativeCellUnsigned || width != 4 { return false; }
        let local_seconds, location_ok = T::UnixAtLocation(raw as! i64, location);
        if !location_ok { return false; }
        json::format_string(output, T::ToDateTimeStr(local_seconds));
        return true;
    }
    let scale = clickhouse_native_datetime64_scale(effective_type);
    if scale < 0 || kind != ClickHouseNativeCellSigned || width != 8 { return false; }
    let datetime, datetime_ok = clickhouse_native_datetime64_location_text(
        clickhouse_native_sign_extend(raw, width), scale, location,
    );
    if !datetime_ok { return false; }
    json::format_string(output, datetime);
    return true;
}

fn clickhouse_native_read_json_scalar_value(
    client:              ClickHouseNativeClient&, element_type: const u8[:], output: u8[>..]&,
    server_timezone_utc: bool, location: T::Location&, use_location: bool,
) -> bool {
    if use_location {
        return clickhouse_native_read_array_json_datetime_value_at_location(
            client, element_type, output, location,
        );
    }
    return clickhouse_native_read_array_json_value(client, element_type, output, server_timezone_utc);
}

fn clickhouse_native_read_map_json_key(
    client: ClickHouseNativeClient&, key_type: const u8[:], output: u8[>..]&,
) -> bool {
    if key_type == "String" || key_type == "UUID" || clickhouse_native_fixed_string_width(key_type) > 0 {
        return clickhouse_native_read_array_json_value(client, key_type, output, false);
    }
    if !clickhouse_native_integer_key_type(key_type) { return false; }
    let kind, width = clickhouse_native_cell_layout(key_type);
    if kind != ClickHouseNativeCellSigned && kind != ClickHouseNativeCellUnsigned { return false; }
    let bytes, read_code = clickhouse_native_read_exact(client, width);
    if read_code != 0 { return false; }
    let raw, raw_ok = clickhouse_native_little_endian(bytes, 0, width);
    if !raw_ok { return false; }
    var text: u8[>..] = [];
    if kind == ClickHouseNativeCellSigned {
        format_int(text, clickhouse_native_sign_extend(raw, width));
    } else {
        format_uint(text, raw);
    }
    json::format_string(output, text);
    return true;
}

fn clickhouse_native_read_array_json_column(
    client:  ClickHouseNativeClient&, result: ClickHouseNativeResult&, first_cell: i64,
    columns: u64, rows: u64, column_index: u64, column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let declared_element_type = clickhouse_native_array_json_element_type(column_type);
    if declared_element_type.len == 0 { return false; }
    let nullable_element_type = clickhouse_native_type_parameters(declared_element_type, "Nullable");
    let element_type = if nullable_element_type.len > 0 { nullable_element_type } else { declared_element_type };
    let use_location = clickhouse_native_datetime_json_needs_location(element_type, result.server_timezone_utc);
    var location = T::Location { .. };
    if use_location && !clickhouse_native_load_json_datetime_location(element_type, result.server_timezone, location) {
        return false;
    }

    var offsets:         u64[>..] = [];
    var previous_offset: u64      = 0;
    for _ in rows {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < previous_offset || offset > ClickHouseNativeMaxResultCells { return false; }
        offsets.push(offset);
        previous_offset = offset;
    }

    var element_null_map: u8[>..] = [];
    if nullable_element_type.len > 0 && previous_offset > 0 {
        let values, read_code = clickhouse_native_read_exact(client, previous_offset as! i64);
        if read_code != 0 { return false; }
        element_null_map.append(values);
        for is_null in element_null_map { if is_null > 1 { return false; } }
    }

    var first_element: u64 = 0;
    for row in rows {
        let last_element = offsets[row as! i64];
        var json_row: u8[>..] = [];
        json_row.push('[');
        var element = first_element;
        while element < last_element {
            if element > first_element { json_row.push(','); }
            var encoded_value: u8[>..] = [];
            if !clickhouse_native_read_json_scalar_value(
                client, element_type, encoded_value, result.server_timezone_utc, location, use_location,
            ) { return false; }
            if nullable_element_type.len > 0 && element_null_map[element as! i64] == 1 {
                json_row.append("null");
            } else {
                json_row.append(encoded_value);
            }
            if json_row.len as! u64 > ClickHouseNativeMaxResultText { return false; }
            element++;
        }
        json_row.push(']');
        first_element = last_element;

        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, json_row) { return false; }
        let index = first_cell + (row as! i64) * (columns as! i64) + (column_index as! i64);
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[index] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, json_row);
            if !text_stored { return false; }
            result.cells[index] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
    }
    return first_element == previous_offset;
}

// Decode Tuple-field Map chains iteratively. Each level's native offsets,
// encoded keys, and nullable-value bitmap stay in caller-owned scratch storage;
// the scalar/array leaf uses readers that cannot recurse into Array(Tuple).
fn clickhouse_native_read_tuple_map_append_leaf_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_base: i64,
) -> i64, bool {
    var leaf_result = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
    leaf_result.server_timezone.append(result.server_timezone);
    for _ in rows { leaf_result.cells.push(ClickHouseNativeCell { .. }); }
    let outer_null_start = if outer_null_base >= 0 { outer_null_base } else { 0 };
    let outer_null_end = if outer_null_base >= 0 { outer_null_base + rows as! i64 } else { 0 };
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 || !clickhouse_native_map_json_key_supported(column_type[key_start..key_end]) {
        return -1, false;
    }
    let raw_value_type = column_type[value_start..value_end];
    let nullable_value = clickhouse_native_type_parameters(raw_value_type, "Nullable");
    let value_type = if nullable_value.len > 0 { nullable_value } else { raw_value_type };
    let _, _, array_supported = clickhouse_native_array_json_type(value_type);
    let scalar_supported = clickhouse_native_array_json_scalar_type(value_type);
    let decoded = if array_supported {
        clickhouse_native_read_array_tuple_map_array_json_column(
            client, leaf_result, rows, column_type,
            result.map_json_null_map[outer_null_start..outer_null_end],
        )
    } else if scalar_supported {
        clickhouse_native_read_array_tuple_map_scalar_json_column(
            client, leaf_result, rows, column_type,
            result.map_json_null_map[outer_null_start..outer_null_end],
        )
    } else {
        false
    };
    if !decoded { return -1, false; }
    if leaf_result.text.len as! u64 > ClickHouseNativeMaxResultText
        || result.text.len as! u64 > ClickHouseNativeMaxResultText - leaf_result.text.len as! u64 {
        return -1, false;
    }
    let leaf_text_base = result.text.len;
    result.text.append(leaf_result.text);
    let output_base = result.map_json_cells.len;
    if output_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
    for cell in leaf_result.cells {
        if cell.kind == ClickHouseNativeCellJson {
            if cell.text_offset < 0 || cell.text_length < 0
                || cell.text_offset as! u64 > leaf_result.text.len as! u64
                || cell.text_length as! u64 > leaf_result.text.len as! u64 - cell.text_offset as! u64 {
                return -1, false;
            }
            result.map_json_cells.push(ClickHouseNativeCell {
                kind:        ClickHouseNativeCellJson,
                text_offset: leaf_text_base + cell.text_offset, text_length: cell.text_length,
            });
        } else {
            result.map_json_cells.push(cell);
        }
    }
    return output_base, true;
}

fn clickhouse_native_read_tuple_map_nested_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    if !clickhouse_native_tuple_map_nested_supported(column_type, 0)
        || rows > ClickHouseNativeMaxResultCells
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) { return false; }
    for is_null in outer_null_map { if is_null > 1 { return false; } }

    clickhouse_native_reset_map_json_scratch(result);
    var root_null_base: i64 = -1;
    if outer_null_map.len > 0 {
        root_null_base = result.map_json_null_map.len;
        result.map_json_null_map.append(outer_null_map);
    }

    var levels:       ClickHouseNativeTupleMapLevel[>..] = [];
    var current_type: u8[>..]                            = [];
    current_type.append(column_type);
    var current_rows:        u64 = rows;
    var inherited_null_base: i64 = root_null_base;
    var leaf_output_base:    i64 = -1;
    var found_leaf = false;

    for _ in ClickHouseNativeMaxTypeDepth {
        let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(current_type);
        if key_start < 0 || !clickhouse_native_map_json_key_supported(current_type[key_start..key_end]) {
            clickhouse_native_reset_map_json_scratch(result);
            return false;
        }
        let raw_value_type = current_type[value_start..value_end];
        let nullable_value_type = clickhouse_native_type_parameters(raw_value_type, "Nullable");
        let value_type = if nullable_value_type.len > 0 { nullable_value_type } else { raw_value_type };
        var next_type: u8[>..] = [];
        next_type.append(value_type);
        var key_type: u8[>..] = [];
        key_type.append(current_type[key_start..key_end]);
        let _, _, array_supported = clickhouse_native_array_json_type(value_type);
        if clickhouse_native_array_json_scalar_type(value_type) || array_supported {
            let output_base, leaf_ok = clickhouse_native_read_tuple_map_append_leaf_json_column(
                client, result, current_rows, current_type, inherited_null_base,
            );
            if !leaf_ok {
                clickhouse_native_reset_map_json_scratch(result);
                return false;
            }
            leaf_output_base = output_base;
            found_leaf = true;
            break;
        }

        let nested_key_start, _, _, _ = clickhouse_native_map_json_layout(value_type);
        if nested_key_start < 0 || current_rows > ClickHouseNativeMaxResultCells
            || result.map_json_offsets.len as! u64 > ClickHouseNativeMaxResultCells - current_rows {
            clickhouse_native_reset_map_json_scratch(result);
            return false;
        }
        let offsets_base = result.map_json_offsets.len;
        var entry_count: u64 = 0;
        for _ in current_rows {
            let bytes, read_code = clickhouse_native_read_exact(client, 8);
            if read_code != 0 {
                clickhouse_native_reset_map_json_scratch(result);
                return false;
            }
            let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
            if !offset_ok || offset < entry_count || offset > ClickHouseNativeMaxResultCells {
                clickhouse_native_reset_map_json_scratch(result);
                return false;
            }
            result.map_json_offsets.push(offset);
            entry_count = offset;
        }

        if result.map_json_key_offsets.len as! u64 > ClickHouseNativeMaxResultCells - entry_count
            || result.map_json_key_lengths.len as! u64 > ClickHouseNativeMaxResultCells - entry_count {
            clickhouse_native_reset_map_json_scratch(result);
            return false;
        }
        let keys_base = result.map_json_key_offsets.len;
        for _ in entry_count {
            var encoded_key: u8[>..] = [];
            if !clickhouse_native_read_map_json_key(
                client, key_type, encoded_key,
            ) || result.map_json_key_text.len as! u64 + encoded_key.len as! u64 > ClickHouseNativeMaxResultText {
                clickhouse_native_reset_map_json_scratch(result);
                return false;
            }
            result.map_json_key_offsets.push(result.map_json_key_text.len);
            result.map_json_key_lengths.push(encoded_key.len);
            result.map_json_key_text.append(encoded_key);
        }

        var value_null_base: i64 = -1;
        if nullable_value_type.len > 0 && entry_count > 0 {
            if result.map_json_null_map.len as! u64 > ClickHouseNativeMaxResultCells - entry_count {
                clickhouse_native_reset_map_json_scratch(result);
                return false;
            }
            value_null_base = result.map_json_null_map.len;
            let values, read_code = clickhouse_native_read_exact(client, entry_count as! i64);
            if read_code != 0 {
                clickhouse_native_reset_map_json_scratch(result);
                return false;
            }
            result.map_json_null_map.append(values);
            for is_null in values {
                if is_null > 1 {
                    clickhouse_native_reset_map_json_scratch(result);
                    return false;
                }
            }
        }

        levels.push(ClickHouseNativeTupleMapLevel {
            rows:            current_rows, entries: entry_count, offsets_base: offsets_base,
            keys_base:       keys_base, value_null_base: value_null_base,
            outer_null_base: inherited_null_base,
        });
        current_rows = entry_count;
        current_type.clear();
        current_type.append(next_type);
        inherited_null_base = value_null_base;
    }
    if !found_leaf {
        clickhouse_native_reset_map_json_scratch(result);
        return false;
    }

    var child_output_base = leaf_output_base;
    var level_index = levels.len - 1;
    while level_index >= 0 {
        let level = levels[level_index];
        if level.rows > ClickHouseNativeMaxResultCells
            || result.map_json_cells.len as! u64 > ClickHouseNativeMaxResultCells - level.rows {
            clickhouse_native_reset_map_json_scratch(result);
            return false;
        }
        if child_output_base < 0
            || child_output_base as! u64 > result.map_json_cells.len as! u64
            || level.entries > result.map_json_cells.len as! u64 - child_output_base as! u64 {
            clickhouse_native_reset_map_json_scratch(result);
            return false;
        }
        let output_base = result.map_json_cells.len;
        var first_entry: u64 = 0;
        for row in level.rows {
            let last_entry = result.map_json_offsets[level.offsets_base + row as! i64];
            if last_entry < first_entry || last_entry > level.entries {
                clickhouse_native_reset_map_json_scratch(result);
                return false;
            }
            var json_row: u8[>..] = "{";
            var entry = first_entry;
            while entry < last_entry {
                if entry > first_entry { json_row.push(','); }
                let key_index = level.keys_base + entry as! i64;
                let key_offset = result.map_json_key_offsets[key_index];
                let key_length = result.map_json_key_lengths[key_index];
                json_row.append(result.map_json_key_text[key_offset..key_offset + key_length]);
                json_row.push(':');
                if level.value_null_base >= 0
                    && result.map_json_null_map[level.value_null_base + entry as! i64] == 1 {
                    json_row.append("null");
                } else {
                    let child_value = result.map_json_cells[child_output_base + entry as! i64];
                    if child_value.kind == ClickHouseNativeCellNull {
                        json_row.append("null");
                    } else if child_value.kind == ClickHouseNativeCellJson
                        && child_value.text_offset >= 0 && child_value.text_length >= 0
                        && child_value.text_offset as! u64 <= result.text.len as! u64
                        && child_value.text_length as! u64 <= result.text.len as! u64 - child_value.text_offset as! u64 {
                        json_row.append(result.text[
                            child_value.text_offset..child_value.text_offset + child_value.text_length
                        ]);
                    } else {
                        clickhouse_native_reset_map_json_scratch(result);
                        return false;
                    }
                }
                if json_row.len as! u64 > ClickHouseNativeMaxResultText {
                    clickhouse_native_reset_map_json_scratch(result);
                    return false;
                }
                entry++;
            }
            if last_entry > level.entries {
                clickhouse_native_reset_map_json_scratch(result);
                return false;
            }
            json_row.push('}');
            var validation_tree = S::JsonTree { .. };
            if !S::JsonParseTree(validation_tree, json_row) {
                clickhouse_native_reset_map_json_scratch(result);
                return false;
            }
            if level.outer_null_base >= 0
                && result.map_json_null_map[level.outer_null_base + row as! i64] == 1 {
                result.map_json_cells.push(ClickHouseNativeCell { kind: ClickHouseNativeCellNull });
            } else {
                let text_offset, text_length, text_stored = clickhouse_native_append_text(result, json_row);
                if !text_stored {
                    clickhouse_native_reset_map_json_scratch(result);
                    return false;
                }
                result.map_json_cells.push(ClickHouseNativeCell {
                    kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
                });
            }
            first_entry = last_entry;
        }
        if first_entry != level.entries {
            clickhouse_native_reset_map_json_scratch(result);
            return false;
        }
        child_output_base = output_base;
        level_index--;
    }

    if child_output_base < 0 || child_output_base as! u64 + rows > result.map_json_cells.len as! u64 {
        clickhouse_native_reset_map_json_scratch(result);
        return false;
    }
    for row in rows { result.cells[row as! i64] = result.map_json_cells[child_output_base + row as! i64]; }
    clickhouse_native_reset_map_json_scratch(result);
    return true;
}

fn clickhouse_native_read_tuple_map_scalar_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 { return false; }
    let key_type = column_type[key_start..key_end];
    let value_type = column_type[value_start..value_end];
    let nullable_value_type = clickhouse_native_type_parameters(value_type, "Nullable");
    let value_element_type = if nullable_value_type.len > 0 { nullable_value_type } else { value_type };
    let tuple_field_count, _, tuple_supported = clickhouse_native_tuple_json_field_count(value_element_type);
    if tuple_supported {
        if tuple_field_count <= 0 || !clickhouse_native_map_json_key_supported(key_type)
            || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) { return false; }
        return clickhouse_native_read_tuple_map_tuple_json_column(
            client, result, rows, column_type, outer_null_map,
        );
    }
    return clickhouse_native_read_tuple_map_field_json_column(
        client, result, rows, column_type, outer_null_map,
    );
}

fn clickhouse_native_read_tuple_map_field_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 { return false; }
    let value_type = column_type[value_start..value_end];
    let nullable_value = clickhouse_native_type_parameters(value_type, "Nullable");
    let value_element_type = if nullable_value.len > 0 { nullable_value } else { value_type };
    let nested_key_start, _, _, _ = clickhouse_native_map_json_layout(value_element_type);
    if nested_key_start >= 0 {
        return clickhouse_native_read_tuple_map_nested_json_column(
            client, result, rows, column_type, outer_null_map,
        );
    }
    return clickhouse_native_read_tuple_map_simple_json_column(
        client, result, rows, column_type, outer_null_map,
    );
}

fn clickhouse_native_read_tuple_map_simple_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 { return false; }
    let key_type = column_type[key_start..key_end];
    let value_type = column_type[value_start..value_end];
    let nullable_value_type = clickhouse_native_type_parameters(value_type, "Nullable");
    let value_element_type = if nullable_value_type.len > 0 { nullable_value_type } else { value_type };
    let _, array_depth, array_supported = clickhouse_native_array_json_type(value_element_type);
    let _, _, array_tuple_supported = clickhouse_native_array_tuple_supported_fields(value_element_type);
    let scalar_supported = clickhouse_native_array_json_scalar_type(value_element_type);
    if !clickhouse_native_map_json_key_supported(key_type)
        || (!scalar_supported && !array_supported && !array_tuple_supported)
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) { return false; }
    for is_null in outer_null_map { if is_null > 1 { return false; } }
    let use_location = scalar_supported
        && clickhouse_native_datetime_json_needs_location(value_element_type, result.server_timezone_utc);
    var location = T::Location { .. };
    if use_location && !clickhouse_native_load_json_datetime_location(
        value_element_type, result.server_timezone, location,
    ) { return false; }

    var offsets:         u64[>..] = [];
    var previous_offset: u64      = 0;
    for _ in rows {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < previous_offset || offset > ClickHouseNativeMaxResultCells { return false; }
        offsets.push(offset);
        previous_offset = offset;
    }

    var key_offsets: i64[>..] = [];
    var key_lengths: i64[>..] = [];
    var key_text:    u8[>..]  = [];
    for _ in previous_offset {
        var encoded_key: u8[>..] = [];
        if !clickhouse_native_read_map_json_key(client, key_type, encoded_key) { return false; }
        if key_text.len as! u64 + encoded_key.len as! u64 > ClickHouseNativeMaxResultText { return false; }
        key_offsets.push(key_text.len);
        key_lengths.push(encoded_key.len);
        key_text.append(encoded_key);
    }

    var value_null_map: u8[>..] = [];
    if nullable_value_type.len > 0 && previous_offset > 0 {
        let values, read_code = clickhouse_native_read_exact(client, previous_offset as! i64);
        if read_code != 0 { return false; }
        value_null_map.append(values);
        for is_null in value_null_map { if is_null > 1 { return false; } }
    }

    var array_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
    array_values.server_timezone.append(result.server_timezone);
    if array_supported {
        for _ in previous_offset { array_values.cells.push(ClickHouseNativeCell { .. }); }
        let parsed = if array_depth > 4 {
            clickhouse_native_read_deep_array_json_column(
                client, array_values, 0, 1, previous_offset, 0, value_element_type, value_null_map,
            )
        } else if array_depth == 4 {
            clickhouse_native_read_4d_array_json_column(
                client, array_values, 0, 1, previous_offset, 0, value_element_type, value_null_map,
            )
        } else if array_depth == 3 {
            clickhouse_native_read_3d_array_json_column(
                client, array_values, 0, 1, previous_offset, 0, value_element_type, value_null_map,
            )
        } else if array_depth == 2 {
            clickhouse_native_read_nested_array_json_column(
                client, array_values, 0, 1, previous_offset, 0, value_element_type, value_null_map,
            )
        } else {
            clickhouse_native_read_array_json_column(
                client, array_values, 0, 1, previous_offset, 0, value_element_type, value_null_map,
            )
        };
        if !parsed { return false; }
    } else if array_tuple_supported {
        for _ in previous_offset { array_values.cells.push(ClickHouseNativeCell { .. }); }
        if !clickhouse_native_read_array_tuple_scalar_array_json_column(
            client, array_values, 0, 1, previous_offset, 0, value_element_type, value_null_map,
        ) { return false; }
    }

    var value_offsets: i64[>..] = [];
    var value_lengths: i64[>..] = [];
    var value_text:    u8[>..]  = [];
    if scalar_supported {
        for _ in previous_offset {
            var encoded_value: u8[>..] = [];
            if !clickhouse_native_read_json_scalar_value(
                client, value_element_type, encoded_value, result.server_timezone_utc, location, use_location,
            ) { return false; }
            if value_text.len as! u64 + encoded_value.len as! u64 > ClickHouseNativeMaxResultText { return false; }
            value_offsets.push(value_text.len);
            value_lengths.push(encoded_value.len);
            value_text.append(encoded_value);
        }
    }

    var first_entry: u64 = 0;
    for row in rows {
        let last_entry = offsets[row as! i64];
        var json_row: u8[>..] = "{";
        var entry = first_entry;
        while entry < last_entry {
            if entry > first_entry { json_row.push(','); }
            let key_offset = key_offsets[entry as! i64];
            let key_length = key_lengths[entry as! i64];
            json_row.append(key_text[key_offset..key_offset + key_length]);
            json_row.push(':');
            if nullable_value_type.len > 0 && value_null_map[entry as! i64] == 1 {
                json_row.append("null");
            } else if array_supported || array_tuple_supported {
                let array_value = array_values.cells[entry as! i64];
                if array_value.kind == ClickHouseNativeCellNull {
                    json_row.append("null");
                } else if array_value.kind == ClickHouseNativeCellJson {
                    json_row.append(array_values.text[
                        array_value.text_offset..array_value.text_offset + array_value.text_length
                    ]);
                } else {
                    return false;
                }
            } else {
                let value_offset = value_offsets[entry as! i64];
                let value_length = value_lengths[entry as! i64];
                json_row.append(value_text[value_offset..value_offset + value_length]);
            }
            if json_row.len as! u64 > ClickHouseNativeMaxResultText { return false; }
            entry++;
        }
        json_row.push('}');
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, json_row) { return false; }
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[row as! i64] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, json_row);
            if !text_stored { return false; }
            result.cells[row as! i64] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
        first_entry = last_entry;
    }
    return first_entry == previous_offset;
}

// Decode a Map whose values are Tuples with scalar, scalar-array, or Map fields.
// This avoids calling the recursive general tuple reader from inside itself.
fn clickhouse_native_read_tuple_map_tuple_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 { return false; }
    let key_type = column_type[key_start..key_end];
    let value_type = column_type[value_start..value_end];
    let nullable_value = clickhouse_native_type_parameters(value_type, "Nullable");
    let tuple_type = if nullable_value.len > 0 { nullable_value } else { value_type };
    let fields, named, tuple_supported = clickhouse_native_tuple_json_fields(tuple_type);
    if !clickhouse_native_map_json_key_supported(key_type) || !tuple_supported || fields.len == 0
        || !clickhouse_native_tuple_map_fields_supported(tuple_type)
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) { return false; }
    for is_null in outer_null_map { if is_null > 1 { return false; } }

    var offsets:     u64[>..] = [];
    var entry_count: u64      = 0;
    for _ in rows {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < entry_count || offset > ClickHouseNativeMaxResultCells { return false; }
        offsets.push(offset);
        entry_count = offset;
    }
    if entry_count > 0 && fields.len as! u64 > ClickHouseNativeMaxResultCells / entry_count { return false; }

    var key_offsets: i64[>..] = [];
    var key_lengths: i64[>..] = [];
    var key_text:    u8[>..]  = [];
    for _ in entry_count {
        var encoded_key: u8[>..] = [];
        if !clickhouse_native_read_map_json_key(client, key_type, encoded_key) { return false; }
        if key_text.len as! u64 + encoded_key.len as! u64 > ClickHouseNativeMaxResultText { return false; }
        key_offsets.push(key_text.len);
        key_lengths.push(encoded_key.len);
        key_text.append(encoded_key);
    }

    var value_null_map: u8[>..] = [];
    if nullable_value.len > 0 && entry_count > 0 {
        let values, read_code = clickhouse_native_read_exact(client, entry_count as! i64);
        if read_code != 0 { return false; }
        value_null_map.append(values);
        for is_null in value_null_map { if is_null > 1 { return false; } }
    }

    let parameters = clickhouse_native_type_parameters(tuple_type, "Tuple");
    var field_bases:  i64[>..]                        = [];
    var field_values: ClickHouseNativeTupleValue[>..] = [];
    var field_text:   u8[>..]                         = [];
    for field_index in fields.len {
        let field = fields[field_index];
        let field_type = parameters[field.type_offset..field.type_offset + field.type_length];
        let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
        let scalar_type = if nullable_field.len > 0 { nullable_field } else { field_type };
        let _, array_depth, array_supported = clickhouse_native_array_json_type(field_type);
        let scalar_supported = clickhouse_native_array_json_scalar_type(field_type);
        let nested_map_supported = clickhouse_native_tuple_map_nested_supported(scalar_type, 0);
        if !scalar_supported && !array_supported && !nested_map_supported { return false; }

        var field_null_map: u8[>..] = [];
        if nullable_field.len > 0 && entry_count > 0 {
            let values, read_code = clickhouse_native_read_exact(client, entry_count as! i64);
            if read_code != 0 { return false; }
            field_null_map.append(values);
            for is_null in field_null_map { if is_null > 1 { return false; } }
        }

        var array_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
        array_values.server_timezone.append(result.server_timezone);
        if array_supported {
            for _ in entry_count { array_values.cells.push(ClickHouseNativeCell { .. }); }
            let parsed = if array_depth > 4 {
                clickhouse_native_read_deep_array_json_column(
                    client, array_values, 0, 1, entry_count, 0, field_type, field_null_map,
                )
            } else if array_depth == 4 {
                clickhouse_native_read_4d_array_json_column(
                    client, array_values, 0, 1, entry_count, 0, field_type, field_null_map,
                )
            } else if array_depth == 3 {
                clickhouse_native_read_3d_array_json_column(
                    client, array_values, 0, 1, entry_count, 0, field_type, field_null_map,
                )
            } else if array_depth == 2 {
                clickhouse_native_read_nested_array_json_column(
                    client, array_values, 0, 1, entry_count, 0, field_type, field_null_map,
                )
            } else {
                clickhouse_native_read_array_json_column(
                    client, array_values, 0, 1, entry_count, 0, field_type, field_null_map,
                )
            };
            if !parsed { return false; }
        }

        var nested_map_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
        nested_map_values.server_timezone.append(result.server_timezone);
        if nested_map_supported {
            for _ in entry_count { nested_map_values.cells.push(ClickHouseNativeCell { .. }); }
            if !clickhouse_native_read_tuple_map_field_json_column(
                client, nested_map_values, entry_count, field_type, field_null_map,
            ) { return false; }
        }

        let use_location = scalar_supported
            && clickhouse_native_datetime_json_needs_location(scalar_type, result.server_timezone_utc);
        var location = T::Location { .. };
        if use_location && !clickhouse_native_load_json_datetime_location(
            scalar_type, result.server_timezone, location,
        ) { return false; }

        field_bases.push(field_values.len);
        for entry in entry_count {
            var encoded: u8[>..] = [];
            if scalar_supported {
                if !clickhouse_native_read_json_scalar_value(
                    client, scalar_type, encoded, result.server_timezone_utc, location, use_location,
                ) { return false; }
                if nullable_field.len > 0 && field_null_map[entry as! i64] == 1 { encoded = "null"; }
            } else if array_supported {
                let array_value = array_values.cells[entry as! i64];
                if array_value.kind == ClickHouseNativeCellNull {
                    encoded = "null";
                } else if array_value.kind == ClickHouseNativeCellJson {
                    encoded.append(array_values.text[
                        array_value.text_offset..array_value.text_offset + array_value.text_length
                    ]);
                } else {
                    return false;
                }
            } else {
                let map_value = nested_map_values.cells[entry as! i64];
                if nullable_field.len > 0 && field_null_map[entry as! i64] == 1
                    || map_value.kind == ClickHouseNativeCellNull {
                    encoded = "null";
                } else if map_value.kind == ClickHouseNativeCellJson
                    && map_value.text_offset >= 0 && map_value.text_length >= 0
                    && map_value.text_offset as! u64 <= nested_map_values.text.len as! u64
                    && map_value.text_length as! u64 <= nested_map_values.text.len as! u64 - map_value.text_offset as! u64 {
                    encoded.append(nested_map_values.text[
                        map_value.text_offset..map_value.text_offset + map_value.text_length
                    ]);
                } else {
                    return false;
                }
            }
            if encoded.len as! u64 > ClickHouseNativeMaxResultText
                || field_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 { return false; }
            field_values.push(ClickHouseNativeTupleValue {
                text_offset: field_text.len, text_length: encoded.len,
            });
            field_text.append(encoded);
        }
    }

    var first_entry: u64 = 0;
    for row in rows {
        let last_entry = offsets[row as! i64];
        var json_row: u8[>..] = "{";
        var entry = first_entry;
        while entry < last_entry {
            if entry > first_entry { json_row.push(','); }
            let key_offset = key_offsets[entry as! i64];
            let key_length = key_lengths[entry as! i64];
            json_row.append(key_text[key_offset..key_offset + key_length]);
            json_row.push(':');
            if nullable_value.len > 0 && value_null_map[entry as! i64] == 1 {
                json_row.append("null");
            } else {
                json_row.push(if named { '{' } else { '[' });
                for field_index in fields.len {
                    if field_index > 0 { json_row.push(','); }
                    let field = fields[field_index];
                    if named {
                        json::format_string(json_row, clickhouse_native_tuple_name(parameters, field));
                        json_row.push(':');
                    }
                    let value = field_values[field_bases[field_index] + entry as! i64];
                    json_row.append(field_text[value.text_offset..value.text_offset + value.text_length]);
                    if json_row.len as! u64 > ClickHouseNativeMaxResultText { return false; }
                }
                json_row.push(if named { '}' } else { ']' });
            }
            if json_row.len as! u64 > ClickHouseNativeMaxResultText { return false; }
            entry++;
        }
        json_row.push('}');
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, json_row) { return false; }
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[row as! i64] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, json_row);
            if !text_stored { return false; }
            result.cells[row as! i64] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
        first_entry = last_entry;
    }
    return first_entry == entry_count;
}

fn clickhouse_native_tuple_append_null_map(
    client: ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
) -> i64, bool {
    if rows > ClickHouseNativeMaxResultCells
        || result.tuple_json_null_map.len as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
    let values, read_code = clickhouse_native_read_exact(client, rows as! i64);
    if read_code != 0 { return -1, false; }
    for is_null in values { if is_null > 1 { return -1, false; } }
    let base = result.tuple_json_null_map.len;
    result.tuple_json_null_map.append(values);
    return base, true;
}

fn clickhouse_native_read_array_tuple_leaf_json_column(
    client:     ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    field_type: const u8[:],
) -> i64, bool {
    let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
    let scalar_type = if nullable_field.len > 0 { nullable_field } else { field_type };
    let _, array_depth, array_supported = clickhouse_native_array_json_type(field_type);
    let scalar_supported = clickhouse_native_array_json_scalar_type(field_type);
    let map_supported = clickhouse_native_array_tuple_map_supported(scalar_type);
    if !scalar_supported && !array_supported && !map_supported { return -1, false; }

    var field_null_map: u8[>..] = [];
    if nullable_field.len > 0 && rows > 0 {
        let values, read_code = clickhouse_native_read_exact(client, rows as! i64);
        if read_code != 0 { return -1, false; }
        field_null_map.append(values);
        for is_null in field_null_map { if is_null > 1 { return -1, false; } }
    }

    var array_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
    array_values.server_timezone.append(result.server_timezone);
    if array_supported {
        for _ in rows { array_values.cells.push(ClickHouseNativeCell { .. }); }
        let parsed = if array_depth > 4 {
            clickhouse_native_read_deep_array_json_column(
                client, array_values, 0, 1, rows, 0, field_type, field_null_map,
            )
        } else if array_depth == 4 {
            clickhouse_native_read_4d_array_json_column(
                client, array_values, 0, 1, rows, 0, field_type, field_null_map,
            )
        } else if array_depth == 3 {
            clickhouse_native_read_3d_array_json_column(
                client, array_values, 0, 1, rows, 0, field_type, field_null_map,
            )
        } else if array_depth == 2 {
            clickhouse_native_read_nested_array_json_column(
                client, array_values, 0, 1, rows, 0, field_type, field_null_map,
            )
        } else {
            clickhouse_native_read_array_json_column(
                client, array_values, 0, 1, rows, 0, field_type, field_null_map,
            )
        };
        if !parsed { return -1, false; }
    }

    var map_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
    map_values.server_timezone.append(result.server_timezone);
    if map_supported {
        for _ in rows { map_values.cells.push(ClickHouseNativeCell { .. }); }
        if !clickhouse_native_read_tuple_map_scalar_json_column(
            client, map_values, rows, scalar_type, field_null_map,
        ) { return -1, false; }
    }

    let use_location = scalar_supported
        && clickhouse_native_datetime_json_needs_location(scalar_type, result.server_timezone_utc);
    var location = T::Location { .. };
    if use_location && !clickhouse_native_load_json_datetime_location(
        scalar_type, result.server_timezone, location,
    ) { return -1, false; }

    let output_base = result.tuple_json_values.len;
    if rows > ClickHouseNativeMaxResultCells
        || output_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
    for row in rows {
        var encoded: u8[>..] = [];
        if field_null_map.len > 0 && field_null_map[row as! i64] == 1 {
            encoded = "null";
        } else if scalar_supported {
            if !clickhouse_native_read_json_scalar_value(
                client, scalar_type, encoded, result.server_timezone_utc, location, use_location,
            ) { return -1, false; }
        } else if array_supported {
            let array_value = array_values.cells[row as! i64];
            if array_value.kind == ClickHouseNativeCellNull {
                encoded = "null";
            } else if array_value.kind == ClickHouseNativeCellJson {
                encoded.append(array_values.text[
                    array_value.text_offset..array_value.text_offset + array_value.text_length
                ]);
            } else {
                return -1, false;
            }
        } else {
            let map_value = map_values.cells[row as! i64];
            if map_value.kind == ClickHouseNativeCellNull {
                encoded = "null";
            } else if map_value.kind == ClickHouseNativeCellJson {
                encoded.append(map_values.text[
                    map_value.text_offset..map_value.text_offset + map_value.text_length
                ]);
            } else {
                return -1, false;
            }
        }
        if encoded.len as! u64 > ClickHouseNativeMaxResultText
            || result.tuple_json_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 {
            return -1, false;
        }
        let text_offset = result.tuple_json_text.len;
        let text_length = encoded.len;
        result.tuple_json_text.append(encoded);
        result.tuple_json_values.push(ClickHouseNativeTupleValue {
            text_offset: text_offset, text_length: text_length,
        });
    }
    return output_base, true;
}

recursive fn clickhouse_native_read_array_tuple_nested_tuple_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_base: i64, outer_null_count: i64, depth: i64,
) -> i64, bool {
    if depth >= ClickHouseNativeMaxTypeDepth
        || (outer_null_count > 0 && outer_null_count != rows as! i64)
        || !clickhouse_native_array_tuple_nested_tuple_supported(column_type, depth) {
        return -1, false;
    }
    let field_count, _, supported = clickhouse_native_tuple_json_field_count(column_type);
    if !supported || field_count <= 0
        || rows > 0 && field_count as! u64 > ClickHouseNativeMaxResultCells / rows { return -1, false; }
    let parameters = clickhouse_native_type_parameters(column_type, "Tuple");
    let field_value_base = result.tuple_json_field_bases.len;
    if result.tuple_json_field_bases.len as! u64 > ClickHouseNativeMaxResultCells
        || field_count as! u64 > ClickHouseNativeMaxResultCells - result.tuple_json_field_bases.len as! u64 {
        return -1, false;
    }
    for _ in field_count { result.tuple_json_field_bases.push(-1); }

    for field_index in field_count {
        let field, _, field_ok = clickhouse_native_tuple_json_field_at(column_type, field_index);
        if !field_ok { return -1, false; }
        let field_type = parameters[field.type_offset..field.type_offset + field.type_length];
        let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
        let effective_field = if nullable_field.len > 0 { nullable_field } else { field_type };
        var field_base: i64 = -1;
        if clickhouse_native_type_parameters(effective_field, "Tuple").len > 0 {
            var child_null_base: i64 = -1;
            if nullable_field.len > 0 && rows > 0 {
                let appended_null_base, null_ok = clickhouse_native_tuple_append_null_map(client, result, rows);
                if !null_ok { return -1, false; }
                child_null_base = appended_null_base;
            }
            let child_base, child_ok = clickhouse_native_read_array_tuple_nested_tuple_json_column(
                client, result, rows, effective_field, child_null_base,
                if nullable_field.len > 0 { rows as! i64 } else { 0 }, depth + 1,
            );
            if !child_ok { return -1, false; }
            field_base = child_base;
        } else {
            let leaf_base, leaf_ok = clickhouse_native_read_array_tuple_leaf_json_column(
                client, result, rows, field_type,
            );
            if !leaf_ok { return -1, false; }
            field_base = leaf_base;
        }
        result.tuple_json_field_bases[field_value_base + field_index] = field_base;
    }

    return clickhouse_native_build_nested_tuple_json_rows(
        result, rows, column_type, field_value_base, outer_null_base, outer_null_count,
    );
}

// This bounded decoder handles supported Tuple members nested inside Array layers.
// It uses shared tuple scratch buffers to keep recursive Tuple members bounded.
recursive fn clickhouse_native_read_nested_array_tuple_field_json_column(
    client:     ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    field_type: const u8[:], outer_null_map: const u8[:],
) -> i64, bool {
    let tuple_type, depth, supported = clickhouse_native_array_tuple_json_type(field_type);
    let fields, named, tuple_supported = clickhouse_native_tuple_json_fields(tuple_type);
    if !supported || !tuple_supported || fields.len == 0
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) {
        client.last_error = "unsupported nested ClickHouse Array(Tuple) shape";
        return -1, false;
    }
    let nullable_tuple = clickhouse_native_type_parameters(tuple_type, "Nullable");
    let effective_tuple = if nullable_tuple.len > 0 { nullable_tuple } else { tuple_type };
    let tuple_parameters = clickhouse_native_type_parameters(effective_tuple, "Tuple");
    if tuple_parameters.len == 0 { return -1, false; }

    var offsets:      u64[>..]                           = [];
    var level_starts: i64[ClickHouseNativeMaxArrayDepth] = [0; ClickHouseNativeMaxArrayDepth];
    var parent_count = rows;
    for level in depth {
        if parent_count > ClickHouseNativeMaxResultCells
            || offsets.len as! u64 > ClickHouseNativeMaxResultCells - parent_count { return -1, false; }
        level_starts[level] = offsets.len;
        var cumulative: u64 = 0;
        for _ in parent_count {
            let bytes, read_code = clickhouse_native_read_exact(client, 8);
            if read_code != 0 { return -1, false; }
            let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
            if !offset_ok || offset < cumulative || offset > ClickHouseNativeMaxResultCells { return -1, false; }
            offsets.push(offset);
            cumulative = offset;
        }
        parent_count = cumulative;
    }
    let tuple_count = parent_count;
    if tuple_count > 0 && fields.len as! u64 > ClickHouseNativeMaxResultCells / tuple_count {
        return -1, false;
    }
    let field_value_count = tuple_count * fields.len as! u64;

    var tuple_null_map: u8[>..] = [];
    if nullable_tuple.len > 0 && tuple_count > 0 {
        let values, read_code = clickhouse_native_read_exact(client, tuple_count as! i64);
        if read_code != 0 { return -1, false; }
        tuple_null_map.append(values);
        for is_null in tuple_null_map { if is_null > 1 { return -1, false; } }
    }

    var field_text:    u8[>..]  = [];
    var field_offsets: i64[>..] = [];
    var field_lengths: i64[>..] = [];
    var field_nulls:   u8[>..]  = [];
    for field_index in fields.len {
        let field = fields[field_index];
        let field_type = tuple_parameters[field.type_offset..field.type_offset + field.type_length];
        let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
        let scalar_type = if nullable_field.len > 0 { nullable_field } else { field_type };
        let map_key_type, map_value_type = clickhouse_native_map_json_types(scalar_type);
        let map_supported = map_key_type.len > 0 && map_value_type.len > 0;
        let nested_tuple_fields, _, nested_tuple_type_supported = clickhouse_native_tuple_json_fields(scalar_type);
        let nested_tuple_supported = nested_tuple_type_supported && nested_tuple_fields.len > 0;
        let _, array_depth, array_supported = clickhouse_native_array_json_type(field_type);
        let array_tuple_supported = clickhouse_native_array_tuple_scalar_array_leaf_supported(field_type);
        let array_tuple_nested_leaf_supported = clickhouse_native_array_tuple_nested_leaf_supported(field_type);
        let scalar_supported = clickhouse_native_array_json_scalar_type(field_type);
        if !scalar_supported && !array_supported && !array_tuple_supported && !array_tuple_nested_leaf_supported
            && !map_supported && !nested_tuple_supported {
            client.last_error = "unsupported field in nested ClickHouse Array(Tuple)";
            return -1, false;
        }

        var field_null_map: u8[>..] = [];
        if nullable_field.len > 0 && tuple_count > 0 {
            let values, read_code = clickhouse_native_read_exact(client, tuple_count as! i64);
            if read_code != 0 { return -1, false; }
            field_null_map.append(values);
            for is_null in field_null_map { if is_null > 1 { return -1, false; } }
        }

        var array_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
        array_values.server_timezone.append(result.server_timezone);
        var map_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
        map_values.server_timezone.append(result.server_timezone);
        let use_location = clickhouse_native_datetime_json_needs_location(scalar_type, result.server_timezone_utc);
        var location = T::Location { .. };
        if array_supported {
            for _ in tuple_count { array_values.cells.push(ClickHouseNativeCell { .. }); }
            let parsed = if array_depth > 4 {
                clickhouse_native_read_deep_array_json_column(
                    client, array_values, 0, 1, tuple_count, 0, field_type, field_null_map,
                )
            } else if array_depth == 4 {
                clickhouse_native_read_4d_array_json_column(
                    client, array_values, 0, 1, tuple_count, 0, field_type, field_null_map,
                )
            } else if array_depth == 3 {
                clickhouse_native_read_3d_array_json_column(
                    client, array_values, 0, 1, tuple_count, 0, field_type, field_null_map,
                )
            } else if array_depth == 2 {
                clickhouse_native_read_nested_array_json_column(
                    client, array_values, 0, 1, tuple_count, 0, field_type, field_null_map,
                )
            } else {
                clickhouse_native_read_array_json_column(
                    client, array_values, 0, 1, tuple_count, 0, field_type, field_null_map,
                )
            };
            if !parsed { return -1, false; }
        } else {
            if use_location && !clickhouse_native_load_json_datetime_location(
                scalar_type, result.server_timezone, location,
            ) { return -1, false; }
        }
        if map_supported {
            for _ in tuple_count { map_values.cells.push(ClickHouseNativeCell { .. }); }
            if !clickhouse_native_read_tuple_map_scalar_json_column(
                client, map_values, tuple_count, scalar_type, field_null_map,
            ) { return -1, false; }
        }
        var nested_tuple_output_base: i64 = -1;
        if nested_tuple_supported {
            var nested_null_base: i64 = -1;
            if field_null_map.len > 0 {
                if tuple_count > ClickHouseNativeMaxResultCells
                    || result.tuple_json_null_map.len as! u64 > ClickHouseNativeMaxResultCells - tuple_count {
                    return -1, false;
                }
                nested_null_base = result.tuple_json_null_map.len;
                result.tuple_json_null_map.append(field_null_map);
            }
            let nested_base, parsed = clickhouse_native_read_array_tuple_nested_tuple_json_column(
                client, result, tuple_count, scalar_type, nested_null_base, field_null_map.len, 1,
            );
            if !parsed { return -1, false; }
            nested_tuple_output_base = nested_base;
        }
        var nested_array_tuple_output_base: i64 = -1;
        if array_tuple_supported || array_tuple_nested_leaf_supported {
            var nested_base: i64 = -1;
            var parsed = false;
            if array_tuple_supported {
                nested_base, parsed = clickhouse_native_read_array_tuple_scalar_array_leaf_json_column(
                    client, result, tuple_count, field_type, field_null_map,
                );
            } else {
                nested_base, parsed = clickhouse_native_read_array_tuple_nested_leaf_json_column(
                    client, result, tuple_count, field_type, field_null_map,
                );
            }
            if !parsed {
                if client.last_error.len == 0 {
                    client.last_error = "failed to decode nested child Array(Tuple)";
                }
                return -1, false;
            }
            nested_array_tuple_output_base = nested_base;
        }

        for tuple_index in tuple_count {
            var encoded: u8[>..] = [];
            if array_supported {
                let array_value = array_values.cells[tuple_index as! i64];
                if field_null_map.len > 0 && field_null_map[tuple_index as! i64] == 1
                    || array_value.kind == ClickHouseNativeCellNull {
                    encoded = "null";
                } else if array_value.kind == ClickHouseNativeCellJson {
                    encoded.append(array_values.text[
                        array_value.text_offset..array_value.text_offset + array_value.text_length
                    ]);
                } else {
                    return -1, false;
                }
            } else if map_supported {
                let map_value = map_values.cells[tuple_index as! i64];
                if map_value.kind == ClickHouseNativeCellNull {
                    encoded = "null";
                } else if map_value.kind == ClickHouseNativeCellJson {
                    encoded.append(map_values.text[
                        map_value.text_offset..map_value.text_offset + map_value.text_length
                    ]);
                } else {
                    return -1, false;
                }
            } else if nested_tuple_supported {
                let nested_value = result.tuple_json_values[nested_tuple_output_base + tuple_index as! i64];
                if nested_value.text_offset < 0 || nested_value.text_length < 0
                    || nested_value.text_offset as! u64 > result.tuple_json_text.len as! u64
                    || nested_value.text_length as! u64 > result.tuple_json_text.len as! u64 - nested_value.text_offset as! u64 {
                    return -1, false;
                }
                encoded.append(result.tuple_json_text[
                    nested_value.text_offset..nested_value.text_offset + nested_value.text_length
                ]);
            } else if array_tuple_supported || array_tuple_nested_leaf_supported {
                let nested_value = result.tuple_json_values[nested_array_tuple_output_base + tuple_index as! i64];
                if nested_value.text_offset < 0 || nested_value.text_length < 0
                    || nested_value.text_offset as! u64 > result.tuple_json_text.len as! u64
                    || nested_value.text_length as! u64 > result.tuple_json_text.len as! u64 - nested_value.text_offset as! u64 {
                    return -1, false;
                }
                encoded.append(result.tuple_json_text[
                    nested_value.text_offset..nested_value.text_offset + nested_value.text_length
                ]);
            } else if !clickhouse_native_read_json_scalar_value(
                client, scalar_type, encoded, result.server_timezone_utc, location, use_location,
            ) { return -1, false; }
            if encoded.len as! u64 > ClickHouseNativeMaxResultText
                || field_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 {
                return -1, false;
            }
            field_offsets.push(field_text.len);
            field_lengths.push(encoded.len);
            field_text.append(encoded);
            field_nulls.push(if array_supported || array_tuple_supported || array_tuple_nested_leaf_supported
                || map_supported || nested_tuple_supported {
                    0
                } else if field_null_map.len > 0 {
                    field_null_map[tuple_index as! i64]
                } else {
                    0
                });
        }
    }
    if field_offsets.len as! u64 != field_value_count || field_lengths.len as! u64 != field_value_count
        || field_nulls.len as! u64 != field_value_count { return -1, false; }

    var tuple_text:    u8[>..]  = [];
    var tuple_offsets: i64[>..] = [];
    var tuple_lengths: i64[>..] = [];
    for tuple_index in tuple_count {
        var encoded: u8[>..] = [];
        if nullable_tuple.len > 0 && tuple_null_map[tuple_index as! i64] == 1 {
            encoded = "null";
        } else {
            encoded.push(if named { '{' } else { '[' });
            for field_index in fields.len {
                if field_index > 0 { encoded.push(','); }
                let field = fields[field_index];
                if named {
                    json::format_string(encoded, clickhouse_native_tuple_name(tuple_parameters, field));
                    encoded.push(':');
                }
                let value_index = field_index as! u64 * tuple_count + tuple_index;
                if field_nulls[value_index as! i64] == 1 {
                    encoded.append("null");
                } else {
                    let value_start = field_offsets[value_index as! i64];
                    let value_end = value_start + field_lengths[value_index as! i64];
                    if value_start < 0 || value_end < value_start || value_end > field_text.len { return -1, false; }
                    encoded.append(field_text[value_start..value_end]);
                }
                if encoded.len as! u64 > ClickHouseNativeMaxResultText { return -1, false; }
            }
            encoded.push(if named { '}' } else { ']' });
        }
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, encoded) { return -1, false; }
        if encoded.len as! u64 > ClickHouseNativeMaxResultText
            || tuple_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 { return -1, false; }
        tuple_offsets.push(tuple_text.len);
        tuple_lengths.push(encoded.len);
        tuple_text.append(encoded);
    }

    let output_base = result.tuple_json_values.len;
    if rows > ClickHouseNativeMaxResultCells
        || output_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
    for row in rows {
        var encoded: u8[>..] = [];
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            encoded = "null";
        } else {
            let root_start = level_starts[0] + row as! i64;
            let end = offsets[root_start];
            let start = if row == 0 { 0 } else { offsets[root_start - 1] };
            if !clickhouse_native_append_deep_array_json(
                encoded, offsets, level_starts, depth, 0, start, end, false, [],
                tuple_text, tuple_offsets, tuple_lengths,
            ) { return -1, false; }
        }
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, encoded) { return -1, false; }
        if encoded.len as! u64 > ClickHouseNativeMaxResultText
            || result.tuple_json_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 {
            return -1, false;
        }
        let text_offset = result.tuple_json_text.len;
        let text_length = encoded.len;
        result.tuple_json_text.append(encoded);
        result.tuple_json_values.push(ClickHouseNativeTupleValue {
            text_offset: text_offset, text_length: text_length,
        });
    }
    return output_base, true;
}

fn clickhouse_native_read_nested_tuple_field_json_column(
    client:              ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    field_type:          const u8[:], null_base: i64, null_count: i64,
    server_timezone_utc: bool, server_timezone: const u8[:],
) -> i64, bool {
    if null_count > 0 && null_count != rows as! i64 { return -1, false; }
    let output_base = result.tuple_json_values.len;
    if rows > ClickHouseNativeMaxResultCells
        || output_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
    var null_map: u8[>..] = [];
    if null_count > 0 { null_map.append(result.tuple_json_null_map[null_base..null_base + null_count]); }
    let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
    let complex_type = if nullable_field.len > 0 { nullable_field } else { field_type };
    let _, array_depth, array_supported = clickhouse_native_array_json_type(field_type);
    let _, array_map_supported = clickhouse_native_array_map_json_type(field_type);
    let _, _, array_tuple_supported = clickhouse_native_array_tuple_json_type(field_type);
    let map_key_type, map_value_type = clickhouse_native_map_json_types(complex_type);
    let map_supported = map_key_type.len > 0 && map_value_type.len > 0;
    if array_tuple_supported {
        return clickhouse_native_read_nested_array_tuple_field_json_column(
            client, result, rows, field_type, null_map,
        );
    }

    var decoded = ClickHouseNativeResult { server_timezone_utc: server_timezone_utc, .. };
    decoded.server_timezone.append(server_timezone);
    if array_supported || array_map_supported || map_supported {
        for _ in rows { decoded.cells.push(ClickHouseNativeCell { .. }); }
        let parsed = if array_supported {
            if array_depth > 4 {
                clickhouse_native_read_deep_array_json_column(
                    client, decoded, 0, 1, rows, 0, field_type, null_map,
                )
            } else if array_depth == 4 {
                clickhouse_native_read_4d_array_json_column(
                    client, decoded, 0, 1, rows, 0, field_type, null_map,
                )
            } else if array_depth == 3 {
                clickhouse_native_read_3d_array_json_column(
                    client, decoded, 0, 1, rows, 0, field_type, null_map,
                )
            } else if array_depth == 2 {
                clickhouse_native_read_nested_array_json_column(
                    client, decoded, 0, 1, rows, 0, field_type, null_map,
                )
            } else {
                clickhouse_native_read_array_json_column(
                    client, decoded, 0, 1, rows, 0, field_type, null_map,
                )
            }
        } else if array_map_supported {
            clickhouse_native_read_array_map_json_column(
                client, decoded, 0, 1, rows, 0, field_type, null_map,
            )
        } else {
            clickhouse_native_read_tuple_map_scalar_json_column(
                client, decoded, rows, complex_type, null_map,
            )
        };
        if !parsed { return -1, false; }
    }

    let use_location = clickhouse_native_datetime_json_needs_location(complex_type, server_timezone_utc);
    var location = T::Location { .. };
    if use_location && !clickhouse_native_load_json_datetime_location(
        complex_type, server_timezone, location,
    ) { return -1, false; }
    for row in rows {
        var encoded: u8[>..] = [];
        if array_supported || array_map_supported || map_supported {
            let value = decoded.cells[row as! i64];
            if value.kind == ClickHouseNativeCellNull {
                encoded = "null";
            } else if value.kind == ClickHouseNativeCellJson {
                encoded.append(decoded.text[value.text_offset..value.text_offset + value.text_length]);
            } else {
                return -1, false;
            }
        } else {
            if !clickhouse_native_read_json_scalar_value(
                client, complex_type, encoded, server_timezone_utc, location, use_location,
            ) { return -1, false; }
            if null_count > 0 && null_map[row as! i64] == 1 { encoded = "null"; }
        }
        if encoded.len as! u64 > ClickHouseNativeMaxResultText
            || result.tuple_json_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 {
            return -1, false;
        }
        let text_offset = result.tuple_json_text.len;
        let text_length = encoded.len;
        result.tuple_json_text.append(encoded);
        result.tuple_json_values.push(ClickHouseNativeTupleValue { text_offset: text_offset, text_length: text_length });
    }
    return output_base, true;
}

fn clickhouse_native_build_nested_tuple_json_rows(
    result:           ClickHouseNativeResult&, rows: u64, column_type: const u8[:],
    field_value_base: i64, outer_null_base: i64, outer_null_count: i64,
) -> i64, bool {
    let fields, named, supported = clickhouse_native_tuple_json_fields(column_type);
    if !supported || fields.len == 0 || (outer_null_count > 0 && outer_null_count != rows as! i64) {
        return -1, false;
    }
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let parameters = clickhouse_native_type_parameters(effective_type, "Tuple");
    let output_base = result.tuple_json_values.len;
    if rows > ClickHouseNativeMaxResultCells
        || output_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
    for row in rows {
        var json_row: u8[>..] = [];
        if outer_null_count > 0 && result.tuple_json_null_map[outer_null_base + row as! i64] == 1 {
            json_row = "null";
        } else {
            json_row.push(if named { '{' } else { '[' });
            for field_index in fields.len {
                if field_index > 0 { json_row.push(','); }
                let field = fields[field_index];
                if named {
                    json::format_string(json_row, clickhouse_native_tuple_name(parameters, field));
                    json_row.push(':');
                }
                let value_base = result.tuple_json_field_bases[field_value_base + field_index];
                let value_count = result.tuple_json_values.len as! u64;
                if value_base < 0 || value_count <= row
                    || value_base as! u64 > value_count - row - 1 {
                    return -1, false;
                }
                let value = result.tuple_json_values[value_base + row as! i64];
                if value.text_offset < 0 || value.text_length < 0
                    || value.text_offset as! u64 > result.tuple_json_text.len as! u64
                    || value.text_length as! u64 > result.tuple_json_text.len as! u64 - value.text_offset as! u64 {
                    return -1, false;
                }
                json_row.append(result.tuple_json_text[value.text_offset..value.text_offset + value.text_length]);
                if json_row.len as! u64 > ClickHouseNativeMaxResultText { return -1, false; }
            }
            json_row.push(if named { '}' } else { ']' });
        }
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, json_row) { return -1, false; }
        if json_row.len as! u64 > ClickHouseNativeMaxResultText
            || result.tuple_json_text.len as! u64 > ClickHouseNativeMaxResultText - json_row.len as! u64 {
            return -1, false;
        }
        let text_offset = result.tuple_json_text.len;
        let text_length = json_row.len;
        result.tuple_json_text.append(json_row);
        result.tuple_json_values.push(ClickHouseNativeTupleValue { text_offset: text_offset, text_length: text_length });
    }
    return output_base, true;
}

recursive fn clickhouse_native_read_array_tuple_scalar_nested_tuple_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_base: i64, outer_null_count: i64, depth: i64,
) -> i64, bool {
    if depth >= ClickHouseNativeMaxTypeDepth
        || (outer_null_count > 0 && outer_null_count != rows as! i64)
        || !clickhouse_native_array_tuple_scalar_nested_tuple_supported(column_type, depth) {
        return -1, false;
    }
    let field_count, _, supported = clickhouse_native_tuple_json_field_count(column_type);
    if !supported || field_count <= 0
        || rows > 0 && field_count as! u64 > ClickHouseNativeMaxResultCells / rows { return -1, false; }
    let descriptor_count = result.tuple_json_field_bases.len as! u64;
    if descriptor_count > ClickHouseNativeMaxResultCells
        || field_count as! u64 > ClickHouseNativeMaxResultCells - descriptor_count { return -1, false; }
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let parameters = clickhouse_native_type_parameters(effective_type, "Tuple");
    let field_value_base = result.tuple_json_field_bases.len;
    for _ in field_count { result.tuple_json_field_bases.push(-1); }

    for field_index in field_count {
        let field, _, field_ok = clickhouse_native_tuple_json_field_at(column_type, field_index);
        if !field_ok { return -1, false; }
        let field_type = parameters[field.type_offset..field.type_offset + field.type_length];
        let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
        let complex_type = if nullable_field.len > 0 { nullable_field } else { field_type };
        var null_base:  i64 = -1;
        var null_count: i64 = 0;
        if nullable_field.len > 0 && rows > 0 {
            let appended_null_base, null_ok = clickhouse_native_tuple_append_null_map(client, result, rows);
            if !null_ok { return -1, false; }
            null_base = appended_null_base;
            null_count = rows as! i64;
        }

        let nested_field_count, _, nested_tuple_supported = clickhouse_native_tuple_json_field_count(complex_type);
        var field_base: i64 = -1;
        if nested_tuple_supported {
            if nested_field_count <= 0 { return -1, false; }
            let child_base, child_ok = clickhouse_native_read_array_tuple_scalar_nested_tuple_json_column(
                client, result, rows, complex_type, null_base, null_count, depth + 1,
            );
            if !child_ok { return -1, false; }
            field_base = child_base;
        } else {
            let _, array_depth, array_supported = clickhouse_native_array_json_type(complex_type);
            let array_tuple_supported = clickhouse_native_array_tuple_scalar_array_leaf_supported(complex_type);
            let array_tuple_nested_leaf_supported = clickhouse_native_array_tuple_nested_leaf_supported(complex_type);
            let map_chain_supported = clickhouse_native_array_tuple_map_chain_field_supported(
                complex_type, depth + 1,
            );
            if array_supported {
                var array_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
                array_values.server_timezone.append(result.server_timezone);
                for _ in rows { array_values.cells.push(ClickHouseNativeCell { .. }); }
                var field_null_map: u8[>..] = [];
                if null_count > 0 {
                    field_null_map.append(result.tuple_json_null_map[null_base..null_base + null_count]);
                }
                let parsed = if array_depth > 4 {
                    clickhouse_native_read_deep_array_json_column(
                        client, array_values, 0, 1, rows, 0, complex_type, field_null_map,
                    )
                } else if array_depth == 4 {
                    clickhouse_native_read_4d_array_json_column(
                        client, array_values, 0, 1, rows, 0, complex_type, field_null_map,
                    )
                } else if array_depth == 3 {
                    clickhouse_native_read_3d_array_json_column(
                        client, array_values, 0, 1, rows, 0, complex_type, field_null_map,
                    )
                } else if array_depth == 2 {
                    clickhouse_native_read_nested_array_json_column(
                        client, array_values, 0, 1, rows, 0, complex_type, field_null_map,
                    )
                } else {
                    clickhouse_native_read_array_json_column(
                        client, array_values, 0, 1, rows, 0, complex_type, field_null_map,
                    )
                };
                if !parsed { return -1, false; }
                field_base = result.tuple_json_values.len;
                if rows > ClickHouseNativeMaxResultCells
                    || field_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
                for row in rows {
                    var encoded: u8[>..] = [];
                    let array_value = array_values.cells[row as! i64];
                    if array_value.kind == ClickHouseNativeCellNull {
                        encoded = "null";
                    } else if array_value.kind == ClickHouseNativeCellJson {
                        encoded.append(array_values.text[
                            array_value.text_offset..array_value.text_offset + array_value.text_length
                        ]);
                    } else { return -1, false; }
                    if encoded.len as! u64 > ClickHouseNativeMaxResultText
                        || result.tuple_json_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 {
                        return -1, false;
                    }
                    let text_offset = result.tuple_json_text.len;
                    let text_length = encoded.len;
                    result.tuple_json_text.append(encoded);
                    result.tuple_json_values.push(ClickHouseNativeTupleValue {
                        text_offset: text_offset, text_length: text_length,
                    });
                }
            } else if array_tuple_supported || array_tuple_nested_leaf_supported {
                var field_null_map: u8[>..] = [];
                if null_count > 0 {
                    field_null_map.append(result.tuple_json_null_map[null_base..null_base + null_count]);
                }
                var array_tuple_base: i64 = -1;
                var parsed = false;
                if array_tuple_supported {
                    array_tuple_base, parsed = clickhouse_native_read_array_tuple_scalar_array_leaf_json_column(
                        client, result, rows, complex_type, field_null_map,
                    );
                } else {
                    array_tuple_base, parsed = clickhouse_native_read_array_tuple_nested_leaf_json_column(
                        client, result, rows, complex_type, field_null_map,
                    );
                }
                if !parsed { return -1, false; }
                field_base = array_tuple_base;
            } else if clickhouse_native_array_tuple_map_field_supported(complex_type) || map_chain_supported {
                var map_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
                map_values.server_timezone.append(result.server_timezone);
                for _ in rows { map_values.cells.push(ClickHouseNativeCell { .. }); }
                var field_null_map: u8[>..] = [];
                if null_count > 0 {
                    field_null_map.append(result.tuple_json_null_map[null_base..null_base + null_count]);
                }
                let decoded = if map_chain_supported {
                    clickhouse_native_read_tuple_map_nested_json_column(
                        client, map_values, rows, complex_type, field_null_map,
                    )
                } else if clickhouse_native_map_scalar_field_supported(complex_type) {
                    clickhouse_native_read_array_tuple_map_scalar_json_column(
                        client, map_values, rows, complex_type, field_null_map,
                    )
                } else {
                    clickhouse_native_read_array_tuple_map_array_json_column(
                        client, map_values, rows, complex_type, field_null_map,
                    )
                };
                if !decoded { return -1, false; }
                field_base = result.tuple_json_values.len;
                if rows > ClickHouseNativeMaxResultCells
                    || field_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
                for row in rows {
                    var encoded: u8[>..] = [];
                    let map_value = map_values.cells[row as! i64];
                    if map_value.kind == ClickHouseNativeCellNull {
                        encoded = "null";
                    } else if map_value.kind == ClickHouseNativeCellJson {
                        encoded.append(map_values.text[map_value.text_offset..map_value.text_offset + map_value.text_length]);
                    } else { return -1, false; }
                    if encoded.len as! u64 > ClickHouseNativeMaxResultText
                        || result.tuple_json_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 {
                        return -1, false;
                    }
                    let text_offset = result.tuple_json_text.len;
                    let text_length = encoded.len;
                    result.tuple_json_text.append(encoded);
                    result.tuple_json_values.push(ClickHouseNativeTupleValue {
                        text_offset: text_offset, text_length: text_length,
                    });
                }
            } else {
                if !clickhouse_native_array_json_scalar_type(complex_type) { return -1, false; }
                let use_location = clickhouse_native_datetime_json_needs_location(complex_type, result.server_timezone_utc);
                var location = T::Location { .. };
                if use_location && !clickhouse_native_load_json_datetime_location(
                    complex_type, result.server_timezone, location,
                ) { return -1, false; }
                field_base = result.tuple_json_values.len;
                if rows > ClickHouseNativeMaxResultCells
                    || field_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
                for row in rows {
                    var encoded: u8[>..] = [];
                    if !clickhouse_native_read_json_scalar_value(
                        client, complex_type, encoded, result.server_timezone_utc, location, use_location,
                    ) { return -1, false; }
                    if null_count > 0 && result.tuple_json_null_map[null_base + row as! i64] == 1 {
                        encoded = "null";
                    }
                    if encoded.len as! u64 > ClickHouseNativeMaxResultText
                        || result.tuple_json_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 {
                        return -1, false;
                    }
                    let text_offset = result.tuple_json_text.len;
                    let text_length = encoded.len;
                    result.tuple_json_text.append(encoded);
                    result.tuple_json_values.push(ClickHouseNativeTupleValue {
                        text_offset: text_offset, text_length: text_length,
                    });
                }
            }
        }
        result.tuple_json_field_bases[field_value_base + field_index] = field_base;
    }

    return clickhouse_native_build_nested_tuple_json_rows(
        result, rows, column_type, field_value_base, outer_null_base, outer_null_count,
    );
}

recursive fn clickhouse_native_read_nested_tuple_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_base: i64, outer_null_count: i64, depth: i64,
) -> i64, bool {
    if depth >= ClickHouseNativeMaxTypeDepth || (outer_null_count > 0 && outer_null_count != rows as! i64) {
        return -1, false;
    }
    let field_count, _, supported = clickhouse_native_tuple_json_field_count(column_type);
    if !supported || field_count <= 0 || (rows > 0 && field_count as! u64 > ClickHouseNativeMaxResultCells / rows) {
        return -1, false;
    }
    let descriptor_count = result.tuple_json_field_bases.len as! u64;
    if descriptor_count > ClickHouseNativeMaxResultCells
        || field_count as! u64 > ClickHouseNativeMaxResultCells - descriptor_count { return -1, false; }
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let parameters = clickhouse_native_type_parameters(effective_type, "Tuple");
    let field_value_base = result.tuple_json_field_bases.len;
    for _ in field_count { result.tuple_json_field_bases.push(-1); }

    for field_index in field_count {
        let field, _, field_ok = clickhouse_native_tuple_json_field_at(column_type, field_index);
        if !field_ok { return -1, false; }
        let field_type = parameters[field.type_offset..field.type_offset + field.type_length];
        let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
        let complex_type = if nullable_field.len > 0 { nullable_field } else { field_type };
        var null_base:  i64 = -1;
        var null_count: i64 = 0;
        if nullable_field.len > 0 && rows > 0 {
            let appended_null_base, null_ok = clickhouse_native_tuple_append_null_map(client, result, rows);
            if !null_ok { return -1, false; }
            null_base = appended_null_base;
            null_count = rows as! i64;
        }
        let nested_field_count, _, nested_tuple_supported = clickhouse_native_tuple_json_field_count(complex_type);
        var field_base: i64 = -1;
        var field_ok = false;
        if nested_tuple_supported {
            let child_base, child_ok = clickhouse_native_read_nested_tuple_json_column(
                client, result, rows, complex_type, null_base, null_count, depth + 1,
            );
            field_base = child_base;
            field_ok = child_ok;
        } else {
            let decoded_base, decoded_ok = clickhouse_native_read_nested_tuple_field_json_column(
                client, result, rows, field_type, null_base, null_count,
                result.server_timezone_utc, result.server_timezone,
            );
            field_base = decoded_base;
            field_ok = decoded_ok;
        }
        if !field_ok || (nested_tuple_supported && nested_field_count <= 0) { return -1, false; }
        result.tuple_json_field_bases[field_value_base + field_index] = field_base;
    }

    return clickhouse_native_build_nested_tuple_json_rows(
        result, rows, column_type, field_value_base, outer_null_base, outer_null_count,
    );
}

fn clickhouse_native_read_tuple_json_column(
    client:  ClickHouseNativeClient&, result: ClickHouseNativeResult&, first_cell: i64,
    columns: u64, rows: u64, column_index: u64, column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let fields, named, supported = clickhouse_native_tuple_json_fields(column_type);
    if !supported || fields.len == 0 {
        client.last_error = "unsupported ClickHouse native Tuple field type";
        return false;
    }
    if rows > 0 && fields.len as! u64 > ClickHouseNativeMaxResultCells / rows {
        client.last_error = "ClickHouse native Tuple exceeds the result cell limit";
        return false;
    }
    let value_count = fields.len as! u64 * rows;
    var value_text: u8[>..]                         = [];
    var values:     ClickHouseNativeTupleValue[>..] = [];

    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let parameters = clickhouse_native_type_parameters(effective_type, "Tuple");
    for field_index in fields.len {
        let field = fields[field_index];
        let field_type = parameters[field.type_offset..field.type_offset + field.type_length];
        let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
        let _, array_depth, array_supported = clickhouse_native_array_json_type(field_type);
        let _, array_map_supported = clickhouse_native_array_map_json_type(field_type);
        let _, _, array_tuple_supported = clickhouse_native_array_tuple_json_type(field_type);
        let complex_field_type = if nullable_field.len > 0 { nullable_field } else { field_type };
        let use_location = clickhouse_native_datetime_json_needs_location(complex_field_type, result.server_timezone_utc);
        var location = T::Location { .. };
        if use_location && !clickhouse_native_load_json_datetime_location(
            complex_field_type, result.server_timezone, location,
        ) { return false; }
        let _, _, nested_tuple_supported = clickhouse_native_tuple_json_fields(complex_field_type);
        let nested_map_key_type, nested_map_value_type = clickhouse_native_map_json_types(complex_field_type);
        let nested_map_supported = nested_map_key_type.len > 0 && nested_map_value_type.len > 0;
        var null_map: u8[>..] = [];
        if nullable_field.len > 0 && rows > 0 {
            let null_bytes, read_code = clickhouse_native_read_exact(client, rows as! i64);
            if read_code != 0 { client.last_error = "truncated ClickHouse native Tuple null map"; return false; }
            null_map.append(null_bytes);
            for is_null in null_map {
                if is_null > 1 { client.last_error = "invalid ClickHouse native Tuple null map"; return false; }
            }
        }
        var array_tuple_output_base: i64 = -1;
        if array_tuple_supported {
            let decoded_base, parsed = clickhouse_native_read_nested_array_tuple_field_json_column(
                client, result, rows, field_type, null_map,
            );
            if !parsed {
                if client.last_error.len == 0 {
                    client.last_error = "invalid ClickHouse native Tuple array-of-Tuple field";
                }
                return false;
            }
            array_tuple_output_base = decoded_base;
        }
        var array_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
        array_values.server_timezone.append(result.server_timezone);
        if array_supported {
            for _ in rows { array_values.cells.push(ClickHouseNativeCell { .. }); }
            let parsed = if array_depth > 4 {
                clickhouse_native_read_deep_array_json_column(
                    client, array_values, 0, 1, rows, 0, field_type, null_map,
                )
            } else if array_depth == 4 {
                clickhouse_native_read_4d_array_json_column(
                    client, array_values, 0, 1, rows, 0, field_type, null_map,
                )
            } else if array_depth == 3 {
                clickhouse_native_read_3d_array_json_column(
                    client, array_values, 0, 1, rows, 0, field_type, null_map,
                )
            } else if array_depth == 2 {
                clickhouse_native_read_nested_array_json_column(
                    client, array_values, 0, 1, rows, 0, field_type, null_map,
                )
            } else {
                clickhouse_native_read_array_json_column(
                    client, array_values, 0, 1, rows, 0, field_type, null_map,
                )
            };
            if !parsed {
                client.last_error = "invalid ClickHouse native Tuple array field";
                return false;
            }
        }
        var array_map_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
        array_map_values.server_timezone.append(result.server_timezone);
        if array_map_supported {
            for _ in rows { array_map_values.cells.push(ClickHouseNativeCell { .. }); }
            if !clickhouse_native_read_array_map_json_column(
                client, array_map_values, 0, 1, rows, 0, field_type, null_map,
            ) {
                client.last_error = "invalid ClickHouse native Tuple array-of-Map field";
                return false;
            }
        }
        var nested_tuple_output_base: i64 = -1;
        if nested_tuple_supported {
            var tuple_null_base: i64 = -1;
            if null_map.len > 0 {
                if null_map.len as! u64 > ClickHouseNativeMaxResultCells
                    || result.tuple_json_null_map.len as! u64 > ClickHouseNativeMaxResultCells - null_map.len as! u64 {
                    client.last_error = "ClickHouse native Tuple null maps exceed the result cell limit";
                    return false;
                }
                tuple_null_base = result.tuple_json_null_map.len;
                result.tuple_json_null_map.append(null_map);
            }
            let tuple_base, parsed = clickhouse_native_read_nested_tuple_json_column(
                client, result, rows, complex_field_type, tuple_null_base, null_map.len,
                1,
            );
            if !parsed {
                client.last_error = "invalid ClickHouse native nested Tuple field";
                return false;
            }
            nested_tuple_output_base = tuple_base;
        }
        var complex_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
        complex_values.server_timezone.append(result.server_timezone);
        if nested_map_supported {
            for _ in rows { complex_values.cells.push(ClickHouseNativeCell { .. }); }
            let parsed = clickhouse_native_read_tuple_map_scalar_json_column(
                client, complex_values, rows, complex_field_type, null_map,
            );
            if !parsed {
                client.last_error = "invalid ClickHouse native nested Tuple or Map field";
                return false;
            }
        }
        for row in rows {
            var encoded: u8[>..] = [];
            if array_supported {
                let array_value = array_values.cells[row as! i64];
                if array_value.kind == ClickHouseNativeCellNull {
                    encoded = "null";
                } else if array_value.kind == ClickHouseNativeCellJson {
                    encoded.append(array_values.text[
                        array_value.text_offset..array_value.text_offset + array_value.text_length
                    ]);
                } else {
                    client.last_error = "invalid ClickHouse native Tuple array value";
                    return false;
                }
            } else if array_map_supported {
                let array_value = array_map_values.cells[row as! i64];
                if array_value.kind == ClickHouseNativeCellNull {
                    encoded = "null";
                } else if array_value.kind == ClickHouseNativeCellJson {
                    encoded.append(array_map_values.text[
                        array_value.text_offset..array_value.text_offset + array_value.text_length
                    ]);
                } else {
                    client.last_error = "invalid ClickHouse native Tuple array-of-Map value";
                    return false;
                }
            } else if array_tuple_supported {
                let array_value = result.tuple_json_values[array_tuple_output_base + row as! i64];
                if array_value.text_offset < 0 || array_value.text_length < 0
                    || array_value.text_offset as! u64 > result.tuple_json_text.len as! u64
                    || array_value.text_length as! u64 > result.tuple_json_text.len as! u64 - array_value.text_offset as! u64 {
                    client.last_error = "invalid ClickHouse native Tuple array-of-Tuple value";
                    return false;
                }
                encoded.append(result.tuple_json_text[
                    array_value.text_offset..array_value.text_offset + array_value.text_length
                ]);
            } else if nested_tuple_supported {
                let nested_value = result.tuple_json_values[nested_tuple_output_base + row as! i64];
                if nullable_field.len > 0 && null_map[row as! i64] == 1 {
                    encoded = "null";
                } else if nested_value.text_offset < 0 || nested_value.text_length < 0
                    || nested_value.text_offset as! u64 > result.tuple_json_text.len as! u64
                    || nested_value.text_length as! u64 > result.tuple_json_text.len as! u64 - nested_value.text_offset as! u64 {
                    client.last_error = "invalid ClickHouse native nested Tuple value";
                    return false;
                } else {
                    encoded.append(result.tuple_json_text[
                        nested_value.text_offset..nested_value.text_offset + nested_value.text_length
                    ]);
                }
            } else if nested_map_supported {
                let complex_value = complex_values.cells[row as! i64];
                if nullable_field.len > 0 && null_map[row as! i64] == 1
                    || complex_value.kind == ClickHouseNativeCellNull {
                    encoded = "null";
                } else if complex_value.kind == ClickHouseNativeCellJson {
                    encoded.append(complex_values.text[
                        complex_value.text_offset..complex_value.text_offset + complex_value.text_length
                    ]);
                } else {
                    client.last_error = "invalid ClickHouse native nested Tuple or Map value";
                    return false;
                }
            } else {
                if !clickhouse_native_read_json_scalar_value(
                    client, field_type, encoded, result.server_timezone_utc, location, use_location,
                ) {
                    client.last_error = "invalid ClickHouse native Tuple field value";
                    return false;
                }
                if nullable_field.len > 0 && null_map[row as! i64] == 1 { encoded = "null"; }
            }
            if value_text.len as! u64 + encoded.len as! u64 > ClickHouseNativeMaxResultText {
                client.last_error = "ClickHouse native Tuple exceeds the result text limit";
                return false;
            }
            let text_offset = value_text.len;
            let text_length = encoded.len;
            value_text.append(encoded);
            values.push(ClickHouseNativeTupleValue { text_offset: text_offset, text_length: text_length });
        }
    }
    if values.len as! u64 != value_count { client.last_error = "incomplete ClickHouse native Tuple values"; return false; }

    for row in rows {
        var json_row: u8[>..] = [];
        json_row.push(if named { '{' } else { '[' });
        for field_index in fields.len {
            if field_index > 0 { json_row.push(','); }
            let field = fields[field_index];
            if named {
                let field_name = clickhouse_native_tuple_name(parameters, field);
                json::format_string(json_row, field_name);
                json_row.push(':');
            }
            let value_index = (field_index as! u64) * rows + row;
            let value = values[value_index as! i64];
            json_row.append(value_text[value.text_offset..value.text_offset + value.text_length]);
            if json_row.len as! u64 > ClickHouseNativeMaxResultText {
                client.last_error = "ClickHouse native Tuple row exceeds the result text limit";
                return false;
            }
        }
        json_row.push(if named { '}' } else { ']' });
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, json_row) {
            client.last_error = "invalid JSON produced for ClickHouse native Tuple";
            return false;
        }
        let index = first_cell + (row as! i64) * (columns as! i64) + (column_index as! i64);
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[index] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, json_row);
            if !text_stored { client.last_error = "ClickHouse native Tuple exceeds the result text limit"; return false; }
            result.cells[index] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
    }
    return true;
}

// Decode Array(Array(T)) columns with one nested array level. ClickHouse writes
// one cumulative offset vector per Array level, followed by the leaf null map
// and serialized leaf values.
fn clickhouse_native_read_nested_array_json_column(
    client:  ClickHouseNativeClient&, result: ClickHouseNativeResult&, first_cell: i64,
    columns: u64, rows: u64, column_index: u64, column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let declared_inner_type = clickhouse_native_array_json_element_type(column_type);
    let declared_leaf_type = clickhouse_native_type_parameters(declared_inner_type, "Array");
    if declared_leaf_type.len == 0 || !clickhouse_native_array_json_scalar_type(declared_leaf_type) { return false; }
    let nullable_leaf_type = clickhouse_native_type_parameters(declared_leaf_type, "Nullable");
    let leaf_type = if nullable_leaf_type.len > 0 { nullable_leaf_type } else { declared_leaf_type };
    let use_location = clickhouse_native_datetime_json_needs_location(leaf_type, result.server_timezone_utc);
    var location = T::Location { .. };
    if use_location && !clickhouse_native_load_json_datetime_location(leaf_type, result.server_timezone, location) {
        return false;
    }

    var outer_offsets: u64[>..] = [];
    var inner_count:   u64      = 0;
    for _ in rows {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < inner_count || offset > ClickHouseNativeMaxResultCells { return false; }
        outer_offsets.push(offset);
        inner_count = offset;
    }

    var inner_offsets: u64[>..] = [];
    var leaf_count:    u64      = 0;
    for _ in inner_count {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < leaf_count || offset > ClickHouseNativeMaxResultCells { return false; }
        inner_offsets.push(offset);
        leaf_count = offset;
    }

    var leaf_null_map: u8[>..] = [];
    if nullable_leaf_type.len > 0 && leaf_count > 0 {
        let values, read_code = clickhouse_native_read_exact(client, leaf_count as! i64);
        if read_code != 0 { return false; }
        leaf_null_map.append(values);
        for is_null in leaf_null_map { if is_null > 1 { return false; } }
    }

    var encoded_leaf_values: u8[>..]  = [];
    var encoded_offsets:     i64[>..] = [];
    var encoded_lengths:     i64[>..] = [];
    for _ in leaf_count {
        var encoded: u8[>..] = [];
        if !clickhouse_native_read_json_scalar_value(
            client, leaf_type, encoded, result.server_timezone_utc, location, use_location,
        ) { return false; }
        encoded_offsets.push(encoded_leaf_values.len);
        encoded_lengths.push(encoded.len);
        encoded_leaf_values.append(encoded);
        if encoded_leaf_values.len as! u64 > ClickHouseNativeMaxResultText { return false; }
    }

    var first_inner: u64 = 0;
    var first_leaf:  u64 = 0;
    for row in rows {
        let last_inner = outer_offsets[row as! i64];
        var json_row: u8[>..] = [];
        json_row.push('[');
        var inner = first_inner;
        while inner < last_inner {
            if inner > first_inner { json_row.push(','); }
            let last_leaf = inner_offsets[inner as! i64];
            json_row.push('[');
            var leaf = first_leaf;
            while leaf < last_leaf {
                if leaf > first_leaf { json_row.push(','); }
                if nullable_leaf_type.len > 0 && leaf_null_map[leaf as! i64] == 1 {
                    json_row.append("null");
                } else {
                    let start = encoded_offsets[leaf as! i64];
                    let end = start + encoded_lengths[leaf as! i64];
                    json_row.append(encoded_leaf_values[start..end]);
                }
                if json_row.len as! u64 > ClickHouseNativeMaxResultText { return false; }
                leaf++;
            }
            json_row.push(']');
            first_leaf = last_leaf;
            inner++;
        }
        json_row.push(']');
        first_inner = last_inner;

        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, json_row) { return false; }
        let index = first_cell + (row as! i64) * (columns as! i64) + (column_index as! i64);
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[index] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, json_row);
            if !text_stored { return false; }
            result.cells[index] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
    }
    return first_inner == inner_count && first_leaf == leaf_count;
}

// Decode Array(Array(Array(T))) columns with up to three array levels. The
// protocol supplies cumulative offsets for each level, followed by the leaf
// null map and serialized scalar values.
fn clickhouse_native_read_3d_array_json_column(
    client:  ClickHouseNativeClient&, result: ClickHouseNativeResult&, first_cell: i64,
    columns: u64, rows: u64, column_index: u64, column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let declared_second_type = clickhouse_native_array_json_element_type(column_type);
    let declared_third_type = clickhouse_native_type_parameters(declared_second_type, "Array");
    let declared_leaf_type = clickhouse_native_type_parameters(declared_third_type, "Array");
    if declared_leaf_type.len == 0 || !clickhouse_native_array_json_scalar_type(declared_leaf_type) { return false; }
    let nullable_leaf_type = clickhouse_native_type_parameters(declared_leaf_type, "Nullable");
    let leaf_type = if nullable_leaf_type.len > 0 { nullable_leaf_type } else { declared_leaf_type };
    let use_location = clickhouse_native_datetime_json_needs_location(leaf_type, result.server_timezone_utc);
    var location = T::Location { .. };
    if use_location && !clickhouse_native_load_json_datetime_location(leaf_type, result.server_timezone, location) {
        return false;
    }

    var outer_offsets: u64[>..] = [];
    var outer_count:   u64      = 0;
    for _ in rows {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < outer_count || offset > ClickHouseNativeMaxResultCells { return false; }
        outer_offsets.push(offset);
        outer_count = offset;
    }

    var middle_offsets: u64[>..] = [];
    var middle_count:   u64      = 0;
    for _ in outer_count {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < middle_count || offset > ClickHouseNativeMaxResultCells { return false; }
        middle_offsets.push(offset);
        middle_count = offset;
    }

    var inner_offsets: u64[>..] = [];
    var leaf_count:    u64      = 0;
    for _ in middle_count {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < leaf_count || offset > ClickHouseNativeMaxResultCells { return false; }
        inner_offsets.push(offset);
        leaf_count = offset;
    }

    var leaf_null_map: u8[>..] = [];
    if nullable_leaf_type.len > 0 && leaf_count > 0 {
        let values, read_code = clickhouse_native_read_exact(client, leaf_count as! i64);
        if read_code != 0 { return false; }
        leaf_null_map.append(values);
        for is_null in leaf_null_map { if is_null > 1 { return false; } }
    }

    var encoded_leaf_values: u8[>..]  = [];
    var encoded_offsets:     i64[>..] = [];
    var encoded_lengths:     i64[>..] = [];
    for _ in leaf_count {
        var encoded: u8[>..] = [];
        if !clickhouse_native_read_json_scalar_value(
            client, leaf_type, encoded, result.server_timezone_utc, location, use_location,
        ) { return false; }
        encoded_offsets.push(encoded_leaf_values.len);
        encoded_lengths.push(encoded.len);
        encoded_leaf_values.append(encoded);
        if encoded_leaf_values.len as! u64 > ClickHouseNativeMaxResultText { return false; }
    }

    var first_outer:  u64 = 0;
    var first_middle: u64 = 0;
    var first_leaf:   u64 = 0;
    for row in rows {
        let last_outer = outer_offsets[row as! i64];
        var json_row: u8[>..] = [];
        json_row.push('[');
        var outer = first_outer;
        while outer < last_outer {
            if outer > first_outer { json_row.push(','); }
            let last_middle = middle_offsets[outer as! i64];
            json_row.push('[');
            var middle = first_middle;
            while middle < last_middle {
                if middle > first_middle { json_row.push(','); }
                let last_leaf = inner_offsets[middle as! i64];
                json_row.push('[');
                var leaf = first_leaf;
                while leaf < last_leaf {
                    if leaf > first_leaf { json_row.push(','); }
                    if nullable_leaf_type.len > 0 && leaf_null_map[leaf as! i64] == 1 {
                        json_row.append("null");
                    } else {
                        let start = encoded_offsets[leaf as! i64];
                        let end = start + encoded_lengths[leaf as! i64];
                        json_row.append(encoded_leaf_values[start..end]);
                    }
                    if json_row.len as! u64 > ClickHouseNativeMaxResultText { return false; }
                    leaf++;
                }
                json_row.push(']');
                first_leaf = last_leaf;
                middle++;
            }
            json_row.push(']');
            first_middle = last_middle;
            outer++;
        }
        json_row.push(']');
        first_outer = last_outer;

        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, json_row) { return false; }
        let index = first_cell + (row as! i64) * (columns as! i64) + (column_index as! i64);
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[index] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, json_row);
            if !text_stored { return false; }
            result.cells[index] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
    }
    return first_outer == outer_count && first_middle == middle_count && first_leaf == leaf_count;
}

// Decode Array(Array(Array(Array(T)))) columns. ClickHouse writes one
// cumulative offset vector per Array level, followed by the leaf null map
// and serialized scalar values.
fn clickhouse_native_read_4d_array_json_column(
    client:  ClickHouseNativeClient&, result: ClickHouseNativeResult&, first_cell: i64,
    columns: u64, rows: u64, column_index: u64, column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let declared_second_type = clickhouse_native_array_json_element_type(column_type);
    let declared_third_type = clickhouse_native_type_parameters(declared_second_type, "Array");
    let declared_fourth_type = clickhouse_native_type_parameters(declared_third_type, "Array");
    let declared_leaf_type = clickhouse_native_type_parameters(declared_fourth_type, "Array");
    if declared_leaf_type.len == 0 || !clickhouse_native_array_json_scalar_type(declared_leaf_type) { return false; }
    let nullable_leaf_type = clickhouse_native_type_parameters(declared_leaf_type, "Nullable");
    let leaf_type = if nullable_leaf_type.len > 0 { nullable_leaf_type } else { declared_leaf_type };
    let use_location = clickhouse_native_datetime_json_needs_location(leaf_type, result.server_timezone_utc);
    var location = T::Location { .. };
    if use_location && !clickhouse_native_load_json_datetime_location(leaf_type, result.server_timezone, location) {
        return false;
    }

    var outer_offsets: u64[>..] = [];
    var outer_count:   u64      = 0;
    for _ in rows {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < outer_count || offset > ClickHouseNativeMaxResultCells { return false; }
        outer_offsets.push(offset);
        outer_count = offset;
    }

    var second_offsets: u64[>..] = [];
    var second_count:   u64      = 0;
    for _ in outer_count {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < second_count || offset > ClickHouseNativeMaxResultCells { return false; }
        second_offsets.push(offset);
        second_count = offset;
    }

    var third_offsets: u64[>..] = [];
    var third_count:   u64      = 0;
    for _ in second_count {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < third_count || offset > ClickHouseNativeMaxResultCells { return false; }
        third_offsets.push(offset);
        third_count = offset;
    }

    var leaf_offsets: u64[>..] = [];
    var leaf_count:   u64      = 0;
    for _ in third_count {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < leaf_count || offset > ClickHouseNativeMaxResultCells { return false; }
        leaf_offsets.push(offset);
        leaf_count = offset;
    }

    var leaf_null_map: u8[>..] = [];
    if nullable_leaf_type.len > 0 && leaf_count > 0 {
        let values, read_code = clickhouse_native_read_exact(client, leaf_count as! i64);
        if read_code != 0 { return false; }
        leaf_null_map.append(values);
        for is_null in leaf_null_map { if is_null > 1 { return false; } }
    }

    var encoded_leaf_values: u8[>..]  = [];
    var encoded_offsets:     i64[>..] = [];
    var encoded_lengths:     i64[>..] = [];
    for _ in leaf_count {
        var encoded: u8[>..] = [];
        if !clickhouse_native_read_json_scalar_value(
            client, leaf_type, encoded, result.server_timezone_utc, location, use_location,
        ) { return false; }
        encoded_offsets.push(encoded_leaf_values.len);
        encoded_lengths.push(encoded.len);
        encoded_leaf_values.append(encoded);
        if encoded_leaf_values.len as! u64 > ClickHouseNativeMaxResultText { return false; }
    }

    var first_outer:  u64 = 0;
    var first_second: u64 = 0;
    var first_third:  u64 = 0;
    var first_leaf:   u64 = 0;
    for row in rows {
        let last_outer = outer_offsets[row as! i64];
        var json_row: u8[>..] = [];
        json_row.push('[');
        var outer = first_outer;
        while outer < last_outer {
            if outer > first_outer { json_row.push(','); }
            let last_second = second_offsets[outer as! i64];
            json_row.push('[');
            var second = first_second;
            while second < last_second {
                if second > first_second { json_row.push(','); }
                let last_third = third_offsets[second as! i64];
                json_row.push('[');
                var third = first_third;
                while third < last_third {
                    if third > first_third { json_row.push(','); }
                    let last_leaf = leaf_offsets[third as! i64];
                    json_row.push('[');
                    var leaf = first_leaf;
                    while leaf < last_leaf {
                        if leaf > first_leaf { json_row.push(','); }
                        if nullable_leaf_type.len > 0 && leaf_null_map[leaf as! i64] == 1 {
                            json_row.append("null");
                        } else {
                            let start = encoded_offsets[leaf as! i64];
                            let end = start + encoded_lengths[leaf as! i64];
                            json_row.append(encoded_leaf_values[start..end]);
                        }
                        if json_row.len as! u64 > ClickHouseNativeMaxResultText { return false; }
                        leaf++;
                    }
                    json_row.push(']');
                    first_leaf = last_leaf;
                    third++;
                }
                json_row.push(']');
                first_third = last_third;
                second++;
            }
            json_row.push(']');
            first_second = last_second;
            outer++;
        }
        json_row.push(']');
        first_outer = last_outer;

        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, json_row) { return false; }
        let index = first_cell + (row as! i64) * (columns as! i64) + (column_index as! i64);
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[index] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, json_row);
            if !text_stored { return false; }
            result.cells[index] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
    }
    return first_outer == outer_count && first_second == second_count
        && first_third == third_count && first_leaf == leaf_count;
}

// Deeper arrays use one flattened offsets vector with a starting index for
// each level. This keeps the decoder bounded without a fixed implementation
// per nesting depth.
fn clickhouse_native_read_deep_array_json_column(
    client:  ClickHouseNativeClient&, result: ClickHouseNativeResult&, first_cell: i64,
    columns: u64, rows: u64, column_index: u64, column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let declared_leaf_type, depth, supported = clickhouse_native_array_json_type(column_type);
    if !supported || depth <= 4 { return false; }
    let nullable_leaf_type = clickhouse_native_type_parameters(declared_leaf_type, "Nullable");
    let leaf_type = if nullable_leaf_type.len > 0 { nullable_leaf_type } else { declared_leaf_type };
    let use_location = clickhouse_native_datetime_json_needs_location(leaf_type, result.server_timezone_utc);
    var location = T::Location { .. };
    if use_location && !clickhouse_native_load_json_datetime_location(leaf_type, result.server_timezone, location) {
        return false;
    }

    var offsets:      u64[>..]                           = [];
    var level_starts: i64[ClickHouseNativeMaxArrayDepth] = [0; ClickHouseNativeMaxArrayDepth];
    var parent_count = rows;
    for level in depth {
        if parent_count > ClickHouseNativeMaxResultCells
            || offsets.len as! u64 > ClickHouseNativeMaxResultCells - parent_count { return false; }
        level_starts[level] = offsets.len;
        var cumulative: u64 = 0;
        for _ in parent_count {
            let bytes, read_code = clickhouse_native_read_exact(client, 8);
            if read_code != 0 { return false; }
            let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
            if !offset_ok || offset < cumulative || offset > ClickHouseNativeMaxResultCells { return false; }
            offsets.push(offset);
            cumulative = offset;
        }
        parent_count = cumulative;
    }
    let leaf_count = parent_count;

    var leaf_null_map: u8[>..] = [];
    if nullable_leaf_type.len > 0 && leaf_count > 0 {
        let values, read_code = clickhouse_native_read_exact(client, leaf_count as! i64);
        if read_code != 0 { return false; }
        leaf_null_map.append(values);
        for is_null in leaf_null_map { if is_null > 1 { return false; } }
    }

    var encoded_leaf_values: u8[>..]  = [];
    var encoded_offsets:     i64[>..] = [];
    var encoded_lengths:     i64[>..] = [];
    for _ in leaf_count {
        var encoded: u8[>..] = [];
        if !clickhouse_native_read_json_scalar_value(
            client, leaf_type, encoded, result.server_timezone_utc, location, use_location,
        ) { return false; }
        encoded_offsets.push(encoded_leaf_values.len);
        encoded_lengths.push(encoded.len);
        encoded_leaf_values.append(encoded);
        if encoded_leaf_values.len as! u64 > ClickHouseNativeMaxResultText { return false; }
    }

    for row in rows {
        let root_start = level_starts[0] + row as! i64;
        let end = offsets[root_start];
        let start = if row == 0 { 0 } else { offsets[root_start - 1] };
        var json_row: u8[>..] = [];
        if !clickhouse_native_append_deep_array_json(
            json_row, offsets, level_starts, depth, 0, start, end, nullable_leaf_type.len > 0,
            leaf_null_map, encoded_leaf_values, encoded_offsets, encoded_lengths,
        ) { return false; }
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, json_row) { return false; }
        let index = first_cell + (row as! i64) * (columns as! i64) + (column_index as! i64);
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[index] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, json_row);
            if !text_stored { return false; }
            result.cells[index] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
    }
    return true;
}

recursive fn clickhouse_native_append_deep_array_json(
    output:              u8[>..]&,
    offsets:             const u64[:],
    level_starts:        const i64[:],
    depth:               i64,
    level:               i64,
    start:               u64,
    end:                 u64,
    nullable_leaf:       bool,
    leaf_null_map:       const u8[:],
    encoded_leaf_values: const u8[:],
    encoded_offsets:     const i64[:],
    encoded_lengths:     const i64[:],
) -> bool {
    output.push('[');
    var index = start;
    while index < end {
        if index > start { output.push(','); }
        if level + 1 == depth {
            if nullable_leaf && leaf_null_map[index as! i64] == 1 {
                output.append("null");
            } else {
                let value_start = encoded_offsets[index as! i64];
                let value_end = value_start + encoded_lengths[index as! i64];
                output.append(encoded_leaf_values[value_start..value_end]);
            }
        } else {
            let child_offset = level_starts[level + 1] + index as! i64;
            let child_end = offsets[child_offset];
            let child_start = if index == 0 { 0 } else { offsets[child_offset - 1] };
            if !clickhouse_native_append_deep_array_json(
                output, offsets, level_starts, depth, level + 1, child_start, child_end,
                nullable_leaf, leaf_null_map, encoded_leaf_values, encoded_offsets, encoded_lengths,
            ) { return false; }
        }
        if output.len as! u64 > ClickHouseNativeMaxResultText { return false; }
        index++;
    }
    output.push(']');
    return output.len as! u64 <= ClickHouseNativeMaxResultText;
}

// Decode an Array(Tuple(...)) leaf using the flat Tuple scalar/scalar-array reader.
// Keeping this helper nonrecursive avoids the borrow cycle in the general nested reader.
fn clickhouse_native_read_array_tuple_scalar_array_leaf_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_map: const u8[:],
) -> i64, bool {
    let tuple_type, depth, supported = clickhouse_native_array_tuple_json_type(column_type);
    let fields, _, fields_supported = clickhouse_native_tuple_scalar_array_fields(tuple_type);
    if !supported || !fields_supported || fields.len == 0
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) { return -1, false; }
    for is_null in outer_null_map { if is_null > 1 { return -1, false; } }

    var offsets:      u64[>..]                           = [];
    var level_starts: i64[ClickHouseNativeMaxArrayDepth] = [0; ClickHouseNativeMaxArrayDepth];
    var parent_count = rows;
    for level in depth {
        if parent_count > ClickHouseNativeMaxResultCells
            || offsets.len as! u64 > ClickHouseNativeMaxResultCells - parent_count { return -1, false; }
        level_starts[level] = offsets.len;
        var cumulative: u64 = 0;
        for _ in parent_count {
            let bytes, read_code = clickhouse_native_read_exact(client, 8);
            if read_code != 0 { return -1, false; }
            let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
            if !offset_ok || offset < cumulative || offset > ClickHouseNativeMaxResultCells { return -1, false; }
            offsets.push(offset);
            cumulative = offset;
        }
        parent_count = cumulative;
    }
    let tuple_count = parent_count;
    if tuple_count > ClickHouseNativeMaxResultCells
        || fields.len as! u64 > 0 && tuple_count > ClickHouseNativeMaxResultCells / fields.len as! u64 {
        return -1, false;
    }

    let nullable_tuple = clickhouse_native_type_parameters(tuple_type, "Nullable");
    var tuple_null_map: u8[>..] = [];
    if nullable_tuple.len > 0 && tuple_count > 0 {
        let values, read_code = clickhouse_native_read_exact(client, tuple_count as! i64);
        if read_code != 0 { return -1, false; }
        tuple_null_map.append(values);
        for is_null in tuple_null_map { if is_null > 1 { return -1, false; } }
    }

    var tuple_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
    tuple_values.server_timezone.append(result.server_timezone);
    for _ in tuple_count { tuple_values.cells.push(ClickHouseNativeCell { .. }); }
    if !clickhouse_native_read_array_tuple_nested_scalar_array_json_column(
        client, tuple_values, tuple_count, tuple_type, tuple_null_map,
    ) { return -1, false; }

    var encoded_values:  u8[>..]  = [];
    var encoded_offsets: i64[>..] = [];
    var encoded_lengths: i64[>..] = [];
    for tuple_index in tuple_count {
        let tuple_value = tuple_values.cells[tuple_index as! i64];
        var encoded: u8[>..] = [];
        if tuple_value.kind == ClickHouseNativeCellNull {
            encoded = "null";
        } else if tuple_value.kind == ClickHouseNativeCellJson
            && tuple_value.text_offset >= 0 && tuple_value.text_length >= 0
            && tuple_value.text_offset as! u64 <= tuple_values.text.len as! u64
            && tuple_value.text_length as! u64 <= tuple_values.text.len as! u64 - tuple_value.text_offset as! u64 {
            encoded.append(tuple_values.text[
                tuple_value.text_offset..tuple_value.text_offset + tuple_value.text_length
            ]);
        } else {
            return -1, false;
        }
        if encoded.len as! u64 > ClickHouseNativeMaxResultText
            || encoded_values.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 {
            return -1, false;
        }
        encoded_offsets.push(encoded_values.len);
        encoded_lengths.push(encoded.len);
        encoded_values.append(encoded);
    }

    let output_base = result.tuple_json_values.len;
    if rows > ClickHouseNativeMaxResultCells
        || output_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
    for row in rows {
        var encoded: u8[>..] = [];
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            encoded = "null";
        } else {
            let root_start = level_starts[0] + row as! i64;
            let end = offsets[root_start];
            let start = if row == 0 { 0 } else { offsets[root_start - 1] };
            if !clickhouse_native_append_deep_array_json(
                encoded, offsets, level_starts, depth, 0, start, end, false, [],
                encoded_values, encoded_offsets, encoded_lengths,
            ) { return -1, false; }
        }
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, encoded) { return -1, false; }
        if encoded.len as! u64 > ClickHouseNativeMaxResultText
            || result.tuple_json_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 {
            return -1, false;
        }
        let text_offset = result.tuple_json_text.len;
        let text_length = encoded.len;
        result.tuple_json_text.append(encoded);
        result.tuple_json_values.push(ClickHouseNativeTupleValue {
            text_offset: text_offset, text_length: text_length,
        });
    }
    return output_base, true;
}

// Decode one additional Array(Tuple(...)) layer when its child tuple has only
// scalar/scalar-array fields. The bounded split keeps the reader acyclic: this
// helper calls the existing simple leaf reader for its child Array(Tuple).
fn clickhouse_native_read_array_tuple_nested_leaf_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_map: const u8[:],
) -> i64, bool {
    let tuple_type, depth, supported = clickhouse_native_array_tuple_json_type(column_type);
    let fields, named, fields_supported = clickhouse_native_tuple_json_fields(tuple_type);
    if !supported || !fields_supported || fields.len == 0
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) {
        client.last_error = "unsupported nested ClickHouse Array(Tuple) leaf shape";
        return -1, false;
    }
    for is_null in outer_null_map { if is_null > 1 { return -1, false; } }

    let nullable_tuple = clickhouse_native_type_parameters(tuple_type, "Nullable");
    let effective_tuple = if nullable_tuple.len > 0 { nullable_tuple } else { tuple_type };
    let tuple_parameters = clickhouse_native_type_parameters(effective_tuple, "Tuple");
    if tuple_parameters.len == 0 { return -1, false; }

    var offsets:      u64[>..]                           = [];
    var level_starts: i64[ClickHouseNativeMaxArrayDepth] = [0; ClickHouseNativeMaxArrayDepth];
    var parent_count = rows;
    for level in depth {
        if parent_count > ClickHouseNativeMaxResultCells
            || offsets.len as! u64 > ClickHouseNativeMaxResultCells - parent_count { return -1, false; }
        level_starts[level] = offsets.len;
        var cumulative: u64 = 0;
        for _ in parent_count {
            let bytes, read_code = clickhouse_native_read_exact(client, 8);
            if read_code != 0 { return -1, false; }
            let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
            if !offset_ok || offset < cumulative || offset > ClickHouseNativeMaxResultCells { return -1, false; }
            offsets.push(offset);
            cumulative = offset;
        }
        parent_count = cumulative;
    }
    let tuple_count = parent_count;
    if tuple_count > ClickHouseNativeMaxResultCells
        || (tuple_count > 0 && fields.len as! u64 > ClickHouseNativeMaxResultCells / tuple_count) {
        return -1, false;
    }
    let field_value_count = tuple_count * fields.len as! u64;

    var tuple_null_map: u8[>..] = [];
    if nullable_tuple.len > 0 && tuple_count > 0 {
        let values, read_code = clickhouse_native_read_exact(client, tuple_count as! i64);
        if read_code != 0 { return -1, false; }
        tuple_null_map.append(values);
        for is_null in tuple_null_map { if is_null > 1 { return -1, false; } }
    }

    var field_text:    u8[>..]  = [];
    var field_offsets: i64[>..] = [];
    var field_lengths: i64[>..] = [];
    var field_nulls:   u8[>..]  = [];
    for field_index in fields.len {
        let field = fields[field_index];
        let field_type = tuple_parameters[field.type_offset..field.type_offset + field.type_length];
        let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
        let scalar_type = if nullable_field.len > 0 { nullable_field } else { field_type };
        let scalar_supported = clickhouse_native_array_json_scalar_type(field_type);
        let _, array_depth, array_supported = clickhouse_native_array_json_type(field_type);
        let array_tuple_supported = clickhouse_native_array_tuple_scalar_array_leaf_supported(field_type);
        if !scalar_supported && !array_supported && !array_tuple_supported { return -1, false; }

        var field_null_map: u8[>..] = [];
        if nullable_field.len > 0 && tuple_count > 0 {
            let values, read_code = clickhouse_native_read_exact(client, tuple_count as! i64);
            if read_code != 0 { return -1, false; }
            field_null_map.append(values);
            for is_null in field_null_map { if is_null > 1 { return -1, false; } }
        }

        var array_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
        array_values.server_timezone.append(result.server_timezone);
        if array_supported {
            for _ in tuple_count { array_values.cells.push(ClickHouseNativeCell { .. }); }
            let parsed = if array_depth > 4 {
                clickhouse_native_read_deep_array_json_column(
                    client, array_values, 0, 1, tuple_count, 0, field_type, field_null_map,
                )
            } else if array_depth == 4 {
                clickhouse_native_read_4d_array_json_column(
                    client, array_values, 0, 1, tuple_count, 0, field_type, field_null_map,
                )
            } else if array_depth == 3 {
                clickhouse_native_read_3d_array_json_column(
                    client, array_values, 0, 1, tuple_count, 0, field_type, field_null_map,
                )
            } else if array_depth == 2 {
                clickhouse_native_read_nested_array_json_column(
                    client, array_values, 0, 1, tuple_count, 0, field_type, field_null_map,
                )
            } else {
                clickhouse_native_read_array_json_column(
                    client, array_values, 0, 1, tuple_count, 0, field_type, field_null_map,
                )
            };
            if !parsed { client.last_error = "invalid scalar-array field in nested ClickHouse Array(Tuple)"; return -1, false; }
        }

        let use_location = scalar_supported
            && clickhouse_native_datetime_json_needs_location(scalar_type, result.server_timezone_utc);
        var location = T::Location { .. };
        if use_location && !clickhouse_native_load_json_datetime_location(
            scalar_type, result.server_timezone, location,
        ) { return -1, false; }

        var nested_base: i64 = -1;
        if array_tuple_supported {
            let decoded_base, parsed = clickhouse_native_read_array_tuple_scalar_array_leaf_json_column(
                client, result, tuple_count, field_type, field_null_map,
            );
            if !parsed { client.last_error = "invalid child Array(Tuple) leaf in nested ClickHouse Array(Tuple)"; return -1, false; }
            nested_base = decoded_base;
        }

        for tuple_index in tuple_count {
            var encoded: u8[>..] = [];
            if field_null_map.len > 0 && field_null_map[tuple_index as! i64] == 1 {
                encoded = "null";
            } else if scalar_supported {
                if !clickhouse_native_read_json_scalar_value(
                    client, scalar_type, encoded, result.server_timezone_utc, location, use_location,
                ) { client.last_error = "invalid scalar field in nested ClickHouse Array(Tuple)"; return -1, false; }
            } else if array_supported {
                let array_value = array_values.cells[tuple_index as! i64];
                if array_value.kind == ClickHouseNativeCellNull {
                    encoded = "null";
                } else if array_value.kind == ClickHouseNativeCellJson {
                    encoded.append(array_values.text[
                        array_value.text_offset..array_value.text_offset + array_value.text_length
                    ]);
                } else { return -1, false; }
            } else {
                let nested_value = result.tuple_json_values[nested_base + tuple_index as! i64];
                if nested_value.text_offset < 0 || nested_value.text_length < 0
                    || nested_value.text_offset as! u64 > result.tuple_json_text.len as! u64
                    || nested_value.text_length as! u64 > result.tuple_json_text.len as! u64 - nested_value.text_offset as! u64 {
                    return -1, false;
                }
                encoded.append(result.tuple_json_text[
                    nested_value.text_offset..nested_value.text_offset + nested_value.text_length
                ]);
            }
            if encoded.len as! u64 > ClickHouseNativeMaxResultText
                || field_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 {
                return -1, false;
            }
            field_offsets.push(field_text.len);
            field_lengths.push(encoded.len);
            field_text.append(encoded);
            field_nulls.push(if array_supported || array_tuple_supported { 0 }
                else if field_null_map.len > 0 { field_null_map[tuple_index as! i64] } else { 0 });
        }
    }
    if field_offsets.len as! u64 != field_value_count || field_lengths.len as! u64 != field_value_count
        || field_nulls.len as! u64 != field_value_count { return -1, false; }

    var tuple_text:    u8[>..]  = [];
    var tuple_offsets: i64[>..] = [];
    var tuple_lengths: i64[>..] = [];
    for tuple_index in tuple_count {
        var encoded: u8[>..] = [];
        if nullable_tuple.len > 0 && tuple_null_map[tuple_index as! i64] == 1 {
            encoded = "null";
        } else {
            encoded.push(if named { '{' } else { '[' });
            for field_index in fields.len {
                let field = fields[field_index];
                if field_index > 0 { encoded.push(','); }
                if named {
                    json::format_string(encoded, clickhouse_native_tuple_name(tuple_parameters, field));
                    encoded.push(':');
                }
                let value_index = field_index as! u64 * tuple_count + tuple_index;
                if field_nulls[value_index as! i64] == 1 {
                    encoded.append("null");
                } else {
                    let value_start = field_offsets[value_index as! i64];
                    let value_end = value_start + field_lengths[value_index as! i64];
                    if value_start < 0 || value_end < value_start || value_end > field_text.len { return -1, false; }
                    encoded.append(field_text[value_start..value_end]);
                }
            }
            encoded.push(if named { '}' } else { ']' });
        }
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, encoded) { return -1, false; }
        if encoded.len as! u64 > ClickHouseNativeMaxResultText
            || tuple_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 { return -1, false; }
        tuple_offsets.push(tuple_text.len);
        tuple_lengths.push(encoded.len);
        tuple_text.append(encoded);
    }

    let output_base = result.tuple_json_values.len;
    if rows > ClickHouseNativeMaxResultCells
        || output_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
    for row in rows {
        var encoded: u8[>..] = [];
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            encoded = "null";
        } else {
            let root_start = level_starts[0] + row as! i64;
            let end = offsets[root_start];
            let start = if row == 0 { 0 } else { offsets[root_start - 1] };
            if !clickhouse_native_append_deep_array_json(
                encoded, offsets, level_starts, depth, 0, start, end, false, [],
                tuple_text, tuple_offsets, tuple_lengths,
            ) { return -1, false; }
        }
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, encoded) { return -1, false; }
        if encoded.len as! u64 > ClickHouseNativeMaxResultText
            || result.tuple_json_text.len as! u64 > ClickHouseNativeMaxResultText - encoded.len as! u64 {
            return -1, false;
        }
        let text_offset = result.tuple_json_text.len;
        let text_length = encoded.len;
        result.tuple_json_text.append(encoded);
        result.tuple_json_values.push(ClickHouseNativeTupleValue {
            text_offset: text_offset, text_length: text_length,
        });
    }
    return output_base, true;
}

fn clickhouse_native_read_array_tuple_json_column(
    client:  ClickHouseNativeClient&, result: ClickHouseNativeResult&, first_cell: i64,
    columns: u64, rows: u64, column_index: u64, column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let tuple_type, depth, supported = clickhouse_native_array_tuple_json_type(column_type);
    if !supported || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) {
        client.last_error = "unsupported ClickHouse native Array(Tuple) result type";
        return false;
    }

    var offsets:      u64[>..]                           = [];
    var level_starts: i64[ClickHouseNativeMaxArrayDepth] = [0; ClickHouseNativeMaxArrayDepth];
    var parent_count = rows;
    for level in depth {
        if parent_count > ClickHouseNativeMaxResultCells
            || offsets.len as! u64 > ClickHouseNativeMaxResultCells - parent_count {
            client.last_error = "ClickHouse native Array(Tuple) exceeds the result cell limit";
            return false;
        }
        level_starts[level] = offsets.len;
        var cumulative: u64 = 0;
        for _ in parent_count {
            let bytes, read_code = clickhouse_native_read_exact(client, 8);
            if read_code != 0 {
                client.last_error = "truncated ClickHouse native Array(Tuple) offsets";
                return false;
            }
            let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
            if !offset_ok || offset < cumulative || offset > ClickHouseNativeMaxResultCells {
                client.last_error = "invalid ClickHouse native Array(Tuple) offset";
                return false;
            }
            offsets.push(offset);
            cumulative = offset;
        }
        parent_count = cumulative;
    }
    let tuple_count = parent_count;

    let nullable_tuple = clickhouse_native_type_parameters(tuple_type, "Nullable");
    var tuple_null_map: u8[>..] = [];
    if nullable_tuple.len > 0 && tuple_count > 0 {
        let values, read_code = clickhouse_native_read_exact(client, tuple_count as! i64);
        if read_code != 0 { return false; }
        tuple_null_map.append(values);
        for is_null in tuple_null_map { if is_null > 1 { return false; } }
    }

    var tuple_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
    tuple_values.server_timezone.append(result.server_timezone);
    for _ in tuple_count { tuple_values.cells.push(ClickHouseNativeCell { .. }); }
    if !clickhouse_native_read_tuple_json_column(
        client, tuple_values, 0, 1, tuple_count, 0, tuple_type, tuple_null_map,
    ) {
        if client.last_error.len == 0 { client.last_error = "invalid ClickHouse native Array(Tuple) fields"; }
        return false;
    }

    var encoded_values:  u8[>..]  = [];
    var encoded_offsets: i64[>..] = [];
    var encoded_lengths: i64[>..] = [];
    for tuple_index in tuple_count {
        let tuple_value = tuple_values.cells[tuple_index as! i64];
        var encoded: u8[>..] = [];
        if tuple_value.kind == ClickHouseNativeCellNull {
            encoded = "null";
        } else if tuple_value.kind == ClickHouseNativeCellJson {
            encoded.append(tuple_values.text[
                tuple_value.text_offset..tuple_value.text_offset + tuple_value.text_length
            ]);
        } else {
            client.last_error = "invalid ClickHouse native Array(Tuple) value";
            return false;
        }
        encoded_offsets.push(encoded_values.len);
        encoded_lengths.push(encoded.len);
        encoded_values.append(encoded);
        if encoded_values.len as! u64 > ClickHouseNativeMaxResultText { return false; }
    }

    for row in rows {
        let root_start = level_starts[0] + row as! i64;
        let end = offsets[root_start];
        let start = if row == 0 { 0 } else { offsets[root_start - 1] };
        var json_row: u8[>..] = [];
        if !clickhouse_native_append_deep_array_json(
            json_row, offsets, level_starts, depth, 0, start, end, false, [],
            encoded_values, encoded_offsets, encoded_lengths,
        ) { return false; }
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, json_row) { return false; }
        let index = first_cell + (row as! i64) * (columns as! i64) + (column_index as! i64);
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[index] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, json_row);
            if !text_stored { return false; }
            result.cells[index] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
    }
    return true;
}

fn clickhouse_native_read_array_tuple_nested_scalar_array_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let tuple_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let fields, named, supported = clickhouse_native_tuple_scalar_array_fields(tuple_type);
    let parameters = clickhouse_native_type_parameters(tuple_type, "Tuple");
    let row_divisor = if rows > 0 { rows } else { 1 };
    if !supported || fields.len == 0 || parameters.len == 0
        || rows > ClickHouseNativeMaxResultCells
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64)
        || fields.len as! u64 > ClickHouseNativeMaxResultCells / row_divisor {
        return false;
    }
    for is_null in outer_null_map { if is_null > 1 { return false; } }

    var field_bases:  i64[>..]                        = [];
    var field_values: ClickHouseNativeTupleValue[>..] = [];
    var field_text:   u8[>..]                         = [];
    for field_index in fields.len {
        let field = fields[field_index];
        let field_type = parameters[field.type_offset..field.type_offset + field.type_length];
        let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
        let scalar_type = if nullable_field.len > 0 { nullable_field } else { field_type };
        let scalar_supported = clickhouse_native_array_json_scalar_type(field_type);
        let _, array_depth, array_supported = clickhouse_native_array_json_type(field_type);
        var field_null_map: u8[>..] = [];
        if nullable_field.len > 0 && rows > 0 {
            let values, read_code = clickhouse_native_read_exact(client, rows as! i64);
            if read_code != 0 { return false; }
            field_null_map.append(values);
            for is_null in field_null_map { if is_null > 1 { return false; } }
        }

        var array_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
        array_values.server_timezone.append(result.server_timezone);
        if array_supported {
            for _ in rows { array_values.cells.push(ClickHouseNativeCell { .. }); }
            let parsed = if array_depth > 4 {
                clickhouse_native_read_deep_array_json_column(
                    client, array_values, 0, 1, rows, 0, field_type, field_null_map,
                )
            } else if array_depth == 4 {
                clickhouse_native_read_4d_array_json_column(
                    client, array_values, 0, 1, rows, 0, field_type, field_null_map,
                )
            } else if array_depth == 3 {
                clickhouse_native_read_3d_array_json_column(
                    client, array_values, 0, 1, rows, 0, field_type, field_null_map,
                )
            } else if array_depth == 2 {
                clickhouse_native_read_nested_array_json_column(
                    client, array_values, 0, 1, rows, 0, field_type, field_null_map,
                )
            } else {
                clickhouse_native_read_array_json_column(
                    client, array_values, 0, 1, rows, 0, field_type, field_null_map,
                )
            };
            if !parsed { return false; }
        }

        let use_location = scalar_supported
            && clickhouse_native_datetime_json_needs_location(scalar_type, result.server_timezone_utc);
        var location = T::Location { .. };
        if use_location && !clickhouse_native_load_json_datetime_location(
            scalar_type, result.server_timezone, location,
        ) { return false; }
        field_bases.push(field_values.len);
        for row in rows {
            var encoded: u8[>..] = [];
            if scalar_supported {
                if !clickhouse_native_read_json_scalar_value(
                    client, scalar_type, encoded, result.server_timezone_utc, location, use_location,
                ) { return false; }
                if nullable_field.len > 0 && field_null_map[row as! i64] == 1 { encoded = "null"; }
            } else {
                let array_value = array_values.cells[row as! i64];
                if nullable_field.len > 0 && field_null_map[row as! i64] == 1
                    || array_value.kind == ClickHouseNativeCellNull {
                    encoded = "null";
                } else if array_value.kind == ClickHouseNativeCellJson {
                    encoded.append(array_values.text[
                        array_value.text_offset..array_value.text_offset + array_value.text_length
                    ]);
                } else {
                    return false;
                }
            }
            if field_text.len as! u64 > ClickHouseNativeMaxResultText
                || encoded.len as! u64 > ClickHouseNativeMaxResultText - field_text.len as! u64 {
                return false;
            }
            let text_offset = field_text.len;
            let text_length = encoded.len;
            field_text.append(encoded);
            field_values.push(ClickHouseNativeTupleValue { text_offset: text_offset, text_length: text_length });
        }
    }

    for row in rows {
        var encoded: u8[>..] = [];
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[row as! i64] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
            continue;
        }
        encoded.push(if named { '{' } else { '[' });
        for field_index in fields.len {
            if field_index > 0 { encoded.push(','); }
            let field = fields[field_index];
            if named {
                json::format_string(encoded, clickhouse_native_tuple_name(parameters, field));
                encoded.push(':');
            }
            let value = field_values[field_bases[field_index] + row as! i64];
            encoded.append(field_text[value.text_offset..value.text_offset + value.text_length]);
            if encoded.len as! u64 > ClickHouseNativeMaxResultText { return false; }
        }
        encoded.push(if named { '}' } else { ']' });
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, encoded) { return false; }
        let text_offset, text_length, stored = clickhouse_native_append_text(result, encoded);
        if !stored { return false; }
        result.cells[row as! i64] = ClickHouseNativeCell {
            kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
        };
    }
    return true;
}

fn clickhouse_native_read_array_tuple_map_array_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(column_type);
    if key_start < 0 || rows > ClickHouseNativeMaxResultCells
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64)
        || !clickhouse_native_map_json_key_supported(column_type[key_start..key_end]) { return false; }
    for is_null in outer_null_map { if is_null > 1 { return false; } }
    let key_type = column_type[key_start..key_end];
    let raw_value_type = column_type[value_start..value_end];
    let nullable_value = clickhouse_native_type_parameters(raw_value_type, "Nullable");
    let value_type = if nullable_value.len > 0 { nullable_value } else { raw_value_type };
    let _, array_depth, array_supported = clickhouse_native_array_json_type(value_type);
    if !array_supported { return false; }

    var offsets: u64[>..] = [];
    var entries: u64      = 0;
    for _ in rows {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < entries || offset > ClickHouseNativeMaxResultCells { return false; }
        offsets.push(offset);
        entries = offset;
    }

    var key_offsets: i64[>..] = [];
    var key_lengths: i64[>..] = [];
    var key_text:    u8[>..]  = [];
    for _ in entries {
        var key: u8[>..] = [];
        if !clickhouse_native_read_map_json_key(client, key_type, key)
            || key.len as! u64 > ClickHouseNativeMaxResultText
            || key_text.len as! u64 > ClickHouseNativeMaxResultText - key.len as! u64 {
            return false;
        }
        key_offsets.push(key_text.len);
        key_lengths.push(key.len);
        key_text.append(key);
    }

    var value_null_map: u8[>..] = [];
    if nullable_value.len > 0 && entries > 0 {
        let values, read_code = clickhouse_native_read_exact(client, entries as! i64);
        if read_code != 0 { return false; }
        value_null_map.append(values);
        for is_null in value_null_map { if is_null > 1 { return false; } }
    }

    var array_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
    array_values.server_timezone.append(result.server_timezone);
    for _ in entries { array_values.cells.push(ClickHouseNativeCell { .. }); }
    let parsed = if array_depth > 4 {
        clickhouse_native_read_deep_array_json_column(
            client, array_values, 0, 1, entries, 0, value_type, value_null_map,
        )
    } else if array_depth == 4 {
        clickhouse_native_read_4d_array_json_column(
            client, array_values, 0, 1, entries, 0, value_type, value_null_map,
        )
    } else if array_depth == 3 {
        clickhouse_native_read_3d_array_json_column(
            client, array_values, 0, 1, entries, 0, value_type, value_null_map,
        )
    } else if array_depth == 2 {
        clickhouse_native_read_nested_array_json_column(
            client, array_values, 0, 1, entries, 0, value_type, value_null_map,
        )
    } else {
        clickhouse_native_read_array_json_column(
            client, array_values, 0, 1, entries, 0, value_type, value_null_map,
        )
    };
    if !parsed { return false; }

    var first_entry: u64 = 0;
    for row in rows {
        let last_entry = offsets[row as! i64];
        if last_entry < first_entry || last_entry > entries { return false; }
        var encoded: u8[>..] = "{";
        var entry = first_entry;
        while entry < last_entry {
            if entry > first_entry { encoded.push(','); }
            let key_offset = key_offsets[entry as! i64];
            let key_length = key_lengths[entry as! i64];
            encoded.append(key_text[key_offset..key_offset + key_length]);
            encoded.push(':');
            let value = array_values.cells[entry as! i64];
            if nullable_value.len > 0 && value_null_map[entry as! i64] == 1
                || value.kind == ClickHouseNativeCellNull {
                encoded.append("null");
            } else if value.kind == ClickHouseNativeCellJson && value.text_offset >= 0 && value.text_length >= 0
                && value.text_offset as! u64 <= array_values.text.len as! u64
                && value.text_length as! u64 <= array_values.text.len as! u64 - value.text_offset as! u64 {
                encoded.append(array_values.text[value.text_offset..value.text_offset + value.text_length]);
            } else { return false; }
            if encoded.len as! u64 > ClickHouseNativeMaxResultText { return false; }
            entry++;
        }
        encoded.push('}');
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, encoded) { return false; }
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[row as! i64] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, encoded);
            if !text_stored { return false; }
            result.cells[row as! i64] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
        first_entry = last_entry;
    }
    return first_entry == entries;
}

fn clickhouse_native_read_array_tuple_map_scalar_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let map_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let key_start, key_end, value_start, value_end = clickhouse_native_map_json_layout(map_type);
    if key_start < 0 || rows > ClickHouseNativeMaxResultCells
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64)
        || !clickhouse_native_map_json_key_supported(map_type[key_start..key_end]) { return false; }
    for is_null in outer_null_map { if is_null > 1 { return false; } }
    let key_type = map_type[key_start..key_end];
    let value_type = map_type[value_start..value_end];
    let nullable_value = clickhouse_native_type_parameters(value_type, "Nullable");
    let scalar_type = if nullable_value.len > 0 { nullable_value } else { value_type };
    if !clickhouse_native_array_json_scalar_type(scalar_type) { return false; }

    var offsets: u64[>..] = [];
    var entries: u64      = 0;
    for _ in rows {
        if offsets.len as! u64 >= ClickHouseNativeMaxResultCells { return false; }
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < entries || offset > ClickHouseNativeMaxResultCells { return false; }
        offsets.push(offset);
        entries = offset;
    }

    var key_offsets: i64[>..] = [];
    var key_lengths: i64[>..] = [];
    var key_text:    u8[>..]  = [];
    for _ in entries {
        var key: u8[>..] = [];
        if !clickhouse_native_read_map_json_key(client, key_type, key)
            || key.len as! u64 > ClickHouseNativeMaxResultText
            || key_text.len as! u64 > ClickHouseNativeMaxResultText - key.len as! u64 { return false; }
        key_offsets.push(key_text.len);
        key_lengths.push(key.len);
        key_text.append(key);
    }

    var value_null_map: u8[>..] = [];
    if nullable_value.len > 0 && entries > 0 {
        let values, read_code = clickhouse_native_read_exact(client, entries as! i64);
        if read_code != 0 { return false; }
        value_null_map.append(values);
        for is_null in value_null_map { if is_null > 1 { return false; } }
    }
    let use_location = clickhouse_native_datetime_json_needs_location(scalar_type, result.server_timezone_utc);
    var location = T::Location { .. };
    if use_location && !clickhouse_native_load_json_datetime_location(
        scalar_type, result.server_timezone, location,
    ) { return false; }
    var value_offsets: i64[>..] = [];
    var value_lengths: i64[>..] = [];
    var value_text:    u8[>..]  = [];
    for _ in entries {
        var value: u8[>..] = [];
        if !clickhouse_native_read_json_scalar_value(
            client, scalar_type, value, result.server_timezone_utc, location, use_location,
        ) || value.len as! u64 > ClickHouseNativeMaxResultText
            || value_text.len as! u64 > ClickHouseNativeMaxResultText - value.len as! u64 { return false; }
        value_offsets.push(value_text.len);
        value_lengths.push(value.len);
        value_text.append(value);
    }

    var first_entry: u64 = 0;
    for row in rows {
        let last_entry = offsets[row as! i64];
        var encoded: u8[>..] = "{";
        var entry = first_entry;
        while entry < last_entry {
            if entry > first_entry { encoded.push(','); }
            let key_offset = key_offsets[entry as! i64];
            let key_length = key_lengths[entry as! i64];
            encoded.append(key_text[key_offset..key_offset + key_length]);
            encoded.push(':');
            if nullable_value.len > 0 && value_null_map[entry as! i64] == 1 {
                encoded.append("null");
            } else {
                let value_offset = value_offsets[entry as! i64];
                let value_length = value_lengths[entry as! i64];
                encoded.append(value_text[value_offset..value_offset + value_length]);
            }
            if encoded.len as! u64 > ClickHouseNativeMaxResultText { return false; }
            entry++;
        }
        encoded.push('}');
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, encoded) { return false; }
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[row as! i64] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, stored = clickhouse_native_append_text(result, encoded);
            if !stored { return false; }
            result.cells[row as! i64] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
        first_entry = last_entry;
    }
    return first_entry == entries;
}

fn clickhouse_native_read_array_tuple_field_json_column(
    client:     ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    field_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    if rows > ClickHouseNativeMaxResultCells
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) { return false; }
    for is_null in outer_null_map { if is_null > 1 { return false; } }
    let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
    let effective_type = if nullable_field.len > 0 { nullable_field } else { field_type };
    if clickhouse_native_array_json_scalar_type(effective_type) {
        let use_location = clickhouse_native_datetime_json_needs_location(effective_type, result.server_timezone_utc);
        var location = T::Location { .. };
        if use_location && !clickhouse_native_load_json_datetime_location(
            effective_type, result.server_timezone, location,
        ) { return false; }
        for row in rows {
            var encoded: u8[>..] = [];
            if !clickhouse_native_read_json_scalar_value(
                client, effective_type, encoded, result.server_timezone_utc, location, use_location,
            ) { return false; }
            if nullable_field.len > 0 && outer_null_map[row as! i64] == 1 {
                result.cells[row as! i64] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
            } else {
                let text_offset, text_length, stored = clickhouse_native_append_text(result, encoded);
                if !stored { return false; }
                result.cells[row as! i64] = ClickHouseNativeCell {
                    kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
                };
            }
        }
        return true;
    }
    let _, array_depth, array_supported = clickhouse_native_array_json_type(field_type);
    if array_supported {
        var array_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
        array_values.server_timezone.append(result.server_timezone);
        for _ in rows { array_values.cells.push(ClickHouseNativeCell { .. }); }
        let parsed = if array_depth > 4 {
            clickhouse_native_read_deep_array_json_column(
                client, array_values, 0, 1, rows, 0, field_type, outer_null_map,
            )
        } else if array_depth == 4 {
            clickhouse_native_read_4d_array_json_column(
                client, array_values, 0, 1, rows, 0, field_type, outer_null_map,
            )
        } else if array_depth == 3 {
            clickhouse_native_read_3d_array_json_column(
                client, array_values, 0, 1, rows, 0, field_type, outer_null_map,
            )
        } else if array_depth == 2 {
            clickhouse_native_read_nested_array_json_column(
                client, array_values, 0, 1, rows, 0, field_type, outer_null_map,
            )
        } else {
            clickhouse_native_read_array_json_column(
                client, array_values, 0, 1, rows, 0, field_type, outer_null_map,
            )
        };
        if !parsed { return false; }
        for row in rows {
            let array_value = array_values.cells[row as! i64];
            if array_value.kind == ClickHouseNativeCellNull {
                result.cells[row as! i64] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
            } else if array_value.kind == ClickHouseNativeCellJson {
                let text_offset, text_length, stored = clickhouse_native_append_text(
                    result, array_values.text[
                        array_value.text_offset..array_value.text_offset + array_value.text_length
                    ],
                );
                if !stored { return false; }
                result.cells[row as! i64] = ClickHouseNativeCell {
                    kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
                };
            } else {
                return false;
            }
        }
        return true;
    }
    let _, _, flat_tuple_supported = clickhouse_native_tuple_scalar_array_fields(effective_type);
    if flat_tuple_supported {
        return clickhouse_native_read_array_tuple_nested_scalar_array_json_column(
            client, result, rows, effective_type, outer_null_map,
        );
    }
    let nested_tuple_supported = clickhouse_native_type_parameters(effective_type, "Tuple").len > 0
        && clickhouse_native_array_tuple_scalar_nested_tuple_supported(effective_type, 0);
    if nested_tuple_supported {
        return clickhouse_native_read_array_tuple_recursive_json_column(
            client, result, rows, effective_type, outer_null_map,
        );
    }
    if clickhouse_native_map_scalar_field_supported(effective_type) {
        return clickhouse_native_read_array_tuple_map_scalar_json_column(
            client, result, rows, effective_type, outer_null_map,
        );
    }
    return false;
}

fn clickhouse_native_read_array_tuple_recursive_json_column(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    if rows > ClickHouseNativeMaxResultCells
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) { return false; }
    var outer_null_base: i64 = -1;
    if outer_null_map.len > 0 {
        if outer_null_map.len as! u64 > ClickHouseNativeMaxResultCells
            || result.tuple_json_null_map.len as! u64 > ClickHouseNativeMaxResultCells - outer_null_map.len as! u64 {
            return false;
        }
        outer_null_base = result.tuple_json_null_map.len;
        result.tuple_json_null_map.append(outer_null_map);
    }
    let output_base, decoded = clickhouse_native_read_array_tuple_scalar_nested_tuple_json_column(
        client, result, rows, column_type, outer_null_base, outer_null_map.len, 0,
    );
    if !decoded || output_base < 0 || output_base as! u64 > result.tuple_json_values.len as! u64
        || rows > result.tuple_json_values.len as! u64 - output_base as! u64 { return false; }
    for row in rows {
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[row as! i64] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
            continue;
        }
        let value = result.tuple_json_values[output_base + row as! i64];
        if value.text_offset < 0 || value.text_length < 0
            || value.text_offset as! u64 > result.tuple_json_text.len as! u64
            || value.text_length as! u64 > result.tuple_json_text.len as! u64 - value.text_offset as! u64 {
            return false;
        }
        var encoded: u8[>..] = [];
        encoded.append(result.tuple_json_text[value.text_offset..value.text_offset + value.text_length]);
        let text_offset, text_length, stored = clickhouse_native_append_text(result, encoded);
        if !stored { return false; }
        result.cells[row as! i64] = ClickHouseNativeCell {
            kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
        };
    }
    return true;
}

fn clickhouse_native_read_array_tuple_scalar_array_json_column(
    client:  ClickHouseNativeClient&, result: ClickHouseNativeResult&, first_cell: i64,
    columns: u64, rows: u64, column_index: u64, column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let tuple_type, depth, supported = clickhouse_native_array_tuple_json_type(column_type);
    let fields, named, tuple_supported = clickhouse_native_array_tuple_supported_fields(column_type);
    if !supported || !tuple_supported || rows > ClickHouseNativeMaxResultCells
        || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) { return false; }
    for is_null in outer_null_map { if is_null > 1 { return false; } }

    var offsets:      u64[>..]                           = [];
    var level_starts: i64[ClickHouseNativeMaxArrayDepth] = [0; ClickHouseNativeMaxArrayDepth];
    var tuple_count = rows;
    for level in depth {
        if tuple_count > ClickHouseNativeMaxResultCells
            || offsets.len as! u64 > ClickHouseNativeMaxResultCells - tuple_count { return false; }
        level_starts[level] = offsets.len;
        var cumulative: u64 = 0;
        for _ in tuple_count {
            let bytes, read_code = clickhouse_native_read_exact(client, 8);
            if read_code != 0 { return false; }
            let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
            if !offset_ok || offset < cumulative || offset > ClickHouseNativeMaxResultCells { return false; }
            offsets.push(offset);
            cumulative = offset;
        }
        tuple_count = cumulative;
    }

    let nullable_tuple = clickhouse_native_type_parameters(tuple_type, "Nullable");
    let effective_tuple = if nullable_tuple.len > 0 { nullable_tuple } else { tuple_type };
    if fields.len == 0
        || tuple_count > 0 && fields.len as! u64 > ClickHouseNativeMaxResultCells / tuple_count { return false; }
    let parameters = clickhouse_native_type_parameters(effective_tuple, "Tuple");

    var tuple_null_map: u8[>..] = [];
    if nullable_tuple.len > 0 && tuple_count > 0 {
        let values, read_code = clickhouse_native_read_exact(client, tuple_count as! i64);
        if read_code != 0 { return false; }
        tuple_null_map.append(values);
        for is_null in tuple_null_map { if is_null > 1 { return false; } }
    }

    var field_bases:  i64[>..]                        = [];
    var field_values: ClickHouseNativeTupleValue[>..] = [];
    var field_text:   u8[>..]                         = [];
    for field_index in fields.len {
        let field = fields[field_index];
        let field_type = parameters[field.type_offset..field.type_offset + field.type_length];
        let nullable_field = clickhouse_native_type_parameters(field_type, "Nullable");
        var field_null_map: u8[>..] = [];
        if nullable_field.len > 0 && tuple_count > 0 {
            let values, read_code = clickhouse_native_read_exact(client, tuple_count as! i64);
            if read_code != 0 { return false; }
            field_null_map.append(values);
            for is_null in field_null_map { if is_null > 1 { return false; } }
        }

        var decoded_field = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
        decoded_field.server_timezone.append(result.server_timezone);
        for _ in tuple_count { decoded_field.cells.push(ClickHouseNativeCell { .. }); }
        if !clickhouse_native_read_array_tuple_field_json_column(
            client, decoded_field, tuple_count, field_type, field_null_map,
        ) { return false; }

        field_bases.push(field_values.len);
        for tuple_index in tuple_count {
            var encoded: u8[>..] = [];
            let decoded_value = decoded_field.cells[tuple_index as! i64];
            if decoded_value.kind == ClickHouseNativeCellNull {
                encoded = "null";
            } else if decoded_value.kind == ClickHouseNativeCellJson {
                encoded.append(decoded_field.text[
                    decoded_value.text_offset..decoded_value.text_offset + decoded_value.text_length
                ]);
            } else {
                return false;
            }
            if field_text.len as! u64 > ClickHouseNativeMaxResultText
                || encoded.len as! u64 > ClickHouseNativeMaxResultText - field_text.len as! u64 {
                return false;
            }
            let text_offset = field_text.len;
            let text_length = encoded.len;
            field_text.append(encoded);
            field_values.push(ClickHouseNativeTupleValue { text_offset: text_offset, text_length: text_length });
        }
    }

    var tuple_text:    u8[>..]  = [];
    var tuple_offsets: i64[>..] = [];
    var tuple_lengths: i64[>..] = [];
    for tuple_index in tuple_count {
        var encoded: u8[>..] = [];
        if nullable_tuple.len > 0 && tuple_null_map[tuple_index as! i64] == 1 {
            encoded = "null";
        } else {
            encoded.push(if named { '{' } else { '[' });
            for field_index in fields.len {
                if field_index > 0 { encoded.push(','); }
                let field = fields[field_index];
                if named {
                    json::format_string(encoded, clickhouse_native_tuple_name(parameters, field));
                    encoded.push(':');
                }
                let value = field_values[field_bases[field_index] + tuple_index as! i64];
                encoded.append(field_text[value.text_offset..value.text_offset + value.text_length]);
                if encoded.len as! u64 > ClickHouseNativeMaxResultText { return false; }
            }
            encoded.push(if named { '}' } else { ']' });
        }
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, encoded)
            || tuple_text.len as! u64 > ClickHouseNativeMaxResultText
            || encoded.len as! u64 > ClickHouseNativeMaxResultText - tuple_text.len as! u64 {
            return false;
        }
        tuple_offsets.push(tuple_text.len);
        tuple_lengths.push(encoded.len);
        tuple_text.append(encoded);
    }

    for row in rows {
        let root_offset = level_starts[0] + row as! i64;
        let end = offsets[root_offset];
        let start = if row == 0 { 0 } else { offsets[root_offset - 1] };
        var encoded: u8[>..] = [];
        if !clickhouse_native_append_deep_array_json(
            encoded, offsets, level_starts, depth, 0, start, end, false, [],
            tuple_text, tuple_offsets, tuple_lengths,
        ) { return false; }
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, encoded) { return false; }
        let index = first_cell + (row as! i64) * (columns as! i64) + (column_index as! i64);
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[index] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, encoded);
            if !text_stored { return false; }
            result.cells[index] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
    }
    return true;
}

fn clickhouse_native_read_array_map_json_column(
    client:  ClickHouseNativeClient&, result: ClickHouseNativeResult&, first_cell: i64,
    columns: u64, rows: u64, column_index: u64, column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    let map_type, supported = clickhouse_native_array_map_json_type(column_type);
    if !supported || (outer_null_map.len > 0 && outer_null_map.len != rows as! i64) { return false; }
    let nullable_outer = clickhouse_native_type_parameters(column_type, "Nullable");
    let effective_type = if nullable_outer.len > 0 { nullable_outer } else { column_type };
    let raw_map_type = clickhouse_native_type_parameters(effective_type, "Array");
    let nullable_map = clickhouse_native_type_parameters(raw_map_type, "Nullable");

    var offsets:   u64[>..] = [];
    var map_count: u64      = 0;
    for _ in rows {
        if offsets.len as! u64 >= ClickHouseNativeMaxResultCells { return false; }
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < map_count || offset > ClickHouseNativeMaxResultCells { return false; }
        offsets.push(offset);
        map_count = offset;
    }

    var map_null_map: u8[>..] = [];
    if nullable_map.len > 0 && map_count > 0 {
        let values, read_code = clickhouse_native_read_exact(client, map_count as! i64);
        if read_code != 0 { return false; }
        map_null_map.append(values);
        for is_null in map_null_map { if is_null > 1 { return false; } }
    }

    var map_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
    map_values.server_timezone.append(result.server_timezone);
    for _ in map_count { map_values.cells.push(ClickHouseNativeCell { .. }); }
    if !clickhouse_native_read_tuple_map_scalar_json_column(
        client, map_values, map_count, map_type, map_null_map,
    ) { return false; }

    var first_map: u64 = 0;
    for row in rows {
        let last_map = offsets[row as! i64];
        var encoded: u8[>..] = [];
        encoded.push('[');
        var map_index = first_map;
        while map_index < last_map {
            if map_index > first_map { encoded.push(','); }
            let map_value = map_values.cells[map_index as! i64];
            if nullable_map.len > 0 && map_null_map[map_index as! i64] == 1
                || map_value.kind == ClickHouseNativeCellNull {
                encoded.append("null");
            } else if map_value.kind == ClickHouseNativeCellJson {
                encoded.append(map_values.text[
                    map_value.text_offset..map_value.text_offset + map_value.text_length
                ]);
            } else {
                return false;
            }
            if encoded.len as! u64 > ClickHouseNativeMaxResultText { return false; }
            map_index++;
        }
        encoded.push(']');
        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, encoded) { return false; }
        let index = first_cell + (row as! i64) * (columns as! i64) + (column_index as! i64);
        if outer_null_map.len > 0 && outer_null_map[row as! i64] == 1 {
            result.cells[index] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, encoded);
            if !text_stored { return false; }
            result.cells[index] = ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            };
        }
        first_map = last_map;
    }
    return first_map == map_count;
}

fn clickhouse_native_reset_map_json_scratch(result: ClickHouseNativeResult&) {
    result.map_json_cells = [];
    result.map_json_offsets = [];
    result.map_json_key_text = [];
    result.map_json_key_offsets = [];
    result.map_json_key_lengths = [];
    result.map_json_null_map = [];
}

fn clickhouse_native_read_map_json_column(
    client:  ClickHouseNativeClient&, result: ClickHouseNativeResult&, first_cell: i64,
    columns: u64, rows: u64, column_index: u64, column_type: const u8[:], outer_null_map: const u8[:],
) -> bool {
    clickhouse_native_reset_map_json_scratch(result);
    let outer_null_base = result.map_json_null_map.len;
    result.map_json_null_map.append(outer_null_map);
    let output_base, parsed = clickhouse_native_read_map_json_column_level(
        client, result, rows, column_type,
        if outer_null_map.len > 0 { outer_null_base } else { -1 }, outer_null_map.len,
    );
    if !parsed { clickhouse_native_reset_map_json_scratch(result); return false; }
    for row in rows {
        let cell = result.map_json_cells[output_base + row as! i64];
        let index = first_cell + (row as! i64) * (columns as! i64) + (column_index as! i64);
        result.cells[index] = cell;
    }
    clickhouse_native_reset_map_json_scratch(result);
    return true;
}

recursive fn clickhouse_native_read_map_json_column_level(
    client:      ClickHouseNativeClient&, result: ClickHouseNativeResult&, rows: u64,
    column_type: const u8[:], outer_null_base: i64, outer_null_count: i64,
) -> i64, bool {
    let type_info = clickhouse_native_map_json_type_info(column_type);
    if !type_info.valid { return -1, false; }
    if outer_null_count > 0 && outer_null_count != rows as! i64 { return -1, false; }
    let map_value_type = column_type[type_info.value_start..type_info.value_end];
    let map_scalar_type = clickhouse_native_map_json_element_type(map_value_type);
    let offsets_base = result.map_json_offsets.len;
    if offsets_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
    var previous_offset: u64 = 0;
    for _ in rows {
        let bytes, read_code = clickhouse_native_read_exact(client, 8);
        if read_code != 0 { return -1, false; }
        let offset, offset_ok = clickhouse_native_little_endian(bytes, 0, 8);
        if !offset_ok || offset < previous_offset || offset > ClickHouseNativeMaxResultCells { return -1, false; }
        result.map_json_offsets.push(offset);
        previous_offset = offset;
    }

    let key_offsets_base = result.map_json_key_offsets.len;
    if key_offsets_base as! u64 > ClickHouseNativeMaxResultCells - previous_offset { return -1, false; }
    for _ in previous_offset {
        var encoded_key: u8[>..] = [];
        if !clickhouse_native_read_map_json_key(
            client, column_type[type_info.key_start..type_info.key_end], encoded_key,
        ) { return -1, false; }
        if result.map_json_key_text.len as! u64 + encoded_key.len as! u64 > ClickHouseNativeMaxResultText { return -1, false; }
        result.map_json_key_offsets.push(result.map_json_key_text.len);
        result.map_json_key_lengths.push(encoded_key.len);
        result.map_json_key_text.append(encoded_key);
    }

    let value_null_base = result.map_json_null_map.len;
    if type_info.nullable_value && previous_offset > 0 {
        if value_null_base as! u64 > ClickHouseNativeMaxResultCells - previous_offset { return -1, false; }
        let values, read_code = clickhouse_native_read_exact(client, previous_offset as! i64);
        if read_code != 0 { return -1, false; }
        result.map_json_null_map.append(values);
        for is_null in values { if is_null > 1 { return -1, false; } }
    }
    let value_null_end = result.map_json_null_map.len;

    var nested_map_output_base: i64 = -1;
    if type_info.nested_map_supported {
        let nested_null_base = if type_info.nullable_value && previous_offset > 0 { value_null_base } else { -1 };
        let nested_null_count = if nested_null_base >= 0 { previous_offset as! i64 } else { 0 };
        let nested_base, nested_ok = clickhouse_native_read_map_json_column_level(
            client, result, previous_offset,
            column_type[type_info.value_start..type_info.value_end], nested_null_base, nested_null_count,
        );
        if !nested_ok { return -1, false; }
        nested_map_output_base = nested_base;
    }

    var array_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
    array_values.server_timezone.append(result.server_timezone);
    if type_info.array_supported {
        for _ in previous_offset { array_values.cells.push(ClickHouseNativeCell { .. }); }
        let parsed = if type_info.array_depth > 4 {
            clickhouse_native_read_deep_array_json_column(
                client, array_values, 0, 1, previous_offset, 0,
                column_type[type_info.value_start..type_info.value_end],
                result.map_json_null_map[value_null_base..value_null_end],
            )
        } else if type_info.array_depth == 4 {
            clickhouse_native_read_4d_array_json_column(
                client, array_values, 0, 1, previous_offset, 0,
                column_type[type_info.value_start..type_info.value_end],
                result.map_json_null_map[value_null_base..value_null_end],
            )
        } else if type_info.array_depth == 3 {
            clickhouse_native_read_3d_array_json_column(
                client, array_values, 0, 1, previous_offset, 0,
                column_type[type_info.value_start..type_info.value_end],
                result.map_json_null_map[value_null_base..value_null_end],
            )
        } else if type_info.array_depth == 2 {
            clickhouse_native_read_nested_array_json_column(
                client, array_values, 0, 1, previous_offset, 0,
                column_type[type_info.value_start..type_info.value_end],
                result.map_json_null_map[value_null_base..value_null_end],
            )
        } else {
            clickhouse_native_read_array_json_column(
                client, array_values, 0, 1, previous_offset, 0,
                column_type[type_info.value_start..type_info.value_end],
                result.map_json_null_map[value_null_base..value_null_end],
            )
        };
        if !parsed { return -1, false; }
    }

    var array_tuple_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
    array_tuple_values.server_timezone.append(result.server_timezone);
    if type_info.array_tuple_supported {
        for _ in previous_offset { array_tuple_values.cells.push(ClickHouseNativeCell { .. }); }
        if !clickhouse_native_read_array_tuple_json_column(
            client, array_tuple_values, 0, 1, previous_offset, 0,
            column_type[type_info.value_start..type_info.value_end],
            result.map_json_null_map[value_null_base..value_null_end],
        ) { return -1, false; }
    }

    var tuple_values = ClickHouseNativeResult { server_timezone_utc: result.server_timezone_utc, .. };
    tuple_values.server_timezone.append(result.server_timezone);
    if type_info.tuple_supported {
        for _ in previous_offset { tuple_values.cells.push(ClickHouseNativeCell { .. }); }
        if !clickhouse_native_read_tuple_json_column(
            client, tuple_values, 0, 1, previous_offset, 0,
            column_type[type_info.value_start..type_info.value_end],
            result.map_json_null_map[value_null_base..value_null_end],
        ) { return -1, false; }
    }

    let use_location = clickhouse_native_datetime_json_needs_location(map_scalar_type, result.server_timezone_utc);
    var location = T::Location { .. };
    if use_location && !clickhouse_native_load_json_datetime_location(
        map_scalar_type, result.server_timezone, location,
    ) { return -1, false; }

    var first_entry: u64 = 0;
    let output_base = result.map_json_cells.len;
    if output_base as! u64 > ClickHouseNativeMaxResultCells - rows { return -1, false; }
    for row in rows {
        let last_entry = result.map_json_offsets[offsets_base + row as! i64];
        var json_row: u8[>..] = [];
        json_row.push('{');
        var entry = first_entry;
        while entry < last_entry {
            if entry > first_entry { json_row.push(','); }
            let key_offset = result.map_json_key_offsets[key_offsets_base + entry as! i64];
            let key_length = result.map_json_key_lengths[key_offsets_base + entry as! i64];
            json_row.append(result.map_json_key_text[key_offset..key_offset + key_length]);
            json_row.push(':');

            if type_info.array_supported {
                let array_value = array_values.cells[entry as! i64];
                if type_info.nullable_value && result.map_json_null_map[value_null_base + entry as! i64] == 1
                    || array_value.kind == ClickHouseNativeCellNull {
                    json_row.append("null");
                } else if array_value.kind == ClickHouseNativeCellJson {
                    json_row.append(array_values.text[
                        array_value.text_offset..array_value.text_offset + array_value.text_length
                    ]);
                } else {
                    return -1, false;
                }
            } else if type_info.array_tuple_supported {
                let array_value = array_tuple_values.cells[entry as! i64];
                if type_info.nullable_value && result.map_json_null_map[value_null_base + entry as! i64] == 1
                    || array_value.kind == ClickHouseNativeCellNull {
                    json_row.append("null");
                } else if array_value.kind == ClickHouseNativeCellJson {
                    json_row.append(array_tuple_values.text[
                        array_value.text_offset..array_value.text_offset + array_value.text_length
                    ]);
                } else {
                    return -1, false;
                }
            } else if type_info.tuple_supported {
                let tuple_value = tuple_values.cells[entry as! i64];
                if type_info.nullable_value && result.map_json_null_map[value_null_base + entry as! i64] == 1
                    || tuple_value.kind == ClickHouseNativeCellNull {
                    json_row.append("null");
                } else if tuple_value.kind == ClickHouseNativeCellJson {
                    json_row.append(tuple_values.text[
                        tuple_value.text_offset..tuple_value.text_offset + tuple_value.text_length
                    ]);
                } else {
                    return -1, false;
                }
            } else if type_info.nested_map_supported {
                let nested_map_value = result.map_json_cells[nested_map_output_base + entry as! i64];
                if type_info.nullable_value && result.map_json_null_map[value_null_base + entry as! i64] == 1
                    || nested_map_value.kind == ClickHouseNativeCellNull {
                    json_row.append("null");
                } else if nested_map_value.kind == ClickHouseNativeCellJson {
                    json_row.append(result.text[
                        nested_map_value.text_offset..nested_map_value.text_offset + nested_map_value.text_length
                    ]);
                } else {
                    return -1, false;
                }
            } else {
                var encoded_value: u8[>..] = [];
                if !clickhouse_native_read_json_scalar_value(
                    client, map_scalar_type, encoded_value, result.server_timezone_utc, location, use_location,
                ) { return -1, false; }
                if type_info.nullable_value && result.map_json_null_map[value_null_base + entry as! i64] == 1 {
                    json_row.append("null");
                } else {
                    json_row.append(encoded_value);
                }
            }
            if json_row.len as! u64 > ClickHouseNativeMaxResultText { return -1, false; }
            entry++;
        }
        json_row.push('}');
        first_entry = last_entry;

        var validation_tree = S::JsonTree { .. };
        if !S::JsonParseTree(validation_tree, json_row) { return -1, false; }
        if outer_null_count > 0 && result.map_json_null_map[outer_null_base + row as! i64] == 1 {
            result.map_json_cells.push(ClickHouseNativeCell { kind: ClickHouseNativeCellNull });
        } else {
            let text_offset, text_length, text_stored = clickhouse_native_append_text(result, json_row);
            if !text_stored { return -1, false; }
            result.map_json_cells.push(ClickHouseNativeCell {
                kind: ClickHouseNativeCellJson, text_offset: text_offset, text_length: text_length,
            });
        }
    }
    if first_entry != previous_offset { return -1, false; }
    return output_base, true;
}

// Reads one native Data block and appends its rows to result. The result schema
// is fixed across blocks; unsupported column types or malformed data fail and
// the caller must close the connection because unread bytes may remain.
fn clickhouse_native_read_block(client: ClickHouseNativeClient&, result: ClickHouseNativeResult&) -> bool {
    if !clickhouse_native_read_block_info(client) { return false; }
    let columns, columns_ok = clickhouse_native_read_varuint(client);
    let rows, rows_ok = clickhouse_native_read_varuint(client);
    if !columns_ok || !rows_ok || columns > 100000 || rows > 1000000 { return false; }
    if columns == 0 && rows != 0 { return false; }
    let known_schema = result.columns.len > 0;
    if known_schema && result.columns.len != columns as! i64 { return false; }
    if rows > 0 && columns > ClickHouseNativeMaxResultCells / rows { return false; }
    let block_cells = columns * rows;
    if result.cells.len as! u64 + block_cells > ClickHouseNativeMaxResultCells { return false; }
    if result.rows as! u64 + rows > ClickHouseNativeMaxResultCells { return false; }

    let first_cell = result.cells.len;
    for _ in block_cells { result.cells.push(ClickHouseNativeCell { .. }); }
    for column_index in columns {
        let column_name, name_ok = clickhouse_native_read_string_value(client);
        let column_type, type_ok = clickhouse_native_read_string_value(client);
        if !name_ok || !type_ok { return false; }
        let nullable_inner = clickhouse_native_type_parameters(column_type, "Nullable");
        let is_nullable = nullable_inner.len > 0;
        let kind, width = clickhouse_native_cell_layout(column_type);
        if kind == 0 {
            client.last_error = [];
            client.last_error.append("unsupported ClickHouse native column type: ");
            client.last_error.append(column_type);
            return false;
        }
        if client.revision >= ClickHouseNativeCustomSerializationRevision {
            let custom, custom_ok = clickhouse_native_read_bool(client);
            if !custom_ok || custom {
                client.last_error = "ClickHouse native custom column serialization is unsupported";
                return false;
            }
        }

        if known_schema {
            let previous = result.columns[column_index as! i64];
            if previous.kind != kind
                || result.text[previous.name_offset..previous.name_offset + previous.name_length] != column_name
                || result.text[previous.type_offset..previous.type_offset + previous.type_length] != column_type { return false; }
        } else {
            let name_offset, name_length, name_stored = clickhouse_native_append_text(result, column_name);
            let type_offset, type_length, type_stored = clickhouse_native_append_text(result, column_type);
            if !name_stored || !type_stored { return false; }
            result.columns.push(ClickHouseNativeColumn {
                name_offset: name_offset,
                name_length: name_length,
                type_offset: type_offset,
                type_length: type_length,
                kind:        kind,
            });
        }

        var null_map: u8[>..] = [];
        if is_nullable {
            let values, read_code = clickhouse_native_read_exact(client, rows as! i64);
            if read_code != 0 { return false; }
            null_map.append(values);
            for is_null in null_map { if is_null > 1 { return false; } }
        }

        if kind == ClickHouseNativeCellJson {
            let nullable_inner = clickhouse_native_type_parameters(column_type, "Nullable");
            let effective_type = if nullable_inner.len > 0 { nullable_inner } else { column_type };
            if clickhouse_native_type_parameters(effective_type, "Tuple").len > 0 {
                if !clickhouse_native_read_tuple_json_column(
                    client, result, first_cell, columns, rows, column_index, column_type, null_map,
                ) {
                    if client.last_error.len == 0 { client.last_error = "invalid ClickHouse native Tuple result column"; }
                    return false;
                }
            } else {
                let map_key_type, map_value_type = clickhouse_native_map_json_types(column_type);
                if map_key_type.len > 0 && map_value_type.len > 0 {
                    if !clickhouse_native_read_map_json_column(
                        client, result, first_cell, columns, rows, column_index, column_type, null_map,
                    ) { return false; }
                } else {
                    let _, array_map_supported = clickhouse_native_array_map_json_type(column_type);
                    if array_map_supported {
                        if !clickhouse_native_read_array_map_json_column(
                            client, result, first_cell, columns, rows, column_index, column_type, null_map,
                        ) { return false; }
                    } else {
                        let _, _, array_tuple_supported = clickhouse_native_array_tuple_json_type(column_type);
                        if array_tuple_supported {
                            if !clickhouse_native_read_array_tuple_json_column(
                                client, result, first_cell, columns, rows, column_index, column_type, null_map,
                            ) { return false; }
                        } else {
                            let _, array_depth, array_supported = clickhouse_native_array_json_type(column_type);
                            if array_supported && array_depth > 4 {
                                if !clickhouse_native_read_deep_array_json_column(
                                    client, result, first_cell, columns, rows, column_index, column_type, null_map,
                                ) { return false; }
                            } else {
                                let array_element_type = clickhouse_native_array_json_element_type(column_type);
                                let nested_array_type = clickhouse_native_type_parameters(array_element_type, "Array");
                                if nested_array_type.len > 0 {
                                    let third_array_type = clickhouse_native_type_parameters(nested_array_type, "Array");
                                    if third_array_type.len > 0 {
                                        if clickhouse_native_type_parameters(third_array_type, "Array").len > 0 {
                                            if !clickhouse_native_read_4d_array_json_column(
                                                client, result, first_cell, columns, rows, column_index, column_type, null_map,
                                            ) { return false; }
                                        } else if !clickhouse_native_read_3d_array_json_column(
                                            client, result, first_cell, columns, rows, column_index, column_type, null_map,
                                        ) { return false; }
                                    } else if !clickhouse_native_read_nested_array_json_column(
                                        client, result, first_cell, columns, rows, column_index, column_type, null_map,
                                    ) { return false; }
                                } else if !clickhouse_native_read_array_json_column(
                                    client, result, first_cell, columns, rows, column_index, column_type, null_map,
                                ) { return false; }
                            }
                        }
                    }
                }
            }
        } else {
            for row in rows {
                let index = first_cell + (row as! i64) * (columns as! i64) + (column_index as! i64);
                if kind == ClickHouseNativeCellString {
                    if !clickhouse_native_read_string_cell(client, result, index, width) { return false; }
                } else if kind == ClickHouseNativeCellUUID {
                    if !clickhouse_native_read_uuid_cell(client, result, index) { return false; }
                } else if kind == ClickHouseNativeCellIPv4 {
                    if !clickhouse_native_read_ipv4_cell(client, result, index) { return false; }
                } else if kind == ClickHouseNativeCellIPv6 {
                    if !clickhouse_native_read_ipv6_cell(client, result, index) { return false; }
                } else {
                    let value, read_code = clickhouse_native_read_exact(client, width);
                    if read_code != 0 { return false; }
                    if kind == ClickHouseNativeCellDecimalBig {
                        let raw_offset, raw_length, raw_stored = clickhouse_native_append_text(result, value);
                        if !raw_stored { return false; }
                        result.cells[index] = ClickHouseNativeCell { kind: kind, text_offset: raw_offset, text_length: raw_length };
                    } else {
                        let raw, raw_ok = clickhouse_native_little_endian(value, 0, width);
                        if !raw_ok { return false; }
                        if kind == ClickHouseNativeCellSigned {
                            result.cells[index] = ClickHouseNativeCell { kind: kind, signed_value: clickhouse_native_sign_extend(raw, width) };
                        } else if kind == ClickHouseNativeCellUnsigned {
                            result.cells[index] = ClickHouseNativeCell { kind: kind, unsigned_value: raw };
                        } else if kind == ClickHouseNativeCellBool {
                            if raw > 1 { return false; }
                            result.cells[index] = ClickHouseNativeCell { kind: kind, unsigned_value: raw };
                        } else {
                            result.cells[index] = ClickHouseNativeCell { kind: kind, float_bits: raw };
                        }
                    }
                }
                if is_nullable && null_map[row as! i64] == 1 {
                    result.cells[index] = ClickHouseNativeCell { kind: ClickHouseNativeCellNull };
                }
            }
        }
    }
    result.rows += rows as! i64;
    return true;
}

fn clickhouse_native_read_exception(client: ClickHouseNativeClient&) -> http::Error {
    var code:    i32     = 0;
    var name:    u8[>..] = [];
    var message: u8[>..] = [];
    var complete = false;
    for depth in 32 {
        let current_code, code_ok = clickhouse_native_read_int32(client);
        let current_name, name_ok = clickhouse_native_read_string_value(client);
        let current_message, message_ok = clickhouse_native_read_string_value(client);
        let stack_ok = clickhouse_native_read_string(client);
        let nested, nested_ok = clickhouse_native_read_bool(client);
        if !code_ok || !name_ok || !message_ok || !stack_ok || !nested_ok {
            return clickhouse_native_error("ClickHouse native exception packet");
        }
        if depth == 0 {
            code = current_code;
            name = copy(current_name);
            message = copy(current_message);
        }
        if !nested {
            complete = true;
            break;
        }
    }
    if !complete { return clickhouse_native_error("ClickHouse native exception nesting limit"); }
    return clickhouse_native_server_error(client, code, name, message);
}

fn clickhouse_native_no_error() -> http::Error {
    return http::Error { call: "", code: 0 };
}

fn clickhouse_native_close_transport(client: ClickHouseNativeClient&) {
    if tls::ok(client.tls_conn) {
        tls::free(client.tls_conn);
        client.tls_conn = tls::Conn { .. };
    }
    if tls::ok(client.tls_ctx) {
        tls::free(client.tls_ctx);
        client.tls_ctx = tls::Context { .. };
    }
    http::hangup(client.socket);
}

fn clickhouse_native_tls_handshake(client: ClickHouseNativeClient&) -> bool {
    var wire: u8[16384] = [0; 16384];
    loop {
        let status = tls::handshake(client.tls_conn);
        if !clickhouse_native_tls_flush(client) { return false; }
        if status == 0 { return true; }
        if status != tls::WANT_INPUT { return false; }
        let count = http::recv(client.socket, wire, client.timeout_ms);
        if count <= 0 || tls::feed(client.tls_conn, wire[..count]) != count { return false; }
    }
}

fn clickhouse_native_tls_start(client: ClickHouseNativeClient&, host: const u8[:], ca_pem: const u8[:]) -> bool {
    if ca_pem.len > 0 {
        let context, context_ok = tls::client_trusting(ca_pem, []);
        if !context_ok { return false; }
        client.tls_ctx = context;
    } else {
        let context, context_ok = tls::client([]);
        if !context_ok { return false; }
        client.tls_ctx = context;
    }
    client.tls_conn = tls::connect(client.tls_ctx, host);
    if !tls::ok(client.tls_conn) { return false; }
    return clickhouse_native_tls_handshake(client);
}

fn clickhouse_native_connect(
    host:   const u8[:], port: i64, database: const u8[:], username: const u8[:], password: const u8[:],
    ca_pem: const u8[:], timeout_ms: i64, use_tls: bool, use_compression: bool, use_zstd: bool,
) -> ClickHouseNativeClient, http::Error {
    if host.len == 0 || port <= 0 || port > 65535 || timeout_ms <= 0 {
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native arguments");
    }
    let socket, connect_error = http::connect(host, port, timeout_ms);
    if connect_error.code != 0 { return ClickHouseNativeClient { .. }, connect_error; }
    var client = ClickHouseNativeClient {
        socket:           socket, timeout_ms: timeout_ms, tls_enabled: use_tls, compression_enabled: use_compression,
        compression_zstd: use_zstd,
    };
    if use_tls && !clickhouse_native_tls_start(client, host, ca_pem) {
        clickhouse_native_close_transport(client);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native TLS handshake or certificate verification");
    }
    let client_hello = ClickHouseNativeHello(database, username, password);
    let send_error = clickhouse_native_send(client, client_hello);
    if send_error.code != 0 {
        clickhouse_native_close_transport(client);
        return ClickHouseNativeClient { .. }, send_error;
    }
    let packet_type, packet_ok = clickhouse_native_read_varuint(client);
    if !packet_ok || packet_type != 0 {
        clickhouse_native_close_transport(client);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server Hello");
    }
    if !clickhouse_native_read_string(client) {
        clickhouse_native_close_transport(client);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server name");
    }
    let _, major_ok = clickhouse_native_read_varuint(client);
    let _, minor_ok = clickhouse_native_read_varuint(client);
    let server_revision, revision_ok = clickhouse_native_read_varuint(client);
    if !major_ok || !minor_ok || !revision_ok {
        clickhouse_native_close_transport(client);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server version");
    }
    if server_revision >= ClickHouseNativeServerTimezoneRevision {
        let server_timezone, timezone_ok = clickhouse_native_read_string_value(client);
        if !timezone_ok {
            clickhouse_native_close_transport(client);
            return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server timezone");
        }
        client.server_timezone_utc = server_timezone == "UTC" || server_timezone == "Etc/UTC";
        client.server_timezone_len = 0;
        if server_timezone.len <= client.server_timezone.len {
            client.server_timezone_len = server_timezone.len;
            for index in server_timezone.len { client.server_timezone[index] = server_timezone[index]; }
        }
    }
    if server_revision >= ClickHouseNativeDisplayNameRevision && !clickhouse_native_read_string(client) {
        clickhouse_native_close_transport(client);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server display name");
    }
    if server_revision >= ClickHouseNativeVersionPatchRevision {
        let _, patch_ok = clickhouse_native_read_varuint(client);
        if !patch_ok {
            clickhouse_native_close_transport(client);
            return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server patch version");
        }
    }
    if server_revision < ClickHouseNativeMinClientInfoRevision {
        clickhouse_native_close_transport(client);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server revision is too old");
    }
    let revision = if server_revision < ClickHouseNativeProtocolRevision { server_revision } else { ClickHouseNativeProtocolRevision };
    let addendum = ClickHouseNativeAddendum(revision);
    if addendum.len > 0 {
        let addendum_error = clickhouse_native_send(client, addendum);
        if addendum_error.code != 0 {
            clickhouse_native_close_transport(client);
            return ClickHouseNativeClient { .. }, addendum_error;
        }
    }
    client.revision = revision;
    return client, http::Error { call: "", code: 0 };
}

// ClickHouseNativeConnect opens a plaintext ClickHouse native TCP connection
// and completes the client/server Hello exchange.
fn ClickHouseNativeConnect(host: const u8[:], port: i64, database: const u8[:], username: const u8[:], password: const u8[:], timeout_ms: i64) -> ClickHouseNativeClient, http::Error {
    return clickhouse_native_connect(host, port, database, username, password, [], timeout_ms, false, false, false);
}

// ClickHouseNativeConnectLZ4 opts into native LZ4 response-block decompression.
fn ClickHouseNativeConnectLZ4(host: const u8[:], port: i64, database: const u8[:], username: const u8[:], password: const u8[:], timeout_ms: i64) -> ClickHouseNativeClient, http::Error {
    return clickhouse_native_connect(host, port, database, username, password, [], timeout_ms, false, true, false);
}

// ClickHouseNativeConnectZSTD opts into native ZSTD compression. The system
// ZSTD library is resolved lazily when a compressed frame is sent or received.
fn ClickHouseNativeConnectZSTD(host: const u8[:], port: i64, database: const u8[:], username: const u8[:], password: const u8[:], timeout_ms: i64) -> ClickHouseNativeClient, http::Error {
    return clickhouse_native_connect(host, port, database, username, password, [], timeout_ms, false, true, true);
}

// ClickHouseNativeConnectTLS opens a verified TLS ClickHouse native TCP
// connection. A non-empty CA PEM adds those roots; empty uses system roots.
fn ClickHouseNativeConnectTLS(host: const u8[:], port: i64, database: const u8[:], username: const u8[:], password: const u8[:], ca_pem: const u8[:], timeout_ms: i64) -> ClickHouseNativeClient, http::Error {
    return clickhouse_native_connect(host, port, database, username, password, ca_pem, timeout_ms, true, false, false);
}

// ClickHouseNativeConnectTLSLZ4 opts into native LZ4 response-block
// decompression on a verified TLS connection.
fn ClickHouseNativeConnectTLSLZ4(host: const u8[:], port: i64, database: const u8[:], username: const u8[:], password: const u8[:], ca_pem: const u8[:], timeout_ms: i64) -> ClickHouseNativeClient, http::Error {
    return clickhouse_native_connect(host, port, database, username, password, ca_pem, timeout_ms, true, true, false);
}

// ClickHouseNativeConnectTLSZSTD opts into native ZSTD compression on a
// verified TLS connection.
fn ClickHouseNativeConnectTLSZSTD(host: const u8[:], port: i64, database: const u8[:], username: const u8[:], password: const u8[:], ca_pem: const u8[:], timeout_ms: i64) -> ClickHouseNativeClient, http::Error {
    return clickhouse_native_connect(host, port, database, username, password, ca_pem, timeout_ms, true, true, true);
}

fn ClickHouseNativePing(client: ClickHouseNativeClient&) -> http::Error {
    let request = ClickHouseVarUInt(4);
    let send_error = clickhouse_native_send(client, request);
    if send_error.code != 0 {
        clickhouse_native_close_transport(client);
        return send_error;
    }
    let packet_type, packet_ok = clickhouse_native_read_varuint(client);
    if !packet_ok || packet_type != 4 {
        clickhouse_native_close_transport(client);
        return clickhouse_native_error("ClickHouse native Pong");
    }
    return http::Error { call: "", code: 0 };
}

// clickhouse_native_data_packet wraps a native block in ClientData and applies
// negotiated LZ4 compression when enabled.
fn clickhouse_native_data_packet(client: ClickHouseNativeClient&, data_block: const u8[:]) -> u8[>..], bool {
    var packet: u8[>..] = ClickHouseVarUInt(2); // ClientData
    packet.append(ClickHouseVarUInt(0)); // empty table name
    if client.compression_enabled {
        let frame = if client.compression_zstd
            { NativeCompression::ClickHouseNativeCompressZstdFrame(data_block) }
            else { NativeCompression::ClickHouseNativeCompressLz4Frame(data_block) };
        if frame.len == 0 { return [], false; }
        packet.append(frame);
    } else {
        packet.append(data_block);
    }
    return packet, true;
}

fn clickhouse_native_empty_data_block() -> u8[>..] {
    return [1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0];
}

fn clickhouse_native_empty_client_data(client: ClickHouseNativeClient&) -> u8[>..] {
    let packet, ok = clickhouse_native_data_packet(client, clickhouse_native_empty_data_block());
    if !ok { return []; }
    return packet;
}

fn clickhouse_native_read_insert_sample(
    client: ClickHouseNativeClient&, columns: const ClickHouseNativeInputColumn[:],
) -> http::Error {
    while true {
        let packet_type, packet_ok = clickhouse_native_read_varuint(client);
        if !packet_ok {
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native insert sample packet");
        }
        if packet_type == 2 {
            let server_error = clickhouse_native_read_exception(client);
            clickhouse_native_close_transport(client);
            return server_error;
        }
        if packet_type == 3 {
            if clickhouse_native_skip_progress(client) { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native insert sample progress");
        }
        if packet_type == 6 {
            if clickhouse_native_skip_profile_info(client) { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native insert sample profile");
        }
        if packet_type == 11 {
            if clickhouse_native_read_string(client) && clickhouse_native_read_string(client) { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native insert table columns");
        }
        if packet_type == 1 {
            if !clickhouse_native_begin_server_data_block(client) {
                clickhouse_native_close_transport(client);
                return clickhouse_native_error("ClickHouse native insert sample block header");
            }
            var sample = ClickHouseNativeResult { .. };
            let block_ok = clickhouse_native_read_block(client, sample);
            let compression_ok = clickhouse_native_end_compressed_block(client);
            if !block_ok || !compression_ok {
                clickhouse_native_close_transport(client);
                if client.last_error.len > 0 { return clickhouse_native_error("ClickHouse native insert sample block"); }
                return clickhouse_native_error("ClickHouse native malformed insert sample block");
            }
            if sample.rows != 0 || ClickHouseNativeResultColumnCount(sample) != columns.len {
                clickhouse_native_close_transport(client);
                return clickhouse_native_error("ClickHouse native insert sample schema");
            }
            for column_index in columns.len {
                let column = columns[column_index];
                if ClickHouseNativeResultColumnName(sample, column_index) != column.name
                    || ClickHouseNativeResultColumnType(sample, column_index) != clickhouse_native_insert_column_type(column) {
                    clickhouse_native_close_transport(client);
                    return clickhouse_native_error("ClickHouse native insert sample schema");
                }
            }
            return clickhouse_native_no_error();
        }
        clickhouse_native_close_transport(client);
        return clickhouse_native_error("ClickHouse native unexpected insert sample packet");
    }
    return clickhouse_native_error("ClickHouse native insert sample ended unexpectedly");
}

fn clickhouse_native_wait_insert_end(client: ClickHouseNativeClient&) -> http::Error {
    while true {
        let packet_type, packet_ok = clickhouse_native_read_varuint(client);
        if !packet_ok {
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native insert response packet");
        }
        if packet_type == 5 { return clickhouse_native_no_error(); }
        if packet_type == 2 {
            let server_error = clickhouse_native_read_exception(client);
            clickhouse_native_close_transport(client);
            return server_error;
        }
        if packet_type == 3 {
            if clickhouse_native_skip_progress(client) { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native insert response progress");
        }
        if packet_type == 6 {
            if clickhouse_native_skip_profile_info(client) { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native insert response profile");
        }
        if packet_type == 11 {
            if clickhouse_native_read_string(client) && clickhouse_native_read_string(client) { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native insert table columns");
        }
        if packet_type == 1 || packet_type == 7 || packet_type == 8 || packet_type == 14 {
            if !clickhouse_native_begin_server_data_block(client) {
                clickhouse_native_close_transport(client);
                return clickhouse_native_error("ClickHouse native insert result block header");
            }
            let block_ok = clickhouse_native_skip_empty_block(client);
            let compression_ok = clickhouse_native_end_compressed_block(client);
            if block_ok && compression_ok { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native non-empty insert result block");
        }
        clickhouse_native_close_transport(client);
        return clickhouse_native_error("ClickHouse native unexpected insert response packet");
    }
    return clickhouse_native_error("ClickHouse native insert response ended unexpectedly");
}

// ClickHouseNativeInsertWithOptions sends columnar Int64, UInt64, Bool, and
// String input blocks using the same native packet flow as clickhouse-go Batch.
fn ClickHouseNativeInsertWithOptions(
    client:   ClickHouseNativeClient&, query: const u8[:],
    settings: const ClickHouseNativeSetting[:], parameters: const ClickHouseNativeParameter[:],
    columns:  const ClickHouseNativeInputColumn[:],
) -> http::Error {
    client.last_error = [];
    let input_block, input_ok = ClickHouseNativeInputBlock(client.revision, columns);
    if !input_ok { return clickhouse_native_error("ClickHouse native insert input block"); }
    let rows = clickhouse_native_insert_column_rows(columns[0]);
    let request, request_ok = clickhouse_native_query_request_with_options_compression(
        query, client.revision, settings, parameters, client.compression_enabled,
    );
    if !request_ok { return clickhouse_native_error("ClickHouse native insert settings or parameters"); }
    let empty_packet = clickhouse_native_empty_client_data(client);
    if empty_packet.len == 0 { return clickhouse_native_error("ClickHouse native insert empty data block"); }
    var input_packet: u8[>..] = [];
    if rows > 0 {
        let packet, packet_ok = clickhouse_native_data_packet(client, input_block);
        if !packet_ok { return clickhouse_native_error("ClickHouse native insert compressed data block"); }
        input_packet = copy(packet);
    }

    let query_error = clickhouse_native_send(client, request);
    if query_error.code != 0 {
        clickhouse_native_close_transport(client);
        return query_error;
    }
    let initial_data_error = clickhouse_native_send(client, empty_packet);
    if initial_data_error.code != 0 {
        clickhouse_native_close_transport(client);
        return initial_data_error;
    }
    let sample_error = clickhouse_native_read_insert_sample(client, columns);
    if sample_error.code != 0 { return sample_error; }
    if rows > 0 {
        let input_error = clickhouse_native_send(client, input_packet);
        if input_error.code != 0 {
            clickhouse_native_close_transport(client);
            return input_error;
        }
    }
    let end_data_error = clickhouse_native_send(client, empty_packet);
    if end_data_error.code != 0 {
        clickhouse_native_close_transport(client);
        return end_data_error;
    }
    return clickhouse_native_wait_insert_end(client);
}

// ClickHouseNativeInsert sends a typed columnar batch without query options.
fn ClickHouseNativeInsert(
    client: ClickHouseNativeClient&, query: const u8[:], columns: const ClickHouseNativeInputColumn[:],
) -> http::Error {
    var no_settings:   ClickHouseNativeSetting[>..]   = [];
    var no_parameters: ClickHouseNativeParameter[>..] = [];
    return ClickHouseNativeInsertWithOptions(client, query, no_settings, no_parameters, columns);
}

fn clickhouse_native_run_query_with_options(
    client:   ClickHouseNativeClient&, query: const u8[:],
    settings: const ClickHouseNativeSetting[:], parameters: const ClickHouseNativeParameter[:],
    result:   ClickHouseNativeResult&, capture_rows: bool,
) -> http::Error {
    client.last_error = [];
    result.server_timezone_utc = client.server_timezone_utc;
    result.server_timezone.clear();
    if client.server_timezone_len > 0 {
        result.server_timezone.append(client.server_timezone[..client.server_timezone_len]);
    }
    let request, request_ok = clickhouse_native_query_request_with_options_compression(
        query, client.revision, settings, parameters, client.compression_enabled,
    );
    if !request_ok { return clickhouse_native_error("ClickHouse native settings or parameters are unsupported for this server revision"); }
    let send_error = clickhouse_native_send(client, request);
    if send_error.code != 0 {
        clickhouse_native_close_transport(client);
        return send_error;
    }
    if client.compression_enabled {
        let empty_client_data = clickhouse_native_empty_client_data(client);
        if empty_client_data.len == 0 {
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native compressed empty block");
        }
        let data_error = clickhouse_native_send(client, empty_client_data);
        if data_error.code != 0 {
            clickhouse_native_close_transport(client);
            return data_error;
        }
    }
    while true {
        let packet_type, packet_ok = clickhouse_native_read_varuint(client);
        if !packet_ok {
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native response packet");
        }
        if packet_type == 5 { return clickhouse_native_no_error(); }
        if packet_type == 2 {
            let server_error = clickhouse_native_read_exception(client);
            clickhouse_native_close_transport(client);
            return server_error;
        }
        if packet_type == 3 {
            if clickhouse_native_skip_progress(client) { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native progress packet");
        }
        if packet_type == 6 {
            if clickhouse_native_skip_profile_info(client) { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native profile packet");
        }
        if packet_type == 11 {
            if clickhouse_native_read_string(client)
                && clickhouse_native_read_string(client) { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native table columns packet");
        }
        if packet_type == 1 {
            if !clickhouse_native_begin_server_data_block(client) {
                clickhouse_native_close_transport(client);
                return clickhouse_native_error("ClickHouse native result block name or compression state");
            }
            if capture_rows {
                let block_ok = clickhouse_native_read_block(client, result);
                let compression_ok = clickhouse_native_end_compressed_block(client);
                if block_ok && compression_ok { continue; }
                clickhouse_native_close_transport(client);
                if client.last_error.len > 0 { return clickhouse_native_error("ClickHouse native result block"); }
                return clickhouse_native_error("ClickHouse native malformed or unsupported result block");
            }
            let block_ok = clickhouse_native_skip_empty_block(client);
            let compression_ok = clickhouse_native_end_compressed_block(client);
            if block_ok && compression_ok { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native Exec received a non-empty result block");
        }
        if packet_type == 7 || packet_type == 8 || packet_type == 14 {
            if !clickhouse_native_begin_server_data_block(client) {
                clickhouse_native_close_transport(client);
                return clickhouse_native_error("ClickHouse native block name or compression state");
            }
            let block_ok = clickhouse_native_skip_empty_block(client);
            let compression_ok = clickhouse_native_end_compressed_block(client);
            if block_ok && compression_ok { continue; }
            clickhouse_native_close_transport(client);
            return clickhouse_native_error("ClickHouse native non-empty or malformed block");
        }
        clickhouse_native_close_transport(client);
        return clickhouse_native_error("ClickHouse native unexpected response packet");
    }
    return clickhouse_native_error("ClickHouse native response ended unexpectedly");
}

fn clickhouse_native_run_query(client: ClickHouseNativeClient&, query: const u8[:], result: ClickHouseNativeResult&, capture_rows: bool) -> http::Error {
    var no_settings:   ClickHouseNativeSetting[>..]   = [];
    var no_parameters: ClickHouseNativeParameter[>..] = [];
    return clickhouse_native_run_query_with_options(client, query, no_settings, no_parameters, result, capture_rows);
}

// ClickHouseNativeQuery executes a query and decodes primitive native result
// blocks. It resets result before each call. Unsupported types and malformed
// blocks close the socket so a later operation cannot read a partial response.
fn ClickHouseNativeQuery(client: ClickHouseNativeClient&, query: const u8[:], result: ClickHouseNativeResult&) -> http::Error {
    clickhouse_native_reset_result(result);
    return clickhouse_native_run_query(client, query, result, true);
}

// ClickHouseNativeQueryWithOptions adds Go clickhouse-go-style settings and
// string query parameters while preserving ClickHouseNativeQuery's simple API.
fn ClickHouseNativeQueryWithOptions(
    client:   ClickHouseNativeClient&, query: const u8[:],
    settings: const ClickHouseNativeSetting[:], parameters: const ClickHouseNativeParameter[:],
    result:   ClickHouseNativeResult&,
) -> http::Error {
    clickhouse_native_reset_result(result);
    return clickhouse_native_run_query_with_options(client, query, settings, parameters, result, true);
}

// ClickHouseNativeExec consumes a query result while discarding any decoded
// rows. Use ClickHouseNativeQuery when the caller needs the returned values.
fn ClickHouseNativeExec(client: ClickHouseNativeClient&, query: const u8[:]) -> http::Error {
    var empty_result = ClickHouseNativeResult { .. };
    return clickhouse_native_run_query(client, query, empty_result, false);
}

fn ClickHouseNativeExecWithOptions(
    client:   ClickHouseNativeClient&, query: const u8[:],
    settings: const ClickHouseNativeSetting[:], parameters: const ClickHouseNativeParameter[:],
) -> http::Error {
    var empty_result = ClickHouseNativeResult { .. };
    return clickhouse_native_run_query_with_options(client, query, settings, parameters, empty_result, false);
}

fn ClickHouseNativeClose(client: ClickHouseNativeClient&) {
    clickhouse_native_close_transport(client);
}

const ClickHouseNativePoolJobTag:        i32 = 1;
const ClickHouseNativePoolErrorTag:      i32 = -1;
const ClickHouseNativePoolMaxQueryBytes: i64 = 8192;
const ClickHouseNativePoolNoCompression: i32 = 0;
const ClickHouseNativePoolLZ4:           i32 = 1;
const ClickHouseNativePoolZSTD:          i32 = 2;

struct ClickHouseNativePoolConfig {
    tls:          bool     = false,
    compression:  i32      = ClickHouseNativePoolNoCompression,
    host:         u8[256]  = [0; 256],
    host_len:     i64      = 0,
    port:         i64      = 0,
    database:     u8[128]  = [0; 128],
    database_len: i64      = 0,
    username:     u8[128]  = [0; 128],
    username_len: i64      = 0,
    password:     u8[256]  = [0; 256],
    password_len: i64      = 0,
    ca_pem:       u8[4096] = [0; 4096],
    ca_pem_len:   i64      = 0,
    timeout_ms:   i64      = 5000,
}

struct ClickHouseNativePoolJob {
    reply:     http::MailAddress,
    query_len: i64      = 0,
    query:     u8[8192] = [0; 8192],
}

struct ClickHouseNativePoolTicket {
    pending: bool = false,
}

struct ClickHouseNativePoolResponse {
    complete: bool        = false,
    body:     const u8[:] = "",
    error:    http::Error = http::Error { .. },
}

fn clickhouse_native_pool_connect(config: ClickHouseNativePoolConfig) -> ClickHouseNativeClient, http::Error {
    let host = config.host[..config.host_len];
    let database = config.database[..config.database_len];
    let username = config.username[..config.username_len];
    let password = config.password[..config.password_len];
    let ca_pem = config.ca_pem[..config.ca_pem_len];
    if config.tls {
        if config.compression == ClickHouseNativePoolLZ4 {
            return ClickHouseNativeConnectTLSLZ4(host, config.port, database, username, password, ca_pem, config.timeout_ms);
        }
        if config.compression == ClickHouseNativePoolZSTD {
            return ClickHouseNativeConnectTLSZSTD(host, config.port, database, username, password, ca_pem, config.timeout_ms);
        }
        return ClickHouseNativeConnectTLS(host, config.port, database, username, password, ca_pem, config.timeout_ms);
    }
    if config.compression == ClickHouseNativePoolLZ4 {
        return ClickHouseNativeConnectLZ4(host, config.port, database, username, password, config.timeout_ms);
    }
    if config.compression == ClickHouseNativePoolZSTD {
        return ClickHouseNativeConnectZSTD(host, config.port, database, username, password, config.timeout_ms);
    }
    return ClickHouseNativeConnect(host, config.port, database, username, password, config.timeout_ms);
}

thread_fn clickhouse_native_pool_worker(box: http::Box, config: ClickHouseNativePoolConfig) {
    var client = ClickHouseNativeClient { .. };
    var connected = false;
    http::lane(box) { tag, bytes =>
        if tag == ClickHouseNativePoolJobTag {
            var job = ClickHouseNativePoolJob { .. };
            if http::mail_value(bytes, job) && job.query_len > 0
                && job.query_len <= ClickHouseNativePoolMaxQueryBytes {
                if !connected {
                    let opened, open_error = clickhouse_native_pool_connect(config);
                    if open_error.code != 0 {
                        var detail: u8[>..] = [];
                        format(detail, open_error.code, " ", open_error.call);
                        http::mail_send(job.reply, ClickHouseNativePoolErrorTag, detail);
                    } else {
                        client = copy(opened);
                        connected = true;
                    }
                }
                if connected {
                    let err = ClickHouseNativeExec(client, job.query[..job.query_len]);
                    if err.code != 0 {
                        var detail: u8[>..] = [];
                        format(detail, err.code, " ", err.call);
                        http::mail_send(job.reply, ClickHouseNativePoolErrorTag, detail);
                        ClickHouseNativeClose(client);
                        connected = false;
                    } else {
                        http::mail_send(job.reply, 0, "");
                    }
                }
            }
        }
    };
    if connected { ClickHouseNativeClose(client); }
}

// ClickHouseNativePoolOpen creates a bounded group of native protocol lane
// threads. Every thread owns its native socket and reuses it for successful
// executions. Compression is one of the ClickHouseNativePool* constants; a
// nonempty CA PEM is used only when TLS is enabled. Stop after http::run ends.
fn ClickHouseNativePoolOpen(
    tls_enabled: bool, compression: i32,
    host:        const u8[:], port: i64, database: const u8[:], username: const u8[:],
    password:    const u8[:], ca_pem: const u8[:], threads: i64, slots: i64, timeout_ms: i64,
) -> http::Lane, bool {
    if host.len == 0 || host.len > 255 || port <= 0 || port > 65535
        || database.len > 127 || username.len > 127 || password.len > 255 || ca_pem.len > 4095
        || (compression != ClickHouseNativePoolNoCompression && compression != ClickHouseNativePoolLZ4
            && compression != ClickHouseNativePoolZSTD)
        || threads < 1 || threads > 64 || slots < 2 || slots > 256
        || (slots & (slots - 1)) != 0 || timeout_ms <= 0 {
        return http::Lane { .. }, false;
    }
    var config = ClickHouseNativePoolConfig {
        tls: tls_enabled, compression: compression, port: port, timeout_ms: timeout_ms, ..
    };
    config.host_len = host.len;
    config.database_len = database.len;
    config.username_len = username.len;
    config.password_len = password.len;
    config.ca_pem_len = ca_pem.len;
    for index in host.len { config.host[index] = host[index]; }
    for index in database.len { config.database[index] = database[index]; }
    for index in username.len { config.username[index] = username[index]; }
    for index in password.len { config.password[index] = password[index]; }
    for index in ca_pem.len { config.ca_pem[index] = ca_pem[index]; }
    let lane = http::lane_open(http::LaneConfig {
        threads: threads as i32,
        slots:   slots as i32,
        size:    16384,
        ..
    }, config, clickhouse_native_pool_worker);
    return lane, true;
}

fn ClickHouseNativePoolClose(pool: http::Lane) {
    http::lane_stop(pool);
}

// Send one execution to a native pool. The reply mailbox must be owned by the
// caller and large enough for a short error diagnostic; the returned status is
// http::SENT, FULL, TOO_LONG, or STALE.
fn ClickHouseNativePoolSend(pool: http::Lane, reply: http::MailAddress, query: const u8[:]) -> i32 {
    if query.len == 0 || query.len > ClickHouseNativePoolMaxQueryBytes { return http::TOO_LONG; }
    var job = ClickHouseNativePoolJob { reply: reply, query_len: query.len, .. };
    for index in query.len { job.query[index] = query[index]; }
    return http::lane_send_value(pool, ClickHouseNativePoolJobTag, job);
}

// Event-loop form of ClickHouseNativePoolSend. Call at REQUEST and for later
// events in the same connection state. Native Exec intentionally covers
// statements without result rows; use ClickHouseNativeQuery for typed results.
fn ClickHouseNativePoolExec(
    pool:   http::Lane, ev: http::Event, out: http::Reply,
    ticket: ClickHouseNativePoolTicket&, query: const u8[:], wait_ms: i64,
) -> ClickHouseNativePoolResponse {
    if ev.kind == http::REQUEST {
        if ticket.pending || query.len == 0 || query.len > ClickHouseNativePoolMaxQueryBytes
            || wait_ms <= 0 || wait_ms > 2147483647 {
            return ClickHouseNativePoolResponse {
                error: http::Error { call: "ClickHouse native pool query size/state", code: 413 }, ..
            };
        }
        let reply = http::later(out, wait_ms as i32);
        let sent = ClickHouseNativePoolSend(pool, reply, query);
        if sent != http::SENT {
            return ClickHouseNativePoolResponse {
                error: http::Error { call: "ClickHouse native pool busy", code: 503 }, ..
            };
        }
        ticket.pending = true;
        return ClickHouseNativePoolResponse { .. };
    }
    if !ticket.pending { return ClickHouseNativePoolResponse { .. }; }
    if ev.kind == http::WAKE {
        ticket.pending = false;
        if ev.tag != 0 {
            return ClickHouseNativePoolResponse {
                body:  ev.data,
                error: http::Error { call: "ClickHouse native pool execution", code: 502 }, ..
            };
        }
        return ClickHouseNativePoolResponse { complete: true, .. };
    }
    if ev.kind == http::TIMEOUT {
        ticket.pending = false;
        return ClickHouseNativePoolResponse {
            error: http::Error {
                call: if ev.tag == http::NO_ROOM { "ClickHouse native pool waiting limit" } else { "ClickHouse native pool timeout" },
                code: if ev.tag == http::NO_ROOM { 503 } else { 504 },
            }, ..
        };
    }
    if ev.kind == http::CLOSED {
        ticket.pending = false;
        return ClickHouseNativePoolResponse {
            error: http::Error { call: "ClickHouse native pool client closed", code: 499 }, ..
        };
    }
    return ClickHouseNativePoolResponse { .. };
}
