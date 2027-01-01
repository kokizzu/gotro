import std;
import A from "../A";
import base64;
import binary;
import dictionary;
import json;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import L from "../L";
import M from "../M";
import regex;
import S from "../S";
import X from "../X";
import W2Http from "./http";

namespace W2;

// BEGIN GENERATED FIBER UNICODE LETTER TABLE
// Go go1.26.11 Unicode Letter category data (Unicode 15.0.0).
let FIBER_UNICODE_LETTER_RANGES: i64[1318] = [
    65, 90,
    97, 122,
    170, 170,
    181, 181,
    186, 186,
    192, 214,
    216, 246,
    248, 705,
    710, 721,
    736, 740,
    748, 748,
    750, 750,
    880, 884,
    886, 887,
    890, 893,
    895, 895,
    902, 902,
    904, 906,
    908, 908,
    910, 929,
    931, 1013,
    1015, 1153,
    1162, 1327,
    1329, 1366,
    1369, 1369,
    1376, 1416,
    1488, 1514,
    1519, 1522,
    1568, 1610,
    1646, 1647,
    1649, 1747,
    1749, 1749,
    1765, 1766,
    1774, 1775,
    1786, 1788,
    1791, 1791,
    1808, 1808,
    1810, 1839,
    1869, 1957,
    1969, 1969,
    1994, 2026,
    2036, 2037,
    2042, 2042,
    2048, 2069,
    2074, 2074,
    2084, 2084,
    2088, 2088,
    2112, 2136,
    2144, 2154,
    2160, 2183,
    2185, 2190,
    2208, 2249,
    2308, 2361,
    2365, 2365,
    2384, 2384,
    2392, 2401,
    2417, 2432,
    2437, 2444,
    2447, 2448,
    2451, 2472,
    2474, 2480,
    2482, 2482,
    2486, 2489,
    2493, 2493,
    2510, 2510,
    2524, 2525,
    2527, 2529,
    2544, 2545,
    2556, 2556,
    2565, 2570,
    2575, 2576,
    2579, 2600,
    2602, 2608,
    2610, 2611,
    2613, 2614,
    2616, 2617,
    2649, 2652,
    2654, 2654,
    2674, 2676,
    2693, 2701,
    2703, 2705,
    2707, 2728,
    2730, 2736,
    2738, 2739,
    2741, 2745,
    2749, 2749,
    2768, 2768,
    2784, 2785,
    2809, 2809,
    2821, 2828,
    2831, 2832,
    2835, 2856,
    2858, 2864,
    2866, 2867,
    2869, 2873,
    2877, 2877,
    2908, 2909,
    2911, 2913,
    2929, 2929,
    2947, 2947,
    2949, 2954,
    2958, 2960,
    2962, 2965,
    2969, 2970,
    2972, 2972,
    2974, 2975,
    2979, 2980,
    2984, 2986,
    2990, 3001,
    3024, 3024,
    3077, 3084,
    3086, 3088,
    3090, 3112,
    3114, 3129,
    3133, 3133,
    3160, 3162,
    3165, 3165,
    3168, 3169,
    3200, 3200,
    3205, 3212,
    3214, 3216,
    3218, 3240,
    3242, 3251,
    3253, 3257,
    3261, 3261,
    3293, 3294,
    3296, 3297,
    3313, 3314,
    3332, 3340,
    3342, 3344,
    3346, 3386,
    3389, 3389,
    3406, 3406,
    3412, 3414,
    3423, 3425,
    3450, 3455,
    3461, 3478,
    3482, 3505,
    3507, 3515,
    3517, 3517,
    3520, 3526,
    3585, 3632,
    3634, 3635,
    3648, 3654,
    3713, 3714,
    3716, 3716,
    3718, 3722,
    3724, 3747,
    3749, 3749,
    3751, 3760,
    3762, 3763,
    3773, 3773,
    3776, 3780,
    3782, 3782,
    3804, 3807,
    3840, 3840,
    3904, 3911,
    3913, 3948,
    3976, 3980,
    4096, 4138,
    4159, 4159,
    4176, 4181,
    4186, 4189,
    4193, 4193,
    4197, 4198,
    4206, 4208,
    4213, 4225,
    4238, 4238,
    4256, 4293,
    4295, 4295,
    4301, 4301,
    4304, 4346,
    4348, 4680,
    4682, 4685,
    4688, 4694,
    4696, 4696,
    4698, 4701,
    4704, 4744,
    4746, 4749,
    4752, 4784,
    4786, 4789,
    4792, 4798,
    4800, 4800,
    4802, 4805,
    4808, 4822,
    4824, 4880,
    4882, 4885,
    4888, 4954,
    4992, 5007,
    5024, 5109,
    5112, 5117,
    5121, 5740,
    5743, 5759,
    5761, 5786,
    5792, 5866,
    5873, 5880,
    5888, 5905,
    5919, 5937,
    5952, 5969,
    5984, 5996,
    5998, 6000,
    6016, 6067,
    6103, 6103,
    6108, 6108,
    6176, 6264,
    6272, 6276,
    6279, 6312,
    6314, 6314,
    6320, 6389,
    6400, 6430,
    6480, 6509,
    6512, 6516,
    6528, 6571,
    6576, 6601,
    6656, 6678,
    6688, 6740,
    6823, 6823,
    6917, 6963,
    6981, 6988,
    7043, 7072,
    7086, 7087,
    7098, 7141,
    7168, 7203,
    7245, 7247,
    7258, 7293,
    7296, 7304,
    7312, 7354,
    7357, 7359,
    7401, 7404,
    7406, 7411,
    7413, 7414,
    7418, 7418,
    7424, 7615,
    7680, 7957,
    7960, 7965,
    7968, 8005,
    8008, 8013,
    8016, 8023,
    8025, 8025,
    8027, 8027,
    8029, 8029,
    8031, 8061,
    8064, 8116,
    8118, 8124,
    8126, 8126,
    8130, 8132,
    8134, 8140,
    8144, 8147,
    8150, 8155,
    8160, 8172,
    8178, 8180,
    8182, 8188,
    8305, 8305,
    8319, 8319,
    8336, 8348,
    8450, 8450,
    8455, 8455,
    8458, 8467,
    8469, 8469,
    8473, 8477,
    8484, 8484,
    8486, 8486,
    8488, 8488,
    8490, 8493,
    8495, 8505,
    8508, 8511,
    8517, 8521,
    8526, 8526,
    8579, 8580,
    11264, 11492,
    11499, 11502,
    11506, 11507,
    11520, 11557,
    11559, 11559,
    11565, 11565,
    11568, 11623,
    11631, 11631,
    11648, 11670,
    11680, 11686,
    11688, 11694,
    11696, 11702,
    11704, 11710,
    11712, 11718,
    11720, 11726,
    11728, 11734,
    11736, 11742,
    11823, 11823,
    12293, 12294,
    12337, 12341,
    12347, 12348,
    12353, 12438,
    12445, 12447,
    12449, 12538,
    12540, 12543,
    12549, 12591,
    12593, 12686,
    12704, 12735,
    12784, 12799,
    13312, 19903,
    19968, 42124,
    42192, 42237,
    42240, 42508,
    42512, 42527,
    42538, 42539,
    42560, 42606,
    42623, 42653,
    42656, 42725,
    42775, 42783,
    42786, 42888,
    42891, 42954,
    42960, 42961,
    42963, 42963,
    42965, 42969,
    42994, 43009,
    43011, 43013,
    43015, 43018,
    43020, 43042,
    43072, 43123,
    43138, 43187,
    43250, 43255,
    43259, 43259,
    43261, 43262,
    43274, 43301,
    43312, 43334,
    43360, 43388,
    43396, 43442,
    43471, 43471,
    43488, 43492,
    43494, 43503,
    43514, 43518,
    43520, 43560,
    43584, 43586,
    43588, 43595,
    43616, 43638,
    43642, 43642,
    43646, 43695,
    43697, 43697,
    43701, 43702,
    43705, 43709,
    43712, 43712,
    43714, 43714,
    43739, 43741,
    43744, 43754,
    43762, 43764,
    43777, 43782,
    43785, 43790,
    43793, 43798,
    43808, 43814,
    43816, 43822,
    43824, 43866,
    43868, 43881,
    43888, 44002,
    44032, 55203,
    55216, 55238,
    55243, 55291,
    63744, 64109,
    64112, 64217,
    64256, 64262,
    64275, 64279,
    64285, 64285,
    64287, 64296,
    64298, 64310,
    64312, 64316,
    64318, 64318,
    64320, 64321,
    64323, 64324,
    64326, 64433,
    64467, 64829,
    64848, 64911,
    64914, 64967,
    65008, 65019,
    65136, 65140,
    65142, 65276,
    65313, 65338,
    65345, 65370,
    65382, 65470,
    65474, 65479,
    65482, 65487,
    65490, 65495,
    65498, 65500,
    65536, 65547,
    65549, 65574,
    65576, 65594,
    65596, 65597,
    65599, 65613,
    65616, 65629,
    65664, 65786,
    66176, 66204,
    66208, 66256,
    66304, 66335,
    66349, 66368,
    66370, 66377,
    66384, 66421,
    66432, 66461,
    66464, 66499,
    66504, 66511,
    66560, 66717,
    66736, 66771,
    66776, 66811,
    66816, 66855,
    66864, 66915,
    66928, 66938,
    66940, 66954,
    66956, 66962,
    66964, 66965,
    66967, 66977,
    66979, 66993,
    66995, 67001,
    67003, 67004,
    67072, 67382,
    67392, 67413,
    67424, 67431,
    67456, 67461,
    67463, 67504,
    67506, 67514,
    67584, 67589,
    67592, 67592,
    67594, 67637,
    67639, 67640,
    67644, 67644,
    67647, 67669,
    67680, 67702,
    67712, 67742,
    67808, 67826,
    67828, 67829,
    67840, 67861,
    67872, 67897,
    67968, 68023,
    68030, 68031,
    68096, 68096,
    68112, 68115,
    68117, 68119,
    68121, 68149,
    68192, 68220,
    68224, 68252,
    68288, 68295,
    68297, 68324,
    68352, 68405,
    68416, 68437,
    68448, 68466,
    68480, 68497,
    68608, 68680,
    68736, 68786,
    68800, 68850,
    68864, 68899,
    69248, 69289,
    69296, 69297,
    69376, 69404,
    69415, 69415,
    69424, 69445,
    69488, 69505,
    69552, 69572,
    69600, 69622,
    69635, 69687,
    69745, 69746,
    69749, 69749,
    69763, 69807,
    69840, 69864,
    69891, 69926,
    69956, 69956,
    69959, 69959,
    69968, 70002,
    70006, 70006,
    70019, 70066,
    70081, 70084,
    70106, 70106,
    70108, 70108,
    70144, 70161,
    70163, 70187,
    70207, 70208,
    70272, 70278,
    70280, 70280,
    70282, 70285,
    70287, 70301,
    70303, 70312,
    70320, 70366,
    70405, 70412,
    70415, 70416,
    70419, 70440,
    70442, 70448,
    70450, 70451,
    70453, 70457,
    70461, 70461,
    70480, 70480,
    70493, 70497,
    70656, 70708,
    70727, 70730,
    70751, 70753,
    70784, 70831,
    70852, 70853,
    70855, 70855,
    71040, 71086,
    71128, 71131,
    71168, 71215,
    71236, 71236,
    71296, 71338,
    71352, 71352,
    71424, 71450,
    71488, 71494,
    71680, 71723,
    71840, 71903,
    71935, 71942,
    71945, 71945,
    71948, 71955,
    71957, 71958,
    71960, 71983,
    71999, 71999,
    72001, 72001,
    72096, 72103,
    72106, 72144,
    72161, 72161,
    72163, 72163,
    72192, 72192,
    72203, 72242,
    72250, 72250,
    72272, 72272,
    72284, 72329,
    72349, 72349,
    72368, 72440,
    72704, 72712,
    72714, 72750,
    72768, 72768,
    72818, 72847,
    72960, 72966,
    72968, 72969,
    72971, 73008,
    73030, 73030,
    73056, 73061,
    73063, 73064,
    73066, 73097,
    73112, 73112,
    73440, 73458,
    73474, 73474,
    73476, 73488,
    73490, 73523,
    73648, 73648,
    73728, 74649,
    74880, 75075,
    77712, 77808,
    77824, 78895,
    78913, 78918,
    82944, 83526,
    92160, 92728,
    92736, 92766,
    92784, 92862,
    92880, 92909,
    92928, 92975,
    92992, 92995,
    93027, 93047,
    93053, 93071,
    93760, 93823,
    93952, 94026,
    94032, 94032,
    94099, 94111,
    94176, 94177,
    94179, 94179,
    94208, 100343,
    100352, 101589,
    101632, 101640,
    110576, 110579,
    110581, 110587,
    110589, 110590,
    110592, 110882,
    110898, 110898,
    110928, 110930,
    110933, 110933,
    110948, 110951,
    110960, 111355,
    113664, 113770,
    113776, 113788,
    113792, 113800,
    113808, 113817,
    119808, 119892,
    119894, 119964,
    119966, 119967,
    119970, 119970,
    119973, 119974,
    119977, 119980,
    119982, 119993,
    119995, 119995,
    119997, 120003,
    120005, 120069,
    120071, 120074,
    120077, 120084,
    120086, 120092,
    120094, 120121,
    120123, 120126,
    120128, 120132,
    120134, 120134,
    120138, 120144,
    120146, 120485,
    120488, 120512,
    120514, 120538,
    120540, 120570,
    120572, 120596,
    120598, 120628,
    120630, 120654,
    120656, 120686,
    120688, 120712,
    120714, 120744,
    120746, 120770,
    120772, 120779,
    122624, 122654,
    122661, 122666,
    122928, 122989,
    123136, 123180,
    123191, 123197,
    123214, 123214,
    123536, 123565,
    123584, 123627,
    124112, 124139,
    124896, 124902,
    124904, 124907,
    124909, 124910,
    124912, 124926,
    124928, 125124,
    125184, 125251,
    125259, 125259,
    126464, 126467,
    126469, 126495,
    126497, 126498,
    126500, 126500,
    126503, 126503,
    126505, 126514,
    126516, 126519,
    126521, 126521,
    126523, 126523,
    126530, 126530,
    126535, 126535,
    126537, 126537,
    126539, 126539,
    126541, 126543,
    126545, 126546,
    126548, 126548,
    126551, 126551,
    126553, 126553,
    126555, 126555,
    126557, 126557,
    126559, 126559,
    126561, 126562,
    126564, 126564,
    126567, 126570,
    126572, 126578,
    126580, 126583,
    126585, 126588,
    126590, 126590,
    126592, 126601,
    126603, 126619,
    126625, 126627,
    126629, 126633,
    126635, 126651,
    131072, 173791,
    173824, 177977,
    177984, 178205,
    178208, 183969,
    183984, 191456,
    194560, 195101,
    196608, 201546,
    201552, 205743,
];
// END GENERATED FIBER UNICODE LETTER TABLE

// StructField describes a statically known field for API documentation and
// generated route metadata. Goose requires these declarations explicitly;
// unlike the Go implementation, this module does not inspect Go ASTs.
struct StructField {
    Name:                  const u8[:],
    Type:                  const u8[:],
    MapKeyType:            const u8[:],
    Tags:                  const u8[:],
    Comment:               const u8[:],
    IsArray:               bool,
    IsMap:                 bool,
    IsPointer:             bool = false,
    ArrayElementIsPointer: bool = false,
}

const EMPTY_STRUCT_FIELDS: StructField[0] = [];

// StringArrayMap records owned key/value updates in one buffer. The event log
// preserves merge and clear order for repeated nested JSON fields.
struct StringArrayMap {
    entries: u8[>..],
}

fn StringArrayMapClear(values: StringArrayMap&) {
    values.entries = [];
}

fn StringArrayMapReset(values: StringArrayMap&) {
    StringArrayMapClear(values);
}

fn StringArrayMapClearEvent(values: StringArrayMap&) {
    format_uleb(values.entries, 0);
}

fn StringArrayMapSet(values: StringArrayMap&, key: const u8[:], items: const u8[:][:], is_nil: bool) -> bool {
    format_uleb(values.entries, key.len + 1);
    values.entries.append(key);
    format_uleb(values.entries, if is_nil { 0 } else { items.len + 1 });
    if !is_nil {
        for item in items {
            format_uleb(values.entries, item.len);
            values.entries.append(item);
        }
    }
    return true;
}

fn string_array_map_record(
    entries: const u8[:], start: i64,
) -> i64, i64, i64, i64, i64, bool, bool {
    if start < 0 || start >= entries.len { return 0, 0, 0, 0, 0, false, false; }
    let encoded_key_length, key_header = parse_uleb(entries[start..]);
    if key_header <= 0 { return 0, 0, 0, 0, 0, false, false; }
    if encoded_key_length == 0 { return 0, 0, -2, start + key_header, start + key_header, true, true; }
    let key_length = encoded_key_length - 1;
    if key_length > entries.len - start - key_header { return 0, 0, 0, 0, 0, false, false; }
    let key_start = start + key_header;
    let key_end = key_start + key_length;
    if key_end >= entries.len { return 0, 0, 0, 0, 0, false, false; }
    let encoded_count, count_header = parse_uleb(entries[key_end..]);
    if count_header <= 0 { return 0, 0, 0, 0, 0, false, false; }
    let count = if encoded_count == 0 { -1 } else { encoded_count - 1 };
    var next = key_end + count_header;
    if count > 0 {
        for _ in count {
            if next >= entries.len { return 0, 0, 0, 0, 0, false, false; }
            let value_length, value_header = parse_uleb(entries[next..]);
            if value_header <= 0 || value_length > entries.len - next - value_header { return 0, 0, 0, 0, 0, false, false; }
            next += value_header + value_length;
        }
    }
    return key_start, key_end, count, key_end + count_header, next, true, false;
}

fn StringArrayMapLen(values: StringArrayMap&) -> i64 {
    var last_clear = 0;
    var start = 0;
    while start < values.entries.len {
        let _, _, _, _, end, valid, clear = string_array_map_record(values.entries, start);
        if !valid || end <= start { return 0; }
        if clear { last_clear = end; }
        start = end;
    }
    var count = 0;
    start = last_clear;
    while start < values.entries.len {
        let key_start, key_end, _, _, end, valid, clear = string_array_map_record(values.entries, start);
        if !valid || end <= start { return 0; }
        if !clear {
            var next = end;
            var overwritten = false;
            while next < values.entries.len {
                let later_key_start, later_key_end, _, _, later_end, later_valid, later_clear = string_array_map_record(values.entries, next);
                if !later_valid || later_end <= next { return 0; }
                if later_clear { break; }
                if values.entries[key_start..key_end] == values.entries[later_key_start..later_key_end] { overwritten = true; }
                next = later_end;
            }
            if !overwritten { count++; }
        }
        start = end;
    }
    return count;
}

fn StringArrayMapTryGet(
    values: StringArrayMap&, key: const u8[:], output: const u8[:][>..]&, is_nil: bool&,
) -> bool {
    output = [];
    is_nil = false;
    var found = false;
    var found_count = 0;
    var found_values_start = 0;
    var start = 0;
    while start < values.entries.len {
        let key_start, key_end, count, values_start, end, valid, clear = string_array_map_record(values.entries, start);
        if !valid || end <= start { return false; }
        if clear {
            found = false;
        } else if values.entries[key_start..key_end] == key {
            found = true;
            found_count = count;
            found_values_start = values_start;
        }
        start = end;
    }
    if !found { return false; }
    is_nil = found_count == -1;
    if found_count > 0 {
        var offset = found_values_start;
        for _ in found_count {
            if offset >= values.entries.len { return false; }
            let value_length, value_header = parse_uleb(values.entries[offset..]);
            if value_header <= 0 || value_length > values.entries.len - offset - value_header { return false; }
            offset += value_header;
            output.push(values.entries[offset..offset + value_length]);
            offset += value_length;
        }
    }
    return true;
}

struct ErrorSpec {
    Code:    i64,
    Message: const u8[:],
}

struct RouteSpec {
    Name:                  const u8[:],
    Method:                const u8[:],
    Path:                  const u8[:],
    Handler:               const u8[:],
    UploadField:           const u8[:] = "",
    InputFields:           const StructField[:],
    OutputFields:          const StructField[:],
    ApiClientInputFields:  const StructField[:] = EMPTY_STRUCT_FIELDS,
    ApiClientOutputFields: const StructField[:] = EMPTY_STRUCT_FIELDS,
    Reads:                 const u8[:][:],
    Writes:                const u8[:][:],
    Statistics:            const u8[:][:],
    Dependencies:          const u8[:][:],
    Errors:                const ErrorSpec[:],
}

struct ModelSpec {
    Name:     const u8[:],
    Fields:   const StructField[:],
    IsDomain: bool = false,
}

const EMPTY_MODEL_SPECS: ModelSpec[0] = [];

struct GeneratorConfig {
    ProjectName:     const u8[:],
    ApiPrefix:       const u8[:],
    GooseImportPath: const u8[:] = "",
    UpdatedAt:       i64,
    Port:            i64,
    Routes:          const RouteSpec[:],
    Models:          const ModelSpec[:],
    ApiClientModels: const ModelSpec[:] = EMPTY_MODEL_SPECS,
    ThirdParties:    const u8[:][:],
}

// DbChangeEntry is the string-valued Goose form of a database change log.
struct DbChangeEntry {
    Field: const u8[:],
    Old:   const u8[:],
    New:   const u8[:],
}

const DbTraceKindString:  u8 = 1;
const DbTraceKindInt:     u8 = 2;
const DbTraceKindUInt:    u8 = 3;
const DbTraceKindFloat:   u8 = 4;
const DbTraceKindBool:    u8 = 5;
const DbTraceKindNull:    u8 = 6;
const DbTraceKindRawJson: u8 = 7;

// DbTraceValue is a statically typed JSON scalar for database change traces.
// RawJson carries a caller-serialized nested JSON value.
struct DbTraceValue {
    Kind:   u8,
    Text:   const u8[:],
    Int:    i64,
    UInt:   u64,
    Number: f64,
    Bool:   bool,
}

struct DbChangeValueEntry {
    Field: const u8[:],
    Old:   DbTraceValue,
    New:   DbTraceValue,
}

// ResponseCommon mirrors the response fields that do not require Go's
// dynamic any serialization. Use BeginResponse before http::finish.
root struct ResponseCommon {
    SessionToken:         const u8[:],
    SessionMaxAgeSeconds: i64,
    HasSessionMaxAge:     bool,
    Error:                const u8[:],
    StatusCode:           i32,
    Redirect:             const u8[:],
    RequestId:            u8[>..] = [],
    DebugJson:            u8[>..] = [],
    HasDebugJson:         bool,
    TraceEntries:         u8[>..] = [],
    TraceCount:           i64,
}

// ParsedRequestInput owns one JSON tree so handlers can read several typed
// fields from the same request body without parsing it again for each field.
root struct ParsedRequestInput {
    body:         const u8[:],
    json_body:    bool,
    form_body:    bool,
    json_valid:   bool,
    json_nodes:   json::Node[>..],
    json_decoded: u8[>..],
}

// RequestContextConfig supplies transport and application values that a
// parsed goose-http request does not carry by itself, including the selected
// route action used by RequestCommon.
struct RequestContextConfig {
    CookieName:            const u8[:],
    RemoteIP:              const u8[:],
    HeaderName:            const u8[:],
    Action:                const u8[:],
    Now:                   i64,
    TrustForwardedHeaders: bool,
    TransportTLS:          bool,
    RequiredHeaderRoute:   bool,
    ForceDebug:            bool,
}

// RequestURLInfo mirrors the parsed fields of Go's url.URL for request
// targets. UserPresent and PasswordSet preserve URL.User's nil and optional
// password distinctions. Fragment fields stay empty because Go's
// ParseRequestURI does not split request-target fragments; a literal '#' is
// part of the path.
root struct RequestURLInfo {
    Scheme:      u8[>..] = [],
    Opaque:      u8[>..] = [],
    User:        u8[>..] = [],
    Password:    u8[>..] = [],
    UserPresent: bool,
    PasswordSet: bool,
    Host:        u8[>..] = [],
    Path:        u8[>..] = [],
    RawPath:     u8[>..] = [],
    OmitHost:    bool,
    ForceQuery:  bool,
    RawQuery:    u8[>..] = [],
    Fragment:    u8[>..] = [],
    RawFragment: u8[>..] = [],
}

// RequestSnapshot owns the parsed metadata slices copied by RequestClone.
root struct RequestSnapshot {
    Method:     u8[>..] = [],
    Target:     u8[>..] = [],
    Minor:      i64,
    KeepAlive:  bool,
    BodyLength: i64,
    Chunked:    bool,
    Expect:     bool,
    WireLength: i64,
    Fields:     u8[>..] = [],
}

// SessionOptions carries the application-selected session lifetimes. W2 does
// not own a process-global store or choose a persistence backend.
struct SessionOptions {
    ExpireSeconds: i64,
    RenewSeconds:  i64,
}

// SessionState is one caller-owned request session. The application loads and
// persists Values, applies returned deletion keys, and checks new token uniqueness.
root struct SessionState {
    UserAgent:         u8[>..] = [],
    IpAddress:         u8[>..] = [],
    Key:               u8[>..] = [],
    Values:            X::Any,
    Changed:           bool,
    PersistTTLSeconds: i64,
}

// RequestIdGenerator mirrors lexid's second/counter/identity format. Keep one
// generator per process identity and serialize access to it when requests can
// run concurrently; Goose does not provide an atomic counter here.
root struct RequestIdGenerator {
    LastSecond:       i64,
    Counter:          u32,
    MinTimeLength:    i64,
    MinCounterLength: i64,
    Separator:        const u8[:],
    Identity:         u8[>..] = [],
}

// RequestContext mirrors the scalar request metadata in Go's RequestCommon.
// Multipart files use UploadedFile; tracing remains adapter-owned.
root struct RequestContext {
    RequestId:    u8[>..] = [],
    SessionToken: u8[>..] = [],
    UserAgent:    u8[>..] = [],
    IpAddress:    u8[>..] = [],
    OutputFormat: u8[>..] = [],
    Action:       u8[>..] = [],
    Lat:          f64,
    Long:         f64,
    StartedAtNs:  i64,
    Now:          i64,
    Debug:        bool,
    IsAjax:       bool,
    Header:       u8[>..] = [],
    RawBody:      u8[>..] = [],
    Host:         u8[>..] = [],
}

// RequestHeadersCache mirrors W.Context.Headers' lazy, mutable per-request
// snapshot. Keep it alongside the parsed request for the cache's lifetime.
root struct RequestHeadersCache {
    Initialized: bool,
    Values:      dictionary<const u8[:], const u8[:]>,
    KeyStorage:  u8[>..] = [],
}

// RequestPostFieldsCache mirrors W.Context.Posts' lazy, mutable per-request
// form-field snapshot. Its X::Any map owns its keys and values.
root struct RequestPostFieldsCache {
    Initialized: bool,
    Valid:       bool,
    Values:      X::Any,
}

// RequestModel mirrors the lightweight W request holder. Posts, Ajax, and
// Level use explicit X::Any maps in place of Go maps and interface values.
// Goose keeps the context's IsAjax result as a scalar snapshot because root
// request contexts cannot be nested inside another root struct.
root struct RequestModel {
    Id:        u8[>..] = [],
    Uniq:      u8[>..] = [],
    AppId:     u8[>..] = [],
    Posts:     X::Any,
    Ajax:      X::Any,
    DbActor:   u8[>..] = [],
    Actor:     u8[>..] = [],
    Level:     X::Any,
    CtxIsAjax: bool,
    Ok:        bool,
    Action:    u8[>..] = [],
}

// UploadedFile owns one multipart file field's metadata and content.
root struct UploadedFile {
    FileName: u8[>..] = [],
    Mime:     u8[>..] = [],
    Size:     i64,
    Content:  u8[>..] = [],
}

// ContextUploadedFile owns the metadata and content returned by
// W.Context.UploadedFile, with the file extension exposed separately.
root struct ContextUploadedFile {
    FileName:    u8[>..] = [],
    Extension:   u8[>..] = [],
    ContentType: u8[>..] = [],
    Size:        i64,
    Content:     u8[>..] = [],
}

// CookieConfig keeps response-cookie policy explicit at the W2 boundary.
// Expires accepts a Go net/http.TimeFormat-compatible GMT date string.
struct CookieConfig {
    Name:        const u8[:],
    Logout:      const u8[:],
    Days:        i64,
    Path:        const u8[:],
    Domain:      const u8[:],
    Expires:     const u8[:],
    Secure:      bool,
    HttpOnly:    bool,
    SameSite:    const u8[:],
    Partitioned: bool,
}

fn LowerFirstLetter(value: const u8[:]) -> u8[>..] {
    if value.len == 0 { return []; }
    var result: u8[>..] = [];
    for index in value.len {
        if index == 0 && value[index] >= 'A' && value[index] <= 'Z' {
            result.push(value[index] + ('a' - 'A'));
        } else {
            result.push(value[index]);
        }
    }
    return result;
}

fn ApiComment(field: StructField) -> u8[>..] {
    var type_name = str(field.Type);
    if field.IsMap {
        let key_type = if field.MapKeyType.len == 0 { "?" } else { field.MapKeyType };
        type_name = str("map[", key_type, "]", field.Type);
    } else if field.IsArray {
        type_name = str("[]", field.Type);
    }
    if field.Comment.len == 0 {
        if type_name.len == 0 { return []; }
        return str("// ", type_name);
    }
    return str("//", type_name, " | ", field.Comment);
}

fn fiber_multiple_wildcard_skip_param(path: const u8[:], param_at: i64) -> i64 {
    let name_end = fiber_route_param_name_end(path, param_at);
    var token_end = name_end;
    if token_end < path.len && path[token_end] == '<' {
        let constraint_end = fiber_find_next_non_escaped_delimiter(path, token_end + 1, '>');
        if constraint_end < 0 { return path.len; }
        token_end = constraint_end + 1;
    }
    if token_end < path.len && path[token_end] == '?' { token_end++; }
    return if token_end <= param_at { param_at + 1 } else { token_end };
}

fn fiber_multiple_wildcard_count(path: const u8[:]) -> i64 {
    var count = 0;
    var index = 0;
    var param_at = fiber_route_param_start(path, 0);
    while index < path.len {
        if path[index] == '\\' { index += 2; continue; }
        if index == param_at {
            let name_end = fiber_route_param_name_end(path, param_at);
            var token_end = name_end;
            if token_end < path.len && path[token_end] == '<' {
                let constraint_end = fiber_find_next_non_escaped_delimiter(path, token_end + 1, '>');
                if constraint_end >= 0 { token_end = constraint_end + 1; }
            }
            if token_end < path.len && path[token_end] == '?' { token_end++; }
            index = token_end;
            param_at = fiber_route_param_start(path, index);
            continue;
        }
        if path[index] == '*' || path[index] == '+' { count++; }
        index++;
    }
    return count;
}

fn fiber_multiple_wildcard_last_at(path: const u8[:]) -> i64 {
    var last = -1;
    var index = 0;
    var param_at = fiber_route_param_start(path, 0);
    while index < path.len {
        if path[index] == '\\' { index += 2; continue; }
        if index == param_at {
            let name_end = fiber_route_param_name_end(path, param_at);
            var token_end = name_end;
            if token_end < path.len && path[token_end] == '<' {
                let constraint_end = fiber_find_next_non_escaped_delimiter(path, token_end + 1, '>');
                if constraint_end >= 0 { token_end = constraint_end + 1; }
            }
            if token_end < path.len && path[token_end] == '?' { token_end++; }
            index = token_end;
            param_at = fiber_route_param_start(path, index);
            continue;
        }
        if path[index] == '*' || path[index] == '+' { last = index; }
        index++;
    }
    return last;
}

fn fiber_numbered_wildcard_name(marker: u8, index: i64) -> const u8[:] {
    if marker == '*' {
        if index == 1 { return "*1"; }
        if index == 2 { return "*2"; }
        if index == 3 { return "*3"; }
        if index == 4 { return "*4"; }
        if index == 5 { return "*5"; }
        if index == 6 { return "*6"; }
        if index == 7 { return "*7"; }
        if index == 8 { return "*8"; }
        if index == 9 { return "*9"; }
        if index == 10 { return "*10"; }
        if index == 11 { return "*11"; }
        if index == 12 { return "*12"; }
        if index == 13 { return "*13"; }
        if index == 14 { return "*14"; }
        if index == 15 { return "*15"; }
        if index == 16 { return "*16"; }
        if index == 17 { return "*17"; }
        if index == 18 { return "*18"; }
        if index == 19 { return "*19"; }
        if index == 20 { return "*20"; }
        if index == 21 { return "*21"; }
        if index == 22 { return "*22"; }
        if index == 23 { return "*23"; }
        if index == 24 { return "*24"; }
        if index == 25 { return "*25"; }
        if index == 26 { return "*26"; }
        if index == 27 { return "*27"; }
        if index == 28 { return "*28"; }
        if index == 29 { return "*29"; }
        if index == 30 { return "*30"; }
    } else {
        if index == 1 { return "+1"; }
        if index == 2 { return "+2"; }
        if index == 3 { return "+3"; }
        if index == 4 { return "+4"; }
        if index == 5 { return "+5"; }
        if index == 6 { return "+6"; }
        if index == 7 { return "+7"; }
        if index == 8 { return "+8"; }
        if index == 9 { return "+9"; }
        if index == 10 { return "+10"; }
        if index == 11 { return "+11"; }
        if index == 12 { return "+12"; }
        if index == 13 { return "+13"; }
        if index == 14 { return "+14"; }
        if index == 15 { return "+15"; }
        if index == 16 { return "+16"; }
        if index == 17 { return "+17"; }
        if index == 18 { return "+18"; }
        if index == 19 { return "+19"; }
        if index == 20 { return "+20"; }
        if index == 21 { return "+21"; }
        if index == 22 { return "+22"; }
        if index == 23 { return "+23"; }
        if index == 24 { return "+24"; }
        if index == 25 { return "+25"; }
        if index == 26 { return "+26"; }
        if index == 27 { return "+27"; }
        if index == 28 { return "+28"; }
        if index == 29 { return "+29"; }
        if index == 30 { return "+30"; }
    }
    return "";
}

fn fiber_wildcard_name_index(path: const u8[:], wildcard_at: i64, marker: u8) -> i64 {
    var count = 0;
    var index = 0;
    var param_at = fiber_route_param_start(path, 0);
    while index < wildcard_at {
        if path[index] == '\\' { index += 2; continue; }
        if index == param_at {
            index = fiber_multiple_wildcard_skip_param(path, param_at);
            param_at = fiber_route_param_start(path, index);
            continue;
        }
        if path[index] == marker { count++; }
        index++;
    }
    return count + 1;
}

fn RouteParameterNames(path: const u8[:]) -> A::StringList {
    var result = A::NewStringList();
    let wildcard_count = fiber_multiple_wildcard_count(path);
    if wildcard_count > 1 {
        if wildcard_count > 30 { return result; }
        var star_index = 0;
        var plus_index = 0;
        var index = 0;
        var param_at = fiber_route_param_start(path, 0);
        while index < path.len {
            if path[index] == '\\' { index += 2; continue; }
            if index == param_at {
                let name_end = fiber_route_param_name_end(path, param_at);
                if name_end > param_at + 1 { A::StringListPush(result, path[param_at + 1..name_end]); }
                var token_end = name_end;
                if token_end < path.len && path[token_end] == '<' {
                    let constraint_end = fiber_find_next_non_escaped_delimiter(path, token_end + 1, '>');
                    if constraint_end >= 0 { token_end = constraint_end + 1; }
                }
                if token_end < path.len && path[token_end] == '?' { token_end++; }
                index = token_end;
                param_at = fiber_route_param_start(path, index);
                continue;
            }
            if path[index] == '*' {
                star_index++;
                A::StringListPush(result, fiber_numbered_wildcard_name('*', star_index));
            } else if path[index] == '+' {
                plus_index++;
                A::StringListPush(result, fiber_numbered_wildcard_name('+', plus_index));
            }
            index++;
        }
        return result;
    }
    var start = if path.len > 0 && path[0] == '/' { 1 } else { 0 };
    while start < path.len {
        var end = start;
        while end < path.len && path[end] != '/' { end += 1; }
        let segment = path[start..end];
        if fiber_route_param_start(segment, 0) >= 0 {
            var param_at = fiber_route_param_start(segment, 0);
            while param_at >= 0 {
                let name_end = fiber_route_param_name_end(segment, param_at);
                if name_end > param_at + 1 { A::StringListPush(result, segment[param_at + 1..name_end]); }
                param_at = fiber_route_param_start(segment, name_end);
            }
        } else if segment.len > 1 && segment[0] == '*' && segment[1] == '.' {
            A::StringListPush(result, "*");
        } else if segment.len > 1 && segment[0] == '*' {
            A::StringListPush(result, segment[1..]);
        } else if segment.len == 1 && segment[0] == '*' {
            A::StringListPush(result, "*");
        } else if segment.len > 0 && segment[0] == '+' {
            A::StringListPush(result, "+");
        } else {
            let inline_wildcard_at = fiber_route_inline_wildcard_at(segment);
            if inline_wildcard_at >= 0 {
                A::StringListPush(result, segment[inline_wildcard_at..inline_wildcard_at + 1]);
            }
        }
        if end == path.len { break; }
        start = end + 1;
    }
    return result;
}

fn RouteParameterSegment(path: const u8[:], name: const u8[:]) -> i64 {
    let wildcard_count = fiber_multiple_wildcard_count(path);
    if wildcard_count > 1 {
        if wildcard_count > 30 { return -1; }
        var star_index = 0;
        var plus_index = 0;
        var segment = 1;
        var index = if path.len > 0 && path[0] == '/' { 1 } else { 0 };
        var param_at = fiber_route_param_start(path, 0);
        while index < path.len {
            if path[index] == '\\' { index += 2; continue; }
            if path[index] == '/' { segment++; }
            else if index == param_at {
                let name_end = fiber_route_param_name_end(path, param_at);
                if path[param_at + 1..name_end] == name { return segment; }
                var token_end = name_end;
                if token_end < path.len && path[token_end] == '<' {
                    let constraint_end = fiber_find_next_non_escaped_delimiter(path, token_end + 1, '>');
                    if constraint_end >= 0 { token_end = constraint_end + 1; }
                }
                if token_end < path.len && path[token_end] == '?' { token_end++; }
                index = token_end;
                param_at = fiber_route_param_start(path, index);
                continue;
            }
            else if path[index] == '*' || path[index] == '+' {
                if path[index] == '*' {
                    star_index++;
                    if fiber_numbered_wildcard_name('*', star_index) == name { return segment; }
                } else {
                    plus_index++;
                    if fiber_numbered_wildcard_name('+', plus_index) == name { return segment; }
                }
            }
            index++;
        }
        return -1;
    }
    var start = if path.len > 0 && path[0] == '/' { 1 } else { 0 };
    // Go's strings.Split retains the leading empty segment of a slash path.
    var segment = 1;
    while start < path.len {
        var end = start;
        while end < path.len && path[end] != '/' { end += 1; }
        let route_segment = path[start..end];
        if fiber_route_param_start(route_segment, 0) >= 0 {
            var param_at = fiber_route_param_start(route_segment, 0);
            while param_at >= 0 {
                let name_end = fiber_route_param_name_end(route_segment, param_at);
                if name_end > param_at + 1 && route_segment[param_at + 1..name_end] == name { return segment; }
                param_at = fiber_route_param_start(route_segment, name_end);
            }
        } else if route_segment.len > 1 && route_segment[0] == '*' && route_segment[1] == '.' && name == "*" {
            return segment;
        } else if route_segment.len > 1 && route_segment[0] == '*' && route_segment[1..] == name {
            return segment;
        } else if route_segment.len == 1 && route_segment[0] == '*' && name == "*" {
            return segment;
        } else if route_segment.len > 0 && route_segment[0] == '+' && name == "+" {
            return segment;
        } else {
            let inline_wildcard_at = fiber_route_inline_wildcard_at(route_segment);
            if inline_wildcard_at >= 0 && route_segment[inline_wildcard_at..inline_wildcard_at + 1] == name { return segment; }
        }
        segment += 1;
        if end == path.len { break; }
        start = end + 1;
    }
    return -1;
}

fn fiber_route_segment_param_name(segment: const u8[:]) -> const u8[:] {
    if segment.len < 2 || segment[0] != ':' { return ""; }
    let name_end = fiber_route_param_name_end(segment, 0);
    return segment[1..name_end];
}

fn fiber_route_param_start(segment: const u8[:], from: i64) -> i64 {
    var index = from;
    while index < segment.len {
        if segment[index] == '\\' { index += 2; continue; }
        if segment[index] == '<' {
            let constraint_end = fiber_find_next_non_escaped_delimiter(segment, index + 1, '>');
            if constraint_end < 0 { return -1; }
            index = constraint_end + 1;
            continue;
        }
        if segment[index] == ':' {
            // Fiber treats a doubled colon as a quoted colon, with the final
            // colon in a run beginning the parameter.
            if index + 1 < segment.len && segment[index + 1] == ':' { index++; continue; }
            return index;
        }
        index++;
    }
    return -1;
}

fn fiber_route_param_name_end(segment: const u8[:], param_at: i64) -> i64 {
    if param_at < 0 || param_at >= segment.len || segment[param_at] != ':' { return param_at; }
    var index = param_at + 1;
    while index < segment.len {
        let byte = segment[index];
        if byte == '\\' { index += 2; continue; }
        if byte == ':' || byte == '?' || byte == '<' || byte == '/' || byte == '-' || byte == '.' { break; }
        index++;
    }
    return index;
}

// Return the sole unescaped wildcard embedded between fixed literals in a
// segment. Segment-leading wildcards and routes with dynamic tokens stay on
// their existing matching paths.
fn fiber_route_inline_wildcard_at(segment: const u8[:]) -> i64 {
    var wildcard_at = -1;
    var index = 0;
    while index < segment.len {
        let byte = segment[index];
        if byte == '\\' { index += 2; continue; }
        if byte == ':' { return -1; }
        if byte == '*' || byte == '+' {
            if wildcard_at >= 0 || index == 0 { return -1; }
            wildcard_at = index;
        }
        index++;
    }
    if wildcard_at < 0 || wildcard_at + 1 >= segment.len { return -1; }
    return wildcard_at;
}

fn fiber_route_segment_has_embedded_params(segment: const u8[:]) -> bool {
    let first = fiber_route_param_start(segment, 0);
    if first < 0 { return false; }
    if first != 0 { return true; }
    let name_end = fiber_route_param_name_end(segment, first);
    if name_end >= segment.len { return false; }
    if segment[name_end] == '<' {
        let constraint_end = fiber_find_next_non_escaped_delimiter(segment, name_end + 1, '>');
        if constraint_end < 0 { return false; }
        if constraint_end + 1 == segment.len { return false; }
        if constraint_end + 2 == segment.len && segment[constraint_end + 1] == '?' { return false; }
    }
    if segment[name_end] == '?' && name_end + 1 == segment.len { return false; }
    return true;
}

fn fiber_route_ascii_lower(byte: u8) -> u8 {
    return if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte };
}

fn fiber_route_literal_match_at(
    pattern: const u8[:], pattern_at: i64, pattern_end: i64, value: const u8[:], value_at: i64,
) -> i64 {
    var p = pattern_at;
    var v = value_at;
    while p < pattern_end {
        var byte = pattern[p];
        if byte == '\\' && p + 1 < pattern_end { p++; byte = pattern[p]; }
        if v >= value.len || fiber_route_ascii_lower(byte) != fiber_route_ascii_lower(value[v]) { return -1; }
        p++;
        v++;
    }
    return v;
}

fn fiber_route_find_literal(
    pattern: const u8[:], pattern_at: i64, pattern_end: i64, value: const u8[:], value_at: i64,
) -> i64 {
    if pattern_at >= pattern_end { return value_at; }
    var candidate = value_at;
    while candidate <= value.len {
        if fiber_route_literal_match_at(pattern, pattern_at, pattern_end, value, candidate) >= 0 { return candidate; }
        candidate++;
    }
    return -1;
}

// goose-http's Router keeps eight captures inline. Keep Fiber captures in a
// dynamic side structure so W2 can support Fiber's 30-parameter routes.
struct FiberRouteMatcher {
    method: const u8[:],
    path:   const u8[:],
    allow:  u8[..96],
    bad:    bool,
    params: http::Param[..30],
}

fn fiber_route_embedded_params_match(segment: const u8[:], value: const u8[:], router: FiberRouteMatcher&) -> bool {
    var pattern_at = 0;
    var value_at = 0;
    while pattern_at < segment.len {
        let param_at = fiber_route_param_start(segment, pattern_at);
        let literal_end = if param_at < 0 { segment.len } else { param_at };
        if literal_end > pattern_at {
            let after_literal = fiber_route_literal_match_at(segment, pattern_at, literal_end, value, value_at);
            if after_literal < 0 { return false; }
            value_at = after_literal;
            pattern_at = literal_end;
        }
        if param_at < 0 { break; }
        let name_end = fiber_route_param_name_end(segment, param_at);
        if name_end <= param_at + 1 { return false; }
        var token_end = name_end;
        if token_end < segment.len && segment[token_end] == '<' {
            let constraint_end = fiber_find_next_non_escaped_delimiter(segment, token_end + 1, '>');
            if constraint_end < 0 { return false; }
            token_end = constraint_end + 1;
        }
        let optional = token_end < segment.len && segment[token_end] == '?';
        if optional { token_end++; }
        let next_param = fiber_route_param_start(segment, token_end);
        let delimiter_end = if next_param < 0 { segment.len } else { next_param };
        var value_end = value.len;
        if delimiter_end > token_end {
            value_end = fiber_route_find_literal(segment, token_end, delimiter_end, value, value_at);
            if value_end < 0 { return false; }
        } else if next_param >= 0 {
            // Fiber gives each adjacent non-greedy parameter one byte except
            // for the final parameter, which consumes the remaining value.
            if value_at < value.len { value_end = value_at + 1; }
            else if optional { value_end = value_at; }
            else { return false; }
        }
        if value_end == value_at && !optional { return false; }
        router.params.push(http::Param { name: segment[param_at + 1..name_end], value: value[value_at..value_end] });
        value_at = value_end;
        pattern_at = token_end;
    }
    return value_at == value.len;
}

fn fiber_find_next_non_escaped_delimiter(text: const u8[:], start: i64, delimiter: u8) -> i64 {
    var index = start;
    while index < text.len {
        if text[index] == delimiter {
            // Match Fiber's findNextNonEscapedCharsetPosition behavior.
            if index > start && text[index - 1] == '\\' { index++; continue; }
            return index;
        }
        index++;
    }
    return -1;
}

fn fiber_route_param_constraint(segment: const u8[:], param_at: i64) -> const u8[:] {
    let name_end = fiber_route_param_name_end(segment, param_at);
    if name_end >= segment.len || segment[name_end] != '<' { return ""; }
    let constraint_end = fiber_find_next_non_escaped_delimiter(segment, name_end + 1, '>');
    if constraint_end < 0 { return ""; }
    return segment[name_end + 1..constraint_end];
}

fn fiber_route_param_optional(segment: const u8[:], param_at: i64) -> bool {
    var marker_at = fiber_route_param_name_end(segment, param_at);
    if marker_at < segment.len && segment[marker_at] == '<' {
        let constraint_end = fiber_find_next_non_escaped_delimiter(segment, marker_at + 1, '>');
        if constraint_end < 0 { return false; }
        marker_at = constraint_end + 1;
    }
    return marker_at < segment.len && segment[marker_at] == '?';
}

struct FiberRouteRegex {
    Pattern:           const u8[:],
    Compiled:          regex::Regex,
    StartAnchored:     bool,
    EndAnchored:       bool,
    StartBoundary:     i64,
    EndBoundary:       i64,
    BoundaryPartStart: i64,
    BoundaryPartCount: i64,
    Valid:             bool,
    BranchIndex:       i64,
    IsBoundaryPart:    bool,
}

// CompiledFiberRoute holds the route's regex constraints so requests can use
// the same compile-once/search-many lifecycle as Fiber's route registration.
// Path borrows the input bytes; keep them alive and unchanged while the route
// descriptor is used.
struct CompiledFiberRoute {
    Path:    const u8[:],
    Valid:   bool,
    Error:   const u8[:],
    Regexes: FiberRouteRegex[>..],
}

fn fiber_regex_escape_at(pattern: const u8[:], position: i64) -> bool {
    var backslashes = 0;
    var index = position;
    while index > 0 && pattern[index - 1] == '\\' { backslashes++; index--; }
    return backslashes % 2 == 1;
}

fn fiber_regex_has_unsupported_anchor(pattern: const u8[:]) -> bool {
    var in_class = false;
    var index = 0;
    while index < pattern.len {
        let byte = pattern[index];
        if byte == '\\' {
            if index + 1 < pattern.len {
                let escaped = pattern[index + 1];
                if escaped == 'A' || escaped == 'z' { return true; }
                index += 2;
                continue;
            }
        }
        if byte == '[' && !in_class { in_class = true; }
        else if byte == ']' && in_class { in_class = false; }
        else if !in_class && (byte == '^' || byte == '$') { return true; }
        index++;
    }
    return false;
}

struct FiberRegexBranchSpan {
    start: i64,
    end:   i64,
}

struct FiberRegexGroupFrame {
    open:            i64,
    has_alternative: bool,
    special:         bool,
}

struct FiberRegexGroupSpan {
    open:            i64,
    close:           i64,
    has_alternative: bool,
    special:         bool,
    quantified:      bool,
}

fn fiber_regex_copy_pattern(pattern: const u8[:]) -> u8[>..] {
    var copied: u8[>..] = [];
    copied.append(pattern);
    return copied;
}

fn fiber_regex_flatten_boundary_groups(pattern: const u8[:]) -> u8[>..], bool, const u8[:] {
    let prefix_len = fiber_regex_inline_flag_prefix_len(pattern);
    var stack:  FiberRegexGroupFrame[>..] = [];
    var groups: FiberRegexGroupSpan[>..]  = [];
    var in_class = false;
    var index = prefix_len;
    while index < pattern.len {
        let byte = pattern[index];
        if byte == '\\' && index + 1 < pattern.len {
            index += 2;
            continue;
        }
        if byte == '[' && !in_class {
            in_class = true;
            index++;
            continue;
        }
        if byte == ']' && in_class {
            in_class = false;
            index++;
            continue;
        }
        if in_class { index++; continue; }
        if byte == '(' {
            stack.push(FiberRegexGroupFrame {
                open:            index,
                has_alternative: false,
                special:         index + 1 < pattern.len && pattern[index + 1] == '?',
            });
        } else if byte == '|' && stack.len > 0 {
            stack[stack.len - 1].has_alternative = true;
        } else if byte == ')' && stack.len > 0 {
            let frame = stack[stack.len - 1];
            stack.pop();
            var quantified = false;
            if index + 1 < pattern.len {
                let next = pattern[index + 1];
                quantified = next == '*' || next == '+' || next == '?' || next == '{';
            }
            groups.push(FiberRegexGroupSpan {
                open:            frame.open,
                close:           index,
                has_alternative: frame.has_alternative,
                special:         frame.special,
                quantified:      quantified,
            });
        }
        index++;
    }

    var remove: bool[>..] = [];
    remove.resize(pattern.len, false);
    var found_group_boundary = false;
    var in_class = false;
    index = prefix_len;
    while index < pattern.len {
        let byte = pattern[index];
        if byte == '\\' && index + 1 < pattern.len {
            let escaped = pattern[index + 1];
            if !in_class && (escaped == 'b' || escaped == 'B') {
                for group in groups {
                    if group.open < index && index < group.close {
                        if group.has_alternative {
                            return pattern, false, "word boundaries with nested alternatives are unsupported by the Goose regex adapter";
                        }
                        if group.special || group.quantified {
                            return pattern, false, "word boundaries inside special or quantified groups are unsupported by Goose regex";
                        }
                        remove[group.open] = true;
                        remove[group.close] = true;
                        found_group_boundary = true;
                    }
                }
            }
            index += 2;
            continue;
        }
        if byte == '[' && !in_class { in_class = true; }
        else if byte == ']' && in_class { in_class = false; }
        index++;
    }
    if !found_group_boundary {
        var unchanged: u8[>..] = [];
        unchanged.append(pattern);
        return unchanged, true, "";
    }
    var flattened: u8[>..] = [];
    for position in pattern.len {
        if !remove[position] { flattened.push(pattern[position]); }
    }
    return flattened, true, "";
}

fn fiber_regex_alternative_touches_boundary(pattern: const u8[:], open: i64, close: i64) -> bool {
    var in_class = false;
    var index = open + 1;
    while index < close {
        let byte = pattern[index];
        if byte == '\\' && index + 1 < close {
            let escaped = pattern[index + 1];
            if !in_class && (escaped == 'b' || escaped == 'B') { return true; }
            index += 2;
            continue;
        }
        if byte == '[' && !in_class { in_class = true; }
        else if byte == ']' && in_class { in_class = false; }
        index++;
    }
    if close + 3 <= pattern.len && pattern[close + 1] == '\\'
        && (pattern[close + 2] == 'b' || pattern[close + 2] == 'B') { return true; }
    return false;
}

fn fiber_regex_expand_one_alternative_group(pattern: const u8[:]) -> u8[>..], bool, bool {
    var stack: FiberRegexGroupFrame[>..] = [];
    var in_class = false;
    var index = 0;
    while index < pattern.len {
        let byte = pattern[index];
        if byte == '\\' && index + 1 < pattern.len {
            index += 2;
            continue;
        }
        if byte == '[' && !in_class { in_class = true; index++; continue; }
        if byte == ']' && in_class { in_class = false; index++; continue; }
        if in_class { index++; continue; }
        if byte == '(' {
            stack.push(FiberRegexGroupFrame {
                open:            index,
                has_alternative: false,
                special:         index + 1 < pattern.len && pattern[index + 1] == '?',
            });
        } else if byte == '|' && stack.len > 0 {
            stack[stack.len - 1].has_alternative = true;
        } else if byte == ')' && stack.len > 0 {
            let group = stack[stack.len - 1];
            stack.pop();
            var quantified = false;
            if index + 1 < pattern.len {
                let next = pattern[index + 1];
                quantified = next == '*' || next == '+' || next == '?' || next == '{';
            }
            if group.has_alternative && !group.special && !quantified
                && fiber_regex_alternative_touches_boundary(pattern, group.open, index) {
                var alternatives: FiberRegexBranchSpan[>..] = [];
                var part_start = group.open + 1;
                var depth = 0;
                var branch_class = false;
                var part_at = group.open + 1;
                while part_at < index {
                    let part_byte = pattern[part_at];
                    if part_byte == '\\' { part_at += if part_at + 1 < index { 2 } else { 1 }; continue; }
                    if part_byte == '[' && !branch_class { branch_class = true; }
                    else if part_byte == ']' && branch_class { branch_class = false; }
                    else if !branch_class && part_byte == '(' { depth++; }
                    else if !branch_class && part_byte == ')' { depth--; }
                    else if !branch_class && depth == 0 && part_byte == '|' {
                        alternatives.push(FiberRegexBranchSpan { start: part_start, end: part_at });
                        part_start = part_at + 1;
                    }
                    part_at++;
                }
                alternatives.push(FiberRegexBranchSpan { start: part_start, end: index });
                if alternatives.len > 64 { return [], true, false; }
                var expanded: u8[>..] = [];
                for alternative_index in alternatives.len {
                    if alternative_index > 0 { expanded.push('|'); }
                    let alternative = alternatives[alternative_index];
                    expanded.append(pattern[..group.open]);
                    expanded.append(pattern[alternative.start..alternative.end]);
                    expanded.append(pattern[index + 1..]);
                }
                return expanded, true, true;
            }
        }
        index++;
    }
    return fiber_regex_copy_pattern(pattern), false, true;
}

fn fiber_regex_expand_alternative_branch(pattern: const u8[:]) -> u8[>..], bool {
    var current = fiber_regex_copy_pattern(pattern);
    var depth = 0;
    while depth < 32 {
        let expanded, changed, expansion_ok = fiber_regex_expand_one_alternative_group(current);
        if !expansion_ok { return [], false; }
        if !changed { return current, true; }
        let branches = fiber_regex_top_level_branches(expanded);
        if branches.len > 64 { return [], false; }
        current = copy(expanded);
        depth++;
    }
    return [], false;
}

fn fiber_regex_expand_alternative_groups(pattern: const u8[:]) -> u8[>..], bool {
    let prefix_len = fiber_regex_inline_flag_prefix_len(pattern);
    let branches = fiber_regex_top_level_branches(pattern);
    var expanded: u8[>..] = [];
    if prefix_len > 0 { expanded.append(pattern[..prefix_len]); }
    var output_count = 0;
    for branch_index in branches.len {
        let branch = branches[branch_index];
        let content_start = if branch_index == 0 && prefix_len > 0 { branch.start + prefix_len } else { branch.start };
        let expanded_branch, branch_ok = fiber_regex_expand_alternative_branch(pattern[content_start..branch.end]);
        if !branch_ok { return fiber_regex_copy_pattern(pattern), false; }
        let expanded_branches = fiber_regex_top_level_branches(expanded_branch);
        if expanded_branches.len + output_count > 64 { return fiber_regex_copy_pattern(pattern), false; }
        for expanded_index in expanded_branches.len {
            if output_count > 0 { expanded.push('|'); }
            let item = expanded_branches[expanded_index];
            expanded.append(expanded_branch[item.start..item.end]);
            output_count++;
        }
    }
    return expanded, true;
}

fn fiber_regex_inline_flag_prefix_len(pattern: const u8[:]) -> i64 {
    if pattern.len < 4 || pattern[0] != '(' || pattern[1] != '?' { return 0; }
    let close = find(pattern, ")");
    if close < 3 { return 0; }
    var index = 2;
    var has_flag = false;
    while index < close {
        let flag = pattern[index];
        if flag == 'i' || flag == 'm' || flag == 's' || flag == 'U' { has_flag = true; }
        else if flag != '-' { return 0; }
        index++;
    }
    return if has_flag { close + 1 } else { 0 };
}

fn fiber_regex_make_greedy(pattern: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    var in_class = false;
    var index = 0;
    while index < pattern.len {
        let byte = pattern[index];
        if byte == '\\' && index + 1 < pattern.len {
            output.append(pattern[index..index + 2]);
            index += 2;
            continue;
        }
        if byte == '[' && !in_class { in_class = true; }
        else if byte == ']' && in_class { in_class = false; }
        if !in_class && byte == '?' && index > 0
            && (pattern[index - 1] == '*' || pattern[index - 1] == '+' || pattern[index - 1] == '?' || pattern[index - 1] == '}')
            && !fiber_regex_escape_at(pattern, index - 1) {
            index++;
            continue;
        }
        output.push(byte);
        index++;
    }
    return output;
}

fn fiber_regex_split_boundaries(pattern: const u8[:], boundary_at_edge: bool) -> u8[>..], FiberRegexBranchSpan[>..], bool, const u8[:] {
    let flattened, flattened_ok, flatten_error = fiber_regex_flatten_boundary_groups(pattern);
    if !flattened_ok { return pattern, [], false, flatten_error; }
    let source_pattern = flattened;
    let prefix_len = fiber_regex_inline_flag_prefix_len(source_pattern);
    var cleaned: u8[>..]                   = [];
    var spans:   FiberRegexBranchSpan[>..] = [];
    var part_start = prefix_len;
    var depth = 0;
    var in_class = false;
    var found = false;
    var has_nested_alternative = false;
    var index = prefix_len;
    if prefix_len > 0 { cleaned.append(source_pattern[..prefix_len]); }
    while index < source_pattern.len {
        let byte = source_pattern[index];
        if byte == '\\' && index + 1 < source_pattern.len {
            let escaped = source_pattern[index + 1];
            if escaped == 'b' || escaped == 'B' {
                if in_class || depth > 0 { return cleaned, [], false, "word boundaries inside groups or character classes are unsupported by Goose regex"; }
                if index == part_start { return cleaned, [], false, "adjacent word boundaries are unsupported by Goose regex"; }
                let span_start = cleaned.len;
                cleaned.append(source_pattern[part_start..index]);
                spans.push(FiberRegexBranchSpan { start: span_start, end: cleaned.len });
                found = true;
                index += 2;
                part_start = index;
                continue;
            }
            index += 2;
            continue;
        }
        if byte == '[' && !in_class { in_class = true; }
        else if byte == ']' && in_class { in_class = false; }
        else if !in_class && byte == '(' { depth++; }
        else if !in_class && byte == ')' { depth--; }
        else if !in_class && depth > 0 && byte == '|' { has_nested_alternative = true; }
        index++;
    }
    if !found {
        if boundary_at_edge && has_nested_alternative { return copy(source_pattern), [], false, "word boundaries with nested alternatives are unsupported by the Goose regex adapter"; }
        return copy(source_pattern), [], true, "";
    }
    if has_nested_alternative { return cleaned, [], false, "interior word boundaries with nested alternatives are unsupported by the Goose regex adapter"; }
    if part_start >= source_pattern.len { return cleaned, [], false, "adjacent word boundaries are unsupported by Goose regex"; }
    let span_start = cleaned.len;
    cleaned.append(source_pattern[part_start..]);
    spans.push(FiberRegexBranchSpan { start: span_start, end: cleaned.len });
    return cleaned, spans, true, "";
}

fn fiber_regex_top_level_branches(pattern: const u8[:]) -> FiberRegexBranchSpan[>..] {
    var branches: FiberRegexBranchSpan[>..] = [];
    var in_class = false;
    var depth = 0;
    var branch_start = 0;
    var index = 0;
    while index < pattern.len {
        let byte = pattern[index];
        if byte == '\\' { index += if index + 1 < pattern.len { 2 } else { 1 }; continue; }
        if byte == '[' && !in_class { in_class = true; }
        else if byte == ']' && in_class { in_class = false; }
        else if !in_class && byte == '(' { depth++; }
        else if !in_class && byte == ')' { depth--; }
        else if !in_class && depth == 0 && byte == '|' {
            branches.push(FiberRegexBranchSpan { start: branch_start, end: index });
            branch_start = index + 1;
        }
        index++;
    }
    branches.push(FiberRegexBranchSpan { start: branch_start, end: pattern.len });
    return branches;
}

fn fiber_regex_compile_source(pattern: const u8[:]) -> u8[>..], bool, bool, i64, i64, FiberRegexBranchSpan[>..], bool, const u8[:] {
    let prefix_len = fiber_regex_inline_flag_prefix_len(pattern);
    var start = prefix_len;
    var end = pattern.len;
    var start_anchored = false;
    var end_anchored = false;
    var start_boundary = 0;
    var end_boundary = 0;
    if end > start && pattern[start] == '^' {
        start++;
        start_anchored = true;
    } else if end - start >= 2 && pattern[start] == '\\' && pattern[start + 1] == 'A' {
        start += 2;
        start_anchored = true;
    }
    if end - start >= 2 && pattern[start] == '\\' && (pattern[start + 1] == 'b' || pattern[start + 1] == 'B') {
        // Fiber lowercases regex sources when case sensitivity is disabled,
        // so both Go boundary spellings arrive here as ASCII word boundaries.
        start += 2;
        start_boundary = 1;
    }
    if end > start && pattern[end - 1] == '$' && !fiber_regex_escape_at(pattern, end - 1) {
        end--;
        end_anchored = true;
    } else if end - start >= 2 && pattern[end - 2] == '\\' && pattern[end - 1] == 'z' && !fiber_regex_escape_at(pattern, end - 2) {
        end -= 2;
        end_anchored = true;
    }
    if end - start >= 2 && pattern[end - 2] == '\\' && (pattern[end - 1] == 'b' || pattern[end - 1] == 'B') {
        end -= 2;
        end_boundary = 1;
    }
    var body: u8[>..] = [];
    if prefix_len > 0 { body.append(pattern[..prefix_len]); }
    body.append(pattern[start..end]);
    let boundary_at_edge = start_boundary > 0 || end_boundary > 0;
    let source, boundary_parts, boundaries_supported, boundary_error = fiber_regex_split_boundaries(body, boundary_at_edge);
    let unsupported_body_anchor = fiber_regex_has_unsupported_anchor(body);
    let supported = !unsupported_body_anchor && boundaries_supported;
    let error = if unsupported_body_anchor { "anchor placement unsupported by Goose regex" } else if !boundaries_supported { boundary_error } else { "" };
    return source, start_anchored, end_anchored, start_boundary, end_boundary, boundary_parts, supported, error;
}

fn fiber_route_regex_pattern(piece: const u8[:]) -> const u8[:], bool {
    let data_start = find(piece, "(");
    if data_start <= 0 || piece[..data_start] != "regex" || piece.len == 0 || piece[piece.len - 1] != ')' { return "", false; }
    return piece[data_start + 1..piece.len - 1], true;
}

fn fiber_route_add_regex(route: CompiledFiberRoute&, pattern: const u8[:]) {
    for existing in route.Regexes { if !existing.IsBoundaryPart && existing.Pattern == pattern { return; } }
    let normalized_pattern = S::ToLower(pattern);
    let expanded_pattern, expansion_ok = fiber_regex_expand_alternative_groups(normalized_pattern);
    if !expansion_ok {
        route.Valid = false;
        if route.Error.len == 0 { route.Error = "regex alternative expansion exceeds 64 branches"; }
        return;
    }
    let branches = fiber_regex_top_level_branches(expanded_pattern);
    let global_flag_prefix_len = fiber_regex_inline_flag_prefix_len(expanded_pattern);
    var branch_index = 0;
    for branch in branches {
        var branch_pattern: u8[>..] = [];
        if branch_index > 0 && global_flag_prefix_len > 0 { branch_pattern.append(expanded_pattern[..global_flag_prefix_len]); }
        branch_pattern.append(expanded_pattern[branch.start..branch.end]);
        let compiled_pattern, start_anchored, end_anchored, start_boundary, end_boundary, boundary_part_spans, anchors_supported, anchor_error = fiber_regex_compile_source(branch_pattern);
        var compile_error: u8[>..] = [];
        let compiled_source = if start_boundary > 0 || end_boundary > 0 || boundary_part_spans.len > 0 { fiber_regex_make_greedy(compiled_pattern) } else { copy(compiled_pattern) };
        let compiled = regex::compile(compiled_source, compile_error);
        let boundary_part_start = route.Regexes.len;
        var boundary_parts_valid = true;
        let prefix_len = fiber_regex_inline_flag_prefix_len(compiled_pattern);
        for span in boundary_part_spans {
            var source: u8[>..] = [];
            if prefix_len > 0 { source.append(compiled_pattern[..prefix_len]); }
            source.append(compiled_pattern[span.start..span.end]);
            let greedy_source = fiber_regex_make_greedy(source);
            source = copy(greedy_source);
            var part_error: u8[>..] = [];
            let part = regex::compile(source, part_error);
            if part_error.len > 0 { boundary_parts_valid = false; }
            route.Regexes.push(FiberRouteRegex {
                Pattern:           pattern,
                Compiled:          copy(part),
                StartAnchored:     false,
                EndAnchored:       false,
                StartBoundary:     0,
                EndBoundary:       0,
                BoundaryPartStart: 0,
                BoundaryPartCount: 0,
                Valid:             part_error.len == 0,
                BranchIndex:       branch_index,
                IsBoundaryPart:    true,
            });
        }
        let valid = anchors_supported && boundary_parts_valid && compile_error.len == 0;
        route.Regexes.push(FiberRouteRegex {
            Pattern:           pattern,
            Compiled:          copy(compiled),
            StartAnchored:     start_anchored,
            EndAnchored:       end_anchored,
            StartBoundary:     start_boundary,
            EndBoundary:       end_boundary,
            BoundaryPartStart: boundary_part_start,
            BoundaryPartCount: boundary_part_spans.len,
            Valid:             valid,
            BranchIndex:       branch_index,
            IsBoundaryPart:    false,
        });
        if !valid {
            route.Valid = false;
            if route.Error.len == 0 {
                route.Error = if !anchors_supported { anchor_error } else { "invalid regex constraint" };
            }
        }
        branch_index++;
    }
}

fn CompileFiberRoute(path: const u8[:]) -> CompiledFiberRoute {
    var route = CompiledFiberRoute { Path: path, Regexes: [], Valid: true, Error: "" };
    var start = if path.len > 0 && path[0] == '/' { 1 } else { 0 };
    while start < path.len {
        var end = start;
        while end < path.len && path[end] != '/' { end++; }
        let segment = path[start..end];
        var param_at = fiber_route_param_start(segment, 0);
        while param_at >= 0 {
            let name_end = fiber_route_param_name_end(segment, param_at);
            let constraints = fiber_route_param_constraint(segment, param_at);
            if constraints.len > 0 {
                var constraint_start = 0;
                while constraint_start <= constraints.len {
                    let separator = fiber_find_next_non_escaped_delimiter(constraints, constraint_start, ';');
                    let constraint_end = if separator < 0 { constraints.len } else { separator };
                    let piece = constraints[constraint_start..constraint_end];
                    let regex_pattern, is_regex = fiber_route_regex_pattern(piece);
                    if is_regex { fiber_route_add_regex(route, regex_pattern); }
                    if separator < 0 { break; }
                    constraint_start = constraint_end + 1;
                }
            }
            param_at = fiber_route_param_start(segment, name_end);
        }
        if end == path.len { break; }
        start = end + 1;
    }
    return route;
}

fn fiber_regex_ascii_word(byte: u8) -> bool {
    return (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || (byte >= '0' && byte <= '9') || byte == '_';
}

fn fiber_regex_boundary_matches(value: const u8[:], position: i64, boundary: i64) -> bool {
    if boundary == 0 { return true; }
    let left_word = position > 0 && position <= value.len && fiber_regex_ascii_word(value[position - 1]);
    let right_word = position >= 0 && position < value.len && fiber_regex_ascii_word(value[position]);
    return left_word != right_word;
}

fn fiber_regex_exact_match(compiled: regex::Regex&, value: const u8[:]) -> bool {
    let start, end = regex::find(compiled, value);
    return start == 0 && end == value.len;
}

fn fiber_regex_find_match(compiled: FiberRouteRegex&, value: const u8[:]) -> bool {
    if compiled.EndBoundary == 0 && !compiled.EndAnchored {
        var start = 0;
        while start <= value.len {
            if (!compiled.StartAnchored || start == 0) && fiber_regex_boundary_matches(value, start, compiled.StartBoundary) {
                let relative_start, _ = regex::find(compiled.Compiled, value[start..]);
                if relative_start == 0 { return true; }
            }
            if compiled.StartAnchored { break; }
            start++;
        }
        return false;
    }
    var start = 0;
    while start <= value.len {
        if (!compiled.StartAnchored || start == 0) && fiber_regex_boundary_matches(value, start, compiled.StartBoundary) {
            var end = if compiled.EndAnchored { value.len } else { start };
            while end <= value.len {
                if fiber_regex_boundary_matches(value, end, compiled.EndBoundary)
                    && fiber_regex_exact_match(compiled.Compiled, value[start..end]) { return true; }
                end++;
            }
        }
        if compiled.StartAnchored { break; }
        start++;
    }
    return false;
}

recursive fn fiber_regex_boundary_parts_match_at(parts: FiberRouteRegex[:], part_start: i64, part_count: i64, value: const u8[:], part_index: i64, input_at: i64, start_anchored: bool, end_anchored: bool, start_boundary: i64, end_boundary: i64) -> bool {
    var array_index = 0;
    for part in parts {
        if array_index != part_start + part_index { array_index++; continue; }
        if part_index == 0 {
            var start = 0;
            while start <= value.len {
                if (!start_anchored || start == 0) && fiber_regex_boundary_matches(value, start, start_boundary) {
                    var end = start;
                    while end <= value.len {
                        if part_count == 1 {
                            if fiber_regex_exact_match(part.Compiled, value[start..end])
                                && (!end_anchored || end == value.len)
                                && fiber_regex_boundary_matches(value, end, end_boundary) { return true; }
                        } else if fiber_regex_boundary_matches(value, end, 1)
                            && fiber_regex_exact_match(part.Compiled, value[start..end])
                            && fiber_regex_boundary_parts_match_at(parts, part_start, part_count, value, 1, end, start_anchored, end_anchored, start_boundary, end_boundary) {
                            return true;
                        }
                        end++;
                    }
                }
                if start_anchored { break; }
                start++;
            }
            return false;
        }
        var end = input_at;
        while end <= value.len {
            if part_index + 1 < part_count && fiber_regex_boundary_matches(value, end, 1)
                && fiber_regex_exact_match(part.Compiled, value[input_at..end]) {
                if part_index + 1 < part_count {
                    if fiber_regex_boundary_parts_match_at(parts, part_start, part_count, value, part_index + 1, end, start_anchored, end_anchored, start_boundary, end_boundary) { return true; }
                }
            } else if part_index + 1 == part_count && (!end_anchored || end == value.len)
                && fiber_regex_boundary_matches(value, end, end_boundary)
                && fiber_regex_exact_match(part.Compiled, value[input_at..end]) { return true; }
            end++;
        }
        return false;
    }
    return false;
}

fn fiber_regex_boundary_parts_match(parts: FiberRouteRegex[:], compiled: FiberRouteRegex&, value: const u8[:]) -> bool {
    return fiber_regex_boundary_parts_match_at(parts, compiled.BoundaryPartStart, compiled.BoundaryPartCount, value, 0, 0, compiled.StartAnchored, compiled.EndAnchored, compiled.StartBoundary, compiled.EndBoundary);
}

fn fiber_regex_matches(regexes: FiberRouteRegex[:], pattern: const u8[:], value: const u8[:]) -> bool {
    var found = false;
    for compiled in regexes {
        if compiled.IsBoundaryPart || compiled.Pattern != pattern { continue; }
        found = true;
        if !compiled.Valid { return false; }
    }
    if !found { return false; }
    for compiled in regexes {
        if compiled.IsBoundaryPart || compiled.Pattern != pattern { continue; }
        if compiled.BoundaryPartCount > 0 {
            if fiber_regex_boundary_parts_match(regexes, compiled, value) { return true; }
        } else if compiled.StartBoundary > 0 || compiled.EndBoundary > 0 {
            if fiber_regex_find_match(compiled, value) { return true; }
        } else if compiled.StartAnchored || compiled.EndAnchored {
            let start, end = regex::find(compiled.Compiled, value);
            if start >= 0 && (!compiled.StartAnchored || start == 0) && (!compiled.EndAnchored || end == value.len) { return true; }
        } else if regex::matches(compiled.Compiled, value) {
            return true;
        }
    }
    return false;
}

fn fiber_route_segment_without_constraint(segment: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    var index = 0;
    var param_at = fiber_route_param_start(segment, 0);
    while index < segment.len {
        if param_at >= 0 && index == param_at {
            let name_end = fiber_route_param_name_end(segment, param_at);
            output.append(segment[index..name_end]);
            index = name_end;
            if index < segment.len && segment[index] == '<' {
                let constraint_end = fiber_find_next_non_escaped_delimiter(segment, index + 1, '>');
                if constraint_end < 0 { output.append(segment[index..]); break; }
                index = constraint_end + 1;
            }
            param_at = fiber_route_param_start(segment, index);
        } else if segment[index] == '\\' && index + 1 < segment.len {
            output.append(segment[index..index + 2]);
            index += 2;
        } else {
            output.push(segment[index]);
            index++;
        }
    }
    return output;
}

fn fiber_guid_hex_byte(value: u8) -> bool {
    return (value >= '0' && value <= '9') || (value >= 'a' && value <= 'f') || (value >= 'A' && value <= 'F');
}

fn fiber_guid_valid(input: const u8[:]) -> bool {
    var value = input;
    if value.len == 45 {
        if !fiber_param_name_equal(value[..9], "urn:uuid:") { return false; }
        value = value[9..];
    }
    if value.len == 38 {
        value = value[1..value.len - 1];
    }
    if value.len == 32 {
        for byte in value { if !fiber_guid_hex_byte(byte) { return false; } }
        return true;
    }
    if value.len != 36 { return false; }
    for index in value.len {
        let byte = value[index];
        if index == 8 || index == 13 || index == 18 || index == 23 {
            if byte != '-' { return false; }
        } else if !fiber_guid_hex_byte(byte) { return false; }
    }
    return true;
}

fn fiber_unicode_is_letter(codepoint: i64) -> bool {
    var first = 0;
    var after = FIBER_UNICODE_LETTER_RANGES.len / 2;
    while first < after {
        let middle = (first + after) / 2;
        let start = FIBER_UNICODE_LETTER_RANGES[middle * 2];
        let end = FIBER_UNICODE_LETTER_RANGES[middle * 2 + 1];
        if codepoint < start { after = middle; }
        else if codepoint > end { first = middle + 1; }
        else { return true; }
    }
    return false;
}

fn fiber_utf8_continuation(value: u8) -> bool {
    return (value & 0xC0) == 0x80;
}

fn fiber_utf8_rune(value: const u8[:], offset: i64) -> i64, i64, bool {
    if offset < 0 || offset >= value.len { return 0, 0, false; }
    let first = value[offset];
    if first < 0x80 { return first, 1, true; }
    if first >= 0xC2 && first <= 0xDF {
        if offset + 1 >= value.len || !fiber_utf8_continuation(value[offset + 1]) { return 0, 0, false; }
        var codepoint: i64 = first & 0x1F;
        codepoint = (codepoint << 6) | (value[offset + 1] & 0x3F);
        return codepoint, 2, true;
    }
    if first >= 0xE0 && first <= 0xEF {
        if offset + 2 >= value.len { return 0, 0, false; }
        let second = value[offset + 1];
        let third = value[offset + 2];
        if !fiber_utf8_continuation(second) || !fiber_utf8_continuation(third) { return 0, 0, false; }
        if first == 0xE0 && second < 0xA0 { return 0, 0, false; }
        if first == 0xED && second >= 0xA0 { return 0, 0, false; }
        var codepoint: i64 = first & 0x0F;
        codepoint = (codepoint << 6) | (second & 0x3F);
        codepoint = (codepoint << 6) | (third & 0x3F);
        return codepoint, 3, true;
    }
    if first >= 0xF0 && first <= 0xF4 {
        if offset + 3 >= value.len { return 0, 0, false; }
        let second = value[offset + 1];
        let third = value[offset + 2];
        let fourth = value[offset + 3];
        if !fiber_utf8_continuation(second) || !fiber_utf8_continuation(third) || !fiber_utf8_continuation(fourth) { return 0, 0, false; }
        if first == 0xF0 && second < 0x90 { return 0, 0, false; }
        if first == 0xF4 && second > 0x8F { return 0, 0, false; }
        var codepoint: i64 = first & 0x07;
        codepoint = (codepoint << 6) | (second & 0x3F);
        codepoint = (codepoint << 6) | (third & 0x3F);
        codepoint = (codepoint << 6) | (fourth & 0x3F);
        return codepoint, 4, true;
    }
    return 0, 0, false;
}

fn fiber_alpha_unicode_letters(value: const u8[:]) -> bool {
    var offset = 0;
    while offset < value.len {
        let codepoint, rune_length, valid = fiber_utf8_rune(value, offset);
        if !valid || !fiber_unicode_is_letter(codepoint) { return false; }
        offset += rune_length;
    }
    return true;
}

fn fiber_alpha_valid(value: const u8[:]) -> bool {
    return fiber_alpha_unicode_letters(value);
}

fn fiber_datetime_number(value: const u8[:], start: i64, width: i64) -> i64, bool {
    if start < 0 || width <= 0 || start + width > value.len { return 0, false; }
    for index in start..start + width {
        if value[index] < '0' || value[index] > '9' { return 0, false; }
    }
    return parse_int(value[start..start + width]);
}

fn fiber_datetime_variable_number(value: const u8[:], start: i64, max_width: i64) -> i64, i64, bool {
    if start < 0 || start >= value.len || max_width <= 0 { return 0, 0, false; }
    let end_limit = min(start + max_width, value.len);
    var end = start;
    while end < end_limit && value[end] >= '0' && value[end] <= '9' { end++; }
    if end == start { return 0, 0, false; }
    let parsed, valid = parse_int(value[start..end]);
    return parsed, end - start, valid;
}

fn fiber_datetime_month_name(value: const u8[:], start: i64, full_name: bool) -> i64, i64, bool {
    if start < 0 || start >= value.len { return 0, 0, false; }
    if full_name {
        if starts_with(value[start..], "January") { return 1, 7, true; }
        if starts_with(value[start..], "February") { return 2, 8, true; }
        if starts_with(value[start..], "March") { return 3, 5, true; }
        if starts_with(value[start..], "April") { return 4, 5, true; }
        if starts_with(value[start..], "May") { return 5, 3, true; }
        if starts_with(value[start..], "June") { return 6, 4, true; }
        if starts_with(value[start..], "July") { return 7, 4, true; }
        if starts_with(value[start..], "August") { return 8, 6, true; }
        if starts_with(value[start..], "September") { return 9, 9, true; }
        if starts_with(value[start..], "October") { return 10, 7, true; }
        if starts_with(value[start..], "November") { return 11, 8, true; }
        if starts_with(value[start..], "December") { return 12, 8, true; }
        return 0, 0, false;
    }
    if starts_with(value[start..], "Jan") { return 1, 3, true; }
    if starts_with(value[start..], "Feb") { return 2, 3, true; }
    if starts_with(value[start..], "Mar") { return 3, 3, true; }
    if starts_with(value[start..], "Apr") { return 4, 3, true; }
    if starts_with(value[start..], "May") { return 5, 3, true; }
    if starts_with(value[start..], "Jun") { return 6, 3, true; }
    if starts_with(value[start..], "Jul") { return 7, 3, true; }
    if starts_with(value[start..], "Aug") { return 8, 3, true; }
    if starts_with(value[start..], "Sep") { return 9, 3, true; }
    if starts_with(value[start..], "Oct") { return 10, 3, true; }
    if starts_with(value[start..], "Nov") { return 11, 3, true; }
    if starts_with(value[start..], "Dec") { return 12, 3, true; }
    return 0, 0, false;
}

fn fiber_datetime_layout_starts_lowercase(layout: const u8[:], start: i64) -> bool {
    return start < layout.len && layout[start] >= 'a' && layout[start] <= 'z';
}

fn fiber_datetime_weekday_name(value: const u8[:], start: i64, full_name: bool) -> i64, bool {
    if start < 0 || start >= value.len { return 0, false; }
    if full_name {
        if starts_with(value[start..], "Sunday") { return 6, true; }
        if starts_with(value[start..], "Monday") { return 6, true; }
        if starts_with(value[start..], "Tuesday") { return 7, true; }
        if starts_with(value[start..], "Wednesday") { return 9, true; }
        if starts_with(value[start..], "Thursday") { return 8, true; }
        if starts_with(value[start..], "Friday") { return 6, true; }
        if starts_with(value[start..], "Saturday") { return 8, true; }
        return 0, false;
    }
    if starts_with(value[start..], "Sun") || starts_with(value[start..], "Mon") || starts_with(value[start..], "Tue") ||
        starts_with(value[start..], "Wed") || starts_with(value[start..], "Thu") || starts_with(value[start..], "Fri") || starts_with(value[start..], "Sat") {
        return 3, true;
    }
    return 0, false;
}

fn fiber_datetime_zone_name(value: const u8[:], start: i64) -> i64, bool {
    if start < 0 || start >= value.len { return 0, false; }
    if starts_with(value[start..], "ChST") || starts_with(value[start..], "MeST") { return 4, true; }
    if starts_with(value[start..], "UTC") { return 3, true; }
    if starts_with(value[start..], "GMT") {
        if start + 3 >= value.len || (value[start + 3] != '+' && value[start + 3] != '-') { return 3, true; }
        let offset, width, valid = fiber_datetime_variable_number(value, start + 4, value.len - start - 4);
        if valid && offset <= 23 { return width + 4, true; }
        return 3, true;
    }
    if value[start] == '+' || value[start] == '-' {
        if value.len - start < 3 { return 0, false; }
        let offset, width, valid = fiber_datetime_variable_number(value, start + 1, value.len - start - 1);
        if !valid || offset > 23 { return 0, false; }
        return width + 1, true;
    }
    var end = start;
    while end < value.len && end - start < 6 && value[end] >= 'A' && value[end] <= 'Z' { end++; }
    let width = end - start;
    if width == 3 { return width, true; }
    if width == 4 && (value[start..end] == "WITA" || value[end - 1] == 'T') { return width, true; }
    if width == 5 && value[end - 1] == 'T' { return width, true; }
    return 0, false;
}

fn fiber_datetime_zone_offset(value: const u8[:], start: i64, colon: bool, minutes: bool, seconds: bool, allow_z: bool) -> i64, bool {
    if start < 0 || start >= value.len { return 0, false; }
    if allow_z && value[start] == 'Z' { return 1, true; }
    if value[start] != '+' && value[start] != '-' { return 0, false; }
    let hour, hour_ok = fiber_datetime_number(value, start + 1, 2);
    if !hour_ok || hour > 24 { return 0, false; }
    var index = start + 3;
    if minutes {
        if colon {
            if index >= value.len || value[index] != ':' { return 0, false; }
            index++;
        }
        let minute, minute_ok = fiber_datetime_number(value, index, 2);
        if !minute_ok || minute > 60 { return 0, false; }
        index += 2;
    }
    if seconds {
        if colon {
            if index >= value.len || value[index] != ':' { return 0, false; }
            index++;
        }
        let second, second_ok = fiber_datetime_number(value, index, 2);
        if !second_ok || second > 60 { return 0, false; }
        index += 2;
    }
    return index - start, true;
}

fn fiber_datetime_fraction(value: const u8[:], start: i64, expected_separator: u8, fixed_digits: i64) -> i64, bool {
    if start < 0 || start >= value.len { return 0, false; }
    let separator = value[start];
    if (expected_separator != 0 && separator != expected_separator) || (separator != '.' && separator != ',') { return 0, false; }
    var end = start + 1;
    while end < value.len && value[end] >= '0' && value[end] <= '9' { end++; }
    let digit_count = end - start - 1;
    if digit_count == 0 || (fixed_digits > 0 && digit_count != fixed_digits) { return 0, false; }
    return end - start, true;
}

fn fiber_datetime_fraction_layout(layout: const u8[:], start: i64) -> i64, i64, bool {
    if start < 0 || start + 1 >= layout.len || (layout[start] != '.' && layout[start] != ',') { return 0, 0, false; }
    let placeholder = layout[start + 1];
    if placeholder != '0' && placeholder != '9' { return 0, 0, false; }
    var end = start + 1;
    while end < layout.len && layout[end] == placeholder { end++; }
    let digits = end - start - 1;
    if end < layout.len && layout[end] >= '0' && layout[end] <= '9' { return 0, 0, false; }
    return end, if placeholder == '0' { digits } else { 0 }, digits > 0;
}

// Fiber's datetime constraint uses time.Parse. Match Go's supported date,
// clock, fractional-second, and timezone fields.
fn fiber_datetime_layout_matches(layout_input: const u8[:], value: const u8[:]) -> bool {
    var layout: u8[>..] = [];
    var source_index = 0;
    while source_index < layout_input.len {
        if layout_input[source_index] == 92 {
            source_index++;
            if source_index >= layout_input.len { return false; }
        }
        layout.push(layout_input[source_index]);
        source_index++;
    }

    var year:      i64 = 0;
    var month:     i64 = 1;
    var day:       i64 = 1;
    var year_day:  i64 = 0;
    var hour:      i64 = 0;
    var minute:    i64 = 0;
    var second:    i64 = 0;
    var hour_mode: i64 = 0;
    var has_year = false;
    var has_month = false;
    var has_day = false;
    var has_year_day = false;
    var has_hour = false;
    var has_minute = false;
    var has_second = false;
    var has_ampm = false;
    var has_zone = false;
    var layout_index = 0;
    var value_index = 0;
    while layout_index < layout.len {
        if layout_index + 4 <= layout.len && layout[layout_index..layout_index + 4] == "2006" {
            let parsed, valid = fiber_datetime_number(value, value_index, 4);
            if !valid { return false; }
            year = parsed;
            has_year = true;
            layout_index += 4;
            value_index += 4;
            continue;
        }
        if layout_index + 9 <= layout.len && layout[layout_index..layout_index + 9] == "Z07:00:00" {
            let width, valid = fiber_datetime_zone_offset(value, value_index, true, true, true, true);
            if !valid { return false; }
            has_zone = true;
            layout_index += 9;
            value_index += width;
            continue;
        }
        if layout_index + 9 <= layout.len && layout[layout_index..layout_index + 9] == "-07:00:00" {
            let width, valid = fiber_datetime_zone_offset(value, value_index, true, true, true, false);
            if !valid { return false; }
            has_zone = true;
            layout_index += 9;
            value_index += width;
            continue;
        }
        if layout_index + 7 <= layout.len && layout[layout_index..layout_index + 7] == "Z070000" {
            let width, valid = fiber_datetime_zone_offset(value, value_index, false, true, true, true);
            if !valid { return false; }
            has_zone = true;
            layout_index += 7;
            value_index += width;
            continue;
        }
        if layout_index + 7 <= layout.len && layout[layout_index..layout_index + 7] == "-070000" {
            let width, valid = fiber_datetime_zone_offset(value, value_index, false, true, true, false);
            if !valid { return false; }
            has_zone = true;
            layout_index += 7;
            value_index += width;
            continue;
        }
        if layout_index + 6 <= layout.len && layout[layout_index..layout_index + 6] == "Z07:00" {
            let width, valid = fiber_datetime_zone_offset(value, value_index, true, true, false, true);
            if !valid { return false; }
            has_zone = true;
            layout_index += 6;
            value_index += width;
            continue;
        }
        if layout_index + 6 <= layout.len && layout[layout_index..layout_index + 6] == "-07:00" {
            let width, valid = fiber_datetime_zone_offset(value, value_index, true, true, false, false);
            if !valid { return false; }
            has_zone = true;
            layout_index += 6;
            value_index += width;
            continue;
        }
        if layout_index + 5 <= layout.len && layout[layout_index..layout_index + 5] == "Z0700" {
            let width, valid = fiber_datetime_zone_offset(value, value_index, false, true, false, true);
            if !valid { return false; }
            has_zone = true;
            layout_index += 5;
            value_index += width;
            continue;
        }
        if layout_index + 5 <= layout.len && layout[layout_index..layout_index + 5] == "-0700" {
            let width, valid = fiber_datetime_zone_offset(value, value_index, false, true, false, false);
            if !valid { return false; }
            has_zone = true;
            layout_index += 5;
            value_index += width;
            continue;
        }
        if layout_index + 3 <= layout.len && layout[layout_index..layout_index + 3] == "Z07" {
            let width, valid = fiber_datetime_zone_offset(value, value_index, false, false, false, true);
            if !valid { return false; }
            has_zone = true;
            layout_index += 3;
            value_index += width;
            continue;
        }
        if layout_index + 3 <= layout.len && layout[layout_index..layout_index + 3] == "-07" {
            let width, valid = fiber_datetime_zone_offset(value, value_index, false, false, false, false);
            if !valid { return false; }
            has_zone = true;
            layout_index += 3;
            value_index += width;
            continue;
        }
        if layout_index + 2 <= layout.len && layout[layout_index..layout_index + 2] == "15" {
            let parsed, width, valid = fiber_datetime_variable_number(value, value_index, 2);
            if !valid || parsed >= 24 { return false; }
            hour = parsed;
            hour_mode = 1;
            has_hour = true;
            layout_index += 2;
            value_index += width;
            continue;
        }
        if layout_index + 2 <= layout.len && layout[layout_index..layout_index + 2] == "03" {
            let parsed, valid = fiber_datetime_number(value, value_index, 2);
            if !valid || parsed > 12 { return false; }
            hour = parsed;
            hour_mode = 2;
            has_hour = true;
            layout_index += 2;
            value_index += 2;
            continue;
        }
        if layout_index + 2 <= layout.len && layout[layout_index..layout_index + 2] == "04" {
            let parsed, valid = fiber_datetime_number(value, value_index, 2);
            if !valid || parsed >= 60 { return false; }
            minute = parsed;
            has_minute = true;
            layout_index += 2;
            value_index += 2;
            continue;
        }
        if layout_index + 2 <= layout.len && layout[layout_index..layout_index + 2] == "05" {
            let parsed, valid = fiber_datetime_number(value, value_index, 2);
            if !valid || parsed >= 60 { return false; }
            second = parsed;
            has_second = true;
            layout_index += 2;
            value_index += 2;
            let _, _, has_fraction_layout = fiber_datetime_fraction_layout(layout, layout_index);
            if !has_fraction_layout && value_index < value.len && (value[value_index] == '.' || value[value_index] == ',') {
                let width, valid_fraction = fiber_datetime_fraction(value, value_index, 0, 0);
                if valid_fraction { value_index += width; }
            }
            continue;
        }
        if layout_index + 2 <= layout.len && layout[layout_index..layout_index + 2] == "PM" {
            if value_index + 2 > value.len || (value[value_index..value_index + 2] != "AM" && value[value_index..value_index + 2] != "PM") { return false; }
            has_ampm = true;
            layout_index += 2;
            value_index += 2;
            continue;
        }
        if layout_index + 2 <= layout.len && layout[layout_index..layout_index + 2] == "pm" {
            if value_index + 2 > value.len || (value[value_index..value_index + 2] != "am" && value[value_index..value_index + 2] != "pm") { return false; }
            has_ampm = true;
            layout_index += 2;
            value_index += 2;
            continue;
        }
        if layout_index + 7 <= layout.len && layout[layout_index..layout_index + 7] == "January" {
            let parsed, width, valid = fiber_datetime_month_name(value, value_index, true);
            if !valid { return false; }
            month = parsed;
            has_month = true;
            layout_index += 7;
            value_index += width;
            continue;
        }
        if layout_index + 6 <= layout.len && layout[layout_index..layout_index + 6] == "Monday" {
            let width, valid = fiber_datetime_weekday_name(value, value_index, true);
            if !valid { return false; }
            layout_index += 6;
            value_index += width;
            continue;
        }
        if layout_index + 3 <= layout.len && layout[layout_index..layout_index + 3] == "MST" {
            let width, valid = fiber_datetime_zone_name(value, value_index);
            if !valid { return false; }
            has_zone = true;
            layout_index += 3;
            value_index += width;
            continue;
        }
        if layout_index + 3 <= layout.len && layout[layout_index..layout_index + 3] == "__2" {
            var number_start = value_index;
            var padding_spaces = 0;
            while number_start < value.len && value[number_start] == ' ' && padding_spaces < 2 {
                number_start++;
                padding_spaces++;
            }
            let parsed, width, valid = fiber_datetime_variable_number(value, number_start, 3);
            if !valid { return false; }
            year_day = parsed;
            has_year_day = true;
            layout_index += 3;
            value_index = number_start + width;
            continue;
        }
        if layout_index + 3 <= layout.len && layout[layout_index..layout_index + 3] == "002" {
            let parsed, valid = fiber_datetime_number(value, value_index, 3);
            if !valid { return false; }
            year_day = parsed;
            has_year_day = true;
            layout_index += 3;
            value_index += 3;
            continue;
        }
        if layout_index + 3 <= layout.len && layout[layout_index..layout_index + 3] == "Jan" && !fiber_datetime_layout_starts_lowercase(layout, layout_index + 3) {
            let parsed, width, valid = fiber_datetime_month_name(value, value_index, false);
            if !valid { return false; }
            month = parsed;
            has_month = true;
            layout_index += 3;
            value_index += width;
            continue;
        }
        if layout_index + 3 <= layout.len && layout[layout_index..layout_index + 3] == "Mon" && !fiber_datetime_layout_starts_lowercase(layout, layout_index + 3) {
            let width, valid = fiber_datetime_weekday_name(value, value_index, false);
            if !valid { return false; }
            layout_index += 3;
            value_index += width;
            continue;
        }
        if layout_index + 2 <= layout.len && layout[layout_index..layout_index + 2] == "06" {
            let parsed, valid = fiber_datetime_number(value, value_index, 2);
            if !valid { return false; }
            year = if parsed <= 68 { parsed + 2000 } else { parsed + 1900 };
            has_year = true;
            layout_index += 2;
            value_index += 2;
            continue;
        }
        if layout_index + 2 <= layout.len && layout[layout_index..layout_index + 2] == "01" {
            let parsed, valid = fiber_datetime_number(value, value_index, 2);
            if !valid || parsed < 1 || parsed > 12 { return false; }
            month = parsed;
            has_month = true;
            layout_index += 2;
            value_index += 2;
            continue;
        }
        if layout_index + 2 <= layout.len && layout[layout_index..layout_index + 2] == "02" {
            let parsed, valid = fiber_datetime_number(value, value_index, 2);
            if !valid { return false; }
            day = parsed;
            has_day = true;
            layout_index += 2;
            value_index += 2;
            continue;
        }
        if layout_index + 1 <= layout.len && layout[layout_index] == '3' {
            let parsed, width, valid = fiber_datetime_variable_number(value, value_index, 2);
            if !valid || parsed > 12 { return false; }
            hour = parsed;
            hour_mode = 2;
            has_hour = true;
            layout_index++;
            value_index += width;
            continue;
        }
        if layout_index + 1 <= layout.len && layout[layout_index] == '4' {
            let parsed, width, valid = fiber_datetime_variable_number(value, value_index, 2);
            if !valid || parsed >= 60 { return false; }
            minute = parsed;
            has_minute = true;
            layout_index++;
            value_index += width;
            continue;
        }
        if layout_index + 1 <= layout.len && layout[layout_index] == '5' {
            let parsed, width, valid = fiber_datetime_variable_number(value, value_index, 2);
            if !valid || parsed >= 60 { return false; }
            second = parsed;
            has_second = true;
            layout_index++;
            value_index += width;
            let _, _, has_fraction_layout = fiber_datetime_fraction_layout(layout, layout_index);
            if !has_fraction_layout && value_index < value.len && (value[value_index] == '.' || value[value_index] == ',') {
                let width, valid_fraction = fiber_datetime_fraction(value, value_index, 0, 0);
                if valid_fraction { value_index += width; }
            }
            continue;
        }
        if layout_index + 5 <= layout.len && layout[layout_index..layout_index + 5] == "_2006" {
            if value_index >= value.len || value[value_index] != '_' { return false; }
            layout_index++;
            value_index++;
            continue;
        }
        if layout_index + 2 <= layout.len && layout[layout_index..layout_index + 2] == "_2" {
            var number_start = value_index;
            if number_start < value.len && value[number_start] == ' ' { number_start++; }
            let parsed, width, valid = fiber_datetime_variable_number(value, number_start, 2);
            if !valid { return false; }
            day = parsed;
            has_day = true;
            layout_index += 2;
            value_index = number_start + width;
            continue;
        }
        if layout_index < layout.len && layout[layout_index] == '1' {
            let parsed, width, valid = fiber_datetime_variable_number(value, value_index, 2);
            if !valid || parsed < 1 || parsed > 12 { return false; }
            month = parsed;
            has_month = true;
            layout_index++;
            value_index += width;
            continue;
        }
        if layout_index < layout.len && layout[layout_index] == '2' {
            let parsed, width, valid = fiber_datetime_variable_number(value, value_index, 2);
            if !valid { return false; }
            day = parsed;
            has_day = true;
            layout_index++;
            value_index += width;
            continue;
        }
        let fraction_layout_end, fixed_digits, has_fraction_layout = fiber_datetime_fraction_layout(layout, layout_index);
        if has_fraction_layout {
            var has_variable_fraction_value = false;
            if value_index + 1 < value.len && (value[value_index] == '.' || value[value_index] == ',') &&
                value[value_index + 1] >= '0' && value[value_index + 1] <= '9' {
                has_variable_fraction_value = true;
            }
            if fixed_digits == 0 && !has_variable_fraction_value {
                layout_index = fraction_layout_end;
                continue;
            }
            let width, valid = fiber_datetime_fraction(value, value_index, 0, fixed_digits);
            if !valid { return false; }
            layout_index = fraction_layout_end;
            value_index += width;
            continue;
        }
        if layout[layout_index] == ' ' {
            if value_index >= value.len || value[value_index] != ' ' { return false; }
            while layout_index < layout.len && layout[layout_index] == ' ' { layout_index++; }
            while value_index < value.len && value[value_index] == ' ' { value_index++; }
            continue;
        }
        let byte = layout[layout_index];
        if value_index >= value.len || value[value_index] != byte { return false; }
        layout_index++;
        value_index++;
    }
    if value_index != value.len { return false; }
    let leap_year = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
    if has_year_day {
        let last_day = if leap_year { 366 } else { 365 };
        if year_day < 1 || year_day > last_day { return false; }
        var ordinal_month = 1;
        var ordinal_day = year_day;
        while ordinal_month <= 12 {
            let days_in_month = if ordinal_month == 2 { if leap_year { 29 } else { 28 } }
                else if ordinal_month == 4 || ordinal_month == 6 || ordinal_month == 9 || ordinal_month == 11 { 30 }
                else { 31 };
            if ordinal_day <= days_in_month { break; }
            ordinal_day -= days_in_month;
            ordinal_month++;
        }
        if ordinal_month > 12 { return false; }
        if has_month && month != ordinal_month { return false; }
        if has_day && day != ordinal_day { return false; }
        month = ordinal_month;
        day = ordinal_day;
    }
    if month < 1 || month > 12 || day < 1 { return false; }
    let days_in_month = if month == 2 { if leap_year { 29 } else { 28 } }
        else if month == 4 || month == 6 || month == 9 || month == 11 { 30 }
        else { 31 };
    if day > days_in_month { return false; }
    if has_hour && ((hour_mode == 1 && hour > 23) || (hour_mode == 2 && hour > 12)) { return false; }
    if minute > 59 || second > 59 { return false; }
    return true;
}

// RouteDateTimeConstraintMatches shares Fiber's supported datetime semantics
// with generated web routers.
fn RouteDateTimeConstraintMatches(layout: const u8[:], value: const u8[:]) -> bool {
    return fiber_datetime_layout_matches(layout, value);
}

fn fiber_constraint_data_count(data: const u8[:]) -> i64 {
    var count = 1;
    var start = 0;
    while start <= data.len {
        let separator = fiber_find_next_non_escaped_delimiter(data, start, ',');
        if separator < 0 { break; }
        count++;
        start = separator + 1;
    }
    return count;
}

fn fiber_constraint_argument(data: const u8[:], wanted: i64) -> u8[>..], bool {
    let argument_count = fiber_constraint_data_count(data);
    var start = 0;
    var index = 0;
    while start <= data.len {
        let separator = fiber_find_next_non_escaped_delimiter(data, start, ',');
        let end = if separator < 0 { data.len } else { separator };
        if index == wanted {
            var argument: u8[>..] = [];
            for offset in start..end {
                if argument_count > 2 || data[offset] != '\\' { argument.push(data[offset]); }
            }
            return argument, true;
        }
        if separator < 0 { break; }
        start = separator + 1;
        index++;
    }
    return [], false;
}

fn fiber_constraint_integer_argument(data: const u8[:], wanted: i64) -> i64, bool, bool {
    let argument, exists = fiber_constraint_argument(data, wanted);
    if !exists { return 0, false, false; }
    let parsed, valid = parse_int(argument);
    return if valid { parsed } else { 0 }, true, valid;
}

fn fiber_constraint_piece_matches(value: const u8[:], piece: const u8[:], regexes: FiberRouteRegex[:]) -> bool {
    let data_start = find(piece, "(");
    if data_start < 0 { return fiber_constraint_named_matches(value, piece, "", false, regexes); }
    if piece.len == 0 || piece[piece.len - 1] != ')' { return false; }
    return fiber_constraint_named_matches(value, piece[..data_start], piece[data_start + 1..piece.len - 1], true, regexes);
}

fn fiber_float_hex_digit_value(value: u8) -> i64 {
    if value >= '0' && value <= '9' { return value - '0'; }
    if value >= 'a' && value <= 'f' { return value - 'a' + 10; }
    if value >= 'A' && value <= 'F' { return value - 'A' + 10; }
    return -1;
}

fn fiber_float_decimal_normalize(input: const u8[:], normalized: u8[>..]&) -> bool {
    if input.len == 0 { return false; }
    var index = 0;
    if input[index] == '+' || input[index] == '-' { normalized.push(input[index]); index++; }
    var mantissa_digits = 0;
    var exponent_digits = 0;
    var exponent_seen = false;
    var decimal_seen = false;
    var previous_digit = false;
    while index < input.len {
        let byte = input[index];
        if byte >= '0' && byte <= '9' {
            normalized.push(byte);
            if exponent_seen { exponent_digits++; } else { mantissa_digits++; }
            previous_digit = true;
            index++;
        } else if byte == '_' {
            if !previous_digit || index + 1 >= input.len || input[index + 1] < '0' || input[index + 1] > '9' { return false; }
            previous_digit = false;
            index++;
        } else if byte == '.' && !decimal_seen && !exponent_seen {
            normalized.push(byte);
            decimal_seen = true;
            previous_digit = false;
            index++;
        } else if (byte == 'e' || byte == 'E') && !exponent_seen && mantissa_digits > 0 {
            normalized.push('e');
            exponent_seen = true;
            previous_digit = false;
            index++;
            if index < input.len && (input[index] == '+' || input[index] == '-') { normalized.push(input[index]); index++; }
        } else { return false; }
    }
    return mantissa_digits > 0 && (!exponent_seen || exponent_digits > 0);
}

fn fiber_float_significant_compare(value: const u8[:], threshold: const u8[:]) -> i64 {
    var index = 0;
    if index < value.len && (value[index] == '+' || value[index] == '-') { index++; }
    var digits: u8[>..] = [];
    while index < value.len && value[index] != 'e' && value[index] != 'E' {
        if value[index] >= '0' && value[index] <= '9' { digits.push(value[index]); }
        index++;
    }
    var first_nonzero = 0;
    while first_nonzero < digits.len && digits[first_nonzero] == '0' { first_nonzero++; }
    if first_nonzero == digits.len { return -1; }
    for offset in threshold.len {
        let digit = if first_nonzero + offset < digits.len { digits[first_nonzero + offset] } else { '0' };
        if digit < threshold[offset] { return -1; }
        if digit > threshold[offset] { return 1; }
    }
    for offset in first_nonzero + threshold.len..digits.len { if digits[offset] != '0' { return 1; } }
    return 0;
}

fn fiber_float32_decimal_valid(value: const u8[:]) -> bool {
    var index = 0;
    if value[index] == '+' || value[index] == '-' { index++; }
    var exponent_at = -1;
    for offset in index..value.len { if value[offset] == 'e' { exponent_at = offset; break; } }
    let mantissa_end = if exponent_at >= 0 { exponent_at } else { value.len };
    var digits: u8[>..] = [];
    var digits_before_decimal = 0;
    var decimal_seen = false;
    for offset in index..mantissa_end {
        if value[offset] == '.' { decimal_seen = true; }
        else { digits.push(value[offset]); if !decimal_seen { digits_before_decimal++; } }
    }
    if digits.len == 0 { return false; }
    var explicit_exponent: i64 = 0;
    if exponent_at >= 0 {
        var exponent_start = exponent_at + 1;
        var negative_exponent = false;
        if exponent_start < value.len && (value[exponent_start] == '+' || value[exponent_start] == '-') { negative_exponent = value[exponent_start] == '-'; exponent_start++; }
        let parsed_exponent, exponent_ok = parse_int(value[exponent_start..]);
        if !exponent_ok { return false; }
        explicit_exponent = if negative_exponent { -parsed_exponent } else { parsed_exponent };
    }
    var first_nonzero = 0;
    while first_nonzero < digits.len && digits[first_nonzero] == '0' { first_nonzero++; }
    if first_nonzero == digits.len { return true; }
    let decimal_exponent = explicit_exponent + digits_before_decimal - first_nonzero - 1;
    if decimal_exponent > 38 { return false; }
    if decimal_exponent < 38 { return true; }
    return fiber_float_significant_compare(value, "340282356779733661637539395458142568448") < 0;
}

fn fiber_float32_hex_below_overflow(value: const u8[:], prefix_at: i64, mantissa_end: i64, first_nonzero: i64, leading_power: i64) -> bool {
    var digit_position = 0;
    var started = false;
    var fraction_bit = 1;
    for index in prefix_at + 2..mantissa_end {
        let digit = fiber_float_hex_digit_value(value[index]);
        if digit < 0 { continue; }
        if !started && digit_position == first_nonzero {
            started = true;
            var bit = leading_power;
            while bit > 0 {
                bit--;
                let actual = (digit >> bit) & 1;
                let expected = if fraction_bit <= 24 { 1 } else { 0 };
                if actual < expected { return true; }
                if actual > expected { return false; }
                fraction_bit++;
            }
        } else if started {
            var bit = 4;
            while bit > 0 {
                bit--;
                let actual = (digit >> bit) & 1;
                let expected = if fraction_bit <= 24 { 1 } else { 0 };
                if actual < expected { return true; }
                if actual > expected { return false; }
                fraction_bit++;
            }
        }
        digit_position++;
    }
    return fraction_bit <= 24;
}

fn fiber_float32_hex_valid(value: const u8[:], prefix_at: i64) -> bool {
    if prefix_at + 2 >= value.len || value[prefix_at] != '0' || (value[prefix_at + 1] != 'x' && value[prefix_at + 1] != 'X') { return false; }
    var index = prefix_at + 2;
    if index < value.len && value[index] == '_' { index++; if index >= value.len || fiber_float_hex_digit_value(value[index]) < 0 { return false; } }
    var digits_before_decimal = 0;
    var digit_count = 0;
    var first_nonzero = -1;
    var leading_digit = 0;
    var decimal_seen = false;
    var previous_digit = false;
    while index < value.len {
        let digit = fiber_float_hex_digit_value(value[index]);
        if digit >= 0 {
            if !decimal_seen { digits_before_decimal++; }
            if digit != 0 && first_nonzero < 0 { first_nonzero = digit_count; leading_digit = digit; }
            digit_count++;
            previous_digit = true;
            index++;
        } else if value[index] == '_' {
            if !previous_digit || index + 1 >= value.len || fiber_float_hex_digit_value(value[index + 1]) < 0 { return false; }
            previous_digit = false;
            index++;
        } else if value[index] == '.' && !decimal_seen {
            decimal_seen = true;
            previous_digit = false;
            index++;
        } else if value[index] == 'p' || value[index] == 'P' { break; }
        else { return false; }
    }
    if digit_count == 0 || index >= value.len || (value[index] != 'p' && value[index] != 'P') { return false; }
    let mantissa_end = index;
    index++;
    var negative_exponent = false;
    if index < value.len && (value[index] == '+' || value[index] == '-') { negative_exponent = value[index] == '-'; index++; }
    var exponent_digits: u8[>..] = [];
    var previous_exponent_digit = false;
    while index < value.len {
        let byte = value[index];
        if byte >= '0' && byte <= '9' { exponent_digits.push(byte); previous_exponent_digit = true; index++; }
        else if byte == '_' {
            if !previous_exponent_digit || index + 1 >= value.len || value[index + 1] < '0' || value[index + 1] > '9' { return false; }
            previous_exponent_digit = false;
            index++;
        } else { return false; }
    }
    if exponent_digits.len == 0 { return false; }
    let parsed_exponent, exponent_ok = parse_int(exponent_digits);
    if !exponent_ok { return false; }
    if first_nonzero < 0 { return true; }
    let leading_power = if leading_digit >= 8 { 3 } else if leading_digit >= 4 { 2 } else if leading_digit >= 2 { 1 } else { 0 };
    let binary_exponent = (if negative_exponent { -parsed_exponent } else { parsed_exponent }) + 4 * (digits_before_decimal - first_nonzero - 1) + leading_power;
    if binary_exponent > 127 { return false; }
    if binary_exponent < 127 { return true; }
    return fiber_float32_hex_below_overflow(value, prefix_at, mantissa_end, first_nonzero, leading_power);
}

fn fiber_float32_valid(value: const u8[:]) -> bool {
    var unsigned_value = value;
    var has_sign = false;
    if value.len > 0 && (value[0] == '+' || value[0] == '-') { unsigned_value = value[1..]; has_sign = true; }
    let special = S::ToLower(unsigned_value);
    if special == "nan" { return !has_sign; }
    if special == "inf" || special == "infinity" { return true; }
    var prefix_at = 0;
    if value.len > 0 && (value[0] == '+' || value[0] == '-') { prefix_at = 1; }
    if prefix_at + 1 < value.len && value[prefix_at] == '0' && (value[prefix_at + 1] == 'x' || value[prefix_at + 1] == 'X') { return fiber_float32_hex_valid(value, prefix_at); }
    var normalized: u8[>..] = [];
    if !fiber_float_decimal_normalize(value, normalized) { return false; }
    return fiber_float32_decimal_valid(normalized);
}

// RouteFloat32ConstraintMatches follows strconv.ParseFloat(value, 32), as used by Fiber's float route constraint.
fn RouteFloat32ConstraintMatches(value: const u8[:]) -> bool {
    return fiber_float32_valid(value);
}

fn fiber_constraint_named_matches(value: const u8[:], name: const u8[:], data: const u8[:], has_data: bool, regexes: FiberRouteRegex[:]) -> bool {
    if name == "int" {
        let _, valid = parse_int(value);
        return valid;
    }
    if name == "bool" {
        let _, valid = parse_bool_value(value);
        return valid;
    }
    if name == "guid" { return fiber_guid_valid(value); }
    if name == "alpha" { return fiber_alpha_valid(value); }
    if name == "float" { return fiber_float32_valid(value); }
    if name == "minLen" || name == "minlen" || name == "maxLen" || name == "maxlen" || name == "len" {
        if !has_data { return false; }
        let bound, has_bound, _ = fiber_constraint_integer_argument(data, 0);
        if !has_bound { return false; }
        if name == "minLen" || name == "minlen" { return value.len >= bound; }
        if name == "maxLen" || name == "maxlen" { return value.len <= bound; }
        return value.len == bound;
    }
    if name == "betweenLen" || name == "betweenlen" || name == "range" {
        if !has_data { return false; }
        let lower, has_lower, _ = fiber_constraint_integer_argument(data, 0);
        let upper, has_upper, _ = fiber_constraint_integer_argument(data, 1);
        if !has_lower || !has_upper { return false; }
        if name == "betweenLen" || name == "betweenlen" {
            return value.len >= lower && value.len <= upper;
        }
        let numeric, numeric_ok = parse_int(value);
        return numeric_ok && numeric >= lower && numeric <= upper;
    }
    if name == "min" || name == "max" {
        if !has_data { return false; }
        let bound, has_bound, _ = fiber_constraint_integer_argument(data, 0);
        let numeric, numeric_ok = parse_int(value);
        if !has_bound || !numeric_ok { return false; }
        return if name == "min" { numeric >= bound } else { numeric <= bound };
    }
    if name == "datetime" { return RouteDateTimeConstraintMatches(data, value); }
    if name == "regex" { return fiber_regex_matches(regexes, data, value); }
    // Fiber treats unrecognized constraint names as noConstraint.
    return true;
}

fn fiber_constraints_match(value: const u8[:], constraints: const u8[:], regexes: FiberRouteRegex[:]) -> bool {
    var start = 0;
    while start <= constraints.len {
        let separator = fiber_find_next_non_escaped_delimiter(constraints, start, ';');
        let end = if separator < 0 { constraints.len } else { separator };
        if !fiber_constraint_piece_matches(value, constraints[start..end], regexes) { return false; }
        if separator < 0 { break; }
        start = end + 1;
    }
    return true;
}

fn fiber_route_params_match_constraints(pattern: const u8[:], params: const http::Param[:], regexes: FiberRouteRegex[:]) -> bool {
    var start = if pattern.len > 0 && pattern[0] == '/' { 1 } else { 0 };
    while start < pattern.len {
        var end = start;
        while end < pattern.len && pattern[end] != '/' { end++; }
        let segment = pattern[start..end];
        var param_at = fiber_route_param_start(segment, 0);
        while param_at >= 0 {
            let name_end = fiber_route_param_name_end(segment, param_at);
            let constraints = fiber_route_param_constraint(segment, param_at);
            if constraints.len > 0 {
                let name = segment[param_at + 1..name_end];
                let optional = fiber_route_param_optional(segment, param_at);
                var found = false;
                for param in params {
                    if fiber_param_name_equal(param.name, name) {
                        found = true;
                        if !(optional && param.value.len == 0) && !fiber_constraints_match(param.value, constraints, regexes) { return false; }
                        break;
                    }
                }
                if !found && !optional { return false; }
            }
            param_at = fiber_route_param_start(segment, name_end);
        }
        if end == pattern.len { break; }
        start = end + 1;
    }
    return true;
}

fn fiber_route_path(path: const u8[:]) -> u8[>..] {
    if path.len == 0 { return "/"; }
    var end = path.len;
    while end > 1 && path[end - 1] == '/' { end--; }
    var folded: u8[>..] = [];
    if path[0] != '/' { folded.push('/'); }
    for index in end {
        let byte = path[index];
        folded.push(if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte });
    }
    return folded;
}

// Fiber's getGroupPath inserts a separator before paths without a leading
// slash. The app then normalizes the final registered route to start with '/'.
fn fiber_group_route_path(prefix: const u8[:], path: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    if path.len == 0 {
        var prefix_end = prefix.len;
        while prefix_end > 0 && prefix[prefix_end - 1] == '/' { prefix_end--; }
        if prefix_end == 0 { output.push('/'); }
        else {
            if prefix[0] != '/' { output.push('/'); }
            output.append(prefix[0..prefix_end]);
        }
    } else {
        var prefix_end = prefix.len;
        while prefix_end > 0 && prefix[prefix_end - 1] == '/' { prefix_end--; }
        if prefix_end > 0 {
            if prefix[0] != '/' { output.push('/'); }
            output.append(prefix[0..prefix_end]);
        }
        if path[0] != '/' { output.push('/'); }
        output.append(path);
    }
    return output;
}

fn fiber_http_route_pattern(pattern: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    var start = if pattern.len > 0 && pattern[0] == '/' { 1 } else { 0 };
    while start < pattern.len {
        var end = start;
        while end < pattern.len && pattern[end] != '/' { end++; }
        let segment = pattern[start..end];
        output.push('/');
        if segment == "+" { output.push('*'); }
        else { output.append(fiber_route_segment_without_constraint(segment)); }
        if end == pattern.len { break; }
        start = end + 1;
    }
    if output.len == 0 { output.push('/'); }
    return output;
}

fn fiber_optional_route_segments(pattern: const u8[:]) -> i64 {
    var count = 0;
    var start = 0;
    while start < pattern.len {
        if pattern[start] != '/' { start += 1; continue; }
        start++;
        var end = start;
        while end < pattern.len && pattern[end] != '/' { end++; }
        if end > start + 2 && pattern[start] == ':' && pattern[end - 1] == '?' { count++; }
        start = end;
    }
    return count;
}

fn fiber_trailing_optional_route_segments(pattern: const u8[:]) -> i64 {
    var count = 0;
    var start = 0;
    while start < pattern.len {
        if pattern[start] != '/' { start++; continue; }
        start++;
        var end = start;
        while end < pattern.len && pattern[end] != '/' { end++; }
        let optional = end > start + 2 && pattern[start] == ':' && pattern[end - 1] == '?';
        if optional { count++; } else { count = 0; }
        start = end;
    }
    return count;
}

fn fiber_route_pattern_variant(pattern: const u8[:], optional_count: i64, omitted_suffix: i64) -> u8[>..] {
    var output: u8[>..] = [];
    var start = 0;
    var optional_index = 0;
    while start < pattern.len {
        if pattern[start] != '/' { start++; continue; }
        start++;
        var end = start;
        while end < pattern.len && pattern[end] != '/' { end++; }
        let segment = pattern[start..end];
        if segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?' {
            if optional_index < optional_count - omitted_suffix {
                output.push('/');
                output.append(segment[0..segment.len - 1]);
            }
            optional_index++;
        } else {
            output.push('/');
            output.append(segment);
        }
        start = end;
    }
    if output.len == 0 { output.push('/'); }
    return output;
}

fn fiber_optional_route_path(
    path: const u8[:], pattern: const u8[:], optional_count: i64, omitted_suffix: i64,
) -> u8[>..] {
    var path_end = path.len;
    while path_end > 1 && path[path_end - 1] == '/' { path_end--; }
    var output: u8[>..] = [];
    var path_at = 0;
    var pattern_at = 0;
    var optional_index = 0;
    while path_at < path_end {
        var pattern_end = pattern_at;
        var has_pattern_segment = false;
        var optional_segment = false;
        while pattern_at < pattern.len {
            if pattern[pattern_at] == '/' { pattern_at++; }
            if pattern_at >= pattern.len { break; }
            pattern_end = pattern_at;
            while pattern_end < pattern.len && pattern[pattern_end] != '/' { pattern_end++; }
            let segment = pattern[pattern_at..pattern_end];
            optional_segment = segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?';
            let skip_optional = optional_segment && optional_index >= optional_count - omitted_suffix;
            if optional_segment { optional_index++; }
            if skip_optional { pattern_at = pattern_end; continue; }
            has_pattern_segment = true;
            break;
        }
        if path[path_at] == '/' { path_at++; }
        var current_path_end = path_at;
        while current_path_end < path_end && path[current_path_end] != '/' { current_path_end++; }
        output.push('/');
        if has_pattern_segment && optional_segment && current_path_end == path_at {
            output.append("__gotro_optional_empty_segment__");
        } else {
            for index in path_at..current_path_end {
                let byte = path[index];
                output.push(if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte });
            }
        }
        path_at = current_path_end;
        if has_pattern_segment { pattern_at = pattern_end; }
    }
    if output.len == 0 { output.push('/'); }
    return output;
}

fn fiber_restore_route_params_inner(
    router:         FiberRouteMatcher&, original_path: const u8[:], pattern: const u8[:],
    optional_count: i64, omitted_suffix: i64, param_count: i64, clear_existing: bool,
) -> bool {
    if clear_existing { router.params.clear(); }
    let normalized_path = fiber_route_path(original_path);
    if pattern.len == 0 { return normalized_path == "/"; }
    var pattern_at = 0;
    var path_at = 0;
    var param_at = 0;
    var optional_index = 0;
    while pattern_at < pattern.len {
        if pattern[pattern_at] == '/' { pattern_at++; }
        var pattern_end = pattern_at;
        while pattern_end < pattern.len && pattern[pattern_end] != '/' { pattern_end++; }
        let segment = pattern[pattern_at..pattern_end];
        let optional = segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?';
        let skip_optional = optional && optional_index >= optional_count - omitted_suffix;
        if optional { optional_index++; }
        if skip_optional {
            pattern_at = pattern_end;
            continue;
        }
        if path_at < original_path.len && original_path[path_at] == '/' { path_at++; }
        var path_end = path_at;
        while path_end < original_path.len && original_path[path_end] != '/' { path_end++; }
        if segment.len > 0 && (segment[0] == '*' || segment[0] == '+') {
            if param_at < param_count {
                let wildcard_name = if segment.len == 1 { segment[0..1] } else { segment[1..] };
                router.params.push(http::Param { name: wildcard_name, value: original_path[path_at..] });
            }
            return true;
        }
        if fiber_route_segment_has_embedded_params(segment) {
            if param_at >= param_count || !fiber_route_embedded_params_match(segment, original_path[path_at..path_end], router) {
                router.params.clear();
                return false;
            }
            // goose-http captures a whole slash-delimited segment once, while
            // Fiber exposes each embedded name as a distinct parameter.
            param_at++;
        } else if segment.len > 0 && segment[0] == ':' && param_at < param_count {
            router.params.push(http::Param { name: fiber_route_segment_param_name(segment), value: original_path[path_at..path_end] });
            param_at++;
        } else if segment.len == 0 || segment[0] != ':' {
            let literal_end = fiber_route_literal_match_at(segment, 0, segment.len, normalized_path, path_at);
            if literal_end != path_end {
                router.params.clear();
                return false;
            }
        }
        pattern_at = pattern_end;
        path_at = path_end;
    }
    var path_end = original_path.len;
    while path_end > 1 && original_path[path_end - 1] == '/' { path_end--; }
    if path_at != path_end { router.params.clear(); return false; }
    return true;
}

fn fiber_restore_route_params(
    router:         FiberRouteMatcher&, original_path: const u8[:], pattern: const u8[:],
    optional_count: i64, omitted_suffix: i64, param_count: i64,
) -> bool {
    return fiber_restore_route_params_inner(router, original_path, pattern, optional_count, omitted_suffix, param_count, true);
}

fn fiber_append_route_params(
    router:         FiberRouteMatcher&, original_path: const u8[:], pattern: const u8[:],
    optional_count: i64, omitted_suffix: i64, param_count: i64,
) -> bool {
    return fiber_restore_route_params_inner(router, original_path, pattern, optional_count, omitted_suffix, param_count, false);
}

fn fiber_try_route(
    router:  FiberRouteMatcher&, original_path: const u8[:], normalized_path: const u8[:], pattern: const u8[:],
    method:  const u8[:], candidate: const u8[:], optional_count: i64, omitted_suffix: i64,
    regexes: FiberRouteRegex[:],
) -> bool {
    var route_check = http::Router {
        method: router.method,
        path:   normalized_path,
        params: [],
        allow:  router.allow,
        bad:    router.bad,
    };
    if http::on(route_check, method, normalized_path) {
        router.allow = route_check.allow;
        let capture_names = RouteParameterNames(candidate);
        if !fiber_restore_route_params(router, original_path, pattern, optional_count, omitted_suffix, A::StringListLen(capture_names)) { return false; }
        var empty_required_wildcard = false;
        for param in router.params {
            if param.name == "+" && param.value.len == 0 { empty_required_wildcard = true; }
        }
        if empty_required_wildcard { router.params.clear(); return false; }
        if !fiber_route_params_match_constraints(pattern, router.params, regexes) { router.params.clear(); return false; }
        return true;
    }
    router.allow = route_check.allow;
    return false;
}

fn fiber_match_route_part(
    router: FiberRouteMatcher&, original_path: const u8[:], normalized_path: const u8[:], pattern: const u8[:],
    method: const u8[:], regexes: FiberRouteRegex[:],
) -> bool, i64, i64 {
    let normalized_pattern = fiber_route_path(pattern);
    let http_pattern = fiber_http_route_pattern(normalized_pattern);
    let optional_count = fiber_optional_route_segments(normalized_pattern);
    if optional_count == 0 {
        let matched = fiber_try_route(router, original_path, normalized_path, pattern, method, http_pattern, 0, 0, regexes);
        if !matched { router.params.clear(); }
        return matched, 0, router.params.len;
    }
    let trailing_optional_count = fiber_trailing_optional_route_segments(normalized_pattern);
    for omitted_suffix in trailing_optional_count + 1 {
        let candidate = fiber_route_pattern_variant(http_pattern, optional_count, omitted_suffix);
        let candidate_path = fiber_optional_route_path(normalized_path, normalized_pattern, optional_count, omitted_suffix);
        if fiber_try_route(router, original_path, candidate_path, pattern, method, candidate, optional_count, omitted_suffix, regexes) { return true, omitted_suffix, router.params.len; }
    }
    router.params.clear();
    return false, 0, 0;
}

// Fiber allows a wildcard between fixed literals inside one route segment,
// such as /foo*bar. goose-http recognizes segment-leading wildcards, so match
// this narrow literal form here and keep its captured bytes from the request.
fn fiber_inline_wildcard_match(
    router: FiberRouteMatcher&, original_path: const u8[:], normalized_pattern: const u8[:], method: const u8[:],
) -> i64 {
    var wildcard_at = -1;
    var segment_start = 0;
    var pattern_at = 0;
    while pattern_at < normalized_pattern.len {
        let byte = normalized_pattern[pattern_at];
        if byte == '/' { segment_start = pattern_at + 1; pattern_at++; continue; }
        if byte == '\\' { pattern_at += 2; continue; }
        if byte == ':' { return -1; }
        if byte == '*' || byte == '+' {
            if wildcard_at >= 0 || pattern_at == segment_start { return -1; }
            wildcard_at = pattern_at;
        }
        pattern_at++;
    }
    if wildcard_at < 0 || wildcard_at + 1 >= normalized_pattern.len { return -1; }

    let prefix_pattern = normalized_pattern[..wildcard_at];
    let suffix_pattern = normalized_pattern[wildcard_at + 1..];
    let normalized_path = fiber_route_path(original_path);
    let prefix_end = fiber_route_literal_match_at(prefix_pattern, 0, prefix_pattern.len, normalized_path, 0);
    if prefix_end < 0 { return 0; }

    var split_at = normalized_path.len;
    while split_at >= prefix_end {
        let wildcard_is_nonempty = normalized_pattern[wildcard_at] != '+' || split_at > prefix_end;
        if wildcard_is_nonempty
            && fiber_route_literal_match_at(suffix_pattern, 0, suffix_pattern.len, normalized_path, split_at) == normalized_path.len {
            var route_check = http::Router {
                method: router.method, path: normalized_path, params: [], allow: router.allow, bad: router.bad,
            };
            if !http::on(route_check, method, normalized_path) {
                router.allow = route_check.allow;
                router.params.clear();
                return 0;
            }
            router.allow = route_check.allow;
            router.params.clear();
            let wildcard_name: const u8[:] = if normalized_pattern[wildcard_at] == '*' { "*" } else { "+" };
            router.params.push(http::Param {
                name:  wildcard_name,
                value: original_path[prefix_end..split_at],
            });
            return 1;
        }
        if split_at == prefix_end { break; }
        split_at--;
    }
    return 0;
}

fn fiber_next_unescaped_wildcard(pattern: const u8[:], from: i64) -> i64 {
    var index = from;
    var param_at = fiber_route_param_start(pattern, from);
    while index < pattern.len {
        if pattern[index] == '\\' { index += 2; continue; }
        if index == param_at {
            index = fiber_multiple_wildcard_skip_param(pattern, param_at);
            param_at = fiber_route_param_start(pattern, index);
            continue;
        }
        if pattern[index] == '*' || pattern[index] == '+' { return index; }
        index++;
    }
    return -1;
}

fn fiber_route_original_path_shift(path: const u8[:]) -> i64 {
    return if path.len > 0 && path[0] == '/' { 0 } else { 1 };
}

// Match a route fragment between greedy wildcards. Ordinary Fiber parameters
// stay within one path segment, use the first following literal as their
// delimiter, and retain slices into the original request path.
struct FiberRouteCapturePosition {
    name_start:      i64,
    name_end:        i64,
    value_start:     i64,
    value_end:       i64,
    wildcard_marker: u8,
    wildcard_index:  i64,
}

struct FiberRouteCaptureState {
    items: FiberRouteCapturePosition[..30],
}

fn fiber_multiple_wildcard_part_match(
    captures:       FiberRouteCaptureState&, original_path: const u8[:], normalized_path: const u8[:],
    source_pattern: const u8[:], pattern: const u8[:], pattern_shift: i64,
    pattern_start:  i64, pattern_end: i64, path_start: i64, path_end: i64, regexes: FiberRouteRegex[:],
) -> bool {
    if path_start < 0 || path_end < path_start || path_end > normalized_path.len { return false; }
    let path_fragment = normalized_path[path_start..path_end];
    var pattern_at = pattern_start;
    var path_at = 0;
    while pattern_at < pattern_end {
        let param_relative = fiber_route_param_start(pattern[pattern_at..pattern_end], 0);
        if param_relative < 0 {
            let after_literal = fiber_route_literal_match_at(pattern, pattern_at, pattern_end, path_fragment, path_at);
            return after_literal >= 0 && after_literal == path_fragment.len;
        }
        let param_at = pattern_at + param_relative;
        if param_at > pattern_at {
            let after_literal = fiber_route_literal_match_at(pattern, pattern_at, param_at, path_fragment, path_at);
            if after_literal < 0 { return false; }
            path_at = after_literal;
            pattern_at = param_at;
        }

        let name_end = fiber_route_param_name_end(pattern, param_at);
        if name_end <= param_at + 1 { return false; }
        var token_end = name_end;
        if token_end < pattern_end && pattern[token_end] == '<' {
            let constraint_end = fiber_find_next_non_escaped_delimiter(pattern, token_end + 1, '>');
            if constraint_end < 0 || constraint_end >= pattern_end { return false; }
            token_end = constraint_end + 1;
        }
        let optional = token_end < pattern_end && pattern[token_end] == '?';
        if optional { token_end++; }
        let next_param_relative = if token_end < pattern_end
            { fiber_route_param_start(pattern[token_end..pattern_end], 0) }
            else { -1 };
        let delimiter_end = if next_param_relative < 0 { pattern_end } else { token_end + next_param_relative };
        var value_end = path_fragment.len;
        if delimiter_end > token_end {
            value_end = fiber_route_find_literal(pattern, token_end, delimiter_end, path_fragment, path_at);
            if value_end < path_at || value_end > path_fragment.len { return false; }
            if find(path_fragment[path_at..value_end], "/") >= 0 { return false; }
        } else if next_param_relative >= 0 {
            if path_at < path_fragment.len { value_end = path_at + 1; }
            else if optional { value_end = path_at; }
            else { return false; }
        } else {
            let slash_at = find(path_fragment[path_at..], "/");
            value_end = if slash_at < 0 { path_fragment.len } else { path_at + slash_at };
        }
        if value_end == path_at && !optional { return false; }
        let source_param_at = param_at - pattern_shift;
        let source_name_end = source_param_at + (name_end - param_at);
        let source_value_at = path_start + path_at - fiber_route_original_path_shift(original_path);
        let source_value_end = source_value_at + (value_end - path_at);
        if source_param_at < 0 || source_name_end > source_pattern.len || source_value_at < 0 || source_value_end > original_path.len { return false; }
        let value = original_path[source_value_at..source_value_end];
        let constraints = fiber_route_param_constraint(source_pattern[source_param_at..], 0);
        if !(optional && value.len == 0) && !fiber_constraints_match(value, constraints, regexes) { return false; }
        captures.items.push(FiberRouteCapturePosition {
            name_start:      source_param_at + 1,
            name_end:        source_name_end,
            value_start:     source_value_at,
            value_end:       source_value_end,
            wildcard_marker: 0,
            wildcard_index:  0,
        });
        path_at = value_end;
        pattern_at = token_end;
    }
    return path_at == path_fragment.len;
}

recursive fn fiber_multiple_wildcard_match_at(
    captures: FiberRouteCaptureState&, original_path: const u8[:], normalized_path: const u8[:],
    pattern:  const u8[:], pattern_at: i64, path_at: i64,
) -> bool {
    let wildcard_at = fiber_next_unescaped_wildcard(pattern, pattern_at);
    if wildcard_at < 0 {
        return fiber_route_literal_match_at(pattern, pattern_at, pattern.len, normalized_path, path_at) == normalized_path.len;
    }
    let prefix_end = fiber_route_literal_match_at(pattern, pattern_at, wildcard_at, normalized_path, path_at);
    if prefix_end < 0 { return false; }
    let literal_end = fiber_next_unescaped_wildcard(pattern, wildcard_at + 1);
    let delimiter_end = if literal_end < 0 { pattern.len } else { literal_end };
    var candidate = normalized_path.len;
    while candidate >= prefix_end {
        let wildcard_is_nonempty = pattern[wildcard_at] != '+' || candidate > prefix_end;
        let after_delimiter = fiber_route_literal_match_at(
            pattern, wildcard_at + 1, delimiter_end, normalized_path, candidate,
        );
        if wildcard_is_nonempty && after_delimiter >= 0 {
            let original_param_count = captures.items.len;
            let marker = pattern[wildcard_at];
            let name_index = fiber_wildcard_name_index(pattern, wildcard_at, marker);
            let source_offset = fiber_route_original_path_shift(original_path);
            let source_start = prefix_end - source_offset;
            let source_end = candidate - source_offset;
            if source_start < 0 || source_end > original_path.len { return false; }
            captures.items.push(FiberRouteCapturePosition {
                name_start:      -1,
                name_end:        -1,
                value_start:     source_start,
                value_end:       source_end,
                wildcard_marker: marker,
                wildcard_index:  name_index,
            });
            if fiber_multiple_wildcard_match_at(
                captures, original_path, normalized_path, pattern, delimiter_end, after_delimiter,
            ) { return true; }
            captures.items.resize(original_param_count, FiberRouteCapturePosition {
                name_start:      0, name_end: 0, value_start: 0, value_end: 0,
                wildcard_marker: 0, wildcard_index: 0,
            });
        }
        if candidate == prefix_end { break; }
        candidate--;
    }
    return false;
}

// Match wildcard captures through the last wildcard at an exact path offset.
// The dynamic route suffix is validated separately by the outer matcher so
// route parameter slices remain tied to the caller's full pattern lifetime.
recursive fn fiber_multiple_wildcard_prefix_match_at(
    captures:       FiberRouteCaptureState&, original_path: const u8[:], normalized_path: const u8[:],
    source_pattern: const u8[:], pattern: const u8[:], pattern_shift: i64,
    pattern_at:     i64, path_at: i64, final_candidate: i64, regexes: FiberRouteRegex[:],
) -> bool {
    let wildcard_at = fiber_next_unescaped_wildcard(pattern, pattern_at);
    if wildcard_at < 0 {
        return fiber_multiple_wildcard_part_match(
            captures, original_path, normalized_path, source_pattern, pattern, pattern_shift,
            pattern_at, pattern.len, path_at, final_candidate, regexes,
        );
    }
    var prefix_end = path_at;
    while prefix_end <= final_candidate {
        let prefix_param_count = captures.items.len;
        if fiber_multiple_wildcard_part_match(
            captures, original_path, normalized_path, source_pattern, pattern, pattern_shift,
            pattern_at, wildcard_at, path_at, prefix_end, regexes,
        ) {
            if wildcard_at == pattern.len - 1 {
                let wildcard_is_nonempty = pattern[wildcard_at] != '+' || final_candidate > prefix_end;
                if wildcard_is_nonempty {
                    let source_offset = fiber_route_original_path_shift(original_path);
                    let source_start = prefix_end - source_offset;
                    let source_end = final_candidate - source_offset;
                    if source_start >= 0 && source_end <= original_path.len {
                        let marker = pattern[wildcard_at];
                        let name_index = fiber_wildcard_name_index(pattern, wildcard_at, marker);
                        captures.items.push(FiberRouteCapturePosition {
                            name_start:      -1,
                            name_end:        -1,
                            value_start:     source_start,
                            value_end:       source_end,
                            wildcard_marker: marker,
                            wildcard_index:  name_index,
                        });
                        return true;
                    }
                }
            } else {
                var candidate = final_candidate;
                while candidate >= prefix_end {
                    let wildcard_is_nonempty = pattern[wildcard_at] != '+' || candidate > prefix_end;
                    if wildcard_is_nonempty {
                        let source_offset = fiber_route_original_path_shift(original_path);
                        let source_start = prefix_end - source_offset;
                        let source_end = candidate - source_offset;
                        if source_start >= 0 && source_end <= original_path.len {
                            let marker = pattern[wildcard_at];
                            let name_index = fiber_wildcard_name_index(pattern, wildcard_at, marker);
                            let original_param_count = captures.items.len;
                            captures.items.push(FiberRouteCapturePosition {
                                name_start:      -1,
                                name_end:        -1,
                                value_start:     source_start,
                                value_end:       source_end,
                                wildcard_marker: marker,
                                wildcard_index:  name_index,
                            });
                            if fiber_multiple_wildcard_prefix_match_at(
                                captures, original_path, normalized_path, source_pattern, pattern, pattern_shift,
                                wildcard_at + 1, candidate, final_candidate, regexes,
                            ) { return true; }
                            captures.items.resize(original_param_count, FiberRouteCapturePosition {
                                name_start:      0, name_end: 0, value_start: 0, value_end: 0,
                                wildcard_marker: 0, wildcard_index: 0,
                            });
                        }
                    }
                    if candidate == prefix_end { break; }
                    candidate--;
                }
            }
        }
        captures.items.resize(prefix_param_count, FiberRouteCapturePosition {
            name_start:      0, name_end: 0, value_start: 0, value_end: 0,
            wildcard_marker: 0, wildcard_index: 0,
        });
        prefix_end++;
    }
    return false;
}

fn fiber_multiple_wildcard_dynamic_suffix_match(
    router: FiberRouteMatcher&, original_path: const u8[:], original_pattern: const u8[:], normalized_pattern: const u8[:],
    method: const u8[:], regexes: FiberRouteRegex[:], last_wildcard: i64,
) -> bool {
    let prefix_pattern = normalized_pattern[..last_wildcard + 1];
    let pattern_shift = if original_pattern.len > 0 && original_pattern[0] != '/' { 1 } else { 0 };
    let raw_last_wildcard = last_wildcard - pattern_shift;
    if raw_last_wildcard < 0 || raw_last_wildcard >= original_pattern.len { router.params.clear(); return false; }
    let raw_suffix_pattern = original_pattern[raw_last_wildcard + 1..];
    let normalized_suffix_pattern = fiber_route_path(raw_suffix_pattern);
    let suffix_param_at = fiber_route_param_start(normalized_suffix_pattern, 0);
    var suffix_literal_end = if suffix_param_at < 0 { normalized_suffix_pattern.len } else { suffix_param_at };
    if suffix_param_at >= 0 && fiber_route_param_optional(normalized_suffix_pattern, suffix_param_at)
        && suffix_literal_end > 0 && normalized_suffix_pattern[suffix_literal_end - 1] == '/' {
        suffix_literal_end--;
    }
    let normalized_path = fiber_route_path(original_path);
    var candidate = normalized_path.len;
    while candidate >= 0 {
        if fiber_route_literal_match_at(normalized_suffix_pattern, 0, suffix_literal_end, normalized_path, candidate) >= 0 {
            let source_candidate = candidate - fiber_route_original_path_shift(original_path);
            if source_candidate >= 0 {
                var suffix_router = FiberRouteMatcher {
                    method: router.method, path: normalized_path[candidate..], allow: router.allow, bad: router.bad, params: [],
                };
                let suffix_matched, omitted_suffix, param_count = fiber_match_route_part(
                    suffix_router, original_path[source_candidate..], normalized_path[candidate..], raw_suffix_pattern, method, regexes,
                );
                if suffix_matched {
                    router.params.clear();
                    var capture_state = FiberRouteCaptureState { items: [] };
                    if fiber_multiple_wildcard_prefix_match_at(
                        capture_state, original_path, normalized_path, original_pattern, prefix_pattern, pattern_shift,
                        0, 0, candidate, regexes,
                    ) {
                        for capture in capture_state.items {
                            let capture_name = if capture.wildcard_marker == 0
                                { original_pattern[capture.name_start..capture.name_end] }
                                else { fiber_numbered_wildcard_name(capture.wildcard_marker, capture.wildcard_index) };
                            router.params.push(http::Param {
                                name:  capture_name,
                                value: original_path[capture.value_start..capture.value_end],
                            });
                        }
                        let suffix_optional_count = fiber_optional_route_segments(normalized_suffix_pattern);
                        if fiber_append_route_params(
                            router, original_path[source_candidate..], raw_suffix_pattern, suffix_optional_count, omitted_suffix, param_count,
                        ) {
                            router.allow = suffix_router.allow;
                            return true;
                        }
                    }
                }
            }
        }
        if candidate == 0 { break; }
        candidate--;
    }
    router.params.clear();
    return false;
}

// Fiber's wildcard parser allows several greedy captures in one route. Try
// candidate delimiters from right to left and backtrack when the remaining
// literals and captures cannot match, preserving Fiber's greedy ordering.
fn fiber_multiple_wildcard_match(
    router: FiberRouteMatcher&, original_path: const u8[:], original_pattern: const u8[:], normalized_pattern: const u8[:],
    method: const u8[:], regexes: FiberRouteRegex[:],
) -> i64 {
    let wildcard_count = fiber_multiple_wildcard_count(normalized_pattern);
    if wildcard_count <= 1 { return -1; }
    if wildcard_count > 30 { router.params.clear(); return 0; }
    let last_wildcard = fiber_multiple_wildcard_last_at(normalized_pattern);
    let dynamic_param = fiber_route_param_start(normalized_pattern, 0);
    let route_parameter_names = RouteParameterNames(normalized_pattern);
    if A::StringListLen(route_parameter_names) > 30 { router.params.clear(); return 0; }
    let normalized_path = fiber_route_path(original_path);
    router.params.clear();
    if dynamic_param >= 0 {
        if !fiber_multiple_wildcard_dynamic_suffix_match(
            router, original_path, original_pattern, normalized_pattern, method, regexes, last_wildcard,
        ) {
            router.params.clear();
            return 0;
        }
    } else {
        var capture_state = FiberRouteCaptureState { items: [] };
        if !fiber_multiple_wildcard_match_at(capture_state, original_path, normalized_path, normalized_pattern, 0, 0) {
            router.params.clear();
            return 0;
        }
        for capture in capture_state.items {
            let capture_name = fiber_numbered_wildcard_name(capture.wildcard_marker, capture.wildcard_index);
            router.params.push(http::Param {
                name:  capture_name,
                value: original_path[capture.value_start..capture.value_end],
            });
        }
    }
    var route_check = http::Router {
        method: router.method, path: normalized_path, params: [], allow: router.allow, bad: router.bad,
    };
    if !http::on(route_check, method, normalized_path) {
        router.allow = route_check.allow;
        router.params.clear();
        return 0;
    }
    router.allow = route_check.allow;
    return 1;
}

// Fiber's greedy wildcard may be followed by route parameters and constraints.
// Split at candidate path boundaries from right to left, matching the prefix
// through its terminal wildcard and the suffix through the regular route parser.
fn fiber_wildcard_suffix_match(
    router: FiberRouteMatcher&, original_path: const u8[:], pattern: const u8[:], normalized_pattern: const u8[:],
    method: const u8[:], regexes: FiberRouteRegex[:],
) -> i64 {
    var wildcard_end = -1;
    var inline_wildcard = false;
    var pattern_at = 0;
    while pattern_at < normalized_pattern.len {
        if normalized_pattern[pattern_at] != '/' { pattern_at++; continue; }
        pattern_at++;
        let segment_start = pattern_at;
        while pattern_at < normalized_pattern.len && normalized_pattern[pattern_at] != '/' { pattern_at++; }
        let segment = normalized_pattern[segment_start..pattern_at];
        if segment.len > 0 && (segment[0] == '*' || segment[0] == '+') {
            if wildcard_end >= 0 { return -1; }
            if segment[0] == '+' && segment.len > 1 {
                wildcard_end = segment_start + 1;
                inline_wildcard = true;
                break;
            }
            if segment[0] == '*' && segment.len > 1 && segment[1] == '.' {
                wildcard_end = segment_start + 1;
                inline_wildcard = true;
                break;
            }
            if segment[0] == '+' && segment.len != 1 { return -1; }
            wildcard_end = pattern_at;
            break;
        }
    }
    if wildcard_end < 0 || wildcard_end >= normalized_pattern.len { return -1; }
    let pattern_offset = if pattern.len > 0 && pattern[0] == '/' { 0 } else { 1 };
    let raw_wildcard_end = wildcard_end - pattern_offset;
    let suffix_pattern = pattern[raw_wildcard_end..];
    if inline_wildcard {
        var suffix_at = 0;
        while suffix_at < suffix_pattern.len {
            if suffix_pattern[suffix_at] == '\\' { suffix_at += 2; continue; }
            let byte = suffix_pattern[suffix_at];
            if byte == ':' || byte == '*' || byte == '+' || byte == '?' || byte == '<' || byte == '>' { return 0; }
            suffix_at++;
        }
        let normalized_path = fiber_route_path(original_path);
        let prefix_pattern = pattern[..raw_wildcard_end];
        var split_at = normalized_path.len;
        while split_at >= 0 {
            if fiber_route_literal_match_at(suffix_pattern, 0, suffix_pattern.len, normalized_path, split_at) == normalized_path.len {
                let prefix_path = original_path[..split_at];
                let normalized_prefix_path = normalized_path[..split_at];
                var prefix_router = FiberRouteMatcher { method: router.method, path: normalized_prefix_path, allow: router.allow, bad: router.bad, params: [] };
                let prefix_matched, prefix_omitted_suffix, prefix_param_count = fiber_match_route_part(prefix_router, prefix_path, normalized_prefix_path, prefix_pattern, method, regexes);
                if prefix_matched {
                    router.allow = prefix_router.allow;
                    router.params.clear();
                    let prefix_normalized_pattern = fiber_route_path(prefix_pattern);
                    let prefix_optional_count = fiber_optional_route_segments(prefix_normalized_pattern);
                    if !fiber_append_route_params(router, prefix_path, prefix_pattern, prefix_optional_count, prefix_omitted_suffix, prefix_param_count) { router.params.clear(); return 0; }
                    return 1;
                }
            }
            if split_at == 0 { break; }
            split_at--;
        }
        return 0;
    }
    if suffix_pattern.len == 0 || suffix_pattern[0] != '/' { return -1; }
    let normalized_path = fiber_route_path(original_path);
    let prefix_pattern = pattern[..raw_wildcard_end];
    var split_at = normalized_path.len;
    while split_at >= 0 {
        if split_at == normalized_path.len || normalized_path[split_at] == '/' {
            let prefix_path = original_path[..split_at];
            let normalized_prefix_path = normalized_path[..split_at];
            let suffix_path:            const u8[:] = if split_at == normalized_path.len { "/" } else { original_path[split_at..] };
            let normalized_suffix_path: const u8[:] = if split_at == normalized_path.len { "/" } else { normalized_path[split_at..] };
            var prefix_router = FiberRouteMatcher { method: router.method, path: normalized_prefix_path, allow: router.allow, bad: router.bad, params: [] };
            let prefix_matched, prefix_omitted_suffix, prefix_param_count = fiber_match_route_part(prefix_router, prefix_path, normalized_prefix_path, prefix_pattern, method, regexes);
            if prefix_matched {
                var suffix_router = FiberRouteMatcher { method: router.method, path: normalized_suffix_path, allow: prefix_router.allow, bad: router.bad, params: [] };
                let suffix_matched, suffix_omitted_suffix, suffix_param_count = fiber_match_route_part(suffix_router, suffix_path, normalized_suffix_path, suffix_pattern, method, regexes);
                if suffix_matched {
                    router.allow = suffix_router.allow;
                    router.params.clear();
                    let prefix_normalized_pattern = fiber_route_path(prefix_pattern);
                    let prefix_optional_count = fiber_optional_route_segments(prefix_normalized_pattern);
                    let suffix_normalized_pattern = fiber_route_path(suffix_pattern);
                    let suffix_optional_count = fiber_optional_route_segments(suffix_normalized_pattern);
                    if !fiber_append_route_params(router, prefix_path, prefix_pattern, prefix_optional_count, prefix_omitted_suffix, prefix_param_count) { router.params.clear(); return 0; }
                    if !fiber_append_route_params(router, suffix_path, suffix_pattern, suffix_optional_count, suffix_omitted_suffix, suffix_param_count) { router.params.clear(); return 0; }
                    return 1;
                }
            }
        }
        if split_at == 0 { break; }
        split_at--;
    }
    return 0;
}

// FiberRouteOn keeps goose-http's traversal protection and router status
// behavior, while matching Fiber's default ASCII case-insensitive,
// non-strict path settings. Parameter values remain slices of the original
// request target and preserve their case and percent encoding.
fn fiber_route_on_with_regexes(router: FiberRouteMatcher&, request_method: const u8[:], original_path: const u8[:], method: const u8[:], pattern: const u8[:], regexes: FiberRouteRegex[:]) -> bool {
    let normalized_pattern = fiber_route_path(pattern);
    let route_parameter_names = RouteParameterNames(normalized_pattern);
    if A::StringListLen(route_parameter_names) > 30 { router.params.clear(); return false; }
    let http_pattern = fiber_http_route_pattern(normalized_pattern);
    let actual_method = if method == "*" { request_method } else { method };
    let optional_count = fiber_optional_route_segments(normalized_pattern);
    let trailing_optional_count = fiber_trailing_optional_route_segments(normalized_pattern);
    let multiple_wildcard_match = fiber_multiple_wildcard_match(
        router, original_path, pattern, normalized_pattern, actual_method, regexes,
    );
    if multiple_wildcard_match >= 0 {
        if multiple_wildcard_match == 0 { router.params.clear(); }
        return multiple_wildcard_match == 1;
    }
    let inline_wildcard_match = fiber_inline_wildcard_match(router, original_path, normalized_pattern, actual_method);
    if inline_wildcard_match >= 0 {
        if inline_wildcard_match == 0 { router.params.clear(); }
        return inline_wildcard_match == 1;
    }
    let wildcard_suffix_match = fiber_wildcard_suffix_match(router, original_path, pattern, normalized_pattern, actual_method, regexes);
    if wildcard_suffix_match >= 0 {
        if wildcard_suffix_match == 0 { router.params.clear(); }
        return wildcard_suffix_match == 1;
    }
    if optional_count == 0 {
        let normalized_path = fiber_route_path(original_path);
        let matched = fiber_try_route(router, original_path, normalized_path, pattern, actual_method, http_pattern, 0, 0, regexes);
        if !matched { router.params.clear(); }
        return matched;
    }
    for omitted_suffix in trailing_optional_count + 1 {
        let candidate = fiber_route_pattern_variant(http_pattern, optional_count, omitted_suffix);
        let normalized_path = fiber_optional_route_path(original_path, normalized_pattern, optional_count, omitted_suffix);
        if fiber_try_route(router, original_path, normalized_path, pattern, actual_method, candidate, optional_count, omitted_suffix, regexes) { return true; }
    }
    router.params.clear();
    return false;
}

fn fiber_route_matcher_from_http(router: const http::Router&) -> FiberRouteMatcher {
    return FiberRouteMatcher {
        method: router.method,
        path:   router.path,
        allow:  router.allow,
        bad:    router.bad,
        params: [],
    };
}

// The public goose-http adapter retains its fixed-size Router API. Its params
// field receives the first eight captures; W2's higher-level RouteParam APIs
// use the dynamic matcher and can retrieve any of Fiber's 30 captures.
fn FiberRouteOnWithRegexes(router: http::Router&, method: const u8[:], pattern: const u8[:], regexes: FiberRouteRegex[:]) -> bool {
    var matcher = fiber_route_matcher_from_http(router);
    let matched = fiber_route_on_with_regexes(matcher, router.method, router.path, method, pattern, regexes);
    router.allow = matcher.allow;
    router.params.clear();
    for param in matcher.params {
        if router.params.len >= 8 { break; }
        router.params.push(param);
    }
    return matched;
}

fn FiberRouteOn(router: http::Router&, method: const u8[:], pattern: const u8[:]) -> bool {
    var regexes: FiberRouteRegex[>..] = [];
    return FiberRouteOnWithRegexes(router, method, pattern, regexes);
}

fn fiber_param_name_equal(left: const u8[:], right: const u8[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        let a = left[index];
        let b = right[index];
        let lower_a = if a >= 'A' && a <= 'Z' { a + 32 } else { a };
        let lower_b = if b >= 'A' && b <= 'Z' { b + 32 } else { b };
        if lower_a != lower_b { return false; }
    }
    return true;
}

fn fiber_route_param(router: const FiberRouteMatcher&, name: const u8[:]) -> u8[>..] {
    for param in router.params {
        if fiber_param_name_equal(param.name, name) { return str(param.value); }
    }
    return "";
}

// RouteMatches and RouteParam preserve Fiber's default route case and
// trailing-slash behavior while delegating parameter syntax and path safety
// checks to goose-http.
fn RouteMatches(req: const http::Request&, method: const u8[:], path: const u8[:]) -> bool {
    var http_router = http::router(req);
    var router = fiber_route_matcher_from_http(http_router);
    var regexes: FiberRouteRegex[>..] = [];
    return fiber_route_on_with_regexes(router, http_router.method, http_router.path, method, path, regexes);
}

// RouteMatchesCompiled uses regex constraints compiled once by CompileFiberRoute.
fn RouteMatchesCompiled(req: const http::Request&, method: const u8[:], route: CompiledFiberRoute&) -> bool {
    if !route.Valid { return false; }
    var http_router = http::router(req);
    var router = fiber_route_matcher_from_http(http_router);
    return fiber_route_on_with_regexes(router, http_router.method, http_router.path, method, route.Path, route.Regexes);
}

fn RouteParam(req: const http::Request&, method: const u8[:], path: const u8[:], name: const u8[:]) -> u8[>..] {
    var http_router = http::router(req);
    var router = fiber_route_matcher_from_http(http_router);
    var regexes: FiberRouteRegex[>..] = [];
    if fiber_route_on_with_regexes(router, http_router.method, http_router.path, method, path, regexes) { return fiber_route_param(router, name); }
    return "";
}

fn RouteParamCompiled(req: const http::Request&, method: const u8[:], route: CompiledFiberRoute&, name: const u8[:]) -> u8[>..] {
    if !route.Valid { return ""; }
    var http_router = http::router(req);
    var router = fiber_route_matcher_from_http(http_router);
    if fiber_route_on_with_regexes(router, http_router.method, http_router.path, method, route.Path, route.Regexes) { return fiber_route_param(router, name); }
    return "";
}

// RouteParamU64 matches W2's Fiber route generation for path fields ending in
// Id: malformed or missing values become zero, as they do through S::ToU.
fn RouteParamU64(req: const http::Request&, method: const u8[:], path: const u8[:], name: const u8[:]) -> u64 {
    return S::ToU(RouteParam(req, method, path, name));
}

fn RouteParamInt(req: const http::Request&, method: const u8[:], path: const u8[:], name: const u8[:]) -> i64 {
    return X::ToI(RouteParam(req, method, path, name));
}

fn RouteParamBool(req: const http::Request&, method: const u8[:], path: const u8[:], name: const u8[:]) -> bool {
    return X::ToBool(RouteParam(req, method, path, name));
}

// RouteParamJsonObject parses the text returned by RouteParam into caller-owned
// typed JSON storage. Keep the source text alive and unchanged while using the
// tree because JsonTree retains a view of its source.
fn RouteParamJsonObject(source: const u8[:], tree: S::JsonTree&) -> bool {
    if !S::JsonParseTree(tree, source) { return false; }
    return S::JsonTreeKind(S::JsonTreeRoot(tree)) == S::JSON_KIND_OBJECT;
}

// RouteParamJsonMap mirrors W.Context.ParamJsonMap using an owned X::Any map.
// The boolean reports malformed JSON or a non-map, non-null root.
fn RouteParamJsonMap(
    req: const http::Request&, method: const u8[:], path: const u8[:], name: const u8[:],
) -> X::Any, bool {
    return PostsGetJsonMap(RouteParam(req, method, path, name));
}

// RouteParamJsonStrArr ports W.Context.ParamJsonStrArr and owns its decoded
// values in Goose's StringList representation.
fn RouteParamJsonStrArr(
    req: const http::Request&, method: const u8[:], path: const u8[:], name: const u8[:],
) -> A::StringList {
    return S::JsonToStrArr(RouteParam(req, method, path, name));
}

// RequestQuery matches fasthttp.Args.Peek: it returns the first matching value,
// treats '+' as a space, decodes valid percent escapes, and preserves malformed
// percent escapes literally.
fn RequestQuery(req: const http::Request&, name: const u8[:]) -> u8[>..] {
    let query_start = find(req.target, "?");
    if query_start < 0 { return []; }
    let fragment_start = find(req.target, "#");
    if fragment_start >= 0 && fragment_start < query_start { return []; }
    let query_end = if fragment_start < 0 { req.target.len } else { fragment_start };
    let query = req.target[query_start + 1..query_end];

    var cursor = 0;
    while cursor <= query.len {
        let separator_offset = find(query[cursor..], "&");
        let pair_end = if separator_offset < 0 { query.len } else { cursor + separator_offset };
        let pair = query[cursor..pair_end];
        let equals = find(pair, "=");
        let raw_name = if equals < 0 { pair } else { pair[..equals] };
        let raw_value = if equals < 0 { pair[..0] } else { pair[equals + 1..] };
        if (raw_name.len > 0 || raw_value.len > 0) && request_query_decode(raw_name) == name {
            return request_query_decode(raw_value);
        }
        if separator_offset < 0 { break; }
        cursor = pair_end + 1;
    }
    return [];
}

// RequestQueryValues matches fasthttp.Args.PeekMulti: it returns every
// matching value in query order with fasthttp's permissive percent decoding.
fn RequestQueryValues(req: const http::Request&, name: const u8[:]) -> A::StringList {
    var values = A::NewStringList();
    let query_start = find(req.target, "?");
    if query_start < 0 { return values; }
    let fragment_start = find(req.target, "#");
    if fragment_start >= 0 && fragment_start < query_start { return values; }
    let query_end = if fragment_start < 0 { req.target.len } else { fragment_start };
    let query = req.target[query_start + 1..query_end];

    var cursor = 0;
    while cursor <= query.len {
        let separator_offset = find(query[cursor..], "&");
        let pair_end = if separator_offset < 0 { query.len } else { cursor + separator_offset };
        let pair = query[cursor..pair_end];
        let equals = find(pair, "=");
        let raw_name = if equals < 0 { pair } else { pair[..equals] };
        let raw_value = if equals < 0 { pair[..0] } else { pair[equals + 1..] };
        if (raw_name.len > 0 || raw_value.len > 0) && request_query_decode(raw_name) == name {
            A::StringListPush(values, request_query_decode(raw_value));
        }
        if separator_offset < 0 { break; }
        cursor = pair_end + 1;
    }
    return values;
}

// RequestQueryHas matches fasthttp.Args.Has and distinguishes an absent name
// from an argument that is present with an empty value.
fn RequestQueryHas(req: const http::Request&, name: const u8[:]) -> bool {
    let query_start = find(req.target, "?");
    if query_start < 0 { return false; }
    let fragment_start = find(req.target, "#");
    if fragment_start >= 0 && fragment_start < query_start { return false; }
    let query_end = if fragment_start < 0 { req.target.len } else { fragment_start };
    let query = req.target[query_start + 1..query_end];

    var cursor = 0;
    while cursor <= query.len {
        let separator_offset = find(query[cursor..], "&");
        let pair_end = if separator_offset < 0 { query.len } else { cursor + separator_offset };
        let pair = query[cursor..pair_end];
        let equals = find(pair, "=");
        let raw_name = if equals < 0 { pair } else { pair[..equals] };
        let raw_value = if equals < 0 { pair[..0] } else { pair[equals + 1..] };
        if (raw_name.len > 0 || raw_value.len > 0) && request_query_decode(raw_name) == name { return true; }
        if separator_offset < 0 { break; }
        cursor = pair_end + 1;
    }
    return false;
}

// fasthttp's query parser keeps malformed '%' sequences unchanged rather than
// rejecting the whole value, while still decoding valid escapes and '+' spaces.
fn request_query_decode(raw: const u8[:]) -> u8[>..] {
    var decoded: u8[>..] = [];
    var index = 0;
    while index < raw.len {
        if raw[index] == '+' {
            decoded.push(' ');
            index++;
        } else if raw[index] == '%' && index + 2 < raw.len {
            let high = request_query_hex(raw[index + 1]);
            let low = request_query_hex(raw[index + 2]);
            if high >= 0 && low >= 0 {
                decoded.push(((high << 4) | low) as! u8);
                index += 3;
            } else {
                decoded.push('%');
                index++;
            }
        } else {
            decoded.push(raw[index]);
            index++;
        }
    }
    return decoded;
}

fn request_query_hex(byte: u8) -> i64 {
    if byte >= '0' && byte <= '9' { return byte - '0'; }
    if byte >= 'a' && byte <= 'f' { return byte - 'a' + 10; }
    if byte >= 'A' && byte <= 'F' { return byte - 'A' + 10; }
    return -1;
}

fn RequestQueryInt(req: const http::Request&, name: const u8[:]) -> i64 {
    return X::ToI(RequestQuery(req, name));
}

fn RequestQueryFloat(req: const http::Request&, name: const u8[:]) -> f64 {
    return X::ToF(RequestQuery(req, name));
}

// RequestQueryBool matches fasthttp.Args.GetBool's accepted true spellings;
// every other first value, including a missing argument, is false.
fn RequestQueryBool(req: const http::Request&, name: const u8[:]) -> bool {
    return W2Http::ParseFasthttpBoolArg(RequestQuery(req, name));
}

// RequestQueryUint matches fasthttp.Args.GetUint for nonnegative decimal
// integers. It returns -1,false for missing, empty, malformed, or overflowing
// values instead of Go's error value.
fn RequestQueryUint(req: const http::Request&, name: const u8[:]) -> i64, bool {
    return W2Http::ParseFasthttpUintArg(RequestQuery(req, name));
}

// RequestQueryUintOrZero matches fasthttp.Args.GetUintOrZero.
fn RequestQueryUintOrZero(req: const http::Request&, name: const u8[:]) -> i64 {
    let value, ok = RequestQueryUint(req, name);
    if !ok { return 0; }
    return value;
}

// RequestQueryUfloat matches fasthttp.Args.GetUfloat: it accepts Go float
// syntax but rejects missing, malformed, overflowing, and negative values.
fn RequestQueryUfloat(req: const http::Request&, name: const u8[:]) -> f64, bool {
    return W2Http::ParseFasthttpUfloatArg(RequestQuery(req, name));
}

// RequestQueryUfloatOrZero matches fasthttp.Args.GetUfloatOrZero.
fn RequestQueryUfloatOrZero(req: const http::Request&, name: const u8[:]) -> f64 {
    let value, ok = RequestQueryUfloat(req, name);
    if !ok { return 0.0; }
    return value;
}

fn append_cookie_value(field: const u8[:], name: const u8[:], output: u8[>..]&) -> bool {
    var start = 0;
    while start < field.len {
        var end = start;
        while end < field.len && field[end] != ';' { end++; }
        var pair_start = start;
        var pair_end = end;
        while pair_start < pair_end && field[pair_start] == ' ' { pair_start++; }
        while pair_end > pair_start && field[pair_end - 1] == ' ' { pair_end--; }
        let equals = find(field[pair_start..pair_end], "=");
        if equals > 0 {
            let key_end = pair_start + equals;
            var key_stop = key_end;
            while key_stop > pair_start && (field[key_stop - 1] == ' ' || field[key_stop - 1] == '\t') { key_stop--; }
            if field[pair_start..key_stop] == name {
                var value_start = key_end + 1;
                var value_end = pair_end;
                while value_start < value_end && field[value_start] == ' ' { value_start++; }
                while value_end > value_start && field[value_end - 1] == ' ' { value_end--; }
                if value_end - value_start >= 2 && field[value_start] == '"' && field[value_end - 1] == '"' {
                    value_start++;
                    value_end--;
                }
                output.append(field[value_start..value_end]);
                return true;
            }
        }
        if end == field.len { break; }
        start = end + 1;
    }
    return false;
}

// RequestCookie matches fasthttp's named-cookie lookup, including space-only
// trimming and first-duplicate selection.
fn RequestCookie(req: const http::Request&, name: const u8[:]) -> u8[>..], bool {
    var output: u8[>..] = [];
    var found = false;
    let cookie_fields = W2Http::RequestHeaderValues(req, "Cookie");
    for field_index in A::StringListLen(cookie_fields) {
        if !found { found = append_cookie_value(A::StringListAt(cookie_fields, field_index), name, output); }
    }
    return output, found;
}

fn RequestUserAgent(req: const http::Request&) -> u8[>..] {
    let value, _ = W2Http::RequestHeaderFirst(req, "User-Agent");
    return value;
}

// RequestReferer returns the first Referer field, like net/http.Request.Referer.
fn RequestReferer(req: const http::Request&) -> u8[>..] {
    let value, _ = W2Http::RequestHeaderFirst(req, "Referer");
    return value;
}

// RequestHeader returns an owned copy of the first matching header value.
fn RequestHeader(req: const http::Request&, name: const u8[:]) -> u8[>..], bool {
    return W2Http::RequestHeaderFirst(req, name);
}

// RequestHeaders snapshots request headers under lowercase names, like
// W.Context.Headers. Repeated ordinary names keep the last value; empty
// special fields follow fasthttp's replacement rules, and Cookie fields are
// parsed and combined. Values borrow from req except for normalized Cookie,
// Trailer, and unfolded continuation values stored in key_storage. Keep
// key_storage alive while using the map.
fn RequestHeaders(
    req:         const http::Request&,
    key_storage: u8[>..]&,
) -> dictionary<const u8[:], const u8[:]> {
    return W2Http::RequestHeaders(req, key_storage);
}

// RequestHeaderClone returns an owned canonical map of header names to
// ordered string arrays, matching Go's Request.Header.Clone values.
fn RequestHeaderClone(req: const http::Request&) -> X::Any {
    return W2Http::RequestHeaderClone(req);
}

// RequestHeadersCacheInit builds the header snapshot on first access. Values
// stays mutable and later calls preserve caller edits instead of rereading req.
fn RequestHeadersCacheInit(req: const http::Request&, cache: RequestHeadersCache&) {
    if cache.Initialized { return; }
    cache.Values = RequestHeaders(req, cache.KeyStorage);
    cache.Initialized = true;
}

// RequestId preserves Fiber's X-Request-ID when present. Otherwise it creates
// an r-prefixed, 128-bit random ID; unlike the Go middleware's lexid value, it
// is random rather than time-and-counter ordered.
fn RequestId(req: const http::Request&) -> u8[>..] {
    let value, found = RequestHeader(req, "X-Request-ID");
    if found && value.len > 0 { return value; }
    return str("r-", S::RandomCB63(2));
}

// InitRequestIdGenerator sets the same default widths, separator, and identity
// as lexid.Config. Use a distinct identity for each process sharing a store.
fn InitRequestIdGenerator(generator: RequestIdGenerator&, identity: const u8[:] = "~0") {
    generator.LastSecond = 0;
    generator.Counter = 0;
    generator.MinTimeLength = S::EncodeCB63((time_ns() / 1000000000) as! u64, 0).len;
    generator.MinCounterLength = S::EncodeCB63(4294967295, 0).len;
    generator.Separator = "~";
    generator.Identity = str(identity);
}

// NextLexidAt generates lexid's second/counter/identity value for the supplied
// Unix second. The explicit time makes the counter behavior deterministic in
// tests and is useful to callers that already have a request timestamp.
fn NextLexidAt(generator: RequestIdGenerator&, unix_seconds: i64) -> u8[>..] {
    if unix_seconds != generator.LastSecond {
        generator.LastSecond = unix_seconds;
        generator.Counter = 0;
    }
    if generator.Counter == 4294967295 {
        generator.Counter = 0;
    } else {
        generator.Counter += 1;
    }
    return str(
        S::EncodeCB63(unix_seconds as! u64, generator.MinTimeLength),
        generator.Separator,
        S::EncodeCB63(generator.Counter, generator.MinCounterLength),
        generator.Identity,
    );
}

// RequestIdWithGenerator preserves Fiber's inbound request ID and otherwise
// creates Go lexid-compatible output with the caller-owned generator.
fn RequestIdWithGenerator(req: const http::Request&, generator: RequestIdGenerator&) -> u8[>..] {
    let value, found = RequestHeader(req, "X-Request-ID");
    if found && value.len > 0 { return str(value); }
    return str("r-", NextLexidAt(generator, time_ns() / 1000000000));
}

fn request_forwarded_ip(value: const u8[:]) -> u8[>..] {
    let comma = find(value, ",");
    let first = if comma < 0 { value } else { value[0..comma] };
    return str(trim(first));
}

// RequestClientIP accepts the transport peer address from the server adapter.
// Forwarding headers are only honored when the caller explicitly trusts the
// immediate proxy; X-Forwarded-For's first address takes precedence.
fn RequestClientIP(req: const http::Request&, remote_ip: const u8[:], trust_forwarded_headers: bool) -> u8[>..] {
    if trust_forwarded_headers {
        let forwarded, has_forwarded = RequestHeader(req, "X-Forwarded-For");
        if has_forwarded {
            let first = request_forwarded_ip(forwarded);
            if first.len > 0 { return first; }
        }
        let real_ip, has_real_ip = RequestHeader(req, "X-Real-IP");
        if has_real_ip {
            let candidate = request_forwarded_ip(real_ip);
            if candidate.len > 0 { return candidate; }
        }
    }
    if remote_ip.len > 0 { return str(remote_ip); }
    return "0.0.0.0";
}

fn request_content_type_is_json(req: const http::Request&) -> bool {
    let content_type, found = RequestHeader(req, "Content-Type");
    guard found else { return false; }
    let media_type = S::ToLower(trim(content_type));
    let parameters = find(media_type, ";");
    // Fiber accepts vendor JSON types (for example application/problem+json)
    // by checking the normalized media type's json suffix.
    if parameters >= 0 { return ends_with(media_type[..parameters], "json"); }
    return ends_with(media_type, "json");
}

fn request_body_is_json(req: const http::Request&, body: const u8[:]) -> bool {
    return body.len > 0 && ((body[0] == '{') || request_content_type_is_json(req));
}

fn ParseRequestInput(req: const http::Request&, body: const u8[:], input: ParsedRequestInput&) -> bool {
    if input.json_nodes.len > 0 || input.json_decoded.len > 0 { return false; }
    input.body = body;
    input.json_body = request_body_is_json(req, body);
    input.form_body = http::has_type(req, "application/x-www-form-urlencoded");
    input.json_valid = false;
    if input.json_body {
        let root, parse_error = json::parse(body, input.json_nodes, input.json_decoded);
        input.json_valid = root && parse_error.len == 0;
    }
    return !input.json_body || input.json_valid;
}

fn request_json_key_matches(raw: const u8[:], wanted: const u8[:]) -> bool {
    if raw == wanted { return true; }
    if fiber_param_name_equal(raw, wanted) { return true; }
    var has_non_ascii = false;
    for index in raw.len {
        if raw[index] >= 128 { has_non_ascii = true; break; }
    }
    if !has_non_ascii {
        for index in wanted.len {
            if wanted[index] >= 128 { has_non_ascii = true; break; }
        }
    }
    if !has_non_ascii { return false; }
    return S::ToLower(raw) == S::ToLower(wanted);
}

// request_json_member mirrors encoding/json's tagged-field lookup: names are
// matched case-insensitively, and later matching object members replace earlier ones.
fn request_json_member(object: json::Node?, wanted: const u8[:]) -> json::Node? {
    guard object else { return null; }
    match object.val { Obj => {}, _ => { return null; } }
    var found: json::Node? = null;
    json::each(object) { item =>
        if request_json_key_matches(item.key, wanted) { found .= item; }
    };
    return found;
}

fn request_json_scalar_member(object: json::Node?, wanted: const u8[:]) -> json::Node? {
    guard object else { return null; }
    match object.val { Obj => {}, _ => { return null; } }
    var found:      json::Node? = null;
    var found_null: json::Node? = null;
    json::each(object) { item =>
        match item.val {
            Null => { if request_json_key_matches(item.key, wanted) { found_null .= item; } },
            _ => { if request_json_key_matches(item.key, wanted) { found .= item; } },
        }
    };
    if found { return found; }
    return found_null;
}

fn RequestInputString(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> u8[>..] {
    let value, _ = RequestInputStringChecked(req, input, name);
    return value;
}

// RequestInputStringChecked returns false for a malformed JSON body or a
// present non-null JSON value that is not a string. Missing and null body
// values fall back to query input, matching scalar null handling in Go.
fn RequestInputStringChecked(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> u8[>..], bool {
    if input.json_body {
        if !input.json_valid { return [], false; }
        let value = request_json_scalar_member(input.json_nodes[0], name);
        if value && !request_json_value_is_null(value) {
            let text, ok = json::as_string(value);
            if !ok { return [], false; }
            return str(text), true;
        }
    } else if input.form_body {
        var form_value: u8[>..] = [];
        if http::form_value(input.body, name, form_value) { return form_value, true; }
    }

    let raw, found = http::query_of(req.target, name);
    if found {
        var query_value: u8[>..] = [];
        if !http::decode(raw, query_value, true) { return [], false; }
        return query_value, true;
    }
    return [], true;
}

fn RequestInputInt(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> i64, bool {
    if input.json_body && !input.json_valid { return 0, false; }
    if input.json_body && input.json_valid {
        let value = request_json_scalar_member(input.json_nodes[0], name);
        if value && !request_json_value_is_null(value) {
            let number, number_ok = json::as_i64(value);
            if number_ok { return number, true; }
            let text, string_ok = json::as_string(value);
            if string_ok { return S::AsI(text); }
            return 0, false;
        }
    }
    return S::AsI(RequestInputString(req, input, name));
}

fn RequestInputUint(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> u64, bool {
    if input.json_body && !input.json_valid { return 0, false; }
    if input.json_body && input.json_valid {
        let value = request_json_scalar_member(input.json_nodes[0], name);
        if value && !request_json_value_is_null(value) {
            let number, number_ok = json::as_i64(value);
            if number_ok {
                if number < 0 { return 0, false; }
                return number as! u64, true;
            }
            let text, string_ok = json::as_string(value);
            if string_ok { return parse_uint(text, 10); }
            return 0, false;
        }
    }
    let text = RequestInputString(req, input, name);
    return parse_uint(text, 10);
}

fn RequestInputFloat(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> f64, bool {
    if input.json_body && !input.json_valid { return 0.0, false; }
    if input.json_body && input.json_valid {
        let value = request_json_scalar_member(input.json_nodes[0], name);
        if value && !request_json_value_is_null(value) {
            let number, number_ok = json::as_f64(value);
            if number_ok { return number, true; }
            let text, string_ok = json::as_string(value);
            if string_ok { return S::AsF(text); }
            return 0.0, false;
        }
    }
    return S::AsF(RequestInputString(req, input, name));
}

fn parse_bool_value(value: const u8[:]) -> bool, bool {
    if value == "1" || value == "t" || value == "T" || value == "true" ||
        value == "TRUE" || value == "True" { return true, true; }
    if value == "0" || value == "f" || value == "F" || value == "false" ||
        value == "FALSE" || value == "False" { return false, true; }
    return false, false;
}

fn RequestInputBool(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> bool, bool {
    if input.json_body && !input.json_valid { return false, false; }
    if input.json_body && input.json_valid {
        let value = request_json_scalar_member(input.json_nodes[0], name);
        if value && !request_json_value_is_null(value) {
            let parsed, parsed_ok = json::as_bool(value);
            if parsed_ok { return parsed, true; }
            let text, string_ok = json::as_string(value);
            if string_ok { return parse_bool_value(text); }
            return false, false;
        }
    }
    return parse_bool_value(RequestInputString(req, input, name));
}

fn field_tag_value(tags: const u8[:], wanted: const u8[:]) -> u8[>..], bool {
    var start = 0;
    while start < tags.len {
        while start < tags.len && (tags[start] == ' ' || tags[start] == '\t' || tags[start] == '`') { start++; }
        if start == tags.len { break; }

        let key_start = start;
        while start < tags.len && tags[start] != ':' && tags[start] != ' ' && tags[start] != '`' { start++; }
        if start == tags.len || tags[start] != ':' { continue; }
        let key = tags[key_start..start];
        start++;
        if start == tags.len || tags[start] != '"' { continue; }
        start++;
        let value_start = start;
        while start < tags.len {
            if tags[start] == '\\' {
                start += if start + 1 < tags.len { 2 } else { 1 };
                continue;
            }
            if tags[start] == '"' { break; }
            start++;
        }
        if start == tags.len { return [], false; }
        if key == wanted { return str(tags[value_start..start]), true; }
        start++;
    }
    return [], false;
}

fn field_input_name(field: StructField, tag_name: const u8[:]) -> u8[>..], bool {
    let tag_value, has_tag = field_tag_value(field.Tags, tag_name);
    if has_tag {
        let comma = find(tag_value, ",");
        let name = if comma >= 0 { tag_value[0..comma] } else { tag_value };
        if name == "-" { return [], false; }
        if name.len > 0 { return str(name), true; }
    }
    return str(field.Name), field.Name.len > 0;
}

fn field_json_string_option(field: StructField) -> bool {
    let tag_value, has_tag = field_tag_value(field.Tags, "json");
    if !has_tag { return false; }
    let first_option = find(tag_value, ",");
    if first_option < 0 { return false; }
    var start = first_option + 1;
    while start < tag_value.len {
        let next_option = find(tag_value[start..], ",");
        let end = if next_option < 0 { tag_value.len } else { start + next_option };
        if tag_value[start..end] == "string" { return true; }
        if next_option < 0 { break; }
        start = end + 1;
    }
    return false;
}

fn field_graphql_hidden(field: StructField) -> bool {
    let value, has_tag = field_tag_value(field.Tags, "graphql");
    return has_tag && value == "-";
}

fn request_field_name_matches(raw: const u8[:], wanted: const u8[:]) -> bool {
    var name: u8[>..] = [];
    if !http::decode(raw, name, true) { return false; }
    if name == wanted { return true; }
    return name.len == wanted.len + 2 && name[..wanted.len] == wanted && name[wanted.len..] == "[]";
}

fn RequestFieldString(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> u8[>..] {
    let query_name, query_ok = field_input_name(field, "query");
    let json_name, json_ok = field_input_name(field, "json");
    let form_name, form_ok = field_input_name(field, "form");
    if input.json_body {
        if input.json_valid && json_ok {
            let value = request_json_scalar_member(input.json_nodes[0], json_name);
            let text, ok = json::as_string(value);
            if ok { return str(text); }
        }
    } else if input.form_body && form_ok {
        var form_value: u8[>..] = [];
        if http::form_value(input.body, form_name, form_value) { return form_value; }
    }
    if query_ok { return RequestQuery(req, query_name); }
    return [];
}

fn request_json_value_is_null(value: json::Node?) -> bool {
    guard value else { return false; }
    match value.val {
        Null => { return true; },
        _ => { return false; },
    }
}

// RequestFieldStringChecked reports malformed present JSON/form/query values
// while treating a missing optional string as a successful empty value.
fn RequestFieldStringChecked(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> u8[>..], bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            let text, ok = json::as_string(value);
            if !ok { return [], false; }
            return str(text), true;
        }
    }

    let form_name, form_ok = field_input_name(field, "form");
    if input.form_body && form_ok {
        var form_value: u8[>..] = [];
        if http::form_value(input.body, form_name, form_value) { return form_value, true; }
    }

    let query_name, query_ok = field_input_name(field, "query");
    if query_ok {
        let raw, found = http::query_of(req.target, query_name);
        if found {
            var value: u8[>..] = [];
            if !http::decode(raw, value, true) { return [], false; }
            return value, true;
        }
    }
    return [], true;
}

// RequestFieldPresent distinguishes an omitted optional field from an invalid
// value. Body values take precedence over query values, matching RequestField*.
fn RequestFieldPresent(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) { return true; }
    }

    let form_name, form_ok = field_input_name(field, "form");
    if input.form_body && form_ok {
        var found = false;
        http::each_form(input.body) { raw_name, _ =>
            if request_field_name_matches(raw_name, form_name) { found = true; }
        };
        if found { return true; }
    }

    let query_name, query_ok = field_input_name(field, "query");
    if query_ok {
        var found = false;
        http::each_query(req.target) { raw_name, _ =>
            if request_field_name_matches(raw_name, query_name) { found = true; }
        };
        return found;
    }
    return false;
}

fn RequestFieldInt(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> i64, bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            if field_json_string_option(field) {
                let text, string_ok = json::as_string(value);
                if !string_ok { return 0, false; }
                let number, number_ok = S::AsI(text);
                if !number_ok || !request_int_fits_type(number, field.Type) { return 0, false; }
                return number, true;
            }
            return request_json_int_value(value, field.Type);
        }
    }
    let number, ok = S::AsI(RequestFieldString(req, input, field));
    if !ok || !request_int_fits_type(number, field.Type) { return 0, false; }
    return number, true;
}

fn RequestFieldUint(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> u64, bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            if field_json_string_option(field) {
                let text, string_ok = json::as_string(value);
                if !string_ok { return 0, false; }
                let number, number_ok = parse_uint(text, 10);
                if !number_ok || !request_uint_fits_type(number, field.Type) { return 0, false; }
                return number, true;
            }
            return request_json_uint_value(value, field.Type);
        }
    }
    let number, ok = parse_uint(RequestFieldString(req, input, field), 10);
    if !ok || !request_uint_fits_type(number, field.Type) { return 0, false; }
    return number, true;
}

fn RequestFieldFloat(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> f64, bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            if field_json_string_option(field) {
                let text, string_ok = json::as_string(value);
                if !string_ok { return 0.0, false; }
                return S::AsF(text);
            }
            return json::as_f64(value);
        }
    }
    return S::AsF(RequestFieldString(req, input, field));
}

// RequestFieldFloat32 applies Go float32 decoding semantics, including
// narrowing and rejecting values outside the float32 range.
fn RequestFieldFloat32(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> f32, bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            if field_json_string_option(field) {
                let text, string_ok = json::as_string(value);
                if !string_ok { return 0.0, false; }
                return request_text_float32_value(text);
            }
            return request_json_float32_value(value);
        }
    }
    return request_text_float32_value(RequestFieldString(req, input, field));
}

fn RequestFieldBool(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> bool, bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            if field_json_string_option(field) {
                let text, string_ok = json::as_string(value);
                if !string_ok { return false, false; }
                return parse_bool_value(text);
            }
            return json::as_bool(value);
        }
    }
    return parse_bool_value(RequestFieldString(req, input, field));
}

// RequestFieldJsonNode returns a field's JSON node using its json tag. It
// exposes nested objects and arrays for handlers that need application types
// not represented by W2's scalar readers.
fn RequestFieldJsonNode(input: ParsedRequestInput&, field: StructField) -> json::Node? {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { return null; }
    let json_name, json_ok = field_input_name(field, "json");
    if !json_ok { return null; }
    return request_json_member(input.json_nodes[0], json_name);
}

// RequestModelFieldNode resolves a tagged field inside a nested JSON object.
// Handlers can compose these readers for statically typed nested models.
fn RequestModelFieldNode(parent: json::Node?, field: StructField) -> json::Node? {
    guard parent else { return null; }
    let json_name, json_ok = field_input_name(field, "json");
    if !json_ok { return null; }
    return request_json_member(parent, json_name);
}

fn RequestModelScalarFieldNode(parent: json::Node?, field: StructField) -> json::Node? {
    let json_name, json_ok = field_input_name(field, "json");
    if !json_ok { return null; }
    return request_json_scalar_member(parent, json_name);
}

fn RequestModelFieldIsNull(parent: json::Node?, field: StructField) -> bool {
    let value = RequestModelFieldNode(parent, field);
    guard value else { return false; }
    match value.val { Null => { return true; }, _ => { return false; } }
}

fn RequestModelStringView(parent: json::Node?, field: StructField) -> const u8[:], bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return "", false; }
    match value.val { Null => { return "", true; }, _ => {} }
    let text, ok = json::as_string(value);
    if !ok { return "", false; }
    return text, true;
}

fn RequestModelString(parent: json::Node?, field: StructField) -> u8[>..], bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return [], false; }
    match value.val { Null => { return [], true; }, _ => {} }
    let text, ok = json::as_string(value);
    if !ok { return [], false; }
    return str(text), true;
}

fn RequestModelInt(parent: json::Node?, field: StructField) -> i64, bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return 0, false; }
    match value.val { Null => { return 0, true; }, _ => {} }
    if field_json_string_option(field) {
        let text, string_ok = json::as_string(value);
        if !string_ok { return 0, false; }
        let number, number_ok = S::AsI(text);
        if !number_ok || !request_int_fits_type(number, field.Type) { return 0, false; }
        return number, true;
    }
    return request_json_int_value(value, field.Type);
}

fn RequestModelUint(parent: json::Node?, field: StructField) -> u64, bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return 0, false; }
    match value.val { Null => { return 0, true; }, _ => {} }
    if field_json_string_option(field) {
        let text, string_ok = json::as_string(value);
        if !string_ok { return 0, false; }
        let number, number_ok = parse_uint(text, 10);
        if !number_ok || !request_uint_fits_type(number, field.Type) { return 0, false; }
        return number, true;
    }
    return request_json_uint_value(value, field.Type);
}

fn RequestModelFloat(parent: json::Node?, field: StructField) -> f64, bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return 0.0, false; }
    match value.val { Null => { return 0.0, true; }, _ => {} }
    if field_json_string_option(field) {
        let text, string_ok = json::as_string(value);
        if !string_ok { return 0.0, false; }
        return S::AsF(text);
    }
    return json::as_f64(value);
}

// RequestModelFloat32 matches Go's float32 model field conversion and
// rejects numeric or ,string values outside the representable range.
fn RequestModelFloat32(parent: json::Node?, field: StructField) -> f32, bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return 0.0, false; }
    match value.val { Null => { return 0.0, true; }, _ => {} }
    if field_json_string_option(field) {
        let text, string_ok = json::as_string(value);
        if !string_ok { return 0.0, false; }
        return request_text_float32_value(text);
    }
    return request_json_float32_value(value);
}

fn RequestModelBool(parent: json::Node?, field: StructField) -> bool, bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return false, false; }
    match value.val { Null => { return false, true; }, _ => {} }
    if field_json_string_option(field) {
        let text, string_ok = json::as_string(value);
        if !string_ok { return false, false; }
        return parse_bool_value(text);
    }
    return json::as_bool(value);
}

// request_each_object validates that every array member is an object before
// calling the visitor, so malformed arrays cannot leave partially applied
// model updates in the caller.
fn request_each_object<F: fn(json::Node)>(node: json::Node?) -> bool {
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val { Obj => {}, _ => { valid = false; } }
    };
    if !valid { return false; }
    json::each(node) { item => F(item); };
    return true;
}

// request_each_model validates an array of Go-style model values before
// visiting it. A null slice is empty, and null members represent zero values.
fn request_each_model<F: fn(json::Node)>(node: json::Node?) -> bool {
    guard node else { return false; }
    match node.val { Null => { return true; }, Arr => {}, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val { Obj => {}, Null => {}, _ => { valid = false; } }
    };
    if !valid { return false; }
    json::each(node) { item => F(item); };
    return true;
}

// RequestModelEachObject visits each object in a nested model array. The
// visitor may use RequestModel* readers for typed fields on each item.
fn RequestModelEachObject<F: fn(json::Node)>(parent: json::Node?, field: StructField) -> bool {
    return request_each_object(RequestModelFieldNode(parent, field)) { item => F(item); };
}

// request_each_object_field validates and visits every matching object or
// null member in source order. This preserves encoding/json merge behavior for
// repeated struct- and map-valued keys.
fn request_each_object_field<F: fn(json::Node)>(parent: json::Node?, name: const u8[:]) -> bool, bool {
    guard parent else { return false, false; }
    match parent.val { Obj => {}, _ => { return false, false; } }
    var valid = true;
    var found = false;
    json::each(parent) { item =>
        if request_json_key_matches(item.key, name) {
            found = true;
            match item.val { Null => {}, Obj => {}, _ => { valid = false; } }
        }
    };
    if !valid { return false, found; }
    json::each(parent) { item =>
        if request_json_key_matches(item.key, name) {
            F(item);
        }
    };
    return true, found;
}

// RequestModelEachFieldObject visits every matching object or null value for
// a repeated nested struct field, in source order. Null values are no-ops.
fn RequestModelEachFieldObject<F: fn(json::Node)>(parent: json::Node?, field: StructField) -> bool, bool {
    let name, found = field_input_name(field, "json");
    if !found { return true, false; }
    return request_each_object_field(parent, name) { item => F(item); };
}

// RequestModelEachFieldValue visits repeated object or null values for a
// nested JSON field, in source order.
fn RequestModelEachFieldValue<F: fn(json::Node)>(parent: json::Node?, field: StructField) -> bool, bool {
    return RequestModelEachFieldObject(parent, field) { item => F(item); };
}

// RequestModelEachModel visits nested arrays of Go-style model values.
// Null slices are empty and null elements are passed through for zero-value binding.
fn RequestModelEachModel<F: fn(json::Node)>(parent: json::Node?, field: StructField) -> bool {
    return request_each_model(RequestModelFieldNode(parent, field)) { item => F(item); };
}

fn RequestModelStringArray(parent: json::Node?, field: StructField, values: const u8[:][>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(""); },
            _ => {
                let value, ok = json::as_string(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestModelBytesArray(parent: json::Node?, field: StructField, values: u8[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Null => { return true; }, Str => {}, _ => { return false; } }
    let encoded, ok = json::as_string(node);
    if !ok { return false; }
    var decoded: u8[>..] = [];
    if !base64::decode(decoded, encoded) { return false; }
    values = copy(decoded);
    return true;
}

fn RequestModelIntArray(parent: json::Node?, field: StructField, values: i64[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_int_value(item, field.Type);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn request_uint_fits_type(value: u64, type_name: const u8[:]) -> bool {
    if type_name == "uint8" && value > 255 { return false; }
    if type_name == "uint16" && value > 65535 { return false; }
    if type_name == "uint32" && value > 4294967295 { return false; }
    return true;
}

fn request_int_fits_type(value: i64, type_name: const u8[:]) -> bool {
    if type_name == "int8" && (value < -128 || value > 127) { return false; }
    if type_name == "int16" && (value < -32768 || value > 32767) { return false; }
    if type_name == "int32" && (value < -2147483648 || value > 2147483647) { return false; }
    return true;
}

fn request_json_int_value(node: const json::Node&, type_name: const u8[:]) -> i64, bool {
    match node.val { Null => { return 0, true; }, _ => {} }
    let value, ok = json::as_i64(node);
    if !ok || !request_int_fits_type(value, type_name) { return 0, false; }
    return value, true;
}

// Goose's JSON number reader currently exposes exact integers as i64. This
// accepts non-negative JSON integers in that range and leaves larger unsigned
// JSON values to the application's own decoder.
fn request_json_uint_value(node: const json::Node&, type_name: const u8[:]) -> u64, bool {
    match node.val { Null => { return 0, true; }, _ => {} }
    let value, ok = json::as_i64(node);
    if !ok || value < 0 { return 0, false; }
    let unsigned = value as! u64;
    if !request_uint_fits_type(unsigned, type_name) { return 0, false; }
    return unsigned, true;
}

fn RequestModelUintArray(parent: json::Node?, field: StructField, values: u64[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_uint_value(item, field.Type);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestModelFloatArray(parent: json::Node?, field: StructField, values: f64[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(0.0); },
            _ => {
                let value, ok = json::as_f64(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestModelFloat32Array(parent: json::Node?, field: StructField, values: f32[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_float32_value(item);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestModelBoolArray(parent: json::Node?, field: StructField, values: bool[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(false); },
            _ => {
                let value, ok = json::as_bool(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestModelStringMapValue(node: const json::Node&, values: dictionary<const u8[:], const u8[:]>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { M::Set(values, item.key, ""); },
            _ => {
                let value, ok = json::as_string(item);
                if ok { M::Set(values, item.key, value); } else { valid = false; }
            },
        }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelStringMap(
    parent: json::Node?, field: StructField,
    values: dictionary<const u8[:], const u8[:]>&,
) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelStringMapValue(item, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn RequestModelStringArrayMapValue(node: const json::Node&, values: StringArrayMap&) -> bool {
    match node.val {
        Obj => {},
        Null => { StringArrayMapClearEvent(values); return true; },
        _ => { return false; },
    }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { StringArrayMapSet(values, item.key, [], true); },
            Arr => {
                var items: const u8[:][>..] = [];
                var item_valid = true;
                json::each(item) { value_node =>
                    match value_node.val {
                        Null => { items.push(""); },
                        _ => {
                            let value, ok = json::as_string(value_node);
                            if ok { items.push(value); } else { item_valid = false; }
                        },
                    }
                };
                if !item_valid { valid = false; }
                else { StringArrayMapSet(values, item.key, items, false); }
            },
            _ => { valid = false; },
        }
    };
    if !valid { StringArrayMapClearEvent(values); }
    return valid;
}

fn RequestModelStringArrayMap(
    parent: json::Node?, field: StructField,
    values: StringArrayMap&,
) -> bool {
    var valid = true;
    let field_ok, _ = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelStringArrayMapValue(item, values) { valid = false; }
    };
    if !field_ok || !valid {
        StringArrayMapClearEvent(values);
        return false;
    }
    return true;
}

fn request_json_int_map_value(node: const json::Node&, type_name: const u8[:]) -> i64, bool {
    return request_json_int_value(node, type_name);
}

fn request_json_uint_map_value(node: const json::Node&, type_name: const u8[:]) -> u64, bool {
    return request_json_uint_value(node, type_name);
}

fn RequestModelIntMapValue(node: const json::Node&, field: StructField, values: dictionary<const u8[:], i64>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_int_map_value(item, field.Type);
        if ok { M::Set(values, item.key, value); } else { valid = false; }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelIntMap(parent: json::Node?, field: StructField, values: dictionary<const u8[:], i64>&) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelIntMapValue(item, field, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn RequestModelUintMapValue(node: const json::Node&, field: StructField, values: dictionary<const u8[:], u64>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_uint_map_value(item, field.Type);
        if ok { M::Set(values, item.key, value); } else { valid = false; }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelUintMap(parent: json::Node?, field: StructField, values: dictionary<const u8[:], u64>&) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelUintMapValue(item, field, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn RequestModelFloatMapValue(node: const json::Node&, values: dictionary<const u8[:], f64>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { M::Set(values, item.key, 0.0); },
            _ => {
                let value, ok = json::as_f64(item);
                if ok { M::Set(values, item.key, value); } else { valid = false; }
            },
        }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelFloatMap(parent: json::Node?, field: StructField, values: dictionary<const u8[:], f64>&) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelFloatMapValue(item, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn request_json_float32_value(node: const json::Node&) -> f32, bool {
    match node.val { Null => { return 0.0, true; }, _ => {} }
    let value, ok = json::as_f64(node);
    if !ok { return 0.0, false; }
    if value > 3.4028234663852886e38 || value < -3.4028234663852886e38 { return 0.0, false; }
    let narrowed = value as! f32;
    return narrowed, true;
}

fn request_text_float32_value(text: const u8[:]) -> f32, bool {
    let value, ok = S::AsF(text);
    if !ok { return 0.0, false; }
    if value > 3.4028234663852886e38 || value < -3.4028234663852886e38 { return 0.0, false; }
    let narrowed = value as! f32;
    return narrowed, true;
}

fn RequestModelFloat32MapValue(node: const json::Node&, values: dictionary<const u8[:], f32>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_float32_value(item);
        if ok { M::Set(values, item.key, value); } else { valid = false; }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelFloat32Map(parent: json::Node?, field: StructField, values: dictionary<const u8[:], f32>&) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelFloat32MapValue(item, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn RequestModelBoolMapValue(node: const json::Node&, values: dictionary<const u8[:], bool>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { M::Set(values, item.key, false); },
            _ => {
                let value, ok = json::as_bool(item);
                if ok { M::Set(values, item.key, value); } else { valid = false; }
            },
        }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelBoolMap(parent: json::Node?, field: StructField, values: dictionary<const u8[:], bool>&) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelBoolMapValue(item, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn RequestFieldStringArray(input: ParsedRequestInput&, field: StructField, values: const u8[:][>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(""); },
            _ => {
                let value, ok = json::as_string(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldIntArray(input: ParsedRequestInput&, field: StructField, values: i64[>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_int_value(item, field.Type);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldUintArray(input: ParsedRequestInput&, field: StructField, values: u64[>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_uint_value(item, field.Type);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldFloatArray(input: ParsedRequestInput&, field: StructField, values: f64[>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(0.0); },
            _ => {
                let value, ok = json::as_f64(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldFloat32Array(input: ParsedRequestInput&, field: StructField, values: f32[>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_float32_value(item);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldBoolArray(input: ParsedRequestInput&, field: StructField, values: bool[>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(false); },
            _ => {
                let value, ok = json::as_bool(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

// Visits decoded form or query values in request order. A present form field
// replaces query values, matching Fiber's QueryParser followed by BodyParser.
fn request_field_each_text<F: fn(const u8[:])>(
    req: const http::Request&, input: ParsedRequestInput&, field: StructField,
) -> bool {
    let form_name, form_ok = field_input_name(field, "form");
    if input.form_body && form_ok {
        var found = false;
        var valid = true;
        http::each_form(input.body) { raw_name, raw_value =>
            if request_field_name_matches(raw_name, form_name) {
                found = true;
                var value: u8[>..] = [];
                if http::decode(raw_value, value, true) { F(value); } else { valid = false; }
            }
        };
        if found { return valid; }
    }

    let query_name, query_ok = field_input_name(field, "query");
    if query_ok {
        var valid = true;
        http::each_query(req.target) { raw_name, raw_value =>
            if request_field_name_matches(raw_name, query_name) {
                var value: u8[>..] = [];
                if http::decode(raw_value, value, true) { F(value); } else { valid = false; }
            }
        };
        return valid;
    }
    return true;
}

// Generated input binders copy string-array values so decoded form/query data
// remains valid independently of parser scratch space.
fn RequestFieldStringArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: A::StringList&,
) -> bool {
    A::StringListClear(values);
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            match item.val {
                Null => { A::StringListPush(values, ""); },
                _ => {
                    let value, ok = json::as_string(item);
                    if ok { A::StringListPush(values, value); } else { valid = false; }
                },
            }
        };
        if !valid { A::StringListClear(values); return false; }
    } else {
        let valid = request_field_each_text(req, input, field) { value => A::StringListPush(values, value); };
        if !valid { A::StringListClear(values); return false; }
    }
    return true;
}

fn RequestFieldBytesArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: u8[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Null => { return true; }, Str => {}, _ => { return false; } }
        let encoded, ok = json::as_string(node);
        if !ok { return false; }
        var decoded: u8[>..] = [];
        if !base64::decode(decoded, encoded) { return false; }
        values = copy(decoded);
        return true;
    }

    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(0); }
        else {
            let value, ok = parse_uint(text, 10);
            if ok && value <= 255 { values.push(value as! u8); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldIntArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: i64[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            let value, ok = request_json_int_value(item, field.Type);
            if ok { values.push(value); } else { valid = false; }
        };
        if !valid { values = []; }
        return valid;
    }
    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(0); }
        else {
            let value, ok = S::AsI(text);
            if ok && request_int_fits_type(value, field.Type) { values.push(value); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldUintArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: u64[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            let value, ok = request_json_uint_value(item, field.Type);
            if ok { values.push(value); } else { valid = false; }
        };
        if !valid { values = []; }
        return valid;
    }
    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(0); }
        else {
            let value, ok = parse_uint(text, 10);
            if ok && request_uint_fits_type(value, field.Type) { values.push(value); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldFloatArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: f64[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            match item.val {
                Null => { values.push(0.0); },
                _ => {
                    let value, ok = json::as_f64(item);
                    if ok { values.push(value); } else { valid = false; }
                },
            }
        };
        if !valid { values = []; }
        return valid;
    }
    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(0.0); }
        else {
            let value, ok = S::AsF(text);
            if ok { values.push(value); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldFloat32ArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: f32[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            let value, ok = request_json_float32_value(item);
            if ok { values.push(value); } else { valid = false; }
        };
        if !valid { values = []; }
        return valid;
    }
    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(0.0); }
        else {
            let value, ok = request_text_float32_value(text);
            if ok { values.push(value); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldBoolArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: bool[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            match item.val {
                Null => { values.push(false); },
                _ => {
                    let value, ok = json::as_bool(item);
                    if ok { values.push(value); } else { valid = false; }
                },
            }
        };
        if !valid { values = []; }
        return valid;
    }
    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(false); }
        else {
            let value, ok = parse_bool_value(text);
            if ok { values.push(value); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldStringMap(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], const u8[:]>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelStringMap(input.json_nodes[0], field, values);
}

fn RequestFieldStringArrayMap(
    input:  ParsedRequestInput&, field: StructField,
    values: StringArrayMap&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { StringArrayMapReset(values); return false; }
    StringArrayMapReset(values);
    return RequestModelStringArrayMap(input.json_nodes[0], field, values);
}

fn RequestFieldIntMap(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], i64>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelIntMap(input.json_nodes[0], field, values);
}

fn RequestFieldUintMap(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], u64>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelUintMap(input.json_nodes[0], field, values);
}

fn RequestFieldFloatMap(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], f64>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelFloatMap(input.json_nodes[0], field, values);
}

fn RequestFieldFloat32Map(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], f32>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelFloat32Map(input.json_nodes[0], field, values);
}

fn RequestFieldBoolMap(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], bool>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelBoolMap(input.json_nodes[0], field, values);
}

// RequestFieldEachObject visits each object in a top-level JSON array field.
// The visitor may use RequestModel* readers to decode the item's fields.
fn RequestFieldEachObject<F: fn(json::Node)>(input: ParsedRequestInput&, field: StructField) -> bool {
    return request_each_object(RequestFieldJsonNode(input, field)) { item => F(item); };
}

// RequestFieldEachModel visits top-level arrays of known Go model values.
// Null slices are empty and null elements are passed through for zero-value binding.
fn RequestFieldEachModel<F: fn(json::Node)>(input: ParsedRequestInput&, field: StructField) -> bool {
    return request_each_model(RequestFieldJsonNode(input, field)) { item => F(item); };
}

// RequestFieldEachFieldObject visits every repeated nested struct object or
// null value in the request body, in source order. Null values are no-ops.
fn RequestFieldEachFieldObject<F: fn(json::Node)>(input: ParsedRequestInput&, field: StructField) -> bool, bool {
    if !input.json_body { return true, false; }
    if !input.json_valid || input.json_nodes.len == 0 { return false, false; }
    let name, found = field_input_name(field, "json");
    if !found { return true, false; }
    return request_each_object_field(input.json_nodes[0], name) { item => F(item); };
}

fn RequestInputString(req: const http::Request&, body: const u8[:], name: const u8[:]) -> u8[>..] {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestInputString(req, input, name);
}

fn RequestInputStringChecked(req: const http::Request&, body: const u8[:], name: const u8[:]) -> u8[>..], bool {
    var input = ParsedRequestInput { .. };
    if !ParseRequestInput(req, body, input) { return [], false; }
    return RequestInputStringChecked(req, input, name);
}

fn RequestInputInt(req: const http::Request&, body: const u8[:], name: const u8[:]) -> i64, bool {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestInputInt(req, input, name);
}

fn RequestInputUint(req: const http::Request&, body: const u8[:], name: const u8[:]) -> u64, bool {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestInputUint(req, input, name);
}

fn RequestInputFloat(req: const http::Request&, body: const u8[:], name: const u8[:]) -> f64, bool {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestInputFloat(req, input, name);
}

fn RequestInputBool(req: const http::Request&, body: const u8[:], name: const u8[:]) -> bool, bool {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestInputBool(req, input, name);
}

// RequestSessionToken follows Fiber's common input order: query, then body,
// then cookie (which FromFiberCtx applies after webApiParseInput).
fn RequestSessionToken(req: const http::Request&, body: const u8[:], cookie_name: const u8[:]) -> u8[>..] {
    let cookie, has_cookie = RequestCookie(req, cookie_name);
    if has_cookie { return str(cookie); }
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestSessionToken(req, input, cookie_name);
}

fn RequestSessionToken(req: const http::Request&, input: ParsedRequestInput&, cookie_name: const u8[:]) -> u8[>..] {
    let cookie, has_cookie = RequestCookie(req, cookie_name);
    if has_cookie { return str(cookie); }
    return RequestInputString(req, input, "sessionToken");
}

fn SessionUserAgentPrefix(user_agent: const u8[:]) -> u8[>..] {
    return str(S::HashPassword(user_agent), "|");
}

// SessionTokenCandidate matches W's user-agent prefix and random suffix.
// The caller must check the candidate against its session store before use.
fn SessionTokenCandidate(user_agent: const u8[:]) -> u8[>..] {
    return str(SessionUserAgentPrefix(user_agent), S::RandomCB63(8));
}

fn SessionTokenMatchesUserAgent(session_token: const u8[:], user_agent: const u8[:]) -> bool {
    return S::StartsWith(session_token, SessionUserAgentPrefix(user_agent));
}

// SessionOptionsFromNanoseconds converts W.InitSession's duration inputs to
// the caller-owned second values used by W2 session lifecycle helpers.
fn SessionOptionsFromNanoseconds(expire_ns: i64, renew_ns: i64) -> SessionOptions {
    let nanos_per_second = LegacyNanosecondsPerSecond();
    return SessionOptions {
        ExpireSeconds: expire_ns / nanos_per_second,
        RenewSeconds:  renew_ns / nanos_per_second,
    };
}

fn session_options_valid(options: SessionOptions) -> bool {
    return options.ExpireSeconds > 0 && options.RenewSeconds >= 0;
}

fn session_candidate_valid(candidate: const u8[:], user_agent: const u8[:]) -> bool {
    let prefix = SessionUserAgentPrefix(user_agent);
    return candidate.len > prefix.len && S::StartsWith(candidate, prefix);
}

fn session_empty_values() -> X::Any {
    var builder = X::AnyMapBegin();
    return X::AnyMapFinish(builder);
}

fn session_values_valid(values: X::Any&) -> bool {
    let count, map_valid = X::AnyMapLen(values);
    if !map_valid { return false; }
    for index in count {
        let key, _, entry_valid = X::AnyMapEntry(values, index);
        if !entry_valid || X::AnyKind(key) != X::AnyKindString { return false; }
        let text, text_valid = X::AnyAsString(key);
        if !text_valid { return false; }
        for previous in index {
            let previous_key, _, previous_valid = X::AnyMapEntry(values, previous);
            if !previous_valid { return false; }
            let previous_text, previous_text_valid = X::AnyAsString(previous_key);
            if !previous_text_valid || previous_text == text { return false; }
        }
    }
    return true;
}

fn session_values_with_timestamp(field: const u8[:], now: i64) -> X::Any, bool {
    var values = session_empty_values();
    let timestamp = X::AnyInt(now);
    if !X::AnyMapSetString(values, field, timestamp) { return X::AnyInvalid(), false; }
    return values, true;
}

// SessionLoad validates a cookie against its user-agent prefix and installs
// caller-supplied stored values. When no live map is found, candidate must be
// a collision-checked SessionTokenCandidate from the caller's store. The
// returned key is the old stored key the caller should delete, when nonempty.
// New or reset anonymous state is marked Changed and carries its persistence
// TTL in PersistTTLSeconds.
fn SessionLoad(
    state:         SessionState&,
    user_agent:    const u8[:],
    ip_address:    const u8[:],
    cookie:        const u8[:],
    stored_values: X::Any&,
    candidate:     const u8[:],
    now:           i64,
    options:       SessionOptions,
) -> u8[>..], bool {
    if !session_options_valid(options) { return [], false; }

    var next = SessionState {
        UserAgent: str(user_agent),
        IpAddress: str(ip_address),
        Values:    session_empty_values(),
        ..
    };
    var delete_key: u8[>..] = [];
    if cookie.len > 0 && SessionTokenMatchesUserAgent(cookie, user_agent) {
        let value_count, map_valid = X::AnyMapLen(stored_values);
        if map_valid && value_count > 0 && session_values_valid(stored_values) {
            next.Key = str(cookie);
            next.Values = copy(stored_values);
            state.UserAgent = copy(next.UserAgent);
            state.IpAddress = copy(next.IpAddress);
            state.Key = copy(next.Key);
            state.Values = copy(next.Values);
            state.Changed = next.Changed;
            state.PersistTTLSeconds = next.PersistTTLSeconds;
            return [], true;
        }
        delete_key = str(cookie);
    }

    if !session_candidate_valid(candidate, user_agent) || candidate == cookie { return [], false; }
    let values, values_valid = session_values_with_timestamp("key_at", now);
    if !values_valid { return [], false; }
    next.Key = str(candidate);
    next.Values = copy(values);
    next.Changed = true;
    next.PersistTTLSeconds = options.ExpireSeconds;
    state.UserAgent = copy(next.UserAgent);
    state.IpAddress = copy(next.IpAddress);
    state.Key = copy(next.Key);
    state.Values = copy(next.Values);
    state.Changed = next.Changed;
    state.PersistTTLSeconds = next.PersistTTLSeconds;
    return delete_key, true;
}

// SessionLogin replaces the value map and adds Go W's login_at timestamp.
// Pass a collision-checked candidate only when state.Key is empty.
fn SessionLogin(
    state:     SessionState&,
    values:    X::Any&,
    candidate: const u8[:],
    now:       i64,
    options:   SessionOptions,
) -> bool {
    if !session_options_valid(options) { return false; }
    if !session_values_valid(values) { return false; }
    if state.Key.len == 0 && !session_candidate_valid(candidate, state.UserAgent) { return false; }

    var next_values = copy(values);
    let login_at = X::AnyInt(now);
    if !X::AnyMapSetString(next_values, "login_at", login_at) { return false; }
    values = copy(next_values);
    if state.Key.len == 0 { state.Key = str(candidate); }
    state.Values = copy(next_values);
    state.Changed = true;
    state.PersistTTLSeconds = options.ExpireSeconds;
    return true;
}

// SessionLogout returns the old key for caller-owned deletion and starts a new
// anonymous session, matching W's key_at marker and persistence lifetime.
fn SessionLogout(
    state:     SessionState&,
    candidate: const u8[:],
    now:       i64,
    options:   SessionOptions,
) -> u8[>..], bool {
    if !session_options_valid(options) || !session_candidate_valid(candidate, state.UserAgent) || candidate == state.Key {
        return [], false;
    }
    let values, values_valid = session_values_with_timestamp("key_at", now);
    if !values_valid { return [], false; }
    let delete_key = str(state.Key);
    state.Key = str(candidate);
    state.Values = copy(values);
    state.Changed = true;
    state.PersistTTLSeconds = options.ExpireSeconds;
    return delete_key, true;
}

// SessionTouch renews the caller's stored value when its remaining TTL is
// strictly below RenewSeconds, matching W.Session.Touch.
fn SessionTouch(state: SessionState&, now: i64, remaining_seconds: i64, options: SessionOptions) -> bool {
    if !session_options_valid(options) || state.Key.len == 0 || remaining_seconds >= options.RenewSeconds {
        return false;
    }
    var values = copy(state.Values);
    if !session_values_valid(values) { return false; }
    let renew_at = X::AnyInt(now);
    if !X::AnyMapSetString(values, "renew_at", renew_at) { return false; }
    state.Values = copy(values);
    state.Changed = true;
    state.PersistTTLSeconds = options.ExpireSeconds;
    return true;
}

// SessionSave mirrors W.Session.Save after the application has persisted the
// state and read its remaining TTL from its chosen store.
fn SessionSave(state: SessionState&, remaining_seconds: i64, response: ResponseCommon&) -> bool {
    if !state.Changed || state.Key.len == 0 { return false; }
    response.SessionToken = state.Key;
    SetSessionMaxAge(response, remaining_seconds);
    return true;
}

fn RequestOutputFormat(req: const http::Request&, body: const u8[:]) -> u8[>..] {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestOutputFormat(req, input);
}

fn RequestOutputFormat(req: const http::Request&, input: ParsedRequestInput&) -> u8[>..] {
    return RequestInputString(req, input, "outputFormat");
}

fn RequestDebug(req: const http::Request&, body: const u8[:]) -> bool {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestDebug(req, input);
}

fn RequestDebug(req: const http::Request&, input: ParsedRequestInput&) -> bool {
    let debug, found = RequestInputBool(req, input, "debug");
    return found && debug;
}

// RequestRawBody preserves the complete body for a configured required-header
// route, or the first 1024 bytes when debug logging is enabled, matching Fiber.
fn RequestRawBody(body: const u8[:], debug: bool, required_header_route: bool) -> u8[>..] {
    var value: u8[>..] = [];
    if required_header_route { value.append(body); }
    else if debug {
        let length = if body.len > 1024 { 1024 } else { body.len };
        value.append(body[..length]);
    }
    return value;
}

// RequestMultipartFile reads the first file with field_name from a complete
// multipart/form-data body. Non-file fields with the same name are skipped.
// It verifies every part before returning and owns the copied file content.
fn RequestMultipartFile(
    req: const http::Request&, body: const u8[:], field_name: const u8[:], file: UploadedFile&,
) -> bool {
    clear_uploaded_file(file);
    var parts = http::Multipart { .. };
    if !http::start_multipart(req, parts) { return false; }
    var found_file = false;
    var reading_file = false;
    let body_ok = http::each_part(parts, body) { part =>
        match part {
            Head head => {
                reading_file = false;
                let part_name, filename, ok = http::disposition(head.fields);
                if !ok || part_name.len == 0 {
                    http::fail_multipart(parts);
                } else if !found_file && part_name == field_name && filename.len > 0 {
                    found_file = true;
                    reading_file = true;
                    file.FileName.append(request_file_basename(filename));
                    let mime, has_mime = http::field_in(head.fields, "content-type");
                    if has_mime { file.Mime.append(mime); }
                }
            },
            Data data => { if reading_file { file.Content.append(data.bytes); } },
            End => { reading_file = false; },
        }
    };
    if !body_ok || !http::multipart_done(parts) || !found_file {
        clear_uploaded_file(file);
        return false;
    }
    file.Size = file.Content.len;
    return true;
}

// net/http multipart parsing applies filepath.Base to uploaded filenames.
// Match the host's Unix separator behavior without trusting the name as a path.
fn request_file_basename(filename: const u8[:]) -> const u8[:] {
    var end = filename.len;
    while end > 0 && filename[end - 1] == '/' { end--; }
    if end == 0 && filename.len > 0 { return "/"; }

    var start = 0;
    for index in end { if filename[index] == '/' { start = index + 1; } }
    return filename[start..end];
}

fn clear_uploaded_file(file: UploadedFile&) {
    file.FileName.clear();
    file.Mime.clear();
    file.Size = 0;
    file.Content.clear();
}

fn clear_context_uploaded_file(file: ContextUploadedFile&) {
    file.FileName.clear();
    file.Extension.clear();
    file.ContentType.clear();
    file.Size = 0;
    file.Content.clear();
}

fn request_context_file_extension(file_name: const u8[:]) -> u8[>..] {
    var extension_start = -1;
    for index in file_name.len {
        if file_name[index] == '.' { extension_start = index; }
    }
    if extension_start < 0 { return []; }
    return S::ToLower(file_name[extension_start..]);
}

// RequestContextUploadedFile matches W.Context.UploadedFile's filename,
// lowercase extension, and content-sniffed MIME type. Unlike
// RequestMultipartFile, it ignores the part's declared Content-Type.
fn RequestContextUploadedFile(
    req: const http::Request&, body: const u8[:], field_name: const u8[:], file: ContextUploadedFile&,
) -> bool {
    clear_context_uploaded_file(file);
    var multipart_file = UploadedFile { .. };
    if !RequestMultipartFile(req, body, field_name, multipart_file) { return false; }

    if multipart_file.FileName.len == 0 {
        file.FileName.append("tmp");
    } else {
        file.FileName.append(multipart_file.FileName);
    }
    file.Extension.append(request_context_file_extension(file.FileName));
    file.ContentType.append(W2Http::DetectContentType(multipart_file.Content));
    file.Size = multipart_file.Size;
    file.Content.append(multipart_file.Content);
    return true;
}

// SaveUploadedFile writes the file content to the caller-selected path. Pick
// the destination independently of the untrusted uploaded filename.
fn SaveUploadedFile(file: const UploadedFile&, path: const u8[:]) -> bool {
    if file.FileName.len == 0 { return false; }
    return L::CreateFile(path, file.Content);
}

// RequestContextAuthority matches fasthttp.RequestCtx.Host for the parsed
// request target and Host field, without applying proxy-header policy.
fn RequestContextAuthority(req: const http::Request&) -> u8[>..] {
    let host, has_host = W2Http::RequestHeaderFirst(req, "Host");
    if req.method == "CONNECT" {
        return if has_host { str(host) } else { str(req.target) };
    }
    let target = req.target;
    if target.len > 0 && target[0] != '/' && target != "*" {
        let scheme_end = find(target, ":");
        if scheme_end >= 0 && target.len - scheme_end >= 3 &&
            target[scheme_end + 1..scheme_end + 3] == "//" {
            let absolute_authority = target[scheme_end + 3..];
            var authority_end = 0;
            while authority_end < absolute_authority.len && absolute_authority[authority_end] != '/' &&
                absolute_authority[authority_end] != '?' { authority_end++; }
            var authority_start = 0;
            for index in authority_end {
                if absolute_authority[index] == '@' { authority_start = index + 1; }
            }
            return str(absolute_authority[authority_start..authority_end]);
        }
    }
    return if has_host { str(host) } else { "" };
}

// RequestContextProto matches W.Context.Proto: transport TLS or the exact
// X-Forwarded-Proto value "https" selects HTTPS. The caller supplies TLS state
// because goose-http requests do not retain the transport connection.
fn RequestContextProto(req: const http::Request&, transport_tls: bool) -> u8[>..] {
    if transport_tls { return "https://"; }
    var key_storage: u8[>..] = [];
    let headers = RequestHeaders(req, key_storage);
    if M::GetStr(headers, "x-forwarded-proto") == "https" { return "https://"; }
    return "http://";
}

// RequestContextHost matches W.Context.Host by combining its selected scheme
// with the request authority.
fn RequestContextHost(req: const http::Request&, transport_tls: bool) -> u8[>..] {
    return str(RequestContextProto(req, transport_tls), RequestContextAuthority(req));
}

// RequestHost matches Fiber's Hostname: the first X-Forwarded-Host value when
// present, otherwise the authority used by goose-http.
fn RequestHost(req: const http::Request&) -> u8[>..] {
    let forwarded_host, has_forwarded_host = RequestHeader(req, "x-forwarded-host");
    if has_forwarded_host && forwarded_host.len > 0 {
        let comma = find(forwarded_host, ",");
        return str(if comma < 0 { forwarded_host } else { forwarded_host[..comma] });
    }
    if req.method == "CONNECT" && find(req.target, "/") < 0 &&
        find(req.target, "?") < 0 && find(req.target, "#") < 0 {
        return str(req.target);
    }
    return str(W2Http::RequestAuthority(req));
}

// RequestURL returns the request-target exactly as received, retaining its
// query string and percent-encoding for logging.
fn RequestURL(req: const http::Request&) -> u8[>..] {
    return str(req.target);
}

// RequestClone fills caller-owned storage with an independent copy of the
// parsed request metadata. Body bytes are not stored in http::Request; only
// their declared length is copied.
fn RequestClone(req: const http::Request&, snapshot: RequestSnapshot&) {
    var method: u8[>..] = [];
    method.append(req.method);
    var target: u8[>..] = [];
    target.append(req.target);
    var fields: u8[>..] = [];
    fields.append(req.fields);
    snapshot.Method = copy(method);
    snapshot.Target = copy(target);
    snapshot.Minor = req.minor;
    snapshot.KeepAlive = req.keep_alive;
    snapshot.BodyLength = req.body;
    snapshot.Chunked = req.chunked;
    snapshot.Expect = req.expect;
    snapshot.WireLength = req.len;
    snapshot.Fields = copy(fields);
}

// RequestURLPath returns the decoded URL path from a request target.
// Asterisk-form stays "*"; CONNECT authority-form has no path.
fn RequestURLPath(req: const http::Request&) -> u8[>..] {
    var parts = RequestURLInfo { .. };
    RequestURLComponents(req, parts);
    return copy(parts.Path);
}

// RequestURLQueryValues matches url.URL.Query for the request target, using
// net/url's strict query decoding and preserving duplicate value order.
fn RequestURLQueryValues(req: const http::Request&, name: const u8[:]) -> A::StringList {
    return W2Http::RequestQueryValues(req, name);
}

// RequestURLQueryValue matches url.Values.Get: the first query value, or an
// empty string when the name is absent or its first value is empty.
fn RequestURLQueryValue(req: const http::Request&, name: const u8[:]) -> u8[>..] {
    let values = RequestURLQueryValues(req, name);
    if A::StringListLen(values) == 0 { return []; }
    return str(A::StringListAt(values, 0));
}

// RequestURLEscapedPath matches url.URL.EscapedPath, preserving a valid
// RawPath hint and otherwise escaping the decoded path.
fn RequestURLEscapedPath(url: const RequestURLInfo&) -> u8[>..] {
    if url.RawPath.len > 0 && request_url_raw_path_is_valid(url.RawPath, url.Path) {
        return str(url.RawPath);
    }
    if url.Path == "*" { return "*"; }
    let hex = "0123456789ABCDEF";
    var escaped: u8[>..] = [];
    for byte in url.Path {
        if request_url_escaped_path_byte_is_safe(byte) { escaped.push(byte); }
        else {
            escaped.push('%');
            escaped.push(hex[(byte >> 4) as! i64]);
            escaped.push(hex[(byte & 0x0F) as! i64]);
        }
    }
    return escaped;
}

// RequestURLEscapedFragment matches url.URL.EscapedFragment, preserving a
// valid RawFragment hint and otherwise escaping the decoded fragment.
fn RequestURLEscapedFragment(url: const RequestURLInfo&) -> u8[>..] {
    if url.RawFragment.len > 0 && request_url_raw_fragment_is_valid(url.RawFragment, url.Fragment) {
        return str(url.RawFragment);
    }
    let hex = "0123456789ABCDEF";
    var escaped: u8[>..] = [];
    for byte in url.Fragment {
        if request_url_escaped_fragment_byte_is_safe(byte) { escaped.push(byte); }
        else {
            escaped.push('%');
            escaped.push(hex[(byte >> 4) as! i64]);
            escaped.push(hex[(byte & 0x0F) as! i64]);
        }
    }
    return escaped;
}

// RequestURLString matches url.URL.String for the fields represented by
// RequestURLInfo, including opaque URLs and user/password presence.
fn RequestURLString(url: const RequestURLInfo&) -> u8[>..] {
    return request_url_string(url, false);
}

// RequestURLMarshalBinary matches url.URL.MarshalBinary by returning URL.String.
fn RequestURLMarshalBinary(url: const RequestURLInfo&) -> u8[>..] {
    return RequestURLString(url);
}

// RequestURLAppendBinary matches url.URL.AppendBinary by appending URL.String
// to caller-owned bytes and preserving the existing prefix.
fn RequestURLAppendBinary(url: const RequestURLInfo&, destination: u8[>..]&) {
    destination.append(RequestURLString(url));
}

// RequestURLUnmarshalBinary matches url.URL.UnmarshalBinary. The destination
// remains unchanged when parsing fails.
fn RequestURLUnmarshalBinary(text: const u8[:], destination: RequestURLInfo&) -> bool {
    var parsed = RequestURLInfo { .. };
    if !RequestURLParse(text, parsed) { return false; }
    request_url_info_copy(parsed, destination);
    return true;
}

// RequestURLRedacted matches url.URL.Redacted by hiding only a present
// password before formatting the URL.
fn RequestURLRedacted(url: const RequestURLInfo&) -> u8[>..] {
    return request_url_string(url, true);
}

fn request_url_string(url: const RequestURLInfo&, redact_password: bool) -> u8[>..] {
    var rendered: u8[>..] = [];
    if url.Scheme.len > 0 {
        rendered.append(url.Scheme);
        rendered.push(':');
    }
    if url.Opaque.len > 0 {
        rendered.append(url.Opaque);
    } else {
        if url.Scheme.len > 0 || url.Host.len > 0 || url.UserPresent {
            if !(url.OmitHost && url.Host.len == 0 && !url.UserPresent) {
                if url.Host.len > 0 || url.Path.len > 0 || url.UserPresent { rendered.append("//"); }
                if url.UserPresent {
                    rendered.append(request_url_escape_userinfo(url.User));
                    if url.PasswordSet {
                        rendered.push(':');
                        rendered.append(request_url_escape_userinfo(
                            if redact_password { "xxxxx" } else { url.Password },
                        ));
                    }
                    rendered.push('@');
                }
                if url.Host.len > 0 { rendered.append(request_url_escape_host(url.Host)); }
            }
        }
        let escaped_path = RequestURLEscapedPath(url);
        if escaped_path.len > 0 && escaped_path[0] != '/' && url.Host.len > 0 { rendered.push('/'); }
        if rendered.len == 0 {
            let slash = find(escaped_path, "/");
            let first_segment = if slash < 0 { escaped_path } else { escaped_path[..slash] };
            if find(first_segment, ":") >= 0 { rendered.append("./"); }
        }
        rendered.append(escaped_path);
    }
    if url.ForceQuery || url.RawQuery.len > 0 {
        rendered.push('?');
        rendered.append(url.RawQuery);
    }
    if url.Fragment.len > 0 {
        rendered.push('#');
        rendered.append(RequestURLEscapedFragment(url));
    }
    return rendered;
}

// RequestURLRequestURI matches url.URL.RequestURI, including opaque URLs,
// empty-path slash fallback, and forced empty queries.
fn RequestURLRequestURI(url: const RequestURLInfo&) -> u8[>..] {
    var request_uri: u8[>..] = if url.Opaque.len > 0 {
        if starts_with(url.Opaque, "//") { str(url.Scheme, ":", url.Opaque) } else { copy(url.Opaque) }
    } else {
        RequestURLEscapedPath(url)
    };
    if url.Opaque.len == 0 && request_uri.len == 0 { request_uri = "/"; }
    if url.ForceQuery || url.RawQuery.len > 0 {
        request_uri.push('?');
        request_uri.append(url.RawQuery);
    }
    return request_uri;
}

// RequestURLRawQuery returns the raw query component without decoding it.
fn RequestURLRawQuery(req: const http::Request&) -> u8[>..] {
    var parts = RequestURLInfo { .. };
    RequestURLComponents(req, parts);
    return copy(parts.RawQuery);
}

// RequestURLIsAbs matches url.URL.IsAbs: a nonempty scheme is absolute.
fn RequestURLIsAbs(url: const RequestURLInfo&) -> bool {
    return url.Scheme.len > 0;
}

// RequestURLHostname matches url.URL.Hostname, removing a valid numeric port
// and any surrounding IPv6 brackets from the parsed host.
fn RequestURLHostname(url: const RequestURLInfo&) -> u8[>..] {
    let port_at = request_url_host_port_colon(url.Host);
    let host = if port_at >= 0 { url.Host[..port_at] } else { url.Host };
    if host.len >= 2 && host[0] == '[' && host[host.len - 1] == ']' {
        return str(host[1..host.len - 1]);
    }
    return str(host);
}

// RequestURLPort matches url.URL.Port and returns only a numeric port.
fn RequestURLPort(url: const RequestURLInfo&) -> u8[>..] {
    let port_at = request_url_host_port_colon(url.Host);
    if port_at < 0 { return []; }
    return str(url.Host[port_at + 1..]);
}

// RequestURLUsername matches url.Userinfo.Username. Check UserPresent to
// distinguish absent user-info from a present empty username.
fn RequestURLUsername(url: const RequestURLInfo&) -> u8[>..] {
    if !url.UserPresent { return []; }
    return str(url.User);
}

// RequestURLPassword matches url.Userinfo.Password and preserves whether an
// explicitly empty password was present.
fn RequestURLPassword(url: const RequestURLInfo&) -> u8[>..], bool {
    if !url.UserPresent || !url.PasswordSet { return [], false; }
    return str(url.Password), true;
}

// RequestURLParse fills caller-owned fields from a valid URL reference,
// matching net/url.Parse for path, authority, query, opaque, and fragment
// components. Query escapes remain raw, as they do in url.URL.
fn RequestURLParse(raw_reference: const u8[:], result: RequestURLInfo&) -> bool {
    request_url_parse_components([], false, result);
    if !request_url_parse_input_valid(raw_reference) { return false; }
    let fragment_at = find(raw_reference, "#");
    let without_fragment = if fragment_at < 0 { raw_reference } else { raw_reference[..fragment_at] };
    if without_fragment.len >= 2 && without_fragment[0] == '/' && without_fragment[1] == '/' &&
        (without_fragment.len == 2 || without_fragment[2] != '/') {
        request_url_parse_components(str("http:", without_fragment), false, result);
        result.Scheme = "";
    } else {
        request_url_parse_components(without_fragment, false, result);
    }

    if fragment_at >= 0 {
        let raw_fragment = raw_reference[fragment_at + 1..];
        if !http::decode(raw_fragment, result.Fragment, false) {
            request_url_parse_components([], false, result);
            return false;
        }
        if RequestURLEscapedFragment(result) != raw_fragment { result.RawFragment = str(raw_fragment); }
    }
    return true;
}

// RequestURLParse matches url.URL.Parse against a caller-owned base URL.
// A bad reference returns false without changing result.
fn RequestURLParse(
    base:          const RequestURLInfo&,
    raw_reference: const u8[:],
    result:        RequestURLInfo&,
) -> bool {
    var reference = RequestURLInfo { .. };
    if !RequestURLParse(raw_reference, reference) { return false; }
    RequestURLResolveReference(base, reference, result);
    return true;
}

// RequestURLParseRequestURI matches url.ParseRequestURI. It treats a literal
// '#' as request-path content and preserves result when parsing fails.
fn RequestURLParseRequestURI(raw_request_uri: const u8[:], result: RequestURLInfo&) -> bool {
    if !request_url_parse_request_uri_input_valid(raw_request_uri) { return false; }
    var parsed = RequestURLInfo { .. };
    request_url_parse_components(raw_request_uri, false, parsed);
    request_url_info_copy(parsed, result);
    return true;
}

fn request_url_parse_input_valid(raw_reference: const u8[:]) -> bool {
    for byte in raw_reference { if byte < 0x20 || byte == 0x7F { return false; } }
    let fragment_at = find(raw_reference, "#");
    let without_fragment = if fragment_at < 0 { raw_reference } else { raw_reference[..fragment_at] };
    let query_at = find(without_fragment, "?");
    let escaped_components = if query_at < 0 { without_fragment } else { without_fragment[..query_at] };
    if !request_url_percent_escapes_valid(escaped_components) { return false; }
    if fragment_at >= 0 && !request_url_percent_escapes_valid(raw_reference[fragment_at + 1..]) {
        return false;
    }

    let scheme_end = request_url_scheme_end(escaped_components);
    if scheme_end < 0 && !starts_with(escaped_components, "/") {
        let slash = find(escaped_components, "/");
        let first_segment = if slash < 0 { escaped_components } else { escaped_components[..slash] };
        if find(first_segment, ":") >= 0 { return false; }
    }

    var authority_start = -1;
    var scheme: const u8[:] = escaped_components[..0];
    if scheme_end > 0 {
        scheme = escaped_components[..scheme_end];
        if escaped_components.len >= scheme_end + 3 && escaped_components[scheme_end + 1] == '/' &&
            escaped_components[scheme_end + 2] == '/' {
            authority_start = scheme_end + 3;
        }
    } else if starts_with(escaped_components, "//") && !starts_with(escaped_components, "///") {
        authority_start = 2;
    }
    if authority_start >= 0 {
        let slash = find(escaped_components[authority_start..], "/");
        let authority_end = if slash < 0 { escaped_components.len } else { authority_start + slash };
        if !request_url_authority_is_valid(scheme, escaped_components[authority_start..authority_end]) {
            return false;
        }
    }
    return true;
}

fn request_url_parse_request_uri_input_valid(raw_request_uri: const u8[:]) -> bool {
    for byte in raw_request_uri { if byte < 0x20 || byte == 0x7F { return false; } }
    if raw_request_uri.len == 0 { return false; }
    if raw_request_uri == "*" { return true; }

    let query_at = find(raw_request_uri, "?");
    let escaped_components = if query_at < 0 { raw_request_uri } else { raw_request_uri[..query_at] };
    if !request_url_percent_escapes_valid(escaped_components) { return false; }

    let scheme_end = request_url_scheme_end(escaped_components);
    if scheme_end < 0 && raw_request_uri[0] != '/' { return false; }
    if scheme_end > 0 && escaped_components.len >= scheme_end + 3 &&
        escaped_components[scheme_end + 1] == '/' && escaped_components[scheme_end + 2] == '/' {
        let authority_start = scheme_end + 3;
        let slash = find(escaped_components[authority_start..], "/");
        let authority_end = if slash < 0 { escaped_components.len } else { authority_start + slash };
        if !request_url_authority_is_valid(escaped_components[..scheme_end],
            escaped_components[authority_start..authority_end]) {
            return false;
        }
    }
    return true;
}

fn request_url_authority_is_valid(scheme: const u8[:], authority: const u8[:]) -> bool {
    var at = -1;
    for index in authority.len { if authority[index] == '@' { at = index; } }
    let host = if at < 0 { authority } else { authority[at + 1..] };
    if at >= 0 {
        for byte in authority[..at] {
            let alpha = (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z');
            let digit = byte >= '0' && byte <= '9';
            if !alpha && !digit && byte != '-' && byte != '.' && byte != '_' && byte != ':' &&
                byte != '~' && byte != '!' && byte != '$' && byte != '&' && byte != '\'' &&
                byte != '(' && byte != ')' && byte != '*' && byte != '+' && byte != ',' &&
                byte != ';' && byte != '=' && byte != '%' && byte != '@' {
                return false;
            }
        }
    }
    if host.len == 0 { return true; }
    if host[0] == '[' {
        let close = find(host, "]");
        if close <= 1 || find(host[close + 1..], "[") >= 0 { return false; }
        let literal = host[1..close];
        let zone_at = find(literal, "%25");
        let address = if zone_at < 0 { literal } else { literal[..zone_at] };
        if !request_url_ipv6_is_valid(address) { return false; }
        if zone_at >= 0 {
            let zone = literal[zone_at + 3..];
            if zone.len == 0 || !request_url_ipv6_zone_is_valid(zone) { return false; }
        } else if find(literal, "%") >= 0 { return false; }
        let suffix = host[close + 1..];
        if suffix.len == 0 { return true; }
        if suffix[0] != ':' { return false; }
        return request_url_port_is_valid(suffix[1..]);
    }
    if find(host, "[") >= 0 || find(host, "]") >= 0 { return false; }
    if !request_url_host_is_valid(host) { return false; }
    var colon = -1;
    var colon_count = 0;
    for index in host.len {
        if host[index] == ':' { colon = index; colon_count++; }
    }
    if colon_count > 1 && (scheme == "http" || scheme == "https") { return false; }
    if colon >= 0 && !request_url_port_is_valid(host[colon + 1..]) { return false; }
    return true;
}

fn request_url_host_is_valid(host: const u8[:]) -> bool {
    var index = 0;
    while index < host.len {
        let byte = host[index];
        if byte == '%' {
            if index + 2 >= host.len { return false; }
            let high = request_url_hex_value(host[index + 1]);
            let low = request_url_hex_value(host[index + 2]);
            if high < 0 || low < 0 { return false; }
            let decoded = (high << 4) | low;
            if decoded < 128 && decoded != '%' { return false; }
            index += 3;
            continue;
        }
        if byte < 128 && !request_url_host_byte_is_valid(byte) { return false; }
        index++;
    }
    return true;
}

fn request_url_host_byte_is_valid(byte: u8) -> bool {
    let alpha = (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z');
    let digit = byte >= '0' && byte <= '9';
    return alpha || digit || byte == '-' || byte == '.' || byte == '_' || byte == '~' ||
        byte == '!' || byte == '$' || byte == '&' || byte == '\'' || byte == '(' ||
        byte == ')' || byte == '*' || byte == '+' || byte == ',' || byte == ';' ||
        byte == '=' || byte == ':';
}

fn request_url_ipv6_zone_is_valid(zone: const u8[:]) -> bool {
    var index = 0;
    while index < zone.len {
        let byte = zone[index];
        if byte == '%' {
            if index + 2 >= zone.len { return false; }
            let high = request_url_hex_value(zone[index + 1]);
            let low = request_url_hex_value(zone[index + 2]);
            if high < 0 || low < 0 { return false; }
            let decoded = (high << 4) | low;
            if decoded < 128 && decoded != '%' && decoded != ' ' &&
                !request_url_host_byte_is_valid(decoded as! u8) {
                return false;
            }
            index += 3;
            continue;
        }
        if byte < 128 && !request_url_host_byte_is_valid(byte) { return false; }
        index++;
    }
    return true;
}

fn request_url_ipv6_is_valid(address: const u8[:]) -> bool {
    if address.len == 0 { return false; }
    let compression = find(address, "::");
    if compression < 0 {
        let _, count, valid = request_url_ipv6_side(address);
        return valid && count == 8;
    }
    if find(address[compression + 2..], "::") >= 0 { return false; }
    let left, left_count, left_valid = request_url_ipv6_side(address[..compression]);
    let right, right_count, right_valid = request_url_ipv6_side(address[compression + 2..]);
    return left_valid && right_valid && left_count + right_count < 8;
}

fn request_url_ipv6_side(side: const u8[:]) -> i64[8], i64, bool {
    var groups: i64[8] = [0; 8];
    if side.len == 0 { return groups, 0, true; }
    let components = S::Split(side, ":");
    var count = 0;
    for component_index in components.len {
        let component = components[component_index];
        if component.len == 0 { return groups, count, false; }
        if find(component, ".") >= 0 {
            if component_index != components.len - 1 || count > 6 { return groups, count, false; }
            let address, valid = request_url_ipv4_value(component);
            if !valid { return groups, count, false; }
            groups[count] = (address >> 16) & 65535;
            groups[count + 1] = address & 65535;
            count += 2;
            continue;
        }
        if component.len > 4 || count >= 8 { return groups, count, false; }
        var value = 0;
        for byte in component {
            let digit = request_url_hex_value(byte);
            if digit < 0 { return groups, count, false; }
            value = value * 16 + digit;
        }
        groups[count] = value;
        count++;
    }
    return groups, count, true;
}

fn request_url_ipv4_value(address: const u8[:]) -> i64, bool {
    let octets = S::Split(address, ".");
    if octets.len != 4 { return 0, false; }
    var value: i64 = 0;
    for index in octets.len {
        let octet = octets[index];
        if octet.len == 0 || (octet.len > 1 && octet[0] == '0') { return 0, false; }
        var part = 0;
        for byte in octet {
            if byte < '0' || byte > '9' { return 0, false; }
            part = part * 10 + (byte - '0');
            if part > 255 { return 0, false; }
        }
        value = (value << 8) | part;
    }
    return value, true;
}

fn request_url_port_is_valid(port: const u8[:]) -> bool {
    for byte in port { if byte < '0' || byte > '9' { return false; } }
    return true;
}

// RequestURLResolveReference fills caller-owned storage with the result of
// url.URL.ResolveReference, including query and fragment inheritance.
fn RequestURLResolveReference(
    base:      const RequestURLInfo&,
    reference: const RequestURLInfo&,
    result:    RequestURLInfo&,
) {
    var base_value = RequestURLInfo { .. };
    var reference_value = RequestURLInfo { .. };
    request_url_info_copy(base, base_value);
    request_url_info_copy(reference, reference_value);
    request_url_info_copy(reference_value, result);
    if reference_value.Scheme.len == 0 { result.Scheme = str(base_value.Scheme); }

    if reference_value.Scheme.len > 0 || reference_value.Host.len > 0 || reference_value.UserPresent {
        let path = request_url_resolve_path(RequestURLEscapedPath(reference_value), []);
        request_url_set_escaped_path(path, result);
        return;
    }
    if reference_value.Opaque.len > 0 {
        result.User = [];
        result.Password = [];
        result.UserPresent = false;
        result.PasswordSet = false;
        result.Host = [];
        result.Path = [];
        result.RawPath = [];
        return;
    }
    if reference_value.Path.len == 0 && !reference_value.ForceQuery && reference_value.RawQuery.len == 0 {
        result.RawQuery = str(base_value.RawQuery);
        if reference_value.Fragment.len == 0 {
            result.Fragment = str(base_value.Fragment);
            result.RawFragment = str(base_value.RawFragment);
        }
    }
    if reference_value.Path.len == 0 && base_value.Opaque.len > 0 {
        result.Opaque = str(base_value.Opaque);
        result.User = [];
        result.Password = [];
        result.UserPresent = false;
        result.PasswordSet = false;
        result.Host = [];
        result.Path = [];
        result.RawPath = [];
        return;
    }

    result.Host = str(base_value.Host);
    result.User = str(base_value.User);
    result.Password = str(base_value.Password);
    result.UserPresent = base_value.UserPresent;
    result.PasswordSet = base_value.PasswordSet;
    let path = request_url_resolve_path(RequestURLEscapedPath(base_value), RequestURLEscapedPath(reference_value));
    request_url_set_escaped_path(path, result);
}

// RequestURLJoinPath matches URL.JoinPath over already escaped path elements.
// It fills caller-owned result with the base URL fields and the cleaned path.
// A malformed percent escape leaves result as an unchanged copy of base,
// matching Go's URL.JoinPath method, which does not return its internal error.
fn RequestURLJoinPath(
    base:     const RequestURLInfo&,
    elements: const u8[:][>..]&,
    result:   RequestURLInfo&,
) {
    request_url_info_copy(base, result);
    let escaped_path = request_url_join_path_escaped(RequestURLEscapedPath(base), elements);
    var decoded_path: u8[>..] = [];
    if !http::decode(escaped_path, decoded_path, false) { return; }
    request_url_set_escaped_path(escaped_path, result);
}

// RequestURLJoinPath matches the package-level url.JoinPath form. It returns
// false for an invalid base URL or malformed element escape and clears result.
fn RequestURLJoinPath(
    base:     const u8[:],
    elements: const u8[:][>..]&,
    result:   u8[>..]&,
) -> bool {
    result = [];
    var parsed_base = RequestURLInfo { .. };
    if !RequestURLParse(base, parsed_base) { return false; }
    let escaped_path = request_url_join_path_escaped(RequestURLEscapedPath(parsed_base), elements);
    var decoded_path: u8[>..] = [];
    if !http::decode(escaped_path, decoded_path, false) { return false; }
    var joined_url = RequestURLInfo { .. };
    RequestURLJoinPath(parsed_base, elements, joined_url);
    result = RequestURLString(joined_url);
    return true;
}

fn request_url_join_path_escaped(base_path: const u8[:], elements: const u8[:][>..]&) -> u8[>..] {
    var source: u8[>..] = [];
    let relative = base_path.len == 0 || base_path[0] != '/';
    if relative { source.push('/'); }
    source.append(base_path);
    for element in elements {
        source.push('/');
        source.append(element);
    }

    let keep_trailing_slash = if elements.len > 0 {
        ends_with(elements[elements.len - 1], "/")
    } else { ends_with(base_path, "/") };
    var segment_starts:  i64[>..] = [];
    var segment_lengths: i64[>..] = [];
    var segment_count:   i64      = 0;
    var cursor:          i64      = 1;
    while cursor <= source.len {
        let remainder = source[cursor..];
        let slash = find(remainder, "/");
        let segment_end = if slash < 0 { source.len } else { cursor + slash };
        let segment = source[cursor..segment_end];
        if segment == ".." {
            if segment_count > 0 { segment_count--; }
        } else if segment.len > 0 && segment != "." {
            if segment_count == segment_starts.len {
                segment_starts.push(cursor);
                segment_lengths.push(segment.len);
            } else {
                segment_starts[segment_count] = cursor;
                segment_lengths[segment_count] = segment.len;
            }
            segment_count++;
        }
        if slash < 0 { break; }
        cursor = segment_end + 1;
    }

    var cleaned: u8[>..] = if relative { [] } else { "/" };
    for index in segment_count {
        if (relative && cleaned.len > 0) || (!relative && cleaned.len > 1) { cleaned.push('/'); }
        let start = segment_starts[index];
        cleaned.append(source[start..start + segment_lengths[index]]);
    }
    if keep_trailing_slash && cleaned.len > 0 && !ends_with(cleaned, "/") { cleaned.push('/'); }
    if relative && base_path.len == 0 && elements.len == 0 { cleaned = "/"; }
    return cleaned;
}

fn request_url_info_copy(source: const RequestURLInfo&, destination: RequestURLInfo&) {
    destination.Scheme = str(source.Scheme);
    destination.Opaque = str(source.Opaque);
    destination.User = str(source.User);
    destination.Password = str(source.Password);
    destination.UserPresent = source.UserPresent;
    destination.PasswordSet = source.PasswordSet;
    destination.Host = str(source.Host);
    destination.Path = str(source.Path);
    destination.RawPath = str(source.RawPath);
    destination.OmitHost = source.OmitHost;
    destination.ForceQuery = source.ForceQuery;
    destination.RawQuery = str(source.RawQuery);
    destination.Fragment = str(source.Fragment);
    destination.RawFragment = str(source.RawFragment);
}

fn request_url_percent_escapes_valid(value: const u8[:]) -> bool {
    var index = 0;
    while index < value.len {
        if value[index] == '%' {
            if index + 2 >= value.len || request_url_hex_value(value[index + 1]) < 0 ||
                request_url_hex_value(value[index + 2]) < 0 {
                return false;
            }
            index += 3;
        } else { index++; }
    }
    return true;
}

fn request_url_set_escaped_path(raw_path: const u8[:], result: RequestURLInfo&) {
    var decoded_path: u8[>..] = [];
    if !http::decode(raw_path, decoded_path, false) {
        result.Path = [];
        result.RawPath = [];
        return;
    }
    result.Path = str(decoded_path);
    result.RawPath = if request_url_path_escape_is_canonical(raw_path, decoded_path) { [] } else { str(raw_path) };
}

fn request_url_resolve_path(base: const u8[:], reference: const u8[:]) -> u8[>..] {
    var full: u8[>..] = [];
    if reference.len == 0 { full.append(base); }
    else if reference[0] != '/' {
        var last_slash = -1;
        for index in base.len { if base[index] == '/' { last_slash = index; } }
        if last_slash >= 0 { full.append(base[..last_slash + 1]); }
        full.append(reference);
    } else { full.append(reference); }
    if full.len == 0 { return []; }

    var resolved: u8[>..] = [];
    resolved.push('/');
    var cursor = 0;
    var first = true;
    var trailing_dot_segment = false;
    var found = true;
    while found {
        let slash = find(full[cursor..], "/");
        found = slash >= 0;
        let segment_end = if found { cursor + slash } else { full.len };
        let dot_segment = full[cursor..segment_end] == ".";
        let dotdot_segment = full[cursor..segment_end] == "..";
        trailing_dot_segment = !found && (dot_segment || dotdot_segment);
        if dot_segment { first = false; }
        else if dotdot_segment {
            var last_slash = -1;
            for index in resolved[1..].len {
                if resolved[index + 1] == '/' { last_slash = index; }
            }
            var shortened: u8[>..] = [];
            if last_slash >= 0 { shortened.append(resolved[..last_slash + 1]); }
            else { shortened.push('/'); }
            resolved = copy(shortened);
            first = resolved.len == 1;
        } else {
            if !first { resolved.push('/'); }
            resolved.append(full[cursor..segment_end]);
            first = false;
        }
        if found { cursor += slash + 1; }
    }
    if trailing_dot_segment { resolved.push('/'); }
    if resolved.len > 1 && resolved[1] == '/' {
        var trimmed: u8[>..] = [];
        trimmed.append(resolved[1..]);
        return trimmed;
    }
    return resolved;
}

fn request_url_host_port_colon(host: const u8[:]) -> i64 {
    var colon_at = -1;
    for index in host.len { if host[index] == ':' { colon_at = index; } }
    if colon_at < 0 { return -1; }
    for byte in host[colon_at + 1..] {
        if byte < '0' || byte > '9' { return -1; }
    }
    return colon_at;
}

// RequestURLComponents maps the request-target to the fields Go stores in
// Request.URL, including CONNECT authority form and opaque absolute URIs.
// The caller owns and provides the root result storage.
fn RequestURLComponents(req: const http::Request&, result: RequestURLInfo&) {
    if req.method == "CONNECT" && (req.target.len == 0 || req.target[0] != '/') {
        request_url_parse_components(str("http://", req.target), true, result);
        return;
    }
    request_url_parse_components(req.target, false, result);
}

fn request_url_parse_components(raw_target: const u8[:], clear_scheme: bool, result: RequestURLInfo&) {
    result.Scheme = "";
    result.Opaque = "";
    result.User = "";
    result.Password = "";
    result.UserPresent = false;
    result.PasswordSet = false;
    result.Host = "";
    result.Path = "";
    result.RawPath = "";
    result.OmitHost = false;
    result.ForceQuery = false;
    result.RawQuery = "";
    result.Fragment = "";
    result.RawFragment = "";
    if raw_target == "*" { result.Path = "*"; return; }
    if raw_target.len == 0 { return; }

    let scheme_end = request_url_scheme_end(raw_target);
    if scheme_end > 0 && !clear_scheme {
        result.Scheme = S::ToLower(str(raw_target[..scheme_end]));
    }
    let rest_start = if scheme_end > 0 { scheme_end + 1 } else { 0 };
    var rest = raw_target[rest_start..];
    var path_start = rest_start;
    var raw_query_start = -1;
    var raw_query_end = -1;
    var user_start = -1;
    var user_end = -1;
    var user_colon = -1;
    var host_start = -1;
    var host_end = -1;
    var opaque_start = -1;
    var opaque_end = -1;
    var raw_path_start = -1;
    var raw_path_end = -1;
    if rest.len > 0 && rest[rest.len - 1] == '?' && find(rest[..rest.len - 1], "?") < 0 {
        result.ForceQuery = true;
        rest = rest[..rest.len - 1];
    } else {
        let query = find(rest, "?");
        if query >= 0 {
            raw_query_start = rest_start + query + 1;
            raw_query_end = rest_start + rest.len;
            rest = rest[..query];
        }
    }

    if scheme_end > 0 && starts_with(rest, "//") {
        let authority_and_path = rest[2..];
        let slash = find(authority_and_path, "/");
        let authority = if slash < 0 { authority_and_path } else { authority_and_path[..slash] };
        rest = if slash < 0 { authority_and_path[..0] } else { authority_and_path[slash..] };
        var user_at = -1;
        for index in authority.len {
            if authority[index] == '@' { user_at = index; }
        }
        let authority_start = rest_start + 2;
        let authority_end = authority_start + authority.len;
        path_start = authority_end;
        if user_at >= 0 {
            user_start = authority_start;
            user_end = authority_start + user_at;
            let colon = find(authority[..user_at], ":");
            if colon >= 0 { user_colon = user_start + colon; }
            host_start = authority_start + user_at + 1;
        } else {
            host_start = authority_start;
        }
        host_end = authority_end;
    } else if scheme_end > 0 && starts_with(rest, "/") {
        result.OmitHost = true;
    } else if scheme_end > 0 && (rest.len == 0 || rest[0] != '/') {
        opaque_start = rest_start;
        opaque_end = rest_start + rest.len;
        request_url_set_opaque(raw_target, opaque_start, opaque_end, result);
        request_url_set_raw_query(raw_target, raw_query_start, raw_query_end, result);
        return;
    }

    var decoded_path: u8[>..] = [];
    if !http::decode(rest, decoded_path, false) { return; }
    if !request_url_path_escape_is_canonical(rest, decoded_path) {
        raw_path_start = path_start;
        raw_path_end = path_start + rest.len;
    }
    result.Path = copy(decoded_path);
    request_url_set_raw_path(raw_target, raw_path_start, raw_path_end, result);
    request_url_set_authority_fields(raw_target, user_start, user_end, user_colon, host_start, host_end, result);
    request_url_set_raw_query(raw_target, raw_query_start, raw_query_end, result);
}

fn request_url_set_authority_fields(
    raw_target: const u8[:], user_start: i64, user_end: i64, user_colon: i64,
    host_start: i64, host_end: i64, result: RequestURLInfo&,
) {
    if user_start >= 0 && user_end >= user_start {
        result.UserPresent = true;
        if user_colon >= 0 {
            result.PasswordSet = true;
            if !http::decode(raw_target[user_start..user_colon], result.User, false) ||
                !http::decode(raw_target[user_colon + 1..user_end], result.Password, false) {
                result.User = "";
                result.Password = "";
                result.UserPresent = false;
                result.PasswordSet = false;
            }
        } else if !http::decode(raw_target[user_start..user_end], result.User, false) {
            result.User = "";
            result.UserPresent = false;
        }
    }
    if host_start >= 0 && host_end >= host_start {
        var host: u8[>..] = [];
        if http::decode(raw_target[host_start..host_end], host, false) {
            result.Host = copy(host);
        }
    }
}

fn request_url_set_opaque(raw_target: const u8[:], start: i64, end: i64, result: RequestURLInfo&) {
    if start < 0 || end < start { return; }
    var opaque: u8[>..] = [];
    opaque.append(raw_target[start..end]);
    result.Opaque = copy(opaque);
}

fn request_url_set_raw_path(raw_target: const u8[:], start: i64, end: i64, result: RequestURLInfo&) {
    if start < 0 || end < start { return; }
    var raw_path: u8[>..] = [];
    raw_path.append(raw_target[start..end]);
    result.RawPath = copy(raw_path);
}

fn request_url_set_raw_query(raw_target: const u8[:], start: i64, end: i64, result: RequestURLInfo&) {
    if start < 0 || end < start { return; }
    var raw_query: u8[>..] = [];
    raw_query.append(raw_target[start..end]);
    result.RawQuery = copy(raw_query);
}

fn request_url_scheme_end(target: const u8[:]) -> i64 {
    for index in target.len {
        let byte = target[index];
        if (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') { continue; }
        if byte == ':' { return if index == 0 { -1 } else { index }; }
        if ((byte >= '0' && byte <= '9') || byte == '+' || byte == '-' || byte == '.') && index > 0 {
            continue;
        }
        return -1;
    }
    return -1;
}

fn request_url_path_byte_is_unescaped(byte: u8) -> bool {
    if (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || (byte >= '0' && byte <= '9') {
        return true;
    }
    return byte == '-' || byte == '.' || byte == '_' || byte == '~' || byte == '$' || byte == '&' ||
        byte == '+' ||
        byte == ',' || byte == ';' || byte == '=' || byte == ':' || byte == '@' || byte == '/';
}

fn request_url_hex_value(byte: u8) -> i64 {
    if byte >= '0' && byte <= '9' { return byte - '0'; }
    if byte >= 'a' && byte <= 'f' { return byte - 'a' + 10; }
    if byte >= 'A' && byte <= 'F' { return byte - 'A' + 10; }
    return -1;
}

fn request_url_escaped_path_byte_is_safe(byte: u8) -> bool {
    return request_url_path_byte_is_unescaped(byte) || byte == '!' || byte == '\'' || byte == '(' ||
        byte == ')' || byte == '*';
}

fn request_url_escaped_fragment_byte_is_safe(byte: u8) -> bool {
    if (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || (byte >= '0' && byte <= '9') {
        return true;
    }
    return byte == '!' || byte == '$' || byte == '&' || byte == '(' || byte == ')' || byte == '*' ||
        byte == '+' || byte == ',' || byte == '-' || byte == '.' || byte == '/' || byte == ':' ||
        byte == ';' || byte == '=' || byte == '?' || byte == '@' || byte == '_' || byte == '~';
}

fn request_url_raw_fragment_is_valid(raw_fragment: const u8[:], fragment: const u8[:]) -> bool {
    var raw_index = 0;
    var fragment_index = 0;
    while raw_index < raw_fragment.len {
        if fragment_index >= fragment.len { return false; }
        let byte = raw_fragment[raw_index];
        if byte == '%' {
            if raw_index + 2 >= raw_fragment.len { return false; }
            let high = request_url_hex_value(raw_fragment[raw_index + 1]);
            let low = request_url_hex_value(raw_fragment[raw_index + 2]);
            if high < 0 || low < 0 || (((high << 4) | low) as! u8) != fragment[fragment_index] {
                return false;
            }
            raw_index += 3;
        } else {
            if !request_url_escaped_fragment_byte_is_safe(byte) || byte != fragment[fragment_index] {
                return false;
            }
            raw_index++;
        }
        fragment_index++;
    }
    return fragment_index == fragment.len;
}

fn request_url_escape_userinfo(value: const u8[:]) -> u8[>..] {
    return request_url_escape_component(value, false);
}

fn request_url_escape_host(value: const u8[:]) -> u8[>..] {
    return request_url_escape_component(value, true);
}

fn request_url_escape_component(value: const u8[:], host: bool) -> u8[>..] {
    let hex = "0123456789ABCDEF";
    var escaped: u8[>..] = [];
    for byte in value {
        var safe = (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') ||
            (byte >= '0' && byte <= '9') || byte == '-' || byte == '.' || byte == '_' || byte == '~';
        if host {
            safe = safe || byte == '!' || byte == '$' || byte == '&' || byte == '\'' || byte == '(' ||
                byte == ')' || byte == '*' || byte == '+' || byte == ',' || byte == ';' || byte == '=' ||
                byte == ':' || byte == '[' || byte == ']' || byte == '<' || byte == '>' || byte == '"';
        } else {
            safe = safe || byte == '$' || byte == '&' || byte == '+' || byte == ',' || byte == ';' ||
                byte == '=';
        }
        if safe { escaped.push(byte); }
        else {
            escaped.push('%');
            escaped.push(hex[(byte >> 4) as! i64]);
            escaped.push(hex[(byte & 0x0F) as! i64]);
        }
    }
    return escaped;
}

fn request_url_raw_path_byte_is_valid(byte: u8) -> bool {
    return request_url_escaped_path_byte_is_safe(byte) || byte == '[' || byte == ']';
}

fn request_url_raw_path_is_valid(raw_path: const u8[:], path: const u8[:]) -> bool {
    var raw_index = 0;
    var path_index = 0;
    while raw_index < raw_path.len {
        if path_index >= path.len { return false; }
        let byte = raw_path[raw_index];
        if byte == '%' {
            if raw_index + 2 >= raw_path.len { return false; }
            let high = request_url_hex_value(raw_path[raw_index + 1]);
            let low = request_url_hex_value(raw_path[raw_index + 2]);
            if high < 0 || low < 0 || (((high << 4) | low) as! u8) != path[path_index] { return false; }
            raw_index += 3;
        } else {
            if !request_url_raw_path_byte_is_valid(byte) || byte != path[path_index] { return false; }
            raw_index++;
        }
        path_index++;
    }
    return path_index == path.len;
}

fn request_url_path_escape_is_canonical(raw_path: const u8[:], decoded_path: const u8[:]) -> bool {
    var raw_index = 0;
    var decoded_index = 0;
    while raw_index < raw_path.len {
        if decoded_index >= decoded_path.len { return false; }
        if raw_path[raw_index] == '%' {
            if raw_index + 2 >= raw_path.len { return false; }
            let high = request_url_hex_value(raw_path[raw_index + 1]);
            let low = request_url_hex_value(raw_path[raw_index + 2]);
            if high < 0 || low < 0 { return false; }
            let byte = ((high << 4) | low) as! u8;
            if request_url_path_byte_is_unescaped(byte) ||
                (raw_path[raw_index + 1] >= 'a' && raw_path[raw_index + 1] <= 'f') ||
                (raw_path[raw_index + 2] >= 'a' && raw_path[raw_index + 2] <= 'f') ||
                decoded_path[decoded_index] != byte {
                return false;
            }
            raw_index += 3;
        } else {
            if !request_url_path_byte_is_unescaped(raw_path[raw_index]) ||
                decoded_path[decoded_index] != raw_path[raw_index] {
                return false;
            }
            raw_index++;
        }
        decoded_index++;
    }
    return decoded_index == decoded_path.len;
}

// RequestProto matches Fiber's default proxy-scheme headers. The caller
// supplies transport TLS state because goose-http requests do not retain it.
fn RequestProto(req: const http::Request&, transport_tls: bool) -> u8[>..] {
    if transport_tls { return "https://"; }
    let forwarded_proto, has_forwarded_proto = RequestHeader(req, "x-forwarded-proto");
    if has_forwarded_proto {
        let comma = find(forwarded_proto, ",");
        let scheme = if comma < 0 { forwarded_proto } else { forwarded_proto[..comma] };
        return str(scheme, "://");
    }
    let forwarded_protocol, has_forwarded_protocol = RequestHeader(req, "x-forwarded-protocol");
    if has_forwarded_protocol {
        let comma = find(forwarded_protocol, ",");
        let scheme = if comma < 0 { forwarded_protocol } else { forwarded_protocol[..comma] };
        return str(scheme, "://");
    }
    let forwarded_ssl, has_forwarded_ssl = RequestHeader(req, "x-forwarded-ssl");
    if has_forwarded_ssl && forwarded_ssl == "on" { return "https://"; }
    let url_scheme, has_url_scheme = RequestHeader(req, "x-url-scheme");
    if has_url_scheme { return str(url_scheme, "://"); }
    return "http://";
}

// RequestHostURL combines W.Context.Proto and W.Context.Host semantics.
fn RequestHostURL(req: const http::Request&, transport_tls: bool) -> u8[>..] {
    return str(RequestProto(req, transport_tls), RequestHost(req));
}

// BuildRequestContext collects the request metadata represented by Go's
// RequestCommon. The caller supplies the selected action, transport peer/TLS,
// and app policy; parsed bodies are read once, and uploads/tracing remain
// adapter-owned.
fn build_request_context(
    req:        const http::Request&, body: const u8[:], config: RequestContextConfig,
    request_id: const u8[:], started_at_ns: i64, context: RequestContext&,
) {
    context.StartedAtNs = started_at_ns;
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    let debug = RequestDebug(req, input) || config.ForceDebug;
    context.RequestId = str(request_id);
    context.SessionToken = RequestSessionToken(req, input, config.CookieName);
    context.UserAgent = RequestUserAgent(req);
    context.IpAddress = RequestClientIP(req, config.RemoteIP, config.TrustForwardedHeaders);
    context.OutputFormat = RequestOutputFormat(req, input);
    context.Action = str(config.Action);
    let latitude, has_latitude = RequestInputFloat(req, input, "lat");
    context.Lat = if has_latitude { latitude } else { 0.0 };
    let longitude, has_longitude = RequestInputFloat(req, input, "long");
    context.Long = if has_longitude { longitude } else { 0.0 };
    context.Now = config.Now;
    if context.Now == 0 { context.Now = time_ns() / 1000000000; }
    context.Debug = debug;
    context.IsAjax = RequestIsAjax(req);
    context.Header = [];
    let header, has_header = RequestHeader(req, config.HeaderName);
    if has_header { context.Header = str(header); }
    context.RawBody = RequestRawBody(body, debug, config.RequiredHeaderRoute);
    context.Host = RequestHostURL(req, config.TransportTLS);
}

// BuildRequestContext collects request metadata using the concurrency-safe
// random request ID fallback.
fn BuildRequestContext(req: const http::Request&, body: const u8[:], config: RequestContextConfig, context: RequestContext&) {
    let started_at_ns = clock_ns();
    let request_id = RequestId(req);
    build_request_context(req, body, config, request_id, started_at_ns, context);
}

// BuildRequestContextWithGenerator opts into lexid-compatible request IDs.
// Serialize calls sharing generator because Goose has no atomic counter here.
fn BuildRequestContextWithGenerator(
    req:     const http::Request&, body: const u8[:], config: RequestContextConfig,
    context: RequestContext&, generator: RequestIdGenerator&,
) {
    let started_at_ns = clock_ns();
    let request_id = RequestIdWithGenerator(req, generator);
    build_request_context(req, body, config, request_id, started_at_ns, context);
}

// RequestLatency reports elapsed request time in seconds, matching
// RequestCommon.Latency. BuildRequestContext initializes the monotonic start.
fn RequestLatency(context: const RequestContext&) -> f64 {
    if context.StartedAtNs <= 0 { return 0.0; }
    let elapsed_ns = clock_ns() - context.StartedAtNs;
    if elapsed_ns <= 0 { return 0.0; }
    return elapsed_ns / 1000000000.0;
}

// RequestIsAjax preserves W.Context.IsAjax: it reports whether the request
// method is POST.
fn RequestIsAjax(req: const http::Request&) -> bool {
    return req.method == "POST";
}

// NewRequestModel_ById_ByDbActor_ByAjax initializes the Go-style holder,
// creating an empty Ajax map when the caller passes an invalid Any value.
fn NewRequestModel_ById_ByDbActor_ByAjax(model: RequestModel&, id: const u8[:], db_actor: const u8[:], ajax: X::Any&) {
    model.Id = str(id);
    model.Uniq = [];
    model.AppId = [];
    model.Posts = X::AnyInvalid();
    model.Ajax = if X::AnyIsValid(ajax) { copy(ajax) } else { NewAjax() };
    model.DbActor = str(db_actor);
    model.Actor = [];
    model.Level = X::AnyInvalid();
    model.CtxIsAjax = false;
    model.Ok = false;
    model.Action = [];
}

// NewRequestModel_ByUniq_ByDbActor_ByAjax initializes the unique-ID variant.
fn NewRequestModel_ByUniq_ByDbActor_ByAjax(model: RequestModel&, uniq_id: const u8[:], db_actor: const u8[:], ajax: X::Any&) {
    model.Id = [];
    model.Uniq = str(uniq_id);
    model.AppId = [];
    model.Posts = X::AnyInvalid();
    model.Ajax = if X::AnyIsValid(ajax) { copy(ajax) } else { NewAjax() };
    model.DbActor = str(db_actor);
    model.Actor = [];
    model.Level = X::AnyInvalid();
    model.CtxIsAjax = false;
    model.Ok = false;
    model.Action = [];
}

// RequestModelSetContext copies the context's IsAjax result into the model.
fn RequestModelSetContext(model: RequestModel&, context: const RequestContext&) {
    model.CtxIsAjax = context.IsAjax;
}

// RequestModelIsAjax reads the copied context POST flag.
fn RequestModelIsAjax(model: const RequestModel&) -> bool {
    return model.CtxIsAjax;
}

// RequestModelIdInt matches W.RequestModel.IdInt and S.ToI overflow behavior.
fn RequestModelIdInt(model: const RequestModel&) -> i64 {
    return S::ToI(model.Id);
}

// RequestFirstPath matches W.Context.FirstPath for origin and absolute URIs,
// removing authority and query before returning the first path segment.
fn RequestFirstPath(req: const http::Request&) -> u8[>..] {
    var uri = req.target;
    if uri.len == 0 { return ""; }
    let scheme_end = find(uri, "://");
    if scheme_end >= 0 {
        let authority_and_path = uri[scheme_end + 3..];
        let slash = find(authority_and_path, "/");
        let query = find(authority_and_path, "?");
        if slash < 0 || (query >= 0 && query < slash) { return ""; }
        uri = authority_and_path[slash..];
    }
    let query = find(uri, "?");
    var path = if query < 0 { uri } else { uri[..query] };
    if path.len > 0 && path[0] == '/' { path = path[1..]; }
    let next_slash = find(path, "/");
    if next_slash < 0 { return str(path); }
    return str(path[..next_slash]);
}

// NewAjax creates the explicit X::Any map used by the Goose replacement for
// W.Ajax. Its values remain compatible with the JSON response shape.
fn NewAjax() -> X::Any {
    var builder = X::AnyMapBegin();
    return X::AnyMapFinish(builder);
}

// AjaxHasError reports whether the response has at least one stored error.
fn AjaxHasError(ajax: X::Any&) -> bool {
    let errors, found = X::AnyMapGetString(ajax, "errors");
    if !found { return false; }
    let count, is_array = X::AnyArrayLen(errors);
    return is_array && count > 0;
}

// AjaxInfo appends an informational message, separated by W's HTML break.
fn AjaxInfo(ajax: X::Any&, message: const u8[:]) -> bool {
    if X::AnyKind(ajax) != X::AnyKindMap { return false; }
    let previous, found = X::AnyMapGetString(ajax, "info");
    let previous_text, is_string = X::AnyAsString(previous);
    var updated: u8[>..] = [];
    if found && is_string { updated.append(previous_text); }
    if updated.len > 0 { updated.append(L::WebBR); }
    updated.append(message);
    var value = X::AnyString(updated);
    return X::AnyMapSetString(ajax, "info", value);
}

// AjaxOverwriteInfo replaces the current informational message.
fn AjaxOverwriteInfo(ajax: X::Any&, message: const u8[:]) -> bool {
    if X::AnyKind(ajax) != X::AnyKindMap { return false; }
    var value = X::AnyString(message);
    return X::AnyMapSetString(ajax, "info", value);
}

// ajax_append_error keeps errors as an X::Any array and preserves unrelated
// response fields. A malformed non-null errors value is rejected.
fn ajax_append_error(ajax: X::Any&, message: const u8[:]) -> bool {
    if X::AnyKind(ajax) != X::AnyKindMap { return false; }
    var builder = X::AnyArrayBegin();
    let previous, found = X::AnyMapGetString(ajax, "errors");
    if found && !X::AnyIsNull(previous) {
        let count, is_array = X::AnyArrayLen(previous);
        if !is_array { return false; }
        for index in count {
            let item, item_found = X::AnyArrayAt(previous, index);
            if !item_found { return false; }
            let _message, is_string = X::AnyAsString(item);
            if !is_string || !X::AnyArrayAppend(builder, item) { return false; }
        }
    }
    var item = X::AnyString(message);
    if !X::AnyArrayAppend(builder, item) { return false; }
    var errors = X::AnyArrayFinish(builder);
    if !X::AnyMapSetString(ajax, "errors", errors) { return false; }
    var success = X::AnyBool(false);
    if !X::AnyMapSetString(ajax, "is_success", success) { return false; }
    return true;
}

// AjaxError appends a nonempty error and marks the response unsuccessful.
fn AjaxError(ajax: X::Any&, message: const u8[:]) -> const u8[:] {
    if message.len == 0 { return message; }
    if ajax_append_error(ajax, message) {
        L::ParentDescribe(str("Ajax error: ", message));
    }
    return message;
}

// AjaxErrorIf adapts Go's error argument to an explicit is_error flag. As in
// Go, a true flag with an empty message reports an error without appending it.
fn AjaxErrorIf(ajax: X::Any&, is_error: bool, message: const u8[:]) -> bool {
    if !L::IsError(is_error, message) { return false; }
    if message.len > 0 { ajax_append_error(ajax, message); }
    return true;
}

// AjaxLastError returns the last string in the errors array, or an empty string.
fn AjaxLastError(ajax: X::Any&) -> u8[>..] {
    let errors, found = X::AnyMapGetString(ajax, "errors");
    if !found { return []; }
    let count, is_array = X::AnyArrayLen(errors);
    if !is_array || count == 0 { return []; }
    let item, item_found = X::AnyArrayAt(errors, count - 1);
    if !item_found { return []; }
    let message, is_string = X::AnyAsString(item);
    if !is_string { return []; }
    return str(message);
}

// AjaxClearErrors resets the errors array without changing is_success, matching
// W.Ajax.ClearErrors.
fn AjaxClearErrors(ajax: X::Any&) -> bool {
    if X::AnyKind(ajax) != X::AnyKindMap { return false; }
    var errors = X::AnyEmptyArray();
    return X::AnyMapSetString(ajax, "errors", errors);
}

// AjaxTestError reports the supplied error and returns the resulting error state.
fn AjaxTestError(ajax: X::Any&, is_error: bool, message: const u8[:]) -> bool {
    if L::IsError(is_error, message) { AjaxError(ajax, message); }
    return AjaxHasError(ajax);
}

// PostsGetBool matches W.Posts.GetBool on a decoded form value. Its false
// markers are intentionally case-sensitive for compatibility with existing handlers.
fn PostsGetBool(value: const u8[:]) -> bool {
    return !(value.len == 0 || value == "0" || value == "f" || value == "false");
}

// RequestPostFieldsCacheInit parses form fields once and preserves subsequent
// caller edits, matching W.Context.Posts. The return value is the cached parse
// status, including on later calls.
fn RequestPostFieldsCacheInit(
    req: const http::Request&, body: const u8[:], cache: RequestPostFieldsCache&,
) -> bool {
    if cache.Initialized { return cache.Valid; }
    let values, valid = W2Http::RequestPostFields(req, body);
    cache.Values = copy(values);
    cache.Valid = valid;
    cache.Initialized = true;
    return valid;
}

// PostsString and PostsNewlineString format a decoded string-valued form map
// like W.Posts. Password values are fully masked before non-password values
// are truncated at the legacy byte limits.
fn PostsString(values: X::Any&) -> u8[>..], bool {
    return posts_format(values, " | ", 64);
}

fn PostsNewlineString(values: X::Any&) -> u8[>..], bool {
    return posts_format(values, "\n\t", 4096);
}

fn posts_format(values: X::Any&, separator: const u8[:], max_bytes: i64) -> u8[>..], bool {
    let count, map_valid = X::AnyMapLen(values);
    if !map_valid { return [], false; }

    var order: i64[>..] = [];
    for index in count {
        let key, item, entry_valid = X::AnyMapEntry(values, index);
        if !entry_valid { return [], false; }
        let _, key_valid = X::AnyAsString(key);
        let _, value_valid = X::AnyAsString(item);
        if !key_valid || !value_valid { return [], false; }
        order.push(index);
    }
    sort(order) { left, right => posts_map_key_less(values, left, right) };

    var result: u8[>..] = [];
    for index in order.len {
        let key, item, entry_valid = X::AnyMapEntry(values, order[index]);
        if !entry_valid { return [], false; }
        let key_text, key_valid = X::AnyAsString(key);
        if !key_valid { return [], false; }
        if index + 1 < order.len {
            let next_key, _, next_valid = X::AnyMapEntry(values, order[index + 1]);
            if !next_valid { return [], false; }
            let next_text, next_text_valid = X::AnyAsString(next_key);
            if !next_text_valid { return [], false; }
            if next_text == key_text { continue; }
        }
        let value, value_valid = X::AnyAsString(item);
        if !value_valid { return [], false; }

        result.append(key_text);
        result.push(' ');
        if key_text == "pass" || key_text == "password" {
            result.append(S::Repeat("*", value.len));
        } else if value.len > max_bytes {
            result.append(value[..max_bytes]);
            result.append("...");
        } else {
            result.append(value);
        }
        result.append(separator);
    }
    return result, true;
}

// SessionString and SessionNewlineString format one caller-owned session's
// dynamic map like W.Session.String and NewlineString. A nil value map formats
// as empty; a non-map or unsupported value reports false.
fn SessionString(state: SessionState&) -> u8[>..], bool {
    if X::AnyKind(state.Values) == X::AnyKindNil { return [], true; }
    return M::Pretty(state.Values, " | ");
}

fn SessionNewlineString(state: SessionState&) -> u8[>..], bool {
    if X::AnyKind(state.Values) == X::AnyKindNil { return [], true; }
    return M::Pretty(state.Values, "\n\t");
}

// SessionHeaderString matches W.Session.HeaderString over the fields Goose
// keeps in SessionState.
fn SessionHeaderString(state: SessionState&) -> u8[>..] {
    return str(
        M::GetStr(state.Values, "id"),
        "\n\tUserAgent: ", state.UserAgent,
        "\n\tSessionKey: ", state.Key,
    );
}

// SessionIsWebMaster matches W.Context.IsWebMaster with the application-owned
// Go W.Webmasters map passed explicitly instead of read from a global.
fn SessionIsWebMaster(
    state: SessionState&, webmasters: dictionary<const u8[:], const u8[:]>&,
) -> bool {
    return M::GetStr(webmasters, M::GetStr(state.Values, "email")).len > 0;
}

// RequestLogStr matches W.Context.RequestLogStr without sending it to a
// process-global logger. Request, session, and parsed post values remain owned
// by the caller.
fn RequestLogStr(req: const http::Request&, state: SessionState&, posts: X::Any&) -> u8[>..], bool {
    let posts_text, posts_valid = PostsNewlineString(posts);
    let session_text, session_valid = SessionNewlineString(state);
    if !posts_valid || !session_valid { return [], false; }
    var path = RequestURLPath(req);
    if path.len == 0 { path = "/"; }
    let method = if RequestIsAjax(req) { "POST" } else { "GET" };
    return str(
        state.IpAddress, " | ", SessionHeaderString(state), "\n",
        "Referrer: ", RequestReferer(req), "\n",
        method, " ", path, "\n\t", posts_text,
        "\nSession:\n\t", session_text,
    ), true;
}

// RequestDebugStr matches W.Context.RequestDebugStr with the caller supplying
// the request's captured local timestamp because Goose has no live W.Context.
fn RequestDebugStr(
    req:       const http::Request&, state: SessionState&, posts: X::Any&, title: const u8[:],
    date_time: const u8[:],
) -> u8[>..], bool {
    let posts_text, posts_valid = PostsString(posts);
    let session_text, session_valid = SessionString(state);
    if !posts_valid || !session_valid { return [], false; }
    var path = RequestURLPath(req);
    if path.len == 0 { path = "/"; }
    let method = if RequestIsAjax(req) { "POST" } else { "GET" };
    return str(
        state.IpAddress, S::WebBR, state.UserAgent, S::WebBR, title, S::WebBR,
        date_time, S::WebBR, method, " ", path, S::WebBR,
        "Session: ", session_text, S::WebBR,
        posts_text, S::WebBR, S::WebBR,
    ), true;
}

// RequestHtmlStr matches W.Context.RequestHtmlStr with a caller-owned local
// timestamp, keeping the formatting deterministic and the clock explicit.
fn RequestHtmlStr(
    req: const http::Request&, state: SessionState&, date_time: const u8[:],
) -> u8[>..], bool {
    let session_text, session_valid = SessionString(state);
    if !session_valid { return [], false; }
    return str(
        "Request Path: ", RequestURL(req), S::WebBR,
        "Server Time: ", date_time, S::WebBR,
        "Session: ", session_text, S::WebBR,
    ), true;
}

fn posts_map_key_less(values: X::Any&, left_index: i64, right_index: i64) -> bool {
    let left_key, _, left_valid = X::AnyMapEntry(values, left_index);
    let right_key, _, right_valid = X::AnyMapEntry(values, right_index);
    if !left_valid || !right_valid { return left_index < right_index; }
    let left, left_valid = X::AnyAsString(left_key);
    let right, right_valid = X::AnyAsString(right_key);
    if !left_valid || !right_valid { return left_index < right_index; }
    var index = 0;
    while index < left.len && index < right.len {
        if left[index] < right[index] { return true; }
        if left[index] > right[index] { return false; }
        index++;
    }
    if left.len != right.len { return left.len < right.len; }
    return left_index < right_index;
}

fn posts_empty_json_map() -> X::Any {
    let builder = X::AnyMapBegin();
    return X::AnyMapFinish(builder);
}

// PostsGetJsonMap reads the JSON object stored in one decoded form value.
// Empty form strings match W's empty-map result; JSON null is preserved as
// X::AnyNull. The boolean distinguishes malformed JSON or a non-object root.
fn PostsGetJsonMap(value: u8[:]) -> X::Any, bool {
    if value.len == 0 { return posts_empty_json_map(), true; }
    let parsed, valid = X::AnyFromJson(value);
    if !valid { return posts_empty_json_map(), false; }
    let kind = X::AnyKind(parsed);
    if kind == X::AnyKindNil { return X::AnyNull(), true; }
    if kind != X::AnyKindMap { return posts_empty_json_map(), false; }
    return parsed, true;
}

// PostsGetJsonStrArr reads one decoded form value as a JSON5 string array.
// Goose returns the zero-valued entries decoded before a type error, matching
// Go's json5b decoder, and reports syntax or element-type failures.
fn PostsGetJsonStrArr(value: u8[:]) -> A::StringList, bool {
    if value.len == 0 { return A::NewStringList(), true; }
    return S::Json5AsStrArr(value);
}

// PostsGetJsonIntArr reads one decoded form value as a JSON5 signed integer
// array, preserving zero-valued entries when a valid element has the wrong type.
fn PostsGetJsonIntArr(value: u8[:]) -> i64[>..], bool {
    if value.len == 0 { return [], true; }
    return S::Json5AsIntArr(value);
}

// PostsGetJsonObjArr reads an array of JSON objects, allowing null elements
// and a null array as encoding/json does for []map[string]any. Values remain
// owned in X::Any, including any nested fields.
fn PostsGetJsonObjArr(value: u8[:]) -> X::Any, bool {
    if value.len == 0 { return X::AnyEmptyArray(), true; }
    let parsed, valid = X::AnyFromJson(value);
    if !valid { return X::AnyEmptyArray(), false; }
    let kind = X::AnyKind(parsed);
    if kind == X::AnyKindNil { return X::AnyNull(), true; }
    if kind != X::AnyKindArray { return X::AnyEmptyArray(), false; }
    let count, is_array = X::AnyArrayLen(parsed);
    if !is_array { return X::AnyEmptyArray(), false; }
    for index in count {
        let item, found = X::AnyArrayAt(parsed, index);
        if !found { return X::AnyEmptyArray(), false; }
        let item_kind = X::AnyKind(item);
        if item_kind != X::AnyKindNil && item_kind != X::AnyKindMap {
            return X::AnyEmptyArray(), false;
        }
    }
    return parsed, true;
}

fn HasError(response: const ResponseCommon&) -> bool {
    return response.StatusCode >= 400 || response.Error.len > 0;
}

fn SetError(response: ResponseCommon&, code: i32, message: const u8[:]) {
    response.StatusCode = code;
    response.Error = message;
}

// LegacyErrorTitle returns W.Errors' built-in title, or an empty view for an
// unmapped code. Goose has no mutable module globals, so this is the default
// table rather than a process-wide caller-mutable map.
fn LegacyErrorTitle(code: i64) -> const u8[:] {
    match code {
        0 => "Unknown Error",
        500 => "Internal Server Error",
        404 => "Page Not Found",
        403 => "Forbidden",
        503 => "Server is Overloaded",
        _ => "",
    }
}

// LegacyMimeExtension returns W.MIME2EXT's built-in extension or an empty
// view for an unmapped content type.
fn LegacyMimeExtension(content_type: const u8[:]) -> const u8[:] {
    if content_type == "application/pdf" { return "pdf"; }
    if content_type == "image/png" { return "png"; }
    if content_type == "image/jpeg" { return "jpg"; }
    if content_type == "application/zip" { return "zip"; }
    if content_type == "video/x-flv" { return "flv"; }
    if content_type == "video/mp4" { return "mp4"; }
    if content_type == "video/quicktime" { return "mov"; }
    if content_type == "video/x-msvideo" { return "avi"; }
    if content_type == "video/x-ms-wmv" { return "wmv"; }
    if content_type == "video/webm" { return "webm"; }
    if content_type == "video/3gpp" { return "3gp"; }
    if content_type == "video/mp2p" || content_type == "video/mp1s" { return "mpegps"; }
    return "";
}

// LegacyYouTubeMimeExtension returns an entry from W.YOUTUBE_MIME2EXT, or an
// empty view when the content type is not one of the built-in YouTube types.
fn LegacyYouTubeMimeExtension(content_type: const u8[:]) -> const u8[:] {
    if content_type == "video/x-flv" { return "flv"; }
    if content_type == "video/mp4" { return "mp4"; }
    if content_type == "video/quicktime" { return "mov"; }
    if content_type == "video/x-msvideo" { return "avi"; }
    if content_type == "video/x-ms-wmv" { return "wmv"; }
    if content_type == "video/webm" { return "webm"; }
    if content_type == "video/3gpp" { return "3gp"; }
    if content_type == "video/mp2p" || content_type == "video/mp1s" { return "mpegps"; }
    return "";
}

// LegacyYouTubeMimeTypes fills output with the W.YOUTUBE_MIME_LIST members in
// deterministic order. Go builds that slice from a map, so its order varies.
fn LegacyYouTubeMimeTypes(output: A::StringList&) {
    A::StringListClear(output);
    A::StringListPush(output, "video/3gpp");
    A::StringListPush(output, "video/mp1s");
    A::StringListPush(output, "video/mp2p");
    A::StringListPush(output, "video/mp4");
    A::StringListPush(output, "video/quicktime");
    A::StringListPush(output, "video/webm");
    A::StringListPush(output, "video/x-flv");
    A::StringListPush(output, "video/x-msvideo");
    A::StringListPush(output, "video/x-ms-wmv");
}

// LegacyPublicSubdir returns W.PUBLIC_SUBDIR's default directory suffix.
fn LegacyPublicSubdir() -> const u8[:] { return "public/"; }

// LegacyViewsSubdir returns W.VIEWS_SUBDIR's default directory suffix.
fn LegacyViewsSubdir() -> const u8[:] { return "views/"; }

// LegacyLogSubdir returns W.LOG_SUBDIR's default directory suffix.
fn LegacyLogSubdir() -> const u8[:] { return "logs/"; }

// LegacyDefaultFileDirPerm returns W.DEFAULT_FILEDIR_PERM's initial 0755 mode.
fn LegacyDefaultFileDirPerm() -> i64 { return 493; }

// LegacyNanosecondsPerSecond returns W.NS2SEC's duration conversion factor.
fn LegacyNanosecondsPerSecond() -> i64 { return 1000000000; }

// LegacyDefaultSessionKey returns W.SESS_KEY's initial "SK" value.
fn LegacyDefaultSessionKey() -> const u8[:] { return "SK"; }

// LegacyDefaultErrorContent returns W.ERROR_DEFAULT_CONTENT byte-for-byte.
fn LegacyDefaultErrorContent() -> u8[>..] {
    return str("\n", """
<div class="pusher" id="vm"  style="text-align: center">
	<div style="display: inline-block;">
		<div class="ui message">
			<div class="header">
				Error #{error_code}: #{error_title}
			</div>
		</div>
		<div class="ui grid">
			<div class="ui sixteen wide centered column active" style="min-height: 200px">
				<div class="eight wide centered column">
				</div>
				<div class="ui success message">
					<div class="header">
						#{requested_path}
					</div>
					<div class="detail">
						#{error_detail}
					</div>
				</div>
				<div class="ui negative message">
					<div class="header">
						<p id="err403" style="display:none">It's forbidden for you to access this page (insufficient privilege), either contact the #{webmaster} or
							try again. Use your browser's <b>Back</b> button to navigate to the page you have previously come from</p>
						<p id="err404" style="display:none">The page you requested could not be found, either contact the #{webmaster} or try again. Use your
							browser's <b>Back</b> button to navigate to the page you have previously come from</p>
						<p id="err" style="display:none">There is a possible programming mistake on this page, either contact the #{webmaster} or try again. Use
							your browser's <b>Back</b> button to navigate to the page you have previously come from</p>
						<p id="err503" style="display:none">Server is overloaded, please wait 2 minutes then try again by clicking your browser's <b>Refresh</b>
							button (F5/Ctrl+R)</p>
						<button class="ui blue button" onclick="window.history.back()">
							<i class="glyphicon glyphicon-arrow-left"></i> Take Me Back
						</button>
						<button class="ui orange button" onclick="window.location='/'">
							<i class="glyphicon glyphicon-home"></i> Take Me Home
						</button>
					</div>
				</div>
				<script>
					var code = '#{error_code}';
					if( code != '404' && code != '403' && code != '503' ) code = '';
					document.getElementById('err'+code).style.display = 'block'
				</script>
			</div>
		</div>
		<hr/>
		<div class="ui message">
			<div class="header">
				&copy; <script>document.write(new Date().getFullYear())</script> #{project_name}
			</div>
		</div>
	</div>
</div>
""", "\n");
}

// LegacyDefaultLayoutContent returns W.LAYOUT_DEFAULT_CONTENT byte-for-byte.
fn LegacyDefaultLayoutContent() -> u8[>..] {
    return str("\n", """
<!doctype html>
<html lang="en">
<head>
	<meta charset="utf-8">
	<meta http-equiv="X-UA-Compatible" content="IE=edge">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<title>#{title} | #{project_name}</title>
	<!--
	<meta name="apple-mobile-web-app-capable" content="yes">
	<meta name="apple-mobile-web-app-status-bar-style" content="black">
	<link rel="apple-touch-icon" sizes="57x57" href="/apple-icon-57x57.png">
	<link rel="apple-touch-icon" sizes="60x60" href="/apple-icon-60x60.png">
	<link rel="apple-touch-icon" sizes="72x72" href="/apple-icon-72x72.png">
	<link rel="apple-touch-icon" sizes="76x76" href="/apple-icon-76x76.png">
	<link rel="apple-touch-icon" sizes="114x114" href="/apple-icon-114x114.png">
	<link rel="apple-touch-icon" sizes="120x120" href="/apple-icon-120x120.png">
	<link rel="apple-touch-icon" sizes="144x144" href="/apple-icon-144x144.png">
	<link rel="apple-touch-icon" sizes="152x152" href="/apple-icon-152x152.png">
	<link rel="apple-touch-icon" sizes="180x180" href="/apple-icon-180x180.png">
	<link rel="icon" type="image/png" sizes="192x192" href="/android-icon-192x192.png">
	<link rel="icon" type="image/png" sizes="32x32" href="/favicon-32x32.png">
	<link rel="icon" type="image/png" sizes="96x96" href="/favicon-96x96.png">
	<link rel="icon" type="image/png" sizes="16x16" href="/favicon-16x16.png">
	-->
	<link rel="manifest" href="/manifest.json">
	<!--
	<meta name="msapplication-TileColor" content="#ffffff">
	<meta name="msapplication-TileImage" content="/ms-icon-144x144.png">
""", " ", "\n", """
	-->
	<meta name="theme-color" content="#ffffff">
</head>
<body onload="_loaded()" style="width:100%; height: 100%; overflow-x: visible">
	<div id='_backdrop'
	     style="position:absolute;top:0;left:0;width:100%;height:100%;z-index:10;text-align:center;vertical-align:middle;background-color:rgba(0, 0, 0, 0.5);">
		<img src='/img/horizontal-loading.gif'/><br/>Loading scripts, please wait..
	</div>
	#{assets}
	<script>
		var is_superadmin = '#{is_superadmin}'=='true';
		var debug_mode = '#{debug_mode}'=='true';
		function _loaded() {$( '#_backdrop' ).remove();}
	</script>
	<noscript>Please enable Javascript or use Javascript-enabled browser.</noscript>
	#{contents}
	<!-- </body></html> anti telkom ad-inject -->
</body>
</html>
""", "\n");
}

fn AddTrace(response: ResponseCommon&, action: const u8[:]) {
    begin_trace_entry(response);
    json::format_string(response.TraceEntries, action);
}

// AddAnyTrace appends a JSON-compatible X::Any value as one trace entry,
// including nested arrays and maps. Unsupported MessagePack extensions fail
// without changing the response.
fn AddAnyTrace(response: ResponseCommon&, value: X::Any&) -> bool {
    let json_value, valid = X::AnyToJson(value);
    if !valid || !db_trace_raw_json_valid(json_value) { return false; }
    let compact = compact_db_trace_json(json_value);
    begin_trace_entry(response);
    response.TraceEntries.append(compact);
    return true;
}

// AddDbChange records the string-valued form of Go's [field, old, new] trace.
fn AddDbChange(response: ResponseCommon&, field: const u8[:], old_value: const u8[:], new_value: const u8[:]) {
    begin_trace_entry(response);
    response.TraceEntries.push('[');
    json::format_string(response.TraceEntries, field);
    response.TraceEntries.push(',');
    json::format_string(response.TraceEntries, old_value);
    response.TraceEntries.push(',');
    json::format_string(response.TraceEntries, new_value);
    response.TraceEntries.push(']');
}

// AddDbChangeLogs appends a batch of typed string-valued changes in order.
fn AddDbChangeLogs(response: ResponseCommon&, changes: const DbChangeEntry[:]) {
    for change in changes { AddDbChange(response, change.Field, change.Old, change.New); }
}

fn DbTraceStringValue(value: const u8[:]) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindString, Text: value, .. };
}

fn DbTraceIntValue(value: i64) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindInt, Int: value, .. };
}

fn DbTraceUIntValue(value: u64) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindUInt, UInt: value, .. };
}

fn DbTraceFloatValue(value: f64) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindFloat, Number: value, .. };
}

fn DbTraceBoolValue(value: bool) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindBool, Bool: value, .. };
}

fn DbTraceNullValue() -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindNull, .. };
}

// DbTraceRawJsonValue embeds a nested JSON object or array after strict
// validation. The bytes are borrowed until the trace append call completes.
fn DbTraceRawJsonValue(value: const u8[:]) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindRawJson, Text: value, .. };
}

fn db_trace_raw_json_valid(value: const u8[:]) -> bool {
    if value.len == 0 { return false; }
    var nodes:   json::Node[>..] = [];
    var decoded: u8[>..]         = [];
    let root, parse_error = json::parse(value, nodes, decoded);
    return root && parse_error.len == 0;
}

// compact_db_trace_json removes JSON whitespace outside strings and applies
// encoding/json's default HTML escaping to raw nested values.
fn compact_db_trace_json(value: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    var in_string = false;
    var escaped = false;
    var index = 0;
    while index < value.len {
        let byte = value[index];
        if in_string {
            if escaped {
                output.push(byte);
                escaped = false;
            } else if byte == '\\' {
                output.push(byte);
                escaped = true;
            } else if byte == '"' {
                output.push(byte);
                in_string = false;
            } else if byte == '<' {
                output.append("\\u003c");
            } else if byte == '>' {
                output.append("\\u003e");
            } else if byte == '&' {
                output.append("\\u0026");
            } else if byte == 0xe2 && index + 2 < value.len && value[index + 1] == 0x80 && value[index + 2] == 0xa8 {
                output.append("\\u2028");
                index += 3;
                continue;
            } else if byte == 0xe2 && index + 2 < value.len && value[index + 1] == 0x80 && value[index + 2] == 0xa9 {
                output.append("\\u2029");
                index += 3;
                continue;
            } else {
                output.push(byte);
            }
        } else if byte == '"' {
            output.push(byte);
            in_string = true;
        } else if byte != ' ' && byte != '\t' && byte != '\r' && byte != '\n' {
            output.push(byte);
        }
        index += 1;
    }
    return output;
}

// SetDebugJson stores a caller-serialized JSON value for Fiber's ResponseCommon.Debug.
// The value is validated, compacted, copied, and HTML-escaped like encoding/json.
fn SetDebugJson(response: ResponseCommon&, value: const u8[:]) -> bool {
    if !db_trace_raw_json_valid(value) { return false; }
    let compact = compact_db_trace_json(value);
    response.DebugJson.clear();
    response.DebugJson.append(compact);
    response.HasDebugJson = true;
    return true;
}

// SetDebugAny serializes an explicit X::Any value for Fiber's ResponseCommon.Debug.
fn SetDebugAny(response: ResponseCommon&, value: X::Any&) -> bool {
    let json_value, valid = X::AnyToJson(value);
    if !valid { return false; }
    return SetDebugJson(response, json_value);
}

fn db_trace_value_valid(value: DbTraceValue) -> bool {
    if value.Kind == DbTraceKindRawJson { return db_trace_raw_json_valid(value.Text); }
    if value.Kind == DbTraceKindString || value.Kind == DbTraceKindInt || value.Kind == DbTraceKindUInt || value.Kind == DbTraceKindBool || value.Kind == DbTraceKindNull { return true; }
    if value.Kind == DbTraceKindFloat {
        if value.Number != value.Number { return false; }
        return value.Number == 0.0 || value.Number / 2.0 != value.Number;
    }
    return false;
}

fn append_db_trace_value(output: u8[>..]&, value: DbTraceValue) -> bool {
    if value.Kind == DbTraceKindString { json::format_string(output, value.Text); }
    else if value.Kind == DbTraceKindInt { json::format_int(output, value.Int); }
    else if value.Kind == DbTraceKindUInt { format_uint(output, value.UInt); }
    else if value.Kind == DbTraceKindFloat { json::format_number(output, value.Number); }
    else if value.Kind == DbTraceKindBool { json::format_bool(output, value.Bool); }
    else if value.Kind == DbTraceKindNull { output.append("null"); }
    else if value.Kind == DbTraceKindRawJson { output.append(compact_db_trace_json(value.Text)); }
    else { return false; }
    return true;
}

fn append_db_change_values(response: ResponseCommon&, field: const u8[:], old_value: DbTraceValue, new_value: DbTraceValue) {
    var entry: u8[>..] = [];
    entry.push('[');
    json::format_string(entry, field);
    entry.push(',');
    assert(append_db_trace_value(entry, old_value));
    entry.push(',');
    assert(append_db_trace_value(entry, new_value));
    entry.push(']');
    begin_trace_entry(response);
    response.TraceEntries.append(entry);
}

// AddDbChangeValues preserves JSON scalar and raw nested JSON values for
// [field, old, new]. Invalid values leave the trace unchanged.
fn AddDbChangeValues(response: ResponseCommon&, field: const u8[:], old_value: DbTraceValue, new_value: DbTraceValue) -> bool {
    if !db_trace_value_valid(old_value) || !db_trace_value_valid(new_value) { return false; }
    append_db_change_values(response, field, old_value, new_value);
    return true;
}

fn append_db_change_json_values(
    response: ResponseCommon&, field: const u8[:], old_value: const u8[:], new_value: const u8[:],
) {
    var entry: u8[>..] = [];
    entry.push('[');
    json::format_string(entry, field);
    entry.push(',');
    entry.append(compact_db_trace_json(old_value));
    entry.push(',');
    entry.append(compact_db_trace_json(new_value));
    entry.push(']');
    begin_trace_entry(response);
    response.TraceEntries.append(entry);
}

// AddDbChangeAnyValues stores arbitrary JSON-compatible old/new values in the
// usual [field, old, new] shape. It validates both values before appending.
fn AddDbChangeAnyValues(
    response: ResponseCommon&, field: const u8[:], old_value: X::Any&, new_value: X::Any&,
) -> bool {
    let old_json, old_valid = X::AnyToJson(old_value);
    let new_json, new_valid = X::AnyToJson(new_value);
    if !old_valid || !new_valid { return false; }
    if !db_trace_raw_json_valid(old_json) || !db_trace_raw_json_valid(new_json) { return false; }
    append_db_change_json_values(response, field, old_json, new_json);
    return true;
}

// AddDbChangeValueLogs validates the full batch before appending any entries.
fn AddDbChangeValueLogs(response: ResponseCommon&, changes: const DbChangeValueEntry[:]) -> bool {
    for change in changes {
        if !db_trace_value_valid(change.Old) || !db_trace_value_valid(change.New) { return false; }
    }
    for change in changes {
        append_db_change_values(response, change.Field, change.Old, change.New);
    }
    return true;
}

// Traces returns JSON for the string trace subset; an empty trace list is "".
fn Traces(response: const ResponseCommon&) -> u8[>..] {
    if response.TraceCount == 0 { return []; }
    var result: u8[>..] = [];
    result.push('[');
    result.append(response.TraceEntries);
    result.push(']');
    return result;
}

fn begin_trace_entry(response: ResponseCommon&) {
    if response.TraceCount > 0 { response.TraceEntries.push(','); }
    response.TraceCount += 1;
}

fn SetRedirect(response: ResponseCommon&, target: const u8[:], status: i32 = 302) {
    response.StatusCode = status;
    response.Redirect = target;
}

fn SetRequestId(response: ResponseCommon&, request_id: const u8[:]) {
    response.RequestId = str(request_id);
}

// SetSessionMaxAge applies an application-derived remaining session lifetime
// to the cookie written by BeginResponse. Zero expires it immediately.
fn SetSessionMaxAge(response: ResponseCommon&, seconds: i64) {
    response.SessionMaxAgeSeconds = seconds;
    response.HasSessionMaxAge = true;
}

// ResponseJsonWithDebug adds the caller-serialized debug value to a JSON object
// body. The body must not already contain a top-level "debug" field.
fn ResponseJsonWithDebug(response: const ResponseCommon&, body: const u8[:]) -> u8[>..], bool {
    if !response.HasDebugJson { return str(body), true; }

    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, body) { return [], false; }
    let root = S::JsonTreeRoot(tree);
    if S::JsonTreeKind(root) != S::JSON_KIND_OBJECT { return [], false; }
    if S::JsonTreeKind(S::JsonTreeMember(root, "debug")) != S::JSON_KIND_MISSING { return [], false; }

    var close = body.len - 1;
    while close >= 0 && (body[close] == ' ' || body[close] == '\t' || body[close] == '\r' || body[close] == '\n') {
        close -= 1;
    }
    if close < 0 || body[close] != '}' { return [], false; }

    var result: u8[>..] = [];
    result.append(body[..close]);
    if S::JsonTreeCount(root) > 0 { result.push(','); }
    json::format_string(result, "debug");
    result.push(':');
    result.append(response.DebugJson);
    result.append(body[close..]);
    return result, true;
}

// BeginResponse applies status, redirect, and session-cookie semantics. The
// caller then writes its JSON or text body and ends it with http::finish.
fn BeginResponse(out: http::Reply, response: const ResponseCommon&, cookie: CookieConfig) -> i32 {
    let status = if response.Redirect.len > 0 && response.StatusCode > 0 { response.StatusCode }
        else if response.Redirect.len > 0 { 302 }
        else if response.StatusCode > 0 { response.StatusCode }
        else { 200 };
    W2Http::StartResponse(out, status);
    if response.SessionToken.len > 0 {
        let clear_cookie = response.SessionToken == cookie.Logout;
        let max_age = if clear_cookie { 0 }
            else if response.HasSessionMaxAge { response.SessionMaxAgeSeconds }
            else if cookie.Days > 0 { cookie.Days * 86400 }
            else { -1 };
        let value = if clear_cookie { "" } else { response.SessionToken };
        W2Http::SetResponseCookie(
            out,
            cookie.Name,
            value,
            max_age,
            cookie.Path,
            cookie.Secure,
            cookie.HttpOnly,
            cookie.SameSite,
            cookie.Domain,
            cookie.Expires,
            cookie.Partitioned,
        );
    }
    if response.Redirect.len > 0 { W2Http::WriteResponseHeader(out, "Location", response.Redirect); }
    if response.RequestId.len > 0 { W2Http::WriteResponseHeader(out, "X-Request-Id", response.RequestId); }
    return status;
}

fn FindModel(models: const ModelSpec[:], name: const u8[:]) -> i64 {
    for index in models.len {
        if models[index].Name == name { return index; }
    }
    return -1;
}

fn FieldDefault(field: StructField) -> u8[:], bool {
    if field.IsArray { return "[]", true; }
    if field.IsMap { return "{key: 'value'}", true; }
    if field.Type == "string" || find(field.Tags, ",string") >= 0 { return "''", true; }
    if field.Type == "bool" { return "false", true; }
    if field.Type == "float32" || field.Type == "float64" { return "0.0", true; }
    return "0", true;
}

fn append_js_string(output: u8[>..]&, value: u8[:]) {
    output.push('"');
    for byte in value {
        if byte == '"' || byte == '\\' { output.push('\\'); output.push(byte); }
        else if byte == '\n' { output.append("\\n"); }
        else if byte == '\r' { output.append("\\r"); }
        else if byte == '\t' { output.append("\\t"); }
        else { output.push(byte); }
    }
    output.push('"');
}

fn append_indent(output: u8[>..]&, depth: i64) {
    for _ in (depth * 2) { output.push(' '); }
}

fn append_field_value(output: u8[>..]&, field: StructField, models: const ModelSpec[:], depth: i64) {
    let model_index = FindModel(models, field.Type);
    if model_index < 0 {
        let value, _ = FieldDefault(field);
        output.append(value);
        return;
    }

    if field.IsArray { output.append("[{\n"); }
    else { output.append("{\n"); }
    let fields = models[model_index].Fields;
    for index in fields.len {
        if fields[index].Name == "Adapter" { continue; }
        append_indent(output, depth + 1);
        output.append(LowerFirstLetter(fields[index].Name));
        output.append(": ");
        let nested, _ = FieldDefault(fields[index]);
        output.append(nested);
        output.push(',');
        let comment = ApiComment(fields[index]);
        if comment.len > 0 { output.append(" "); output.append(comment); }
        output.push('\n');
    }
    append_indent(output, depth);
    if field.IsArray { output.append("}]"); }
    else { output.push('}'); }
}

fn append_fields(output: u8[>..]&, fields: const StructField[:], models: const ModelSpec[:], depth: i64) {
    for index in fields.len {
        append_indent(output, depth);
        output.append(LowerFirstLetter(fields[index].Name));
        output.append(": ");
        append_field_value(output, fields[index], models, depth);
        output.push(',');
        let comment = ApiComment(fields[index]);
        if comment.len > 0 { output.append(" "); output.append(comment); }
        output.push('\n');
    }
}

fn append_string_list(output: u8[>..]&, values: const u8[:][:], depth: i64) {
    for index in values.len {
        append_indent(output, depth);
        append_js_string(output, values[index]);
        output.append(",\n");
    }
}

fn output_field_seen(fields: const StructField[:], index: i64) -> bool {
    for previous in index {
        if fields[previous].Name == fields[index].Name { return true; }
    }
    return false;
}

fn BuildApiDocs(config: GeneratorConfig) -> u8[>..] {
    var output: u8[>..] = [];
    output.append("// Generated from the typed Goose route descriptors for ");
    format(output, config.ProjectName);
    output.append(".\nexport const LastUpdatedAt = ");
    format(output, config.UpdatedAt);
    output.append("\nexport const APIs = {\n");
    for route_index in config.Routes.len {
        let route = config.Routes[route_index];
        if route.Name == "XXX" { continue; }
        output.append("  ");
        format(output, route.Name);
        output.append(": {\n    in: {\n");
        append_fields(output, route.InputFields, config.Models, 3);
        output.append("    },\n    out: {\n");
        for field_index in route.OutputFields.len {
            if !output_field_seen(route.OutputFields, field_index) {
                append_fields(output, route.OutputFields[field_index..field_index + 1], config.Models, 3);
            }
        }
        output.append("    },\n    read: [\n");
        append_string_list(output, route.Reads, 3);
        output.append("    ],\n    write: [\n");
        append_string_list(output, route.Writes, 3);
        output.append("    ],\n    stat: [\n");
        append_string_list(output, route.Statistics, 3);
        output.append("    ],\n    deps: [\n");
        append_string_list(output, route.Dependencies, 3);
        output.append("    ],\n    err: [\n");
        for error_index in route.Errors.len {
            append_indent(output, 3);
            output.push('[');
            format(output, route.Errors[error_index].Code);
            output.append(", ");
            append_js_string(output, route.Errors[error_index].Message);
            output.append("],\n");
        }
        output.append("    ],\n  },\n");
    }
    output.append("}\n");
    return output;
}

fn api_client_string_less(left: const u8[:], right: const u8[:]) -> bool {
    var index = 0;
    while index < left.len && index < right.len {
        if left[index] != right[index] { return left[index] < right[index]; }
        index++;
    }
    return left.len < right.len;
}

fn api_client_path_params(path: const u8[:]) -> A::StringList {
    var params = A::NewStringList();
    var from = 0;
    while from < path.len {
        let param_at = fiber_route_param_start(path, from);
        if param_at < 0 { break; }
        let name_end = fiber_route_param_name_end(path, param_at);
        if name_end <= param_at + 1 { from = param_at + 1; continue; }
        let name = path[param_at + 1..name_end];
        let required = !fiber_route_param_optional(path, param_at);
        var found = false;
        for index in (A::StringListLen(params) / 2) {
            if A::StringListAt(params, index * 2) == name { found = true; break; }
        }
        if !found {
            A::StringListPush(params, name);
            A::StringListPush(params, if required { "1" } else { "0" });
        }
        from = name_end;
    }
    return params;
}

fn api_client_json_option(value: const u8[:], wanted: const u8[:]) -> bool {
    var start = 0;
    while start <= value.len {
        let next = find(value[start..], ",");
        let end = if next < 0 { value.len } else { start + next };
        if value[start..end] == wanted { return true; }
        if next < 0 { break; }
        start = end + 1;
    }
    return false;
}

fn api_client_json_field(field: StructField, input: bool) -> u8[>..], bool, bool, bool {
    var name = if input { LowerFirstLetter(field.Name) } else { str(field.Name) };
    let tag, has_tag = field_tag_value(field.Tags, "json");
    if !has_tag { return name, false, false, false; }
    let comma = find(tag, ",");
    let tag_name = if comma < 0 { tag } else { tag[..comma] };
    if tag_name == "-" { return [], false, false, true; }
    if tag_name.len > 0 { name = str(tag_name); }
    return name, api_client_json_option(tag, "string"), api_client_json_option(tag, "omitempty"), false;
}

fn api_client_model_index(models: const ModelSpec[:], type_name: const u8[:]) -> i64 {
    var model_match = -1;
    for index in models.len {
        let name = models[index].Name;
        if !models[index].IsDomain && name == type_name { return index; }
    }
    for index in models.len {
        let name = models[index].Name;
        if models[index].IsDomain || name.len <= type_name.len || !S::EndsWith(name, str(".", type_name)) { continue; }
        if model_match >= 0 { return -1; }
        model_match = index;
    }
    if model_match >= 0 { return model_match; }
    for index in models.len {
        if models[index].IsDomain && models[index].Name == type_name { return index; }
    }
    for index in models.len {
        let name = models[index].Name;
        if !models[index].IsDomain || name.len <= type_name.len || !S::EndsWith(name, str(".", type_name)) { continue; }
        if model_match >= 0 { return -1; }
        model_match = index;
    }
    return model_match;
}

recursive fn api_client_append_type(output: u8[>..]&, type_name: const u8[:], input: bool, models: const ModelSpec[:], needed: bool[>..]&, changed: bool&) {
    if type_name.len == 0 { output.append("unknown"); return; }
    if type_name[0] == '*' {
        api_client_append_type(output, type_name[1..], input, models, needed, changed);
        output.append(" | null");
        return;
    }
    if S::StartsWith(type_name, "[]") {
        if S::StartsWith(type_name[2..], "byte") || S::StartsWith(type_name[2..], "uint8") { output.append("string"); return; }
        let pointer_element = type_name[2..].len > 0 && type_name[2..][0] == '*';
        if pointer_element { output.push('('); }
        api_client_append_type(output, type_name[2..], input, models, needed, changed);
        if pointer_element { output.append(")[]"); } else { output.append("[]"); }
        return;
    }
    if S::StartsWith(type_name, "map[") {
        let close = find(type_name, "]");
        if close < 0 { output.append("unknown"); return; }
        output.append("Record<string, ");
        api_client_append_type(output, type_name[close + 1..], input, models, needed, changed);
        output.push('>');
        return;
    }
    if type_name == "string" || type_name == "time.Time" || type_name == "net.IP" || type_name == "url.URL" || type_name == "uuid.UUID" { output.append("string"); return; }
    if type_name == "bool" { output.append("boolean"); return; }
    if type_name == "int8" || type_name == "int16" || type_name == "int32" || type_name == "uint8" || type_name == "uint16" || type_name == "uint32" || type_name == "float32" || type_name == "float64" { output.append("number"); return; }
    if type_name == "int" || type_name == "uint" || type_name == "int64" || type_name == "uint64" { output.append(if input { "ApiIntegerInput" } else { "ApiInteger" }); return; }
    if type_name == "any" || type_name == "interface{}" || type_name == "json.RawMessage" { output.append("unknown"); return; }
    if type_name == "json.Number" { output.append("number | string"); return; }
    if type_name == "rqAuth.MapSlice" { output.append("Record<string, unknown>"); return; }
    let model_index = api_client_model_index(models, type_name);
    if model_index < 0 { output.append("unknown"); return; }
    if !needed[model_index] { needed[model_index] = true; changed = true; }
    output.append(if models[model_index].IsDomain { "ApiDomain_" } else { "ApiModel_" });
    for byte in models[model_index].Name {
        if (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || (byte >= '0' && byte <= '9') || byte == '_' { output.push(byte); }
        else { output.push('_'); }
    }
    if input { output.append("Input"); }
}

fn api_client_field_type(field: StructField, input: bool, models: const ModelSpec[:], needed: bool[>..]&, changed: bool&) -> u8[>..] {
    if field.IsArray {
        if field.Type == "byte" || field.Type == "uint8" {
            return if field.IsPointer { "string | null" } else { "string" };
        }
        var element: u8[>..] = [];
        if field.ArrayElementIsPointer { element.push('('); }
        api_client_append_type(element, field.Type, input, models, needed, changed);
        if field.ArrayElementIsPointer { element.append(" | null)[]"); } else { element.append("[]"); }
        if field.IsPointer { element.append(" | null"); }
        return element;
    }
    if field.IsMap {
        var value: u8[>..] = "Record<string, ";
        api_client_append_type(value, field.Type, input, models, needed, changed);
        value.push('>');
        if field.IsPointer { value.append(" | null"); }
        return value;
    }
    var result: u8[>..] = [];
    api_client_append_type(result, field.Type, input, models, needed, changed);
    if field.IsPointer { result.append(" | null"); }
    return result;
}

fn api_client_field_stringable(field: StructField) -> bool {
    if field.IsArray || field.IsMap { return false; }
    return field.Type == "int" || field.Type == "int8" || field.Type == "int16" || field.Type == "int32" || field.Type == "int64" ||
        field.Type == "uint" || field.Type == "uint8" || field.Type == "uint16" || field.Type == "uint32" || field.Type == "uint64" ||
        field.Type == "float32" || field.Type == "float64" || field.Type == "bool";
}

fn api_client_add_property(properties: A::StringList&, name: const u8[:], type_name: const u8[:], optional: bool) {
    var updated = A::NewStringList();
    var found = false;
    for index in (A::StringListLen(properties) / 3) {
        let old_name = A::StringListAt(properties, index * 3);
        let old_type = A::StringListAt(properties, index * 3 + 1);
        let old_optional = A::StringListAt(properties, index * 3 + 2);
        if old_name == name {
            A::StringListPush(updated, name);
            A::StringListPush(updated, type_name);
            A::StringListPush(updated, if optional { "1" } else { "0" });
            found = true;
        } else {
            A::StringListPush(updated, old_name);
            A::StringListPush(updated, old_type);
            A::StringListPush(updated, old_optional);
        }
    }
    if !found {
        A::StringListPush(updated, name);
        A::StringListPush(updated, type_name);
        A::StringListPush(updated, if optional { "1" } else { "0" });
    }
    properties = copy(updated);
}

fn api_client_field_matches_path(field: StructField, property_name: const u8[:], param: const u8[:]) -> bool {
    return property_name == param || LowerFirstLetter(field.Name) == param;
}

fn api_client_route_properties(route: RouteSpec, input: bool, models: const ModelSpec[:], needed: bool[>..]&, changed: bool&) -> A::StringList {
    var properties = A::NewStringList();
    let path_params = api_client_path_params(route.Path);
    let api_client_fields = if input { route.ApiClientInputFields } else { route.ApiClientOutputFields };
    let fields = if api_client_fields.len > 0 { api_client_fields } else if input { route.InputFields } else { route.OutputFields };
    for field in fields {
        let name, string_encoded, omitempty, skip = api_client_json_field(field, input);
        if skip || name.len == 0 { continue; }
        var type_name = api_client_field_type(field, input, models, needed, changed);
        if string_encoded && api_client_field_stringable(field) { type_name = "string"; }
        var optional = input || omitempty;
        if input {
            for param_index in (A::StringListLen(path_params) / 2) {
                let param_name = A::StringListAt(path_params, param_index * 2);
                let param_required = A::StringListAt(path_params, param_index * 2 + 1) == "1";
                if param_required && api_client_field_matches_path(field, name, param_name) { optional = false; }
            }
        }
        api_client_add_property(properties, name, type_name, optional);
    }
    if input {
        for param_index in (A::StringListLen(path_params) / 2) {
            let param_name = A::StringListAt(path_params, param_index * 2);
            let param_required = A::StringListAt(path_params, param_index * 2 + 1) == "1";
            var found = false;
            for property_index in (A::StringListLen(properties) / 3) { if A::StringListAt(properties, property_index * 3) == param_name { found = true; } }
            if !found { api_client_add_property(properties, param_name, "string | number | bigint", !param_required); }
        }
    }
    return properties;
}

fn api_client_type_properties(model: ModelSpec, input: bool, models: const ModelSpec[:], needed: bool[>..]&, changed: bool&) -> A::StringList {
    var properties = A::NewStringList();
    for field in model.Fields {
        let name, string_encoded, omitempty, skip = api_client_json_field(field, input);
        if skip || name.len == 0 { continue; }
        var type_name = api_client_field_type(field, input, models, needed, changed);
        if string_encoded && api_client_field_stringable(field) { type_name = "string"; }
        api_client_add_property(properties, name, type_name, input || omitempty);
    }
    return properties;
}

fn api_client_property_name(output: u8[>..]&, name: const u8[:]) {
    var valid = name.len > 0;
    for index in name.len {
        let byte = name[index];
        if index == 0 {
            if !((byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || byte == '_' || byte == '$') { valid = false; }
        } else if !((byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || (byte >= '0' && byte <= '9') || byte == '_' || byte == '$') { valid = false; }
    }
    if valid { output.append(name); } else { append_js_string(output, name); }
}

fn append_api_client_properties(output: u8[>..]&, properties: A::StringList&) {
    for property_index in (A::StringListLen(properties) / 3) {
        let name = A::StringListAt(properties, property_index * 3);
        let type_name = A::StringListAt(properties, property_index * 3 + 1);
        let optional = A::StringListAt(properties, property_index * 3 + 2) == "1";
        output.append("\t");
        api_client_property_name(output, name);
        if optional { output.push('?'); }
        output.append(": ");
        output.append(type_name);
        output.append(";\n");
    }
}

fn BuildApiClientTypes(config: GeneratorConfig) -> u8[>..] {
    var models: ModelSpec[>..] = [];
    for model in config.Models { models.push(model); }
    for model in config.ApiClientModels { models.push(model); }
    var needed: bool[>..] = [];
    for _ in models { needed.push(false); }
    var changed = false;
    var route_order: i64[>..] = [];
    for index in config.Routes.len { if config.Routes[index].Name != "XXX" { route_order.push(index); } }
    sort(route_order) { left, right => api_client_string_less(config.Routes[left].Name, config.Routes[right].Name) };
    for route_index in route_order {
        api_client_route_properties(config.Routes[route_index], true, models, needed, changed);
        api_client_route_properties(config.Routes[route_index], false, models, needed, changed);
    }
    while changed {
        changed = false;
        for model_index in models.len {
            if !needed[model_index] { continue; }
            api_client_type_properties(models[model_index], true, models, needed, changed);
            api_client_type_properties(models[model_index], false, models, needed, changed);
        }
    }
    var output: u8[>..] = [];
    output.append("// Generated by W2.GenerateApiClient. Do not edit.\n");
    output.append("export type ApiInteger = number | string;\nexport type ApiIntegerInput = number | bigint;\n");
    output.append("export type ApiRequestOptions = { headers?: HeadersInit; signal?: AbortSignal };\n");
    output.append("export type ApiClientOptions<TRoutes extends Readonly<Record<string, string>> = typeof API_ROUTES> = { baseUrl?: string; fetchImpl?: typeof fetch; headers?: HeadersInit; routes?: TRoutes };\n");
    output.append("export interface ApiError extends Error { status: number; data: unknown; response: Response }\n\nexport declare const API_ROUTES: Readonly<{\n");
    for route_index in route_order {
        let route = config.Routes[route_index];
        output.append("\t");
        api_client_property_name(output, route.Name);
        output.append(": ");
        append_js_string(output, route.Path);
        output.append(";\n");
    }
    output.append("}>;\n\n");
    var model_order: i64[>..] = [];
    for index in models.len { if needed[index] { model_order.push(index); } }
    sort(model_order) { left, right => api_client_string_less(models[left].Name, models[right].Name) };
    for model_index in model_order {
        let model = models[model_index];
        var model_name: u8[>..] = if model.IsDomain { "ApiDomain_" } else { "ApiModel_" };
        for byte in model.Name {
            if (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || (byte >= '0' && byte <= '9') || byte == '_' { model_name.push(byte); }
            else { model_name.push('_'); }
        }
        for input in [true, false] {
            output.append("export interface ");
            output.append(model_name);
            if input { output.append("Input"); }
            output.append(" {\n");
            let properties = api_client_type_properties(model, input, models, needed, changed);
            append_api_client_properties(output, properties);
            output.append("}\n\n");
        }
    }
    for route_index in route_order {
        let route = config.Routes[route_index];
        let inputs = api_client_route_properties(route, true, models, needed, changed);
        let outputs = api_client_route_properties(route, false, models, needed, changed);
        output.append("export interface Api"); output.append(route.Name); output.append("Input {\n");
        append_api_client_properties(output, inputs);
        output.append("}\n\nexport interface Api"); output.append(route.Name); output.append("Output {\n");
        append_api_client_properties(output, outputs);
        output.append("}\n\n");
    }
    output.append("export interface ApiClient {\n");
    for route_index in route_order {
        let route = config.Routes[route_index];
        var required = false;
        let path_params = api_client_path_params(route.Path);
        for param_index in (A::StringListLen(path_params) / 2) { if A::StringListAt(path_params, param_index * 2 + 1) == "1" { required = true; } }
        output.append("\t"); output.append(route.Name);
        output.append(if required { "(input: Api" } else { "(input?: Api" });
        output.append(route.Name); output.append("Input, requestOptions?: ApiRequestOptions): Promise<Api");
        output.append(route.Name); output.append("Output>;\n");
    }
    output.append("}\n\nexport type ApiClientFor<TRoutes extends Readonly<Record<string, string>>> = { [K in keyof TRoutes]: K extends keyof ApiClient ? ApiClient[K] : (input?: Record<string, unknown>, requestOptions?: ApiRequestOptions) => Promise<unknown> };\n");
    output.append("export declare function createApiClient<TRoutes extends Readonly<Record<string, string>> = typeof API_ROUTES>(options?: ApiClientOptions<TRoutes>): ApiClientFor<TRoutes>;\nexport declare const api: ApiClient;\n");
    return output;
}

fn BuildApiClient(config: GeneratorConfig) -> u8[>..] {
    var routes: i64[>..] = [];
    for index in config.Routes.len { if config.Routes[index].Name != "XXX" { routes.push(index); } }
    sort(routes) { left, right => api_client_string_less(config.Routes[left].Name, config.Routes[right].Name) };
    var output: u8[>..] = [];
    output.append("// Generated by W2.GenerateApiClient. Do not edit.\nexport const API_ROUTES = Object.freeze({\n");
    for route_index in routes {
        let route = config.Routes[route_index];
        output.append("  "); append_js_string(output, route.Name); output.append(": "); append_js_string(output, route.Path); output.append(",\n");
    }
    output.append("});\n\n");
    output.append("function resolveApiPath(template, input) {\n");
    output.append("\tconst optional = template.replace(/(\\/?):([A-Za-z_$][\\w$]*)(?:<[^>]+>)?\\?/g, (match, slash, name) => !Object.prototype.hasOwnProperty.call(input, name) || input[name] == null ? \"\" : slash + encodeURIComponent(String(input[name])));\n");
    output.append("\treturn optional.replace(/:([A-Za-z_$][\\w$]*)(?:<[^>]+>)?/g, (match, name) => { if (!Object.prototype.hasOwnProperty.call(input, name) || input[name] == null) throw new TypeError(`Missing required API path parameter: ${name}`); return encodeURIComponent(String(input[name])); });\n}\n\n");
    output.append("function mergeHeaders(...sources) { const merged = new Headers(); for (const source of sources) { if (source != null) new Headers(source).forEach((value, name) => merged.set(name, value)); } return merged; }\n");
    output.append("const maxSafeIntegerBigInt = BigInt(Number.MAX_SAFE_INTEGER);\nconst minSafeIntegerBigInt = BigInt(Number.MIN_SAFE_INTEGER);\n");
    output.append("const jsonNumberOrStringPattern = /\"(?:\\\\.|[^\"\\\\])*\"|-?(?:0|[1-9]\\d*)(?:\\.\\d+)?(?:[eE][+-]?\\d+)?/g;\nconst jsonIntegerPattern = /^-?(?:0|[1-9]\\d*)$/;\n");
    output.append("function parseLosslessJSON(text) { return JSON.parse(String(text).replace(jsonNumberOrStringPattern, token => { if (token[0] === '\"' || !jsonIntegerPattern.test(token)) return token; const value = BigInt(token); return value > maxSafeIntegerBigInt || value < minSafeIntegerBigInt ? JSON.stringify(token) : token; })); }\n");
    output.append("const bigIntTokenPrefix = \"__W2_BIGINT__:\";\nfunction stringifyApiInput(value) { const serialized = JSON.stringify(value, (_key, item) => { if (typeof item === \"bigint\") return bigIntTokenPrefix + item.toString(); if (typeof item === \"string\" && item.startsWith(bigIntTokenPrefix)) throw new TypeError(\"API input string uses a reserved BigInt serialization prefix\"); if (typeof item === \"number\" && Number.isInteger(item) && !Number.isSafeInteger(item)) throw new TypeError(\"API input contains an unsafe integer Number; use BigInt for exact integer values\"); return item; }); return serialized === undefined ? serialized : serialized.replace(/\"__W2_BIGINT__:(-?\\d+)\"/g, \"$1\"); }\n\n");
    output.append("export function createApiClient({ baseUrl = \"/api\", fetchImpl = globalThis.fetch, headers = {}, routes = API_ROUTES } = {}) {\n");
    output.append("\tif (typeof fetchImpl !== \"function\") throw new TypeError(\"fetchImpl must be a function\");\n\tif (routes == null || typeof routes !== \"object\" || Array.isArray(routes)) throw new TypeError(\"routes must be an object\");\n\tconst client = Object.create(null); const basePath = String(baseUrl ?? \"\").replace(/\\/+$/, \"\");\n");
    output.append("\tfor (const [name, template] of Object.entries(routes)) { if (typeof template !== \"string\") throw new TypeError(`API route ${name} must be a string`); client[name] = async (input = {}, requestOptions = {}) => {\n");
    output.append("\t\tif (input == null) input = {}; if (typeof input !== \"object\" || Array.isArray(input)) throw new TypeError(\"API input must be an object\"); if (requestOptions == null) requestOptions = {}; if (typeof requestOptions !== \"object\" || Array.isArray(requestOptions)) throw new TypeError(\"request options must be an object\");\n");
    output.append("\t\tconst path = resolveApiPath(template, input); const url = basePath + (path.startsWith(\"/\") ? path : `/${path}`);\n");
    output.append("\t\tconst response = await fetchImpl(url, { method: \"POST\", credentials: \"same-origin\", headers: mergeHeaders({ Accept: \"application/json\", \"Content-Type\": \"application/json\" }, headers, requestOptions.headers), signal: requestOptions.signal, body: stringifyApiInput(input) });\n");
    output.append("\t\tconst contentType = response.headers?.get?.(\"content-type\") ?? \"\"; const text = await response.text(); const data = contentType.toLowerCase().includes(\"json\") ? parseLosslessJSON(text) : text;\n");
    output.append("\t\tif (!response.ok) { const error = new Error(`API ${name} failed with HTTP ${response.status}`); error.status = response.status; error.data = data; error.response = response; throw error; } return data; }; }\n\treturn client;\n}\n\nexport const api = createApiClient();\n");
    return output;
}

fn GenerateApiClient(config: GeneratorConfig, javascript_path: const u8[:], types_path: const u8[:]) -> bool {
    return write_file(javascript_path, BuildApiClient(config)) && write_file(types_path, BuildApiClientTypes(config));
}

struct WebRegexSpec {
    Pattern:           const u8[:],
    StartAnchored:     bool,
    EndAnchored:       bool,
    StartBoundary:     i64,
    EndBoundary:       i64,
    BoundaryPartCount: i64,
    Valid:             bool,
    BranchIndex:       i64,
}

fn web_route_regex_specs(config: GeneratorConfig) -> WebRegexSpec[>..] {
    var specs: WebRegexSpec[>..] = [];
    for route_index in config.Routes.len {
        let route = config.Routes[route_index];
        if route.Name == "XXX" { continue; }
        let compiled_route = CompileFiberRoute(route.Path);
        for compiled_regex in compiled_route.Regexes {
            if compiled_regex.IsBoundaryPart { continue; }
            var found = false;
            for spec in specs {
                if spec.Pattern == compiled_regex.Pattern
                    && spec.StartAnchored == compiled_regex.StartAnchored
                    && spec.EndAnchored == compiled_regex.EndAnchored
                    && spec.StartBoundary == compiled_regex.StartBoundary
                    && spec.EndBoundary == compiled_regex.EndBoundary
                    && spec.BoundaryPartCount == compiled_regex.BoundaryPartCount
                    && spec.BranchIndex == compiled_regex.BranchIndex {
                    found = true;
                    break;
                }
            }
            if !found {
                specs.push(WebRegexSpec {
                    Pattern:           compiled_regex.Pattern,
                    StartAnchored:     compiled_regex.StartAnchored,
                    EndAnchored:       compiled_regex.EndAnchored,
                    StartBoundary:     compiled_regex.StartBoundary,
                    EndBoundary:       compiled_regex.EndBoundary,
                    BoundaryPartCount: compiled_regex.BoundaryPartCount,
                    Valid:             compiled_regex.Valid,
                    BranchIndex:       compiled_regex.BranchIndex,
                });
            }
        }
    }
    return specs;
}

fn append_web_route_regex_globals(output: u8[>..]&, specs: const WebRegexSpec[:]) {
    for index in specs.len {
        let spec = specs[index];
        let normalized_pattern = S::ToLower(spec.Pattern);
        let expanded_pattern, expansion_ok = fiber_regex_expand_alternative_groups(normalized_pattern);
        if !expansion_ok {
            output.append("// W2 warning: regex alternative expansion exceeded 64 branches for ");
            append_js_string(output, spec.Pattern);
            output.append("; generated matching rejects this pattern.\n");
            continue;
        }
        let branches = fiber_regex_top_level_branches(expanded_pattern);
        let branch = branches[spec.BranchIndex];
        var branch_pattern: u8[>..] = [];
        if spec.BranchIndex > 0 {
            let global_flag_prefix_len = fiber_regex_inline_flag_prefix_len(expanded_pattern);
            if global_flag_prefix_len > 0 { branch_pattern.append(expanded_pattern[..global_flag_prefix_len]); }
        }
        branch_pattern.append(expanded_pattern[branch.start..branch.end]);
        let compiled_pattern, _, _, _, _, boundary_part_spans, _, _ = fiber_regex_compile_source(branch_pattern);
        if !spec.Valid {
            output.append("// W2 warning: invalid or unsupported regex constraint ");
            append_js_string(output, spec.Pattern);
            output.append("; generated matching rejects this pattern.\n");
            continue;
        }
        if spec.BoundaryPartCount > 0 {
            output.append("let w2_route_regex_parts_");
            format(output, index);
            output.append(": regex::Regex[>..] = [");
            let prefix_len = fiber_regex_inline_flag_prefix_len(compiled_pattern);
            var first_part = true;
            for span in boundary_part_spans {
                var source: u8[>..] = [];
                if prefix_len > 0 { source.append(compiled_pattern[..prefix_len]); }
                source.append(compiled_pattern[span.start..span.end]);
                let greedy_source = fiber_regex_make_greedy(source);
                source = copy(greedy_source);
                if !first_part { output.append(", "); }
                output.append("regex::compile(");
                append_js_string(output, source);
                output.push(')');
                first_part = false;
            }
            output.append("];\n");
            continue;
        }
        output.append("let w2_route_regex_");
        format(output, index);
        output.append(" = regex::compile(");
        let compiled_source = if spec.StartBoundary > 0 || spec.EndBoundary > 0 { fiber_regex_make_greedy(compiled_pattern) } else { copy(compiled_pattern) };
        append_js_string(output, compiled_source);
        output.append(");\n");
    }
    if specs.len > 0 { output.push('\n'); }
}

fn append_web_regex_matcher(output: u8[>..]&, specs: const WebRegexSpec[:]) {
    if specs.len > 0 {
        output.append("fn w2_regex_ascii_word(byte: u8) -> bool { return (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || (byte >= '0' && byte <= '9') || byte == '_'; }\n");
        output.append("fn w2_regex_boundary_matches(value: const u8[:], position: i64, boundary: i64) -> bool { if boundary == 0 { return true; } let left_word = position > 0 && position <= value.len && w2_regex_ascii_word(value[position - 1]); let right_word = position >= 0 && position < value.len && w2_regex_ascii_word(value[position]); return left_word != right_word; }\n");
        output.append("fn w2_regex_exact_match(compiled: regex::Regex&, value: const u8[:]) -> bool { let start, end = regex::find(compiled, value); return start == 0 && end == value.len; }\n");
        output.append("fn w2_regex_find_match(compiled: regex::Regex&, value: const u8[:], start_anchored: bool, end_anchored: bool, start_boundary: i64, end_boundary: i64) -> bool { if end_boundary == 0 && !end_anchored { var start = 0; while start <= value.len { if (!start_anchored || start == 0) && w2_regex_boundary_matches(value, start, start_boundary) { let relative_start, _ = regex::find(compiled, value[start..]); if relative_start == 0 { return true; } } if start_anchored { break; } start++; } return false; } var start = 0; while start <= value.len { if (!start_anchored || start == 0) && w2_regex_boundary_matches(value, start, start_boundary) { var end = if end_anchored { value.len } else { start }; while end <= value.len { if w2_regex_boundary_matches(value, end, end_boundary) && w2_regex_exact_match(compiled, value[start..end]) { return true; } end++; } } if start_anchored { break; } start++; } return false; }\n\n");
        var has_boundary_parts = false;
        for spec in specs { if spec.BoundaryPartCount > 0 { has_boundary_parts = true; break; } }
        if has_boundary_parts {
            output.append("recursive fn w2_regex_boundary_parts_match_at(parts: regex::Regex[:], value: const u8[:], part_index: i64, part_count: i64, input_at: i64, start_anchored: bool, end_anchored: bool, start_boundary: i64, end_boundary: i64) -> bool { var array_index = 0; for part in parts { if array_index != part_index { array_index++; continue; } if part_index == 0 { var start = 0; while start <= value.len { if (!start_anchored || start == 0) && w2_regex_boundary_matches(value, start, start_boundary) { var end = start; while end <= value.len { if w2_regex_exact_match(part, value[start..end]) { if part_count == 1 { if (!end_anchored || end == value.len) && w2_regex_boundary_matches(value, end, end_boundary) { return true; } } else if w2_regex_boundary_matches(value, end, 1) && w2_regex_boundary_parts_match_at(parts, value, 1, part_count, end, start_anchored, end_anchored, start_boundary, end_boundary) { return true; } } end++; } } if start_anchored { break; } start++; } return false; } var end = input_at; while end <= value.len { if w2_regex_exact_match(part, value[input_at..end]) { if part_index + 1 < part_count { if w2_regex_boundary_matches(value, end, 1) && w2_regex_boundary_parts_match_at(parts, value, part_index + 1, part_count, end, start_anchored, end_anchored, start_boundary, end_boundary) { return true; } } else if (!end_anchored || end == value.len) && w2_regex_boundary_matches(value, end, end_boundary) { return true; } } end++; } return false; } return false; }\n");
            output.append("fn w2_regex_boundary_parts_match(parts: regex::Regex[:], value: const u8[:], part_count: i64, start_anchored: bool, end_anchored: bool, start_boundary: i64, end_boundary: i64) -> bool { return w2_regex_boundary_parts_match_at(parts, value, 0, part_count, 0, start_anchored, end_anchored, start_boundary, end_boundary); }\n\n");
        }
    }
    output.append("fn w2_regex_matches(value: const u8[:], pattern: const u8[:]) -> bool {\n");
    for index in specs.len {
        let spec = specs[index];
        if !spec.Valid {
            output.append("    if pattern == ");
            append_js_string(output, spec.Pattern);
            output.append(" { return false; }\n");
        }
    }
    for index in specs.len {
        let spec = specs[index];
        if !spec.Valid { continue; }
        output.append("    if pattern == ");
        append_js_string(output, spec.Pattern);
        output.append(" {\n");
        if spec.BoundaryPartCount > 0 {
            output.append("        if w2_regex_boundary_parts_match(w2_route_regex_parts_");
            format(output, index);
            output.append(", value, ");
            format(output, spec.BoundaryPartCount);
            output.append(", ");
            output.append(if spec.StartAnchored { "true" } else { "false" });
            output.append(", ");
            output.append(if spec.EndAnchored { "true" } else { "false" });
            output.append(", ");
            format(output, spec.StartBoundary);
            output.append(", ");
            format(output, spec.EndBoundary);
            output.append(") { return true; }\n");
        } else if spec.StartBoundary > 0 || spec.EndBoundary > 0 {
            output.append("        if w2_regex_find_match(w2_route_regex_");
            format(output, index);
            output.append(", value, ");
            output.append(if spec.StartAnchored { "true" } else { "false" });
            output.append(", ");
            output.append(if spec.EndAnchored { "true" } else { "false" });
            output.append(", ");
            format(output, spec.StartBoundary);
            output.append(", ");
            format(output, spec.EndBoundary);
            output.append(") { return true; }\n");
        } else if spec.StartAnchored || spec.EndAnchored {
            output.append("        let start, end = regex::find(w2_route_regex_");
            format(output, index);
            output.append(", value);\n");
            output.append("        if start >= 0");
            if spec.StartAnchored { output.append(" && start == 0"); }
            if spec.EndAnchored { output.append(" && end == value.len"); }
            output.append(" { return true; }\n");
        } else {
            output.append("        if regex::matches(w2_route_regex_");
            format(output, index);
            output.append(", value) { return true; }\n");
        }
        output.append("    }\n");
    }
    output.append("    return false;\n}\n\n");
}

fn append_web_multiple_wildcard_matcher(output: u8[>..]&) {
    output.append("fn w2_multiple_wildcard_skip_param(path: const u8[:], param_at: i64) -> i64 {\n    let name_end = w2_route_param_name_end(path, param_at);\n    var token_end = name_end;\n    if token_end < path.len && path[token_end] == '<' { let constraint_end = w2_find_next_non_escaped_delimiter(path, token_end + 1, '>'); if constraint_end < 0 { return path.len; } token_end = constraint_end + 1; }\n    if token_end < path.len && path[token_end] == '?' { token_end++; }\n    if token_end <= param_at { return param_at + 1; }\n    return token_end;\n}\n\n");
    output.append("fn w2_multiple_wildcard_count(path: const u8[:]) -> i64 {\n    var count = 0;\n    var index = 0;\n    var param_at = w2_route_param_start(path, 0);\n    while index < path.len {\n        if path[index] == '\\\\' { index += 2; continue; }\n        if index == param_at { index = w2_multiple_wildcard_skip_param(path, param_at); param_at = w2_route_param_start(path, index); continue; }\n        if path[index] == '*' || path[index] == '+' { count++; }\n        index++;\n    }\n    return count;\n}\n\n");
    output.append("fn w2_multiple_wildcard_last_at(path: const u8[:]) -> i64 {\n    var last = -1;\n    var index = 0;\n    var param_at = w2_route_param_start(path, 0);\n    while index < path.len {\n        if path[index] == '\\\\' { index += 2; continue; }\n        if index == param_at { index = w2_multiple_wildcard_skip_param(path, param_at); param_at = w2_route_param_start(path, index); continue; }\n        if path[index] == '*' || path[index] == '+' { last = index; }\n        index++;\n    }\n    return last;\n}\n\n");
    output.append("fn w2_route_parameter_count(path: const u8[:]) -> i64 {\n    var count = 0;\n    var index = 0;\n    var param_at = w2_route_param_start(path, 0);\n    while index < path.len {\n        if path[index] == '\\\\' { index += 2; continue; }\n        if index == param_at { count++; index = w2_multiple_wildcard_skip_param(path, param_at); param_at = w2_route_param_start(path, index); continue; }\n        if path[index] == '*' || path[index] == '+' { count++; }\n        index++;\n    }\n    return count;\n}\n\n");
    output.append("fn w2_numbered_wildcard_name(marker: u8, index: i64) -> const u8[:] {\n");
    output.append("    if marker == '*' {\n");
    for index in 30 {
        let number = index + 1;
        output.append("        if index == "); format(output, number); output.append(" { return \"*"); format(output, number); output.append("\"; }\n");
    }
    output.append("    } else {\n");
    for index in 30 {
        let number = index + 1;
        output.append("        if index == "); format(output, number); output.append(" { return \"+"); format(output, number); output.append("\"; }\n");
    }
    output.append("    }\n    return \"\";\n}\n\n");
    output.append("fn w2_wildcard_name_index(path: const u8[:], wildcard_at: i64, marker: u8) -> i64 {\n    var count = 0;\n    var index = 0;\n    var param_at = w2_route_param_start(path, 0);\n    while index < wildcard_at {\n        if path[index] == '\\\\' { index += 2; continue; }\n        if index == param_at { index = w2_multiple_wildcard_skip_param(path, param_at); param_at = w2_route_param_start(path, index); continue; }\n        if path[index] == marker { count++; }\n        index++;\n    }\n    return count + 1;\n}\n\n");
    output.append("fn w2_next_unescaped_wildcard(pattern: const u8[:], from: i64) -> i64 {\n    var index = from;\n    var param_at = w2_route_param_start(pattern, from);\n    while index < pattern.len {\n        if pattern[index] == '\\\\' { index += 2; continue; }\n        if index == param_at { index = w2_multiple_wildcard_skip_param(pattern, param_at); param_at = w2_route_param_start(pattern, index); continue; }\n        if pattern[index] == '*' || pattern[index] == '+' { return index; }\n        index++;\n    }\n    return -1;\n}\n\n");
    output.append("fn w2_route_original_path_shift(path: const u8[:]) -> i64 { return if path.len > 0 && path[0] == '/' { 0 } else { 1 }; }\n\n");
    output.append("fn w2_multiple_wildcard_part_match(router: W2RouteMatcher&, original_path: const u8[:], normalized_path: const u8[:], source_pattern: const u8[:], pattern: const u8[:], pattern_shift: i64, pattern_start: i64, pattern_end: i64, path_start: i64, path_end: i64) -> bool {\n");
    output.append("    if path_start < 0 || path_end < path_start || path_end > normalized_path.len { return false; }\n    let path_fragment = normalized_path[path_start..path_end];\n    var pattern_at = pattern_start;\n    var path_at = 0;\n    while pattern_at < pattern_end {\n");
    output.append("        let param_relative = w2_route_param_start(pattern[pattern_at..pattern_end], 0);\n        if param_relative < 0 { let after_literal = w2_route_literal_match_at(pattern, pattern_at, pattern_end, path_fragment, path_at); return after_literal >= 0 && after_literal == path_fragment.len; }\n");
    output.append("        let param_at = pattern_at + param_relative;\n        if param_at > pattern_at { let after_literal = w2_route_literal_match_at(pattern, pattern_at, param_at, path_fragment, path_at); if after_literal < 0 { return false; } path_at = after_literal; pattern_at = param_at; }\n");
    output.append("        let name_end = w2_route_param_name_end(pattern, param_at);\n        if name_end <= param_at + 1 { return false; }\n        var token_end = name_end;\n        if token_end < pattern_end && pattern[token_end] == '<' { let constraint_end = w2_find_next_non_escaped_delimiter(pattern, token_end + 1, '>'); if constraint_end < 0 || constraint_end >= pattern_end { return false; } token_end = constraint_end + 1; }\n");
    output.append("        let optional = token_end < pattern_end && pattern[token_end] == '?';\n        if optional { token_end++; }\n        let next_param_relative = if token_end < pattern_end { w2_route_param_start(pattern[token_end..pattern_end], 0) } else { -1 };\n        let delimiter_end = if next_param_relative < 0 { pattern_end } else { token_end + next_param_relative };\n        var value_end = path_fragment.len;\n");
    output.append("        if delimiter_end > token_end { value_end = w2_route_find_literal(pattern, token_end, delimiter_end, path_fragment, path_at); if value_end < path_at || value_end > path_fragment.len || find(path_fragment[path_at..value_end], \"/\") >= 0 { return false; } }\n        else if next_param_relative >= 0 { if path_at < path_fragment.len { value_end = path_at + 1; } else if optional { value_end = path_at; } else { return false; } }\n        else { let slash_at = find(path_fragment[path_at..], \"/\"); value_end = if slash_at < 0 { path_fragment.len } else { path_at + slash_at }; }\n");
    output.append("        if value_end == path_at && !optional { return false; }\n        let source_param_at = param_at - pattern_shift;\n        let source_name_end = source_param_at + (name_end - param_at);\n        let source_value_at = path_start + path_at - w2_route_original_path_shift(original_path);\n        let source_value_end = source_value_at + (value_end - path_at);\n        if source_param_at < 0 || source_name_end > source_pattern.len || source_value_at < 0 || source_value_end > original_path.len { return false; }\n");
    output.append("        let value = original_path[source_value_at..source_value_end];\n        let constraints = w2_route_param_constraint(source_pattern[source_param_at..], 0);\n        if !(optional && value.len == 0) && !w2_constraints_match(value, constraints) { return false; }\n        router.params.push(http::Param { name: source_pattern[source_param_at + 1..source_name_end], value: value });\n        path_at = value_end;\n        pattern_at = token_end;\n    }\n    return path_at == path_fragment.len;\n}\n\n");
    output.append("recursive fn w2_multiple_wildcard_match_at(router: W2RouteMatcher&, original_path: const u8[:], normalized_path: const u8[:], pattern: const u8[:], pattern_at: i64, path_at: i64) -> bool {\n");
    output.append("    let wildcard_at = w2_next_unescaped_wildcard(pattern, pattern_at);\n    if wildcard_at < 0 { return w2_route_literal_match_at(pattern, pattern_at, pattern.len, normalized_path, path_at) == normalized_path.len; }\n");
    output.append("    let prefix_end = w2_route_literal_match_at(pattern, pattern_at, wildcard_at, normalized_path, path_at);\n    if prefix_end < 0 { return false; }\n");
    output.append("    let next_wildcard = w2_next_unescaped_wildcard(pattern, wildcard_at + 1);\n    let delimiter_end = if next_wildcard < 0 { pattern.len } else { next_wildcard };\n    var candidate = normalized_path.len;\n");
    output.append("    while candidate >= prefix_end {\n        let wildcard_is_nonempty = pattern[wildcard_at] != '+' || candidate > prefix_end;\n        let after_delimiter = w2_route_literal_match_at(pattern, wildcard_at + 1, delimiter_end, normalized_path, candidate);\n");
    output.append("        if wildcard_is_nonempty && after_delimiter >= 0 {\n            let original_param_count = router.params.len;\n            let marker = pattern[wildcard_at];\n            let name_index = w2_wildcard_name_index(pattern, wildcard_at, marker);\n");
    output.append("            router.params.push(http::Param { name: w2_numbered_wildcard_name(marker, name_index), value: original_path[prefix_end..candidate] });\n            if w2_multiple_wildcard_match_at(router, original_path, normalized_path, pattern, delimiter_end, after_delimiter) { return true; }\n");
    output.append("            router.params.resize(original_param_count, http::Param { name: \"\", value: \"\" });\n        }\n        if candidate == prefix_end { break; }\n        candidate--;\n    }\n    return false;\n}\n\n");
    output.append("recursive fn w2_multiple_wildcard_prefix_match_at(router: W2RouteMatcher&, original_path: const u8[:], normalized_path: const u8[:], source_pattern: const u8[:], pattern: const u8[:], pattern_shift: i64, pattern_at: i64, path_at: i64, final_candidate: i64) -> bool {\n");
    output.append("    let wildcard_at = w2_next_unescaped_wildcard(pattern, pattern_at);\n    if wildcard_at < 0 { return w2_multiple_wildcard_part_match(router, original_path, normalized_path, source_pattern, pattern, pattern_shift, pattern_at, pattern.len, path_at, final_candidate); }\n    var prefix_end = path_at;\n    while prefix_end <= final_candidate {\n        let prefix_param_count = router.params.len;\n        if w2_multiple_wildcard_part_match(router, original_path, normalized_path, source_pattern, pattern, pattern_shift, pattern_at, wildcard_at, path_at, prefix_end) {\n");
    output.append("            if wildcard_at == pattern.len - 1 {\n                let wildcard_is_nonempty = pattern[wildcard_at] != '+' || final_candidate > prefix_end;\n                let source_offset = w2_route_original_path_shift(original_path);\n                let source_start = prefix_end - source_offset;\n                let source_end = final_candidate - source_offset;\n                if wildcard_is_nonempty && source_start >= 0 && source_end <= original_path.len {\n                    let marker = pattern[wildcard_at];\n                    let name_index = w2_wildcard_name_index(pattern, wildcard_at, marker);\n                    router.params.push(http::Param { name: w2_numbered_wildcard_name(marker, name_index), value: original_path[source_start..source_end] });\n                    return true;\n                }\n            } else {\n                var candidate = final_candidate;\n                while candidate >= prefix_end {\n                    let wildcard_is_nonempty = pattern[wildcard_at] != '+' || candidate > prefix_end;\n                    let source_offset = w2_route_original_path_shift(original_path);\n                    let source_start = prefix_end - source_offset;\n                    let source_end = candidate - source_offset;\n                    if wildcard_is_nonempty && source_start >= 0 && source_end <= original_path.len {\n                        let marker = pattern[wildcard_at];\n                        let name_index = w2_wildcard_name_index(pattern, wildcard_at, marker);\n                        let original_param_count = router.params.len;\n                        router.params.push(http::Param { name: w2_numbered_wildcard_name(marker, name_index), value: original_path[source_start..source_end] });\n");
    output.append("                        if w2_multiple_wildcard_prefix_match_at(router, original_path, normalized_path, source_pattern, pattern, pattern_shift, wildcard_at + 1, candidate, final_candidate) { return true; }\n                        router.params.resize(original_param_count, http::Param { name: \"\", value: \"\" });\n                    }\n                    if candidate == prefix_end { break; }\n                    candidate--;\n                }\n            }\n        }\n        router.params.resize(prefix_param_count, http::Param { name: \"\", value: \"\" });\n        prefix_end++;\n    }\n    return false;\n}\n\n");
    output.append("fn w2_multiple_wildcard_dynamic_suffix_match(router: W2RouteMatcher&, original_path: const u8[:], original_pattern: const u8[:], normalized_pattern: const u8[:], method: const u8[:], last_wildcard: i64) -> bool {\n");
    output.append("    let prefix_pattern = normalized_pattern[..last_wildcard + 1];\n    let pattern_shift = if original_pattern.len > 0 && original_pattern[0] != '/' { 1 } else { 0 };\n    let raw_last_wildcard = last_wildcard - pattern_shift;\n    if raw_last_wildcard < 0 || raw_last_wildcard >= original_pattern.len { router.params.clear(); return false; }\n    let raw_suffix_pattern = original_pattern[raw_last_wildcard + 1..];\n    let normalized_suffix_pattern = w2_route_path(raw_suffix_pattern);\n    let suffix_param_at = w2_route_param_start(normalized_suffix_pattern, 0);\n    var suffix_literal_end = if suffix_param_at < 0 { normalized_suffix_pattern.len } else { suffix_param_at };\n");
    output.append("    if suffix_param_at >= 0 && w2_route_param_optional(normalized_suffix_pattern, suffix_param_at) && suffix_literal_end > 0 && normalized_suffix_pattern[suffix_literal_end - 1] == '/' { suffix_literal_end--; }\n    let normalized_path = w2_route_path(original_path);\n    var candidate = normalized_path.len;\n    while candidate >= 0 {\n");
    output.append("        if w2_route_literal_match_at(normalized_suffix_pattern, 0, suffix_literal_end, normalized_path, candidate) >= 0 {\n            let source_candidate = candidate - w2_route_original_path_shift(original_path);\n            if source_candidate >= 0 {\n                var suffix_router = W2RouteMatcher { method: router.method, path: normalized_path[candidate..], allow: router.allow, bad: router.bad, params: [] };\n                let suffix_matched, omitted_suffix, param_count = w2_match_route_part(suffix_router, original_path[source_candidate..], normalized_path[candidate..], raw_suffix_pattern, method);\n");
    output.append("                if suffix_matched {\n                    router.params.clear();\n                    if w2_multiple_wildcard_prefix_match_at(router, original_path, normalized_path, original_pattern, prefix_pattern, pattern_shift, 0, 0, candidate) {\n                        let suffix_optional_count = w2_optional_count(normalized_suffix_pattern);\n                        if w2_restore_params(router, original_path[source_candidate..], raw_suffix_pattern, suffix_optional_count, omitted_suffix, param_count, false) { router.allow = suffix_router.allow; return true; }\n                    }\n                }\n            }\n        }\n        if candidate == 0 { break; }\n        candidate--;\n    }\n    router.params.clear();\n    return false;\n}\n\n");
    output.append("fn w2_multiple_wildcard_match(router: W2RouteMatcher&, original_path: const u8[:], original_pattern: const u8[:], normalized_pattern: const u8[:], method: const u8[:]) -> i64 {\n");
    output.append("    let wildcard_count = w2_multiple_wildcard_count(normalized_pattern);\n    if wildcard_count <= 1 { return -1; }\n    if wildcard_count > 30 || w2_route_parameter_count(normalized_pattern) > 30 { router.params.clear(); return 0; }\n");
    output.append("    let last_wildcard = w2_multiple_wildcard_last_at(normalized_pattern);\n    let dynamic_param = w2_route_param_start(normalized_pattern, 0);\n    let normalized_path = w2_route_path(original_path);\n    router.params.clear();\n    if dynamic_param >= 0 { if !w2_multiple_wildcard_dynamic_suffix_match(router, original_path, original_pattern, normalized_pattern, method, last_wildcard) { router.params.clear(); return 0; } }\n    else if !w2_multiple_wildcard_match_at(router, original_path, normalized_path, normalized_pattern, 0, 0) { router.params.clear(); return 0; }\n");
    output.append("    var route_check = http::Router { method: router.method, path: normalized_path, params: [], allow: router.allow, bad: router.bad };\n    if !http::on(route_check, method, normalized_path) { router.allow = route_check.allow; router.params.clear(); return 0; }\n");
    output.append("    router.allow = route_check.allow;\n    return 1;\n}\n\n");
}
fn append_web_router_matcher(output: u8[>..]&, regex_specs: const WebRegexSpec[:], use_w2_validators: bool, use_multiple_wildcard_matcher: bool) {
    output.append("struct W2RouteMatcher { method: const u8[:], path: const u8[:], allow: u8[..96], bad: bool, params: http::Param[..30] }\n\n");
    output.append("fn w2_route_path(path: const u8[:]) -> u8[>..] {\n");
    output.append("    var end = path.len;\n");
    output.append("    while end > 1 && path[end - 1] == '/' { end--; }\n");
    output.append("    var folded: u8[>..] = [];\n");
    output.append("    for index in end {\n        let byte = path[index];\n        folded.push(if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte });\n    }\n");
    output.append("    return folded;\n}\n\n");
    output.append("fn w2_route_param_name(segment: const u8[:]) -> const u8[:] {\n");
    output.append("    if segment.len < 2 || segment[0] != ':' { return \"\"; }\n    let name_end = w2_route_param_name_end(segment, 0);\n    return segment[1..name_end];\n}\n\n");
    output.append("fn w2_route_param_start(segment: const u8[:], from: i64) -> i64 {\n    var index = from;\n    while index < segment.len {\n        if segment[index] == '\\\\' { index += 2; continue; }\n        if segment[index] == '<' { let constraint_end = w2_find_next_non_escaped_delimiter(segment, index + 1, '>'); if constraint_end < 0 { return -1; } index = constraint_end + 1; continue; }\n        if segment[index] == ':' { if index + 1 < segment.len && segment[index + 1] == ':' { index++; continue; } return index; }\n        index++;\n    }\n    return -1;\n}\n\n");
    output.append("fn w2_route_param_name_end(segment: const u8[:], param_at: i64) -> i64 {\n    if param_at < 0 || param_at >= segment.len || segment[param_at] != ':' { return param_at; }\n    var index = param_at + 1;\n    while index < segment.len {\n        let byte = segment[index];\n        if byte == '\\\\' { index += 2; continue; }\n        if byte == ':' || byte == '?' || byte == '<' || byte == '/' || byte == '-' || byte == '.' { break; }\n        index++;\n    }\n    return index;\n}\n\n");
    output.append("fn w2_route_param_constraint(segment: const u8[:], param_at: i64) -> const u8[:] {\n    let name_end = w2_route_param_name_end(segment, param_at);\n    if name_end >= segment.len || segment[name_end] != '<' { return \"\"; }\n    let constraint_end = w2_find_next_non_escaped_delimiter(segment, name_end + 1, '>');\n    if constraint_end < 0 { return \"\"; }\n    return segment[name_end + 1..constraint_end];\n}\n\n");
    output.append("fn w2_route_param_optional(segment: const u8[:], param_at: i64) -> bool {\n    var marker_at = w2_route_param_name_end(segment, param_at);\n    if marker_at < segment.len && segment[marker_at] == '<' { let constraint_end = w2_find_next_non_escaped_delimiter(segment, marker_at + 1, '>'); if constraint_end < 0 { return false; } marker_at = constraint_end + 1; }\n    return marker_at < segment.len && segment[marker_at] == '?';\n}\n\n");
    output.append("fn w2_route_segment_has_embedded_params(segment: const u8[:]) -> bool {\n    let first = w2_route_param_start(segment, 0);\n    if first < 0 { return false; }\n    if first != 0 { return true; }\n    let name_end = w2_route_param_name_end(segment, first);\n    if name_end >= segment.len { return false; }\n    if segment[name_end] == '<' { let constraint_end = w2_find_next_non_escaped_delimiter(segment, name_end + 1, '>'); if constraint_end < 0 { return false; } if constraint_end + 1 == segment.len || (constraint_end + 2 == segment.len && segment[constraint_end + 1] == '?') { return false; } }\n    if segment[name_end] == '?' && name_end + 1 == segment.len { return false; }\n    return true;\n}\n\n");
    output.append("fn w2_route_literal_match_at(pattern: const u8[:], pattern_at: i64, pattern_end: i64, value: const u8[:], value_at: i64) -> i64 {\n    var p = pattern_at;\n    var v = value_at;\n    while p < pattern_end {\n        var byte = pattern[p];\n        if byte == '\\\\' && p + 1 < pattern_end { p++; byte = pattern[p]; }\n        if v >= value.len { return -1; }\n        let lower = if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte };\n        let value_lower = if value[v] >= 'A' && value[v] <= 'Z' { value[v] + 32 } else { value[v] };\n        if lower != value_lower { return -1; }\n        p++;\n        v++;\n    }\n    return v;\n}\n\n");
    output.append("fn w2_route_find_literal(pattern: const u8[:], pattern_at: i64, pattern_end: i64, value: const u8[:], value_at: i64) -> i64 {\n    if pattern_at >= pattern_end { return value_at; }\n    var candidate = value_at;\n    while candidate <= value.len { if w2_route_literal_match_at(pattern, pattern_at, pattern_end, value, candidate) >= 0 { return candidate; } candidate++; }\n    return -1;\n}\n\n");
    output.append("fn w2_embedded_params_match(segment: const u8[:], value: const u8[:], router: W2RouteMatcher&) -> bool {\n    var pattern_at = 0;\n    var value_at = 0;\n    while pattern_at < segment.len {\n        let param_at = w2_route_param_start(segment, pattern_at);\n        let literal_end = if param_at < 0 { segment.len } else { param_at };\n        if literal_end > pattern_at { let after_literal = w2_route_literal_match_at(segment, pattern_at, literal_end, value, value_at); if after_literal < 0 { return false; } value_at = after_literal; pattern_at = literal_end; }\n        if param_at < 0 { break; }\n        let name_end = w2_route_param_name_end(segment, param_at);\n        if name_end <= param_at + 1 { return false; }\n        var token_end = name_end;\n        if token_end < segment.len && segment[token_end] == '<' { let constraint_end = w2_find_next_non_escaped_delimiter(segment, token_end + 1, '>'); if constraint_end < 0 { return false; } token_end = constraint_end + 1; }\n        let optional = token_end < segment.len && segment[token_end] == '?';\n        if optional { token_end++; }\n        let next_param = w2_route_param_start(segment, token_end);\n        let delimiter_end = if next_param < 0 { segment.len } else { next_param };\n        var value_end = value.len;\n        if delimiter_end > token_end { value_end = w2_route_find_literal(segment, token_end, delimiter_end, value, value_at); if value_end < 0 { return false; } }\n        else if next_param >= 0 { if value_at < value.len { value_end = value_at + 1; } else if optional { value_end = value_at; } else { return false; } }\n        if value_end == value_at && !optional { return false; }\n        router.params.push(http::Param { name: segment[param_at + 1..name_end], value: value[value_at..value_end] });\n        value_at = value_end;\n        pattern_at = token_end;\n    }\n    return value_at == value.len;\n}\n\n");
    output.append("fn w2_find_next_non_escaped_delimiter(text: const u8[:], start: i64, delimiter: u8) -> i64 {\n    var index = start;\n    while index < text.len {\n        if text[index] == delimiter { if index > start && text[index - 1] == '\\\\' { index++; continue; } return index; }\n        index++;\n    }\n    return -1;\n}\n\n");
    output.append("fn w2_route_segment_without_constraint(segment: const u8[:]) -> u8[>..] {\n    var output: u8[>..] = [];\n    var index = 0;\n    var param_at = w2_route_param_start(segment, 0);\n    while index < segment.len {\n        if param_at >= 0 && index == param_at {\n            let name_end = w2_route_param_name_end(segment, param_at);\n            output.append(segment[index..name_end]);\n            index = name_end;\n            if index < segment.len && segment[index] == '<' { let constraint_end = w2_find_next_non_escaped_delimiter(segment, index + 1, '>'); if constraint_end < 0 { output.append(segment[index..]); break; } index = constraint_end + 1; }\n            param_at = w2_route_param_start(segment, index);\n        } else if segment[index] == '\\\\' && index + 1 < segment.len { output.append(segment[index..index + 2]); index += 2; }\n        else { output.push(segment[index]); index++; }\n    }\n    return output;\n}\n\n");
    append_web_regex_matcher(output, regex_specs);
    output.append("fn w2_constraint_data_count(data: const u8[:]) -> i64 {\n    var count = 1;\n    var start = 0;\n    while start <= data.len {\n        let separator = w2_find_next_non_escaped_delimiter(data, start, ',');\n        if separator < 0 { break; }\n        count++;\n        start = separator + 1;\n    }\n    return count;\n}\n\n");
    output.append("fn w2_constraint_argument(data: const u8[:], wanted: i64) -> u8[>..], bool {\n    let argument_count = w2_constraint_data_count(data);\n    var start = 0;\n    var index = 0;\n    while start <= data.len {\n        let separator = w2_find_next_non_escaped_delimiter(data, start, ',');\n        let end = if separator < 0 { data.len } else { separator };\n        if index == wanted {\n            var argument: u8[>..] = [];\n            for offset in start..end { if argument_count > 2 || data[offset] != 92 { argument.push(data[offset]); } }\n            return argument, true;\n        }\n        if separator < 0 { break; }\n        start = separator + 1;\n        index++;\n    }\n    return [], false;\n}\n\n");
    output.append("fn w2_constraint_integer_argument(data: const u8[:], wanted: i64) -> i64, bool, bool {\n    let argument, exists = w2_constraint_argument(data, wanted);\n    if !exists { return 0, false, false; }\n    let parsed, valid = parse_int(argument);\n    return if valid { parsed } else { 0 }, true, valid;\n}\n\n");
    output.append("fn w2_constraint_piece_matches(value: const u8[:], piece: const u8[:]) -> bool {\n    let data_start = find(piece, \"(\");\n    if data_start < 0 { return w2_constraint_named_matches(value, piece, \"\", false); }\n    if piece.len == 0 || piece[piece.len - 1] != ')' { return false; }\n    return w2_constraint_named_matches(value, piece[..data_start], piece[data_start + 1..piece.len - 1], true);\n}\n\n");
    output.append("fn w2_constraint_named_matches(value: const u8[:], name: const u8[:], data: const u8[:], has_data: bool) -> bool {\n");
    output.append("    if name == \"int\" { let _, valid = parse_int(value); return valid; }\n");
    output.append("    if name == \"bool\" {\n        return value == \"1\" || value == \"t\" || value == \"T\" || value == \"true\" || value == \"TRUE\" || value == \"True\" || value == \"0\" || value == \"f\" || value == \"F\" || value == \"false\" || value == \"FALSE\" || value == \"False\";\n    }\n");
    output.append("    if name == \"guid\" { return w2_guid_compatible(value); }\n");
    output.append("    if name == \"alpha\" { return w2_alpha_valid(value); }\n");
    if use_w2_validators { output.append("    if name == \"float\" { return W2::RouteFloat32ConstraintMatches(value); }\n"); }
    else { output.append("    if name == \"float\" { return false; }\n"); }
    output.append("    if name == \"minLen\" || name == \"minlen\" || name == \"maxLen\" || name == \"maxlen\" || name == \"len\" {\n        if !has_data { return false; }\n        let bound, has_bound, _ = w2_constraint_integer_argument(data, 0);\n        if !has_bound { return false; }\n        if name == \"minLen\" || name == \"minlen\" { return value.len >= bound; }\n        if name == \"maxLen\" || name == \"maxlen\" { return value.len <= bound; }\n        return value.len == bound;\n    }\n");
    output.append("    if name == \"betweenLen\" || name == \"betweenlen\" || name == \"range\" {\n        if !has_data { return false; }\n        let lower, has_lower, _ = w2_constraint_integer_argument(data, 0);\n        let upper, has_upper, _ = w2_constraint_integer_argument(data, 1);\n        if !has_lower || !has_upper { return false; }\n        if name == \"betweenLen\" || name == \"betweenlen\" { return value.len >= lower && value.len <= upper; }\n        let numeric, numeric_ok = parse_int(value);\n        return numeric_ok && numeric >= lower && numeric <= upper;\n    }\n");
    output.append("    if name == \"min\" || name == \"max\" {\n        if !has_data { return false; }\n        let bound, has_bound, _ = w2_constraint_integer_argument(data, 0);\n        let numeric, numeric_ok = parse_int(value);\n        if !has_bound || !numeric_ok { return false; }\n        return if name == \"min\" { numeric >= bound } else { numeric <= bound };\n    }\n");
    if use_w2_validators { output.append("    if name == \"datetime\" { return W2::RouteDateTimeConstraintMatches(data, value); }\n"); }
    else { output.append("    if name == \"datetime\" { return false; }\n"); }
    output.append("    if name == \"regex\" { return w2_regex_matches(value, data); }\n");
    output.append("    return true;\n}\n\n");
    output.append("fn w2_constraints_match(value: const u8[:], constraints: const u8[:]) -> bool {\n    var start = 0;\n    while start <= constraints.len {\n");
    output.append("        let separator = w2_find_next_non_escaped_delimiter(constraints, start, ';');\n        let end = if separator < 0 { constraints.len } else { separator };\n        if !w2_constraint_piece_matches(value, constraints[start..end]) { return false; }\n        if separator < 0 { break; }\n        start = end + 1;\n    }\n    return true;\n}\n\n");
    output.append("fn w2_route_params_match_constraints(pattern: const u8[:], params: const http::Param[:]) -> bool {\n    var start = 0;\n    while start < pattern.len {\n        if pattern[start] != '/' { start++; continue; }\n        start++;\n        var end = start;\n        while end < pattern.len && pattern[end] != '/' { end++; }\n");
    output.append("        let segment = pattern[start..end];\n        var param_at = w2_route_param_start(segment, 0);\n        while param_at >= 0 {\n            let name_end = w2_route_param_name_end(segment, param_at);\n            let constraints = w2_route_param_constraint(segment, param_at);\n            if constraints.len > 0 {\n                let name = segment[param_at + 1..name_end];\n                let optional = w2_route_param_optional(segment, param_at);\n                var found = false;\n                for param in params { if param.name == name { found = true; if !(optional && param.value.len == 0) && !w2_constraints_match(param.value, constraints) { return false; } break; } }\n                if !found && !optional { return false; }\n            }\n            param_at = w2_route_param_start(segment, name_end);\n        }\n        start = end;\n    }\n    return true;\n}\n\n");
    output.append("fn w2_http_route_pattern(pattern: const u8[:]) -> u8[>..] {\n");
    output.append("    var output: u8[>..] = [];\n    var start = 0;\n    while start < pattern.len {\n");
    output.append("        if pattern[start] != '/' { start++; continue; }\n        start++;\n        var end = start;\n        while end < pattern.len && pattern[end] != '/' { end++; }\n");
    output.append("        let segment = pattern[start..end];\n        output.push('/');\n");
    output.append("        if segment == \"+\" { output.push('*'); } else { output.append(w2_route_segment_without_constraint(segment)); }\n        start = end;\n    }\n");
    output.append("    if output.len == 0 { output.push('/'); }\n    return output;\n}\n\n");
    output.append("fn w2_optional_count(pattern: const u8[:]) -> i64 {\n");
    output.append("    var count = 0;\n    var start = 0;\n    while start < pattern.len {\n");
    output.append("        if pattern[start] != '/' { start++; continue; }\n        start++;\n        var end = start;\n");
    output.append("        while end < pattern.len && pattern[end] != '/' { end++; }\n");
    output.append("        if end > start + 2 && pattern[start] == ':' && pattern[end - 1] == '?' { count++; }\n        start = end;\n    }\n");
    output.append("    return count;\n}\n\n");
    output.append("fn w2_trailing_optional_count(pattern: const u8[:]) -> i64 {\n");
    output.append("    var count = 0;\n    var start = 0;\n    while start < pattern.len {\n        if pattern[start] != '/' { start++; continue; }\n        start++;\n        var end = start;\n        while end < pattern.len && pattern[end] != '/' { end++; }\n");
    output.append("        let optional = end > start + 2 && pattern[start] == ':' && pattern[end - 1] == '?';\n        if optional { count++; } else { count = 0; }\n        start = end;\n    }\n    return count;\n}\n\n");
    output.append("fn w2_pattern_variant(pattern: const u8[:], optional_count: i64, omitted_suffix: i64) -> u8[>..] {\n");
    output.append("    var output: u8[>..] = [];\n    var start = 0;\n    var optional_index = 0;\n    while start < pattern.len {\n");
    output.append("        if pattern[start] != '/' { start++; continue; }\n        start++;\n        var end = start;\n");
    output.append("        while end < pattern.len && pattern[end] != '/' { end++; }\n        let segment = pattern[start..end];\n");
    output.append("        if segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?' {\n");
    output.append("            if optional_index < optional_count - omitted_suffix { output.push('/'); output.append(segment[0..segment.len - 1]); }\n");
    output.append("            optional_index++;\n        } else { output.push('/'); output.append(segment); }\n        start = end;\n    }\n");
    output.append("    if output.len == 0 { output.push('/'); }\n    return output;\n}\n\n");
    output.append("fn w2_optional_path(path: const u8[:], pattern: const u8[:], optional_count: i64, omitted_suffix: i64) -> u8[>..] {\n");
    output.append("    var path_end = path.len;\n    while path_end > 1 && path[path_end - 1] == '/' { path_end--; }\n    var output: u8[>..] = [];\n");
    output.append("    var path_at = 0;\n    var pattern_at = 0;\n    var optional_index = 0;\n    while path_at < path_end {\n");
    output.append("        var pattern_end = pattern_at;\n        var has_pattern_segment = false;\n        var optional_segment = false;\n        while pattern_at < pattern.len {\n");
    output.append("            if pattern[pattern_at] == '/' { pattern_at++; }\n            if pattern_at >= pattern.len { break; }\n            pattern_end = pattern_at;\n");
    output.append("            while pattern_end < pattern.len && pattern[pattern_end] != '/' { pattern_end++; }\n            let segment = pattern[pattern_at..pattern_end];\n");
    output.append("            optional_segment = segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?';\n");
    output.append("            let skip_optional = optional_segment && optional_index >= optional_count - omitted_suffix;\n            if optional_segment { optional_index++; }\n");
    output.append("            if skip_optional { pattern_at = pattern_end; continue; }\n            has_pattern_segment = true;\n            break;\n        }\n");
    output.append("        if path[path_at] == '/' { path_at++; }\n        var current_path_end = path_at;\n        while current_path_end < path_end && path[current_path_end] != '/' { current_path_end++; }\n");
    output.append("        output.push('/');\n        if has_pattern_segment && optional_segment && current_path_end == path_at { output.append(\"__gotro_optional_empty_segment__\"); }\n");
    output.append("        else { for index in path_at..current_path_end { let byte = path[index]; output.push(if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte }); } }\n");
    output.append("        path_at = current_path_end;\n        if has_pattern_segment { pattern_at = pattern_end; }\n    }\n");
    output.append("    if output.len == 0 { output.push('/'); }\n    return output;\n}\n\n");
    output.append("fn w2_restore_params(router: W2RouteMatcher&, original_path: const u8[:], pattern: const u8[:], optional_count: i64, omitted_suffix: i64, param_count: i64, clear_existing: bool) -> bool {\n");
    output.append("    if clear_existing { router.params.clear(); }\n    let normalized_path = w2_route_path(original_path);\n    var request_end = original_path.len;\n    while request_end > 1 && original_path[request_end - 1] == '/' { request_end--; }\n    var pattern_at = 0;\n    var path_at = 0;\n    var param_at = 0;\n    var optional_index = 0;\n");
    output.append("    while pattern_at < pattern.len {\n        if pattern[pattern_at] == '/' { pattern_at++; }\n");
    output.append("        var pattern_end = pattern_at;\n        while pattern_end < pattern.len && pattern[pattern_end] != '/' { pattern_end++; }\n");
    output.append("        let segment = pattern[pattern_at..pattern_end];\n        let optional = segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?';\n");
    output.append("        let skip_optional = optional && optional_index >= optional_count - omitted_suffix;\n        if optional { optional_index++; }\n");
    output.append("        if skip_optional { if path_at == 0 && request_end == 1 && normalized_path == \"/\" { path_at = request_end; } pattern_at = pattern_end; continue; }\n        if path_at < request_end && original_path[path_at] == '/' { path_at++; }\n");
    output.append("        var path_end = path_at;\n        while path_end < request_end && original_path[path_end] != '/' { path_end++; }\n");
    output.append("        if segment.len > 0 && (segment[0] == '*' || segment[0] == '+') {\n");
    output.append("            if param_at < param_count { if segment[0] == '+' && path_at >= request_end { router.params.clear(); return false; } let wildcard_name = if segment.len == 1 { segment[0..1] } else { segment[1..] }; router.params.push(http::Param { name: wildcard_name, value: original_path[path_at..request_end] }); }\n            return true;\n        }\n");
    output.append("        if w2_route_segment_has_embedded_params(segment) {\n            if param_at >= param_count || !w2_embedded_params_match(segment, original_path[path_at..path_end], router) { router.params.clear(); return false; }\n            param_at++;\n        } else if segment.len > 0 && segment[0] == ':' && param_at < param_count {\n            if path_end == path_at && (!optional || path_at >= request_end) { router.params.clear(); return false; }\n");
    output.append("            router.params.push(http::Param { name: w2_route_param_name(segment), value: original_path[path_at..path_end] });\n            param_at++;\n        } else {\n            let literal_end = w2_route_literal_match_at(segment, 0, segment.len, normalized_path, path_at);\n            if literal_end != path_end { router.params.clear(); return false; }\n        }\n");
    output.append("        pattern_at = pattern_end;\n        path_at = path_end;\n    }\n    if path_at != request_end { router.params.clear(); return false; }\n    return true;\n}\n\n");
    output.append("fn w2_try_route(router: W2RouteMatcher&, original_path: const u8[:], normalized_path: const u8[:], pattern: const u8[:], method: const u8[:], candidate: const u8[:], optional_count: i64, omitted_suffix: i64) -> bool {\n");
    output.append("    var route_check = http::Router { method: router.method, path: normalized_path, params: [], allow: router.allow, bad: router.bad };\n");
    output.append("    let candidate_param_count = w2_route_parameter_count(candidate);\n    var route_matched = false;\n    if candidate_param_count <= 8 { route_matched = http::on(route_check, method, candidate); }\n    else { route_matched = http::on(route_check, method, normalized_path); }\n");
    output.append("    if route_matched {\n        router.allow = route_check.allow;\n        let param_count = candidate_param_count;\n        if !w2_restore_params(router, original_path, pattern, optional_count, omitted_suffix, param_count, true) { return false; }\n");
    output.append("        var empty_required_wildcard = false;\n        for param in router.params { if param.name == \"+\" && param.value.len == 0 { empty_required_wildcard = true; } }\n");
    output.append("        if empty_required_wildcard { router.params.clear(); return false; }\n        if !w2_route_params_match_constraints(pattern, router.params) { router.params.clear(); return false; }\n        return true;\n    }\n");
    output.append("    router.allow = route_check.allow;\n    return false;\n}\n\n");
    output.append("fn w2_match_route_part(router: W2RouteMatcher&, original_path: const u8[:], normalized_path: const u8[:], pattern: const u8[:], method: const u8[:]) -> bool, i64, i64 {\n");
    output.append("    let normalized_pattern = w2_route_path(pattern);\n    let http_pattern = w2_http_route_pattern(normalized_pattern);\n    let optional_count = w2_optional_count(normalized_pattern);\n    if w2_route_parameter_count(normalized_pattern) > 30 { router.params.clear(); return false, 0, 0; }\n");
    output.append("    if optional_count == 0 { let matched = w2_try_route(router, original_path, normalized_path, pattern, method, http_pattern, 0, 0); if !matched { router.params.clear(); } return matched, 0, router.params.len; }\n");
    output.append("    let trailing_optional_count = w2_trailing_optional_count(normalized_pattern);\n    for omitted_suffix in trailing_optional_count + 1 {\n        let candidate = w2_pattern_variant(http_pattern, optional_count, omitted_suffix);\n        let candidate_path = w2_optional_path(normalized_path, normalized_pattern, optional_count, omitted_suffix);\n        if w2_try_route(router, original_path, candidate_path, pattern, method, candidate, optional_count, omitted_suffix) { return true, omitted_suffix, router.params.len; }\n    }\n    router.params.clear();\n    return false, 0, 0;\n}\n\n");
    output.append("fn w2_inline_wildcard_match(router: W2RouteMatcher&, original_path: const u8[:], pattern: const u8[:], method: const u8[:]) -> i64 {\n");
    output.append("    var wildcard_at = -1;\n    var segment_start = 0;\n    var pattern_at = 0;\n    while pattern_at < pattern.len {\n        let byte = pattern[pattern_at];\n        if byte == '/' { segment_start = pattern_at + 1; pattern_at++; continue; }\n        if byte == '\\\\' { pattern_at += 2; continue; }\n        if byte == ':' { return -1; }\n        if byte == '*' || byte == '+' { if wildcard_at >= 0 || pattern_at == segment_start { return -1; } wildcard_at = pattern_at; }\n        pattern_at++;\n    }\n");
    output.append("    if wildcard_at < 0 || wildcard_at + 1 >= pattern.len { return -1; }\n    let prefix_pattern = pattern[..wildcard_at];\n    let suffix_pattern = pattern[wildcard_at + 1..];\n    let normalized_path = w2_route_path(original_path);\n    let prefix_end = w2_route_literal_match_at(prefix_pattern, 0, prefix_pattern.len, normalized_path, 0);\n    if prefix_end < 0 { return 0; }\n    var split_at = normalized_path.len;\n    while split_at >= prefix_end {\n        let wildcard_is_nonempty = pattern[wildcard_at] != '+' || split_at > prefix_end;\n        if wildcard_is_nonempty && w2_route_literal_match_at(suffix_pattern, 0, suffix_pattern.len, normalized_path, split_at) == normalized_path.len {\n            var route_check = http::Router { method: router.method, path: normalized_path, params: [], allow: router.allow, bad: router.bad };\n            if !http::on(route_check, method, normalized_path) { router.allow = route_check.allow; router.params.clear(); return 0; }\n            router.allow = route_check.allow;\n            router.params.clear();\n            router.params.push(http::Param { name: if pattern[wildcard_at] == '*' { \"*\" } else { \"+\" }, value: original_path[prefix_end..split_at] });\n            return 1;\n        }\n        if split_at == prefix_end { break; }\n        split_at--;\n    }\n    return 0;\n}\n\n");
    output.append("fn w2_wildcard_suffix_match(router: W2RouteMatcher&, original_path: const u8[:], pattern: const u8[:], normalized_pattern: const u8[:], method: const u8[:]) -> i64 {\n");
    output.append("    var wildcard_end = -1;\n    var inline_wildcard = false;\n    var pattern_at = 0;\n    while pattern_at < normalized_pattern.len {\n        if normalized_pattern[pattern_at] != '/' { pattern_at++; continue; }\n        pattern_at++;\n        let segment_start = pattern_at;\n        while pattern_at < normalized_pattern.len && normalized_pattern[pattern_at] != '/' { pattern_at++; }\n");
    output.append("        let segment = normalized_pattern[segment_start..pattern_at];\n        if segment.len > 0 && (segment[0] == '*' || segment[0] == '+') {\n            if segment[0] == '+' && segment.len > 1 { wildcard_end = segment_start + 1; inline_wildcard = true; break; }\n            if segment[0] == '*' && segment.len > 1 && segment[1] == '.' { wildcard_end = segment_start + 1; inline_wildcard = true; break; }\n            if segment[0] == '+' && segment.len != 1 { return -1; }\n            wildcard_end = pattern_at;\n            break;\n        }\n    }\n");
    output.append("    if wildcard_end < 0 || wildcard_end >= normalized_pattern.len { return -1; }\n    let suffix_pattern = pattern[wildcard_end..];\n    if inline_wildcard {\n        var suffix_at = 0;\n        while suffix_at < suffix_pattern.len {\n            if suffix_pattern[suffix_at] == '\\\\' { suffix_at += 2; continue; }\n            let byte = suffix_pattern[suffix_at];\n            if byte == ':' || byte == '*' || byte == '+' || byte == '?' || byte == '<' || byte == '>' { return 0; }\n            suffix_at++;\n        }\n        let normalized_path = w2_route_path(original_path);\n        let prefix_pattern = pattern[..wildcard_end];\n        var split_at = normalized_path.len;\n        while split_at >= 0 {\n            if w2_route_literal_match_at(suffix_pattern, 0, suffix_pattern.len, normalized_path, split_at) == normalized_path.len {\n                let prefix_path = original_path[..split_at];\n                let normalized_prefix_path = normalized_path[..split_at];\n                var prefix_router = W2RouteMatcher { method: router.method, path: normalized_prefix_path, allow: router.allow, bad: router.bad, params: [] };\n                let prefix_matched, prefix_omitted_suffix, prefix_param_count = w2_match_route_part(prefix_router, prefix_path, normalized_prefix_path, prefix_pattern, method);\n                if prefix_matched {\n                    router.allow = prefix_router.allow;\n                    router.params.clear();\n                    let prefix_normalized_pattern = w2_route_path(prefix_pattern);\n                    let prefix_optional_count = w2_optional_count(prefix_normalized_pattern);\n                    if !w2_restore_params(router, prefix_path, prefix_pattern, prefix_optional_count, prefix_omitted_suffix, prefix_param_count, false) { router.params.clear(); return 0; }\n                    return 1;\n                }\n            }\n            if split_at == 0 { break; }\n            split_at--;\n        }\n        return 0;\n    }\n    if suffix_pattern.len == 0 || suffix_pattern[0] != '/' { return -1; }\n");
    output.append("    let normalized_path = w2_route_path(original_path);\n    let prefix_pattern = pattern[..wildcard_end];\n    var split_at = normalized_path.len;\n    while split_at >= 0 {\n        if split_at == normalized_path.len || normalized_path[split_at] == '/' {\n");
    output.append("            let prefix_path = original_path[..split_at];\n            let normalized_prefix_path = normalized_path[..split_at];\n            let suffix_path: const u8[:] = if split_at == normalized_path.len { \"/\" } else { original_path[split_at..] };\n            let normalized_suffix_path: const u8[:] = if split_at == normalized_path.len { \"/\" } else { normalized_path[split_at..] };\n");
    output.append("            var prefix_router = W2RouteMatcher { method: router.method, path: normalized_prefix_path, allow: router.allow, bad: router.bad, params: [] };\n            let prefix_matched, prefix_omitted_suffix, prefix_param_count = w2_match_route_part(prefix_router, prefix_path, normalized_prefix_path, prefix_pattern, method);\n");
    output.append("            if prefix_matched {\n                var suffix_router = W2RouteMatcher { method: router.method, path: normalized_suffix_path, allow: prefix_router.allow, bad: router.bad, params: [] };\n                let suffix_matched, suffix_omitted_suffix, suffix_param_count = w2_match_route_part(suffix_router, suffix_path, normalized_suffix_path, suffix_pattern, method);\n");
    output.append("                if suffix_matched {\n                    router.allow = suffix_router.allow;\n                    router.params.clear();\n                    let prefix_normalized_pattern = w2_route_path(prefix_pattern);\n                    let prefix_optional_count = w2_optional_count(prefix_normalized_pattern);\n                    let suffix_normalized_pattern = w2_route_path(suffix_pattern);\n                    let suffix_optional_count = w2_optional_count(suffix_normalized_pattern);\n");
    output.append("                    if !w2_restore_params(router, prefix_path, prefix_pattern, prefix_optional_count, prefix_omitted_suffix, prefix_param_count, false) { router.params.clear(); return 0; }\n                    if !w2_restore_params(router, suffix_path, suffix_pattern, suffix_optional_count, suffix_omitted_suffix, suffix_param_count, false) { router.params.clear(); return 0; }\n                    return 1;\n                }\n            }\n        }\n        if split_at == 0 { break; }\n        split_at--;\n    }\n    return 0;\n}\n\n");
    output.append("fn w2_route_match(router: W2RouteMatcher&, request_method: const u8[:], original_path: const u8[:], method: const u8[:], pattern: const u8[:]) -> bool {\n");
    output.append("    let actual_method = if method == \"*\" { request_method } else { method };\n");
    output.append("    let normalized_pattern = w2_route_path(pattern);\n");
    output.append("    let http_pattern = w2_http_route_pattern(normalized_pattern);\n");
    output.append("    let optional_count = w2_optional_count(normalized_pattern);\n    if w2_route_parameter_count(normalized_pattern) > 30 { router.params.clear(); return false; }\n");
    if use_multiple_wildcard_matcher {
        output.append("    let multiple_wildcard_match = w2_multiple_wildcard_match(router, original_path, pattern, normalized_pattern, actual_method);\n    if multiple_wildcard_match >= 0 { if multiple_wildcard_match == 0 { router.params.clear(); } return multiple_wildcard_match == 1; }\n");
    }
    output.append("    let inline_wildcard_match = w2_inline_wildcard_match(router, original_path, normalized_pattern, actual_method);\n    if inline_wildcard_match >= 0 { if inline_wildcard_match == 0 { router.params.clear(); } return inline_wildcard_match == 1; }\n");
    output.append("    let wildcard_suffix_match = w2_wildcard_suffix_match(router, original_path, pattern, normalized_pattern, actual_method);\n    if wildcard_suffix_match >= 0 { if wildcard_suffix_match == 0 { router.params.clear(); } return wildcard_suffix_match == 1; }\n");
    output.append("    if optional_count == 0 {\n        let normalized_path = w2_route_path(original_path);\n        let matched = w2_try_route(router, original_path, normalized_path, pattern, actual_method, http_pattern, 0, 0);\n        if !matched { router.params.clear(); }\n        return matched;\n    }\n");
    output.append("    let trailing_optional_count = w2_trailing_optional_count(normalized_pattern);\n    for omitted_suffix in trailing_optional_count + 1 {\n");
    output.append("        let candidate = w2_pattern_variant(http_pattern, optional_count, omitted_suffix);\n");
    output.append("        let normalized_path = w2_optional_path(original_path, normalized_pattern, optional_count, omitted_suffix);\n");
    output.append("        if w2_try_route(router, original_path, normalized_path, pattern, actual_method, candidate, optional_count, omitted_suffix) { return true; }\n");
    output.append("    }\n    router.params.clear();\n    return false;\n}\n\n");
    output.append("fn w2_route_matcher_from_http(router: const http::Router&) -> W2RouteMatcher {\n    return W2RouteMatcher { method: router.method, path: router.path, allow: router.allow, bad: router.bad, params: [] };\n}\n\n");
    output.append("fn w2_route_on(router: http::Router&, method: const u8[:], pattern: const u8[:]) -> bool {\n    var matcher = w2_route_matcher_from_http(router);\n    let matched = w2_route_match(matcher, router.method, router.path, method, pattern);\n    router.allow = matcher.allow;\n    router.params.clear();\n    for param in matcher.params { if router.params.len >= 8 { break; } router.params.push(param); }\n    return matched;\n}\n\n");
    output.append("fn w2_route_param(req: const http::Request&, method: const u8[:], pattern: const u8[:], name: const u8[:]) -> u8[>..] {\n    var http_router = http::router(req);\n    var matcher = w2_route_matcher_from_http(http_router);\n    if w2_route_match(matcher, http_router.method, http_router.path, method, pattern) { for param in matcher.params { if param.name == name { return str(param.value); } } }\n    return str(http_router.path[0..0]);\n}\n\n");
    append_web_multiple_wildcard_matcher(output);
}

fn append_web_unicode_letter_ranges(output: u8[>..]&) {
    output.append("let w2_unicode_letter_ranges: i64[");
    output.append(str(FIBER_UNICODE_LETTER_RANGES.len));
    output.append("] = [\n");
    for index in FIBER_UNICODE_LETTER_RANGES.len {
        output.append("    ");
        output.append(str(FIBER_UNICODE_LETTER_RANGES[index]));
        output.append(",\n");
    }
    output.append("];\n\n");
}

fn append_web_alpha_helpers(output: u8[>..]&) {
    output.append("fn w2_unicode_is_letter(codepoint: i64) -> bool {\n    var first = 0;\n    var after = w2_unicode_letter_ranges.len / 2;\n    while first < after {\n        let middle = (first + after) / 2;\n        let start = w2_unicode_letter_ranges[middle * 2];\n        let end = w2_unicode_letter_ranges[middle * 2 + 1];\n        if codepoint < start { after = middle; }\n        else if codepoint > end { first = middle + 1; }\n        else { return true; }\n    }\n    return false;\n}\n\n");
    output.append("fn w2_utf8_continuation(value: u8) -> bool { return (value & 0xC0) == 0x80; }\n\n");
    output.append("fn w2_utf8_rune(value: const u8[:], offset: i64) -> i64, i64, bool {\n    if offset < 0 || offset >= value.len { return 0, 0, false; }\n    let first = value[offset];\n    if first < 0x80 { return first as! i64, 1, true; }\n    if first >= 0xC2 && first <= 0xDF {\n        if offset + 1 >= value.len || !w2_utf8_continuation(value[offset + 1]) { return 0, 0, false; }\n        let codepoint = ((first & 0x1F) as! i64 << 6) | ((value[offset + 1] & 0x3F) as! i64);\n        return codepoint, 2, true;\n    }\n    if first >= 0xE0 && first <= 0xEF {\n        if offset + 2 >= value.len { return 0, 0, false; }\n        let second = value[offset + 1];\n        let third = value[offset + 2];\n        if !w2_utf8_continuation(second) || !w2_utf8_continuation(third) { return 0, 0, false; }\n        if first == 0xE0 && second < 0xA0 { return 0, 0, false; }\n        if first == 0xED && second >= 0xA0 { return 0, 0, false; }\n        let codepoint = ((first & 0x0F) as! i64 << 12) | ((second & 0x3F) as! i64 << 6) | ((third & 0x3F) as! i64);\n        return codepoint, 3, true;\n    }\n    if first >= 0xF0 && first <= 0xF4 {\n        if offset + 3 >= value.len { return 0, 0, false; }\n        let second = value[offset + 1];\n        let third = value[offset + 2];\n        let fourth = value[offset + 3];\n        if !w2_utf8_continuation(second) || !w2_utf8_continuation(third) || !w2_utf8_continuation(fourth) { return 0, 0, false; }\n        if first == 0xF0 && second < 0x90 { return 0, 0, false; }\n        if first == 0xF4 && second > 0x8F { return 0, 0, false; }\n        let codepoint = ((first & 0x07) as! i64 << 18) | ((second & 0x3F) as! i64 << 12) | ((third & 0x3F) as! i64 << 6) | ((fourth & 0x3F) as! i64);\n        return codepoint, 4, true;\n    }\n    return 0, 0, false;\n}\n\n");
    output.append("fn w2_alpha_valid(value: const u8[:]) -> bool {\n    var offset = 0;\n    while offset < value.len {\n        let codepoint, rune_length, valid = w2_utf8_rune(value, offset);\n        if !valid || !w2_unicode_is_letter(codepoint) { return false; }\n        offset += rune_length;\n    }\n    return true;\n}\n\n");
}

fn BuildWebRoutes(config: GeneratorConfig) -> u8[>..] {
    var output: u8[>..] = [];
    let regex_specs = web_route_regex_specs(config);
    var has_multiple_wildcard_route = false;
    for route in config.Routes {
        if fiber_multiple_wildcard_count(route.Path) > 1 { has_multiple_wildcard_route = true; break; }
    }
    output.append("import http from \"github.com/kaitk/goose-http@v0.5.10\";\n");
    let goose_import_path = if config.GooseImportPath.len > 0 { config.GooseImportPath } else { "github.com/kokizzu/gotro/W2" };
    if config.Routes.len > 0 {
        output.append("import W2 from ");
        append_js_string(output, goose_import_path);
        output.append(";\n");
        var goose_base_import_path: u8[>..] = [];
        if S::EndsWith(goose_import_path, "/W2") {
            goose_base_import_path.append(goose_import_path[..goose_import_path.len - 3]);
        } else {
            goose_base_import_path.append(goose_import_path);
            goose_base_import_path.append("/..");
        }
        for package in ["A", "B", "F", "I", "L", "M", "S", "X"] {
            output.append("import ");
            output.append(package);
            output.append(" from ");
            append_js_string(output, str(goose_base_import_path, "/", package));
            output.append(";\n");
        }
        output.append("import hash from \"github.com/kaitk/goose-hash@v0.0.4\";\n");
        output.append("import W2Http from ");
        append_js_string(output, str(goose_import_path, "/http"));
        output.append(";\n");
    }
    if regex_specs.len > 0 { output.append("import regex;\n"); }
    output.push('\n');
    append_web_route_regex_globals(output, regex_specs);
    output.append("fn w2_ascii_case_equal(left: const u8[:], right: const u8[:]) -> bool {\n    if left.len != right.len { return false; }\n    for index in left.len {\n        let byte = left[index];\n        let lower = if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte };\n        if lower != right[index] { return false; }\n    }\n    return true;\n}\n\n");
    output.append("fn w2_float_special(value: const u8[:]) -> bool {\n    var unsigned_value = value;\n    var has_sign = false;\n    if value.len > 0 && (value[0] == '+' || value[0] == '-') { unsigned_value = value[1..]; has_sign = true; }\n    if w2_ascii_case_equal(unsigned_value, \"nan\") { return !has_sign; }\n    return w2_ascii_case_equal(unsigned_value, \"inf\") || w2_ascii_case_equal(unsigned_value, \"infinity\");\n}\n\n");
    output.append("fn w2_guid_hex_byte(value: u8) -> bool {\n    return (value >= '0' && value <= '9') || (value >= 'a' && value <= 'f') || (value >= 'A' && value <= 'F');\n}\n\n");
    output.append("fn w2_guid_valid(input: const u8[:]) -> bool {\n    var value = input;\n    if value.len == 45 { if !w2_ascii_case_equal(value[..9], \"urn:uuid:\") { return false; } value = value[9..]; }\n    if value.len == 38 { if value[0] != '{' || value[value.len - 1] != '}' { return false; } value = value[1..value.len - 1]; }\n    if value.len == 32 { for byte in value { if !w2_guid_hex_byte(byte) { return false; } } return true; }\n    if value.len != 36 { return false; }\n    for index in value.len {\n        let byte = value[index];\n        if index == 8 || index == 13 || index == 18 || index == 23 { if byte != '-' { return false; } }\n        else if !w2_guid_hex_byte(byte) { return false; }\n    }\n    return true;\n}\n\n");
    output.append("fn w2_guid_compatible(input: const u8[:]) -> bool {\n    if input.len == 38 { return w2_guid_valid(input[1..input.len - 1]); }\n    return w2_guid_valid(input);\n}\n\n");
    append_web_unicode_letter_ranges(output);
    append_web_alpha_helpers(output);
    append_web_router_matcher(output, regex_specs, config.Routes.len > 0, has_multiple_wildcard_route);
    output.append("inline fn w2_route(req: const http::Request&, body: const u8[:], out: http::Reply) {\n");
    output.append("    var r = http::router(req);\n");
    if config.Routes.len == 0 {
        output.append("    http::otherwise(r, out);\n");
    } else {
        for route_index in config.Routes.len {
            let route = config.Routes[route_index];
            let full_path = fiber_group_route_path(config.ApiPrefix, route.Path);
            output.append(if route_index == 0 { "    if " } else { "    else if " });
            if route.Method == "*" {
                output.append("w2_route_on(r, req.method, ");
                append_js_string(output, full_path);
                output.append(") {\n");
            } else {
                output.append("w2_route_on(r, ");
                append_js_string(output, route.Method);
                output.append(", ");
                append_js_string(output, full_path);
                output.append(") {\n");
            }
            if route.UploadField.len > 0 {
                output.append("        var w2_uploaded_file = W2::UploadedFile { .. };\n");
                output.append("        if W2::RequestMultipartFile(req, body, ");
                append_js_string(output, route.UploadField);
                output.append(", w2_uploaded_file) {\n            ");
                output.append(route.Handler);
                output.append("(req, body, out, r, w2_uploaded_file);\n        } else {\n            http::start(out, 400);\n            http::field(out, \"Content-Type\", \"text/plain\");\n            http::finish(out, http::NO_TYPE, \"invalid multipart upload\");\n        }\n    }\n");
            } else {
                output.append("        ");
                output.append(route.Handler);
                output.append("(req, body, out, r);\n    }\n");
            }
        }
        output.append("    else { http::otherwise(r, out); }\n");
    }
    output.append("}\n\n");
    output.append("thread_fn worker(cfg: http::Config) {\n");
    output.append("    let err = http::serve(cfg, w2_route);\n");
    output.append("    http::report(err);\n}\n\n");
    output.append("fn main() {\n    http::exit_on_error(http::stop_on_signals());\n");
    output.append("    http::run(http::Config { port: ");
    format(output, config.Port);
    output.append(", .. }, worker);\n}\n");
    return output;
}

fn BuildCliArgs(config: GeneratorConfig) -> u8[>..] {
    var output: u8[>..] = [];
    output.append("import std;\n\nfn cliArgsRunner(args: const u8[:][:]) {\n");
    output.append("    if args.len == 0 { return; }\n");
    for route_index in config.Routes.len {
        let route = config.Routes[route_index];
        output.append(if route_index == 0 { "    if " } else { "    else if " });
        output.append("args[0] == ");
        append_js_string(output, route.Name);
        output.append(" {\n        ");
        output.append(route.Handler);
        output.append("Cli(args[1..]);\n    }\n");
    }
    output.append("}\n");
    return output;
}

fn GraphqlModelName(name: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    if name.len > 0 && name[0] >= '0' && name[0] <= '9' { output.push('_'); }
    for index in name.len {
        let byte = name[index];
        if (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') ||
            (byte >= '0' && byte <= '9') || byte == '_' { output.push(byte); }
        else { output.push('_'); }
    }
    return output;
}

// GraphqlTokenKind identifies one GraphQL source token. Commas and comments
// are ignored by GraphqlTokenize, while token offsets always refer to the
// original source bytes.
enum GraphqlTokenKind {
    Name,
    Int,
    Float,
    String,
    BlockString,
    Punctuator,
    Spread,
}

struct GraphqlToken {
    Kind:  GraphqlTokenKind,
    Start: i64,
    End:   i64,
}

// GraphqlTokenText returns a token's source spelling, or an empty slice when
// its offsets do not fit the supplied source.
fn GraphqlTokenText(source: const u8[:], token: GraphqlToken) -> const u8[:] {
    if token.Start < 0 || token.End < token.Start || token.End > source.len { return ""; }
    return source[token.Start..token.End];
}

fn graphql_name_start(byte: u8) -> bool {
    return byte == '_' || (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z');
}

fn graphql_name_continue(byte: u8) -> bool {
    return graphql_name_start(byte) || (byte >= '0' && byte <= '9');
}

fn graphql_hex_digit(byte: u8) -> bool {
    return (byte >= '0' && byte <= '9') || (byte >= 'a' && byte <= 'f') ||
        (byte >= 'A' && byte <= 'F');
}

fn graphql_quoted_string_end(source: const u8[:], start: i64) -> i64 {
    var position = start + 1;
    while position < source.len {
        let byte = source[position];
        if byte == '"' { return position + 1; }
        if byte < 0x20 { return -1; }
        if byte == '\\' {
            position++;
            if position >= source.len { return -1; }
            let escaped = source[position];
            if escaped == 'u' {
                if position + 4 >= source.len { return -1; }
                for offset in 4 {
                    if !graphql_hex_digit(source[position + 1 + offset]) { return -1; }
                }
                position += 5;
                continue;
            }
            if escaped != '"' && escaped != '\\' && escaped != '/' && escaped != 'b' &&
                escaped != 'f' && escaped != 'n' && escaped != 'r' && escaped != 't' { return -1; }
        }
        position++;
    }
    return -1;
}

// GraphqlTokenize scans GraphQL tokens and rejects malformed numbers, string
// escapes, and unknown punctuation. A false result may include earlier tokens.
fn GraphqlTokenize(source: const u8[:]) -> GraphqlToken[>..], bool {
    var tokens: GraphqlToken[>..] = [];
    var position = 0;
    if source.len >= 3 && source[0] == 0xef && source[1] == 0xbb && source[2] == 0xbf { position = 3; }
    while position < source.len {
        let byte = source[position];
        if byte == ' ' || byte == '\t' || byte == '\r' || byte == '\n' || byte == ',' {
            position++;
            continue;
        }
        if byte == '#' {
            while position < source.len && source[position] != '\r' && source[position] != '\n' {
                position++;
            }
            continue;
        }

        let start = position;
        if graphql_name_start(byte) {
            position++;
            while position < source.len && graphql_name_continue(source[position]) { position++; }
            tokens.push(GraphqlToken { Kind: GraphqlTokenKind.Name, Start: start, End: position, .. });
            continue;
        }
        if byte == '"' {
            if position + 2 < source.len && source[position + 1] == '"' && source[position + 2] == '"' {
                position += 3;
                var closed = false;
                while position < source.len {
                    if source[position] == '\\' && position + 3 < source.len &&
                        source[position + 1] == '"' && source[position + 2] == '"' && source[position + 3] == '"' {
                        position += 4;
                        continue;
                    }
                    if position + 2 < source.len && source[position] == '"' &&
                        source[position + 1] == '"' && source[position + 2] == '"' {
                        position += 3;
                        closed = true;
                        break;
                    }
                    position++;
                }
                if !closed { return tokens, false; }
                tokens.push(GraphqlToken { Kind: GraphqlTokenKind.BlockString, Start: start, End: position, .. });
                continue;
            }
            let string_end = graphql_quoted_string_end(source, position);
            if string_end < 0 { return tokens, false; }
            position = string_end;
            tokens.push(GraphqlToken { Kind: GraphqlTokenKind.String, Start: start, End: position, .. });
            continue;
        }
        if byte == '-' || (byte >= '0' && byte <= '9') {
            var kind = GraphqlTokenKind.Int;
            if byte == '-' { position++; }
            if position >= source.len || source[position] < '0' || source[position] > '9' { return tokens, false; }
            if source[position] == '0' {
                position++;
                if position < source.len && source[position] >= '0' && source[position] <= '9' { return tokens, false; }
            } else {
                while position < source.len && source[position] >= '0' && source[position] <= '9' { position++; }
            }
            if position < source.len && source[position] == '.' {
                kind = GraphqlTokenKind.Float;
                position++;
                let fraction_start = position;
                while position < source.len && source[position] >= '0' && source[position] <= '9' { position++; }
                if position == fraction_start { return tokens, false; }
            }
            if position < source.len && (source[position] == 'e' || source[position] == 'E') {
                kind = GraphqlTokenKind.Float;
                position++;
                if position < source.len && (source[position] == '+' || source[position] == '-') { position++; }
                let exponent_start = position;
                while position < source.len && source[position] >= '0' && source[position] <= '9' { position++; }
                if position == exponent_start { return tokens, false; }
            }
            if position < source.len && (graphql_name_continue(source[position]) || source[position] == '.') {
                return tokens, false;
            }
            tokens.push(GraphqlToken { Kind: kind, Start: start, End: position, .. });
            continue;
        }
        if position + 2 < source.len && byte == '.' && source[position + 1] == '.' && source[position + 2] == '.' {
            position += 3;
            tokens.push(GraphqlToken { Kind: GraphqlTokenKind.Spread, Start: start, End: position, .. });
            continue;
        }
        if byte == '!' || byte == '$' || byte == '&' || byte == '(' || byte == ')' || byte == ':' ||
            byte == '=' || byte == '@' || byte == '[' || byte == ']' || byte == '{' || byte == '|' || byte == '}' {
            position++;
            tokens.push(GraphqlToken { Kind: GraphqlTokenKind.Punctuator, Start: start, End: position, .. });
            continue;
        }
        return tokens, false;
    }
    return tokens, true;
}

fn graphql_token_matches(source: const u8[:], tokens: const GraphqlToken[:], position: i64, kind: GraphqlTokenKind, text: const u8[:]) -> bool {
    return position >= 0 && position < tokens.len && tokens[position].Kind == kind &&
        GraphqlTokenText(source, tokens[position]) == text;
}

enum GraphqlNodeKind {
    Document,
    Operation,
    FragmentDefinition,
    SelectionSet,
    Field,
    FragmentSpread,
    InlineFragment,
    VariableDefinition,
    NamedType,
    ListType,
    Argument,
    Directive,
    Variable,
    IntValue,
    FloatValue,
    StringValue,
    BlockStringValue,
    EnumValue,
    ListValue,
    ObjectValue,
    ObjectField,
}

enum GraphqlOperationKind {
    None,
    Query,
    Mutation,
    Subscription,
}

// GraphqlNode is one node in the flat executable-document syntax tree. Child
// and sibling indexes are -1 when absent. All source spans are byte offsets;
// name and alias spans are -1 when absent.
struct GraphqlNode {
    Kind:        GraphqlNodeKind,
    Operation:   GraphqlOperationKind,
    Start:       i64,
    End:         i64,
    NameStart:   i64,
    NameEnd:     i64,
    AliasStart:  i64,
    AliasEnd:    i64,
    Parent:      i64,
    FirstChild:  i64,
    LastChild:   i64,
    NextSibling: i64,
    NonNull:     bool,
}

// GraphqlRootFieldResult is one root resolver's JSON value or execution error.
// Json must contain one complete JSON value when HasError is false. The
// slices are borrowed for the duration of GraphqlExecuteRootFields.
struct GraphqlRootFieldResult {
    Json:         const u8[:],
    ErrorMessage: const u8[:],
    HasError:     bool,
}

// GraphqlResolverStatus reports whether one GraphQL field resolver failed.
struct GraphqlResolverStatus {
    ErrorMessage: const u8[:],
    HasError:     bool,
}

fn graphql_ast_add_node(nodes: GraphqlNode[>..]&, kind: GraphqlNodeKind, parent: i64, start: i64) -> i64 {
    let index = nodes.len;
    nodes.push(GraphqlNode {
        Kind:        kind,
        Operation:   GraphqlOperationKind.None,
        Start:       start,
        End:         start,
        NameStart:   -1,
        NameEnd:     -1,
        AliasStart:  -1,
        AliasEnd:    -1,
        Parent:      parent,
        FirstChild:  -1,
        LastChild:   -1,
        NextSibling: -1,
        NonNull:     false,
        ..
    });
    if parent >= 0 {
        if nodes[parent].FirstChild < 0 { nodes[parent].FirstChild = index; }
        else { nodes[nodes[parent].LastChild].NextSibling = index; }
        nodes[parent].LastChild = index;
    }
    return index;
}

fn graphql_ast_finish_node(nodes: GraphqlNode[>..]&, tokens: const GraphqlToken[:], node: i64, position: i64) {
    if position > 0 && position <= tokens.len { nodes[node].End = tokens[position - 1].End; }
}

recursive fn graphql_ast_parse_value(
    source:         const u8[:], tokens: const GraphqlToken[:], position: i64&,
    allow_variable: bool, depth: i64, nodes: GraphqlNode[>..]&, parent: i64,
) -> bool {
    if depth > 128 || position >= tokens.len { return false; }
    let token = tokens[position];
    if token.Kind == GraphqlTokenKind.Int || token.Kind == GraphqlTokenKind.Float ||
        token.Kind == GraphqlTokenKind.String || token.Kind == GraphqlTokenKind.BlockString ||
        token.Kind == GraphqlTokenKind.Name {
        let kind = if token.Kind == GraphqlTokenKind.Int { GraphqlNodeKind.IntValue }
            else if token.Kind == GraphqlTokenKind.Float { GraphqlNodeKind.FloatValue }
            else if token.Kind == GraphqlTokenKind.String { GraphqlNodeKind.StringValue }
            else if token.Kind == GraphqlTokenKind.BlockString { GraphqlNodeKind.BlockStringValue }
            else { GraphqlNodeKind.EnumValue };
        let node = graphql_ast_add_node(nodes, kind, parent, token.Start);
        if token.Kind == GraphqlTokenKind.Name {
            nodes[node].NameStart = token.Start;
            nodes[node].NameEnd = token.End;
        }
        position++;
        graphql_ast_finish_node(nodes, tokens, node, position);
        return true;
    }
    if graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "$") {
        if !allow_variable { return false; }
        let node = graphql_ast_add_node(nodes, GraphqlNodeKind.Variable, parent, token.Start);
        position++;
        if position >= tokens.len || tokens[position].Kind != GraphqlTokenKind.Name { return false; }
        nodes[node].NameStart = tokens[position].Start;
        nodes[node].NameEnd = tokens[position].End;
        position++;
        graphql_ast_finish_node(nodes, tokens, node, position);
        return true;
    }
    if graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "[") {
        let node = graphql_ast_add_node(nodes, GraphqlNodeKind.ListValue, parent, token.Start);
        position++;
        while position < tokens.len && !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "]") {
            if !graphql_ast_parse_value(source, tokens, position, allow_variable, depth + 1, nodes, node) { return false; }
        }
        if !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "]") { return false; }
        position++;
        graphql_ast_finish_node(nodes, tokens, node, position);
        return true;
    }
    if graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "{") {
        let node = graphql_ast_add_node(nodes, GraphqlNodeKind.ObjectValue, parent, token.Start);
        position++;
        while position < tokens.len && !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "}") {
            if tokens[position].Kind != GraphqlTokenKind.Name { return false; }
            let name = tokens[position];
            let field = graphql_ast_add_node(nodes, GraphqlNodeKind.ObjectField, node, name.Start);
            nodes[field].NameStart = name.Start;
            nodes[field].NameEnd = name.End;
            position++;
            if !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, ":") { return false; }
            position++;
            if !graphql_ast_parse_value(source, tokens, position, allow_variable, depth + 1, nodes, field) { return false; }
            graphql_ast_finish_node(nodes, tokens, field, position);
        }
        if !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "}") { return false; }
        position++;
        graphql_ast_finish_node(nodes, tokens, node, position);
        return true;
    }
    return false;
}

fn graphql_ast_parse_arguments(
    source:         const u8[:], tokens: const GraphqlToken[:], position: i64&,
    allow_variable: bool, depth: i64, nodes: GraphqlNode[>..]&, parent: i64,
) -> bool {
    if !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "(") { return true; }
    position++;
    var count = 0;
    while position < tokens.len && !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, ")") {
        if tokens[position].Kind != GraphqlTokenKind.Name { return false; }
        let name = tokens[position];
        let node = graphql_ast_add_node(nodes, GraphqlNodeKind.Argument, parent, name.Start);
        nodes[node].NameStart = name.Start;
        nodes[node].NameEnd = name.End;
        position++;
        if !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, ":") { return false; }
        position++;
        if !graphql_ast_parse_value(source, tokens, position, allow_variable, depth + 1, nodes, node) { return false; }
        graphql_ast_finish_node(nodes, tokens, node, position);
        count++;
    }
    if count == 0 || !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, ")") { return false; }
    position++;
    return true;
}

fn graphql_ast_parse_directives(
    source:         const u8[:], tokens: const GraphqlToken[:], position: i64&,
    allow_variable: bool, depth: i64, nodes: GraphqlNode[>..]&, parent: i64,
) -> bool {
    while graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "@") {
        let start = tokens[position].Start;
        position++;
        if position >= tokens.len || tokens[position].Kind != GraphqlTokenKind.Name { return false; }
        let name = tokens[position];
        let node = graphql_ast_add_node(nodes, GraphqlNodeKind.Directive, parent, start);
        nodes[node].NameStart = name.Start;
        nodes[node].NameEnd = name.End;
        position++;
        if !graphql_ast_parse_arguments(source, tokens, position, allow_variable, depth + 1, nodes, node) { return false; }
        graphql_ast_finish_node(nodes, tokens, node, position);
    }
    return true;
}

recursive fn graphql_ast_parse_type(
    source: const u8[:], tokens: const GraphqlToken[:], position: i64&,
    depth:  i64, nodes: GraphqlNode[>..]&, parent: i64,
) -> bool {
    if depth > 128 || position >= tokens.len { return false; }
    let start = tokens[position].Start;
    if graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "[") {
        let node = graphql_ast_add_node(nodes, GraphqlNodeKind.ListType, parent, start);
        position++;
        if !graphql_ast_parse_type(source, tokens, position, depth + 1, nodes, node) ||
            !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "]") { return false; }
        position++;
        if graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "!") {
            nodes[node].NonNull = true;
            position++;
        }
        graphql_ast_finish_node(nodes, tokens, node, position);
        return true;
    }
    if tokens[position].Kind != GraphqlTokenKind.Name { return false; }
    let name = tokens[position];
    let node = graphql_ast_add_node(nodes, GraphqlNodeKind.NamedType, parent, start);
    nodes[node].NameStart = name.Start;
    nodes[node].NameEnd = name.End;
    position++;
    if graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "!") {
        nodes[node].NonNull = true;
        position++;
    }
    graphql_ast_finish_node(nodes, tokens, node, position);
    return true;
}

fn graphql_ast_parse_variable_definitions(
    source: const u8[:], tokens: const GraphqlToken[:], position: i64&,
    nodes:  GraphqlNode[>..]&, parent: i64,
) -> bool {
    if !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "(") { return true; }
    position++;
    var count = 0;
    while position < tokens.len && !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, ")") {
        if !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "$") { return false; }
        let start = tokens[position].Start;
        position++;
        if position >= tokens.len || tokens[position].Kind != GraphqlTokenKind.Name { return false; }
        let name = tokens[position];
        let node = graphql_ast_add_node(nodes, GraphqlNodeKind.VariableDefinition, parent, start);
        nodes[node].NameStart = name.Start;
        nodes[node].NameEnd = name.End;
        position++;
        if !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, ":") { return false; }
        position++;
        if !graphql_ast_parse_type(source, tokens, position, 0, nodes, node) { return false; }
        if graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "=") {
            position++;
            if !graphql_ast_parse_value(source, tokens, position, false, 0, nodes, node) { return false; }
        }
        if !graphql_ast_parse_directives(source, tokens, position, false, 0, nodes, node) { return false; }
        graphql_ast_finish_node(nodes, tokens, node, position);
        count++;
    }
    if count == 0 || !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, ")") { return false; }
    position++;
    return true;
}

recursive fn graphql_ast_parse_selection_set(
    source: const u8[:], tokens: const GraphqlToken[:], position: i64&,
    depth:  i64, nodes: GraphqlNode[>..]&, parent: i64,
) -> bool {
    if depth > 128 || !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "{") { return false; }
    let node = graphql_ast_add_node(nodes, GraphqlNodeKind.SelectionSet, parent, tokens[position].Start);
    position++;
    var count = 0;
    while position < tokens.len && !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "}") {
        if !graphql_ast_parse_selection(source, tokens, position, depth + 1, nodes, node) { return false; }
        count++;
    }
    if count == 0 || !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "}") { return false; }
    position++;
    graphql_ast_finish_node(nodes, tokens, node, position);
    return true;
}

recursive fn graphql_ast_parse_selection(
    source: const u8[:], tokens: const GraphqlToken[:], position: i64&,
    depth:  i64, nodes: GraphqlNode[>..]&, parent: i64,
) -> bool {
    if depth > 128 || position >= tokens.len { return false; }
    if tokens[position].Kind == GraphqlTokenKind.Spread {
        let start = tokens[position].Start;
        position++;
        if graphql_token_matches(source, tokens, position, GraphqlTokenKind.Name, "on") {
            let node = graphql_ast_add_node(nodes, GraphqlNodeKind.InlineFragment, parent, start);
            position++;
            if position >= tokens.len || tokens[position].Kind != GraphqlTokenKind.Name { return false; }
            let condition = tokens[position];
            let type_node = graphql_ast_add_node(nodes, GraphqlNodeKind.NamedType, node, condition.Start);
            nodes[type_node].NameStart = condition.Start;
            nodes[type_node].NameEnd = condition.End;
            position++;
            graphql_ast_finish_node(nodes, tokens, type_node, position);
            if !graphql_ast_parse_directives(source, tokens, position, true, depth + 1, nodes, node) ||
                !graphql_ast_parse_selection_set(source, tokens, position, depth + 1, nodes, node) { return false; }
            graphql_ast_finish_node(nodes, tokens, node, position);
            return true;
        }
        if position < tokens.len && tokens[position].Kind == GraphqlTokenKind.Name {
            let name = tokens[position];
            let node = graphql_ast_add_node(nodes, GraphqlNodeKind.FragmentSpread, parent, start);
            nodes[node].NameStart = name.Start;
            nodes[node].NameEnd = name.End;
            position++;
            if !graphql_ast_parse_directives(source, tokens, position, true, depth + 1, nodes, node) { return false; }
            graphql_ast_finish_node(nodes, tokens, node, position);
            return true;
        }
        let node = graphql_ast_add_node(nodes, GraphqlNodeKind.InlineFragment, parent, start);
        if !graphql_ast_parse_directives(source, tokens, position, true, depth + 1, nodes, node) ||
            !graphql_ast_parse_selection_set(source, tokens, position, depth + 1, nodes, node) { return false; }
        graphql_ast_finish_node(nodes, tokens, node, position);
        return true;
    }

    if tokens[position].Kind != GraphqlTokenKind.Name { return false; }
    let first_name = tokens[position];
    let node = graphql_ast_add_node(nodes, GraphqlNodeKind.Field, parent, first_name.Start);
    if position + 1 < tokens.len && graphql_token_matches(source, tokens, position + 1, GraphqlTokenKind.Punctuator, ":") {
        nodes[node].AliasStart = first_name.Start;
        nodes[node].AliasEnd = first_name.End;
        position += 2;
        if position >= tokens.len || tokens[position].Kind != GraphqlTokenKind.Name { return false; }
    }
    let field_name = tokens[position];
    nodes[node].NameStart = field_name.Start;
    nodes[node].NameEnd = field_name.End;
    position++;
    if !graphql_ast_parse_arguments(source, tokens, position, true, depth + 1, nodes, node) ||
        !graphql_ast_parse_directives(source, tokens, position, true, depth + 1, nodes, node) { return false; }
    if graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "{") {
        if !graphql_ast_parse_selection_set(source, tokens, position, depth + 1, nodes, node) { return false; }
    }
    graphql_ast_finish_node(nodes, tokens, node, position);
    return true;
}

fn graphql_ast_parse_operation(source: const u8[:], tokens: const GraphqlToken[:], position: i64&, nodes: GraphqlNode[>..]&, parent: i64) -> bool {
    if position >= tokens.len { return false; }
    let node = graphql_ast_add_node(nodes, GraphqlNodeKind.Operation, parent, tokens[position].Start);
    if graphql_token_matches(source, tokens, position, GraphqlTokenKind.Punctuator, "{") {
        nodes[node].Operation = GraphqlOperationKind.Query;
        if !graphql_ast_parse_selection_set(source, tokens, position, 0, nodes, node) { return false; }
        graphql_ast_finish_node(nodes, tokens, node, position);
        return true;
    }
    if tokens[position].Kind != GraphqlTokenKind.Name { return false; }
    let operation_type = GraphqlTokenText(source, tokens[position]);
    if operation_type == "query" { nodes[node].Operation = GraphqlOperationKind.Query; }
    else if operation_type == "mutation" { nodes[node].Operation = GraphqlOperationKind.Mutation; }
    else if operation_type == "subscription" { nodes[node].Operation = GraphqlOperationKind.Subscription; }
    else { return false; }
    position++;
    if position < tokens.len && tokens[position].Kind == GraphqlTokenKind.Name {
        nodes[node].NameStart = tokens[position].Start;
        nodes[node].NameEnd = tokens[position].End;
        position++;
    }
    if !graphql_ast_parse_variable_definitions(source, tokens, position, nodes, node) ||
        !graphql_ast_parse_directives(source, tokens, position, true, 0, nodes, node) ||
        !graphql_ast_parse_selection_set(source, tokens, position, 0, nodes, node) { return false; }
    graphql_ast_finish_node(nodes, tokens, node, position);
    return true;
}

fn graphql_ast_parse_fragment(source: const u8[:], tokens: const GraphqlToken[:], position: i64&, nodes: GraphqlNode[>..]&, parent: i64) -> bool {
    if position >= tokens.len { return false; }
    let node = graphql_ast_add_node(nodes, GraphqlNodeKind.FragmentDefinition, parent, tokens[position].Start);
    position++;
    if position >= tokens.len || tokens[position].Kind != GraphqlTokenKind.Name ||
        GraphqlTokenText(source, tokens[position]) == "on" { return false; }
    nodes[node].NameStart = tokens[position].Start;
    nodes[node].NameEnd = tokens[position].End;
    position++;
    if !graphql_token_matches(source, tokens, position, GraphqlTokenKind.Name, "on") { return false; }
    position++;
    if position >= tokens.len || tokens[position].Kind != GraphqlTokenKind.Name { return false; }
    let condition = tokens[position];
    let type_node = graphql_ast_add_node(nodes, GraphqlNodeKind.NamedType, node, condition.Start);
    nodes[type_node].NameStart = condition.Start;
    nodes[type_node].NameEnd = condition.End;
    position++;
    graphql_ast_finish_node(nodes, tokens, type_node, position);
    if !graphql_ast_parse_directives(source, tokens, position, true, 0, nodes, node) ||
        !graphql_ast_parse_selection_set(source, tokens, position, 0, nodes, node) { return false; }
    graphql_ast_finish_node(nodes, tokens, node, position);
    return true;
}

// graphql_parse_document_with_failure records the byte offset for an HTTP
// syntax diagnostic while keeping the public parser's return shape unchanged.
fn graphql_parse_document_with_failure(source: const u8[:]) -> GraphqlNode[>..], bool, i64, bool {
    var nodes: GraphqlNode[>..] = [];
    let tokens, ok = GraphqlTokenize(source);
    if !ok || tokens.len == 0 { return nodes, false, source.len, false; }
    let document = graphql_ast_add_node(nodes, GraphqlNodeKind.Document, -1, 0);
    var position = 0;
    while position < tokens.len {
        let start = position;
        let parsed = if graphql_token_matches(source, tokens, position, GraphqlTokenKind.Name, "fragment") {
            graphql_ast_parse_fragment(source, tokens, position, nodes, document)
        } else { graphql_ast_parse_operation(source, tokens, position, nodes, document) };
        if !parsed || position <= start {
            let at_eof = position >= tokens.len;
            let last_text = if tokens.len > 0 { GraphqlTokenText(source, tokens[tokens.len - 1]) } else { "" };
            let expects_name = at_eof && (last_text == "(" || last_text == "{" || last_text == "@" || last_text == "$" || last_text == "on");
            let offset = if position >= 0 && position < tokens.len { tokens[position].Start } else { source.len };
            return nodes, false, offset, expects_name;
        }
    }
    nodes[document].End = source.len;
    return nodes, true, -1, false;
}

// GraphqlParseDocument returns a flat, source-span executable-document tree.
// Child and sibling indexes link nodes without nested resizable fields.
fn GraphqlParseDocument(source: const u8[:]) -> GraphqlNode[>..], bool {
    let nodes, parsed, _, _ = graphql_parse_document_with_failure(source);
    return nodes, parsed;
}

// GraphqlSelectOperation selects the named operation or the sole operation
// when operation_name_present is false. It returns -1 and false when the
// request name is missing, ambiguous, or does not identify an operation.
fn GraphqlSelectOperation(
    source:         const u8[:], nodes: const GraphqlNode[:],
    operation_name: const u8[:], operation_name_present: bool,
) -> i64, bool {
    if nodes.len == 0 || nodes[0].Kind != GraphqlNodeKind.Document { return -1, false; }
    var child = nodes[0].FirstChild;
    var visited = 0;
    var operation_count = 0;
    var only_operation = -1;
    var selected_operation = -1;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return -1, false; }
        let node = nodes[child];
        if node.Kind == GraphqlNodeKind.Operation {
            operation_count++;
            only_operation = child;
            if operation_name_present && node.NameStart >= 0 && node.NameEnd >= node.NameStart &&
                node.NameEnd <= source.len && source[node.NameStart..node.NameEnd] == operation_name {
                if selected_operation >= 0 { return -1, false; }
                selected_operation = child;
            }
        }
        child = node.NextSibling;
        visited++;
    }
    if child != -1 { return -1, false; }
    if operation_name_present {
        if selected_operation >= 0 { return selected_operation, true; }
        return -1, false;
    }
    if operation_count == 1 { return only_operation, true; }
    return -1, false;
}

fn graphql_ast_child_kind(nodes: const GraphqlNode[:], parent: i64, kind: GraphqlNodeKind) -> i64 {
    if parent < 0 || parent >= nodes.len { return -1; }
    var child = nodes[parent].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return -1; }
        if nodes[child].Kind == kind { return child; }
        child = nodes[child].NextSibling;
        visited++;
    }
    return -1;
}

fn graphql_ast_node_name(source: const u8[:], nodes: const GraphqlNode[:], index: i64) -> const u8[:] {
    if index < 0 || index >= nodes.len { return ""; }
    let node = nodes[index];
    if node.NameStart < 0 || node.NameEnd < node.NameStart || node.NameEnd > source.len { return ""; }
    return source[node.NameStart..node.NameEnd];
}

fn graphql_find_fragment(source: const u8[:], nodes: const GraphqlNode[:], document: i64, name: const u8[:]) -> i64 {
    if document < 0 || document >= nodes.len || nodes[document].Kind != GraphqlNodeKind.Document { return -1; }
    var child = nodes[document].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return -1; }
        if nodes[child].Kind == GraphqlNodeKind.FragmentDefinition &&
            graphql_ast_node_name(source, nodes, child) == name { return child; }
        child = nodes[child].NextSibling;
        visited++;
    }
    return -1;
}

fn graphql_fragment_type_matches(
    source: const u8[:], nodes: const GraphqlNode[:], fragment: i64, object_type: const u8[:], sanitize_model_name: bool,
) -> bool {
    let type_node = graphql_ast_child_kind(nodes, fragment, GraphqlNodeKind.NamedType);
    if type_node < 0 { return false; }
    let condition = graphql_ast_node_name(source, nodes, type_node);
    return if sanitize_model_name { condition == object_type || GraphqlModelName(object_type) == condition } else { condition == object_type };
}

fn graphql_inline_type_matches(
    source: const u8[:], nodes: const GraphqlNode[:], type_node: i64, object_type: const u8[:], sanitize_model_name: bool,
) -> bool {
    if type_node < 0 { return true; }
    let condition = graphql_ast_node_name(source, nodes, type_node);
    return if sanitize_model_name { condition == object_type || GraphqlModelName(object_type) == condition } else { condition == object_type };
}

fn graphql_descriptor_field_index(
    source: const u8[:], nodes: const GraphqlNode[:], field_node: i64,
    fields: const StructField[:], model_fields: bool,
) -> i64 {
    let wanted = graphql_ast_node_name(source, nodes, field_node);
    for index in fields.len {
        let field = fields[index];
        if field_graphql_hidden(field) || (model_fields && field.Name == "Adapter") { continue; }
        if !model_fields && (LowerFirstLetter(field.Name) == "sessionToken" || output_field_seen(fields, index)) { continue; }
        if LowerFirstLetter(field.Name) == wanted { return index; }
    }
    return -1;
}

fn graphql_ast_is_value_kind(kind: GraphqlNodeKind) -> bool {
    return kind == GraphqlNodeKind.Variable || kind == GraphqlNodeKind.IntValue ||
        kind == GraphqlNodeKind.FloatValue || kind == GraphqlNodeKind.StringValue ||
        kind == GraphqlNodeKind.BlockStringValue || kind == GraphqlNodeKind.EnumValue ||
        kind == GraphqlNodeKind.ListValue || kind == GraphqlNodeKind.ObjectValue;
}

fn graphql_variable_type_node(nodes: const GraphqlNode[:], definition: i64) -> i64 {
    let list_type = graphql_ast_child_kind(nodes, definition, GraphqlNodeKind.ListType);
    if list_type >= 0 { return list_type; }
    return graphql_ast_child_kind(nodes, definition, GraphqlNodeKind.NamedType);
}

fn graphql_variable_default_node(nodes: const GraphqlNode[:], definition: i64) -> i64 {
    if definition < 0 || definition >= nodes.len { return -1; }
    var child = nodes[definition].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return -1; }
        if graphql_ast_is_value_kind(nodes[child].Kind) { return child; }
        child = nodes[child].NextSibling;
        visited++;
    }
    return -1;
}

fn graphql_input_model_index(name: const u8[:], models: const ModelSpec[:]) -> i64 {
    for model_index in models.len {
        if !graphql_model_has_input_fields(models[model_index]) { continue; }
        var type_name: u8[>..] = [];
        type_name.append(GraphqlModelName(models[model_index].Name));
        type_name.append("Input");
        if type_name == name { return model_index; }
    }
    return -1;
}

fn graphql_input_field_index(model: ModelSpec, name: const u8[:]) -> i64 {
    for field_index in model.Fields.len {
        let field = model.Fields[field_index];
        if !field_graphql_hidden(field) && field.Name != "Adapter" && LowerFirstLetter(field.Name) == name {
            return field_index;
        }
    }
    return -1;
}

recursive fn graphql_json_model_input_field_matches(
    value:       json::Node?, field: StructField, models: const ModelSpec[:], parent_model_name: const u8[:],
    expect_list: bool, depth: i64,
) -> bool {
    if depth > 128 { return false; }
    guard value else { return true; }
    match value.val { Null => { return true; }, _ => {} }
    if expect_list {
        match value.val {
            Arr => {
                var valid = true;
                json::each(value) { item =>
                    if !graphql_json_model_input_field_matches(item, field, models, parent_model_name, false, depth + 1) { valid = false; }
                };
                return valid;
            },
            _ => { return graphql_json_model_input_field_matches(value, field, models, parent_model_name, false, depth + 1); },
        }
    }
    if !field.IsMap {
        let model_index = graphql_model_index_for_field(field, models, parent_model_name);
        if model_index >= 0 && graphql_model_has_input_fields(models[model_index]) {
            return graphql_json_model_value_matches(value, model_index, models, depth + 1);
        }
    }
    let expected = graphql_input_leaf_type(field);
    if expected == "String" { match value.val { Str => { return true; }, _ => { return false; } } }
    if expected == "Boolean" { match value.val { Bool => { return true; }, _ => { return false; } } }
    if expected == "Float" { match value.val { Int => { return true; }, Num => { return true; }, _ => { return false; } } }
    if expected == "ID" { match value.val { Int => { return true; }, Str => { return true; }, _ => { return false; } } }
    if expected == "Int" {
        let integer, valid = json::as_i64(value);
        return valid && integer >= -2147483648 && integer <= 2147483647;
    }
    return false;
}

recursive fn graphql_json_model_value_matches(
    value: json::Node?, model_index: i64, models: const ModelSpec[:], depth: i64,
) -> bool {
    if depth > 128 || model_index < 0 || model_index >= models.len { return false; }
    guard value else { return true; }
    match value.val {
        Null => { return true; },
        Obj => {},
        _ => { return false; },
    }
    var valid = true;
    json::each(value) { item =>
        let field_index = graphql_input_field_index(models[model_index], item.key);
        if field_index < 0 || !graphql_json_model_input_field_matches(
            item, models[model_index].Fields[field_index], models, models[model_index].Name,
            models[model_index].Fields[field_index].IsArray, depth + 1,
        ) { valid = false; }
    };
    return valid;
}

recursive fn graphql_ast_model_value_matches(
    source:      const u8[:], nodes: const GraphqlNode[:], value: i64,
    model_index: i64, models: const ModelSpec[:], depth: i64,
) -> bool {
    if depth > 128 || value < 0 || value >= nodes.len || model_index < 0 || model_index >= models.len ||
        nodes[value].Kind != GraphqlNodeKind.ObjectValue { return false; }
    var child = nodes[value].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len || nodes[child].Kind != GraphqlNodeKind.ObjectField { return false; }
        let field_name = graphql_ast_node_name(source, nodes, child);
        let field_index = graphql_input_field_index(models[model_index], field_name);
        let field_value = nodes[child].FirstChild;
        if field_index < 0 || field_value < 0 || !graphql_input_value_matches(
            source, nodes, -1, field_value, models[model_index].Fields[field_index], models, models[model_index].Name,
            models[model_index].Fields[field_index].IsArray, depth + 1,
        ) { return false; }
        var previous = nodes[value].FirstChild;
        var previous_count = 0;
        while previous >= 0 && previous != child && previous_count < nodes.len {
            if previous >= nodes.len { return false; }
            if nodes[previous].Kind == GraphqlNodeKind.ObjectField &&
                graphql_ast_node_name(source, nodes, previous) == field_name { return false; }
            previous = nodes[previous].NextSibling;
            previous_count++;
        }
        if previous != child { return false; }
        child = nodes[child].NextSibling;
        visited++;
    }
    return child == -1;
}

recursive fn graphql_ast_value_matches_type(
    source: const u8[:], nodes: const GraphqlNode[:], type_node: i64, value_node: i64,
    models: const ModelSpec[:], depth: i64,
) -> bool {
    if depth > 128 || type_node < 0 || type_node >= nodes.len || value_node < 0 || value_node >= nodes.len { return false; }
    let value = nodes[value_node];
    if value.Kind == GraphqlNodeKind.EnumValue && graphql_ast_node_name(source, nodes, value_node) == "null" {
        return !nodes[type_node].NonNull;
    }
    if nodes[type_node].Kind == GraphqlNodeKind.ListType {
        let item_type = graphql_ast_child_kind(nodes, type_node, GraphqlNodeKind.ListType);
        let leaf_type = graphql_ast_child_kind(nodes, type_node, GraphqlNodeKind.NamedType);
        let nested_type = if item_type >= 0 { item_type } else { leaf_type };
        if nested_type < 0 { return false; }
        if value.Kind == GraphqlNodeKind.ListValue {
            var item = value.FirstChild;
            var visited = 0;
            while item >= 0 && visited < nodes.len {
                if item >= nodes.len || !graphql_ast_value_matches_type(source, nodes, nested_type, item, models, depth + 1) { return false; }
                item = nodes[item].NextSibling;
                visited++;
            }
            return item == -1;
        }
        // GraphQL input coercion accepts a single value for a list type.
        return graphql_ast_value_matches_type(source, nodes, nested_type, value_node, models, depth + 1);
    }
    if nodes[type_node].Kind != GraphqlNodeKind.NamedType { return false; }
    let named_type = graphql_ast_node_name(source, nodes, type_node);
    if named_type == "String" { return value.Kind == GraphqlNodeKind.StringValue || value.Kind == GraphqlNodeKind.BlockStringValue; }
    if named_type == "Boolean" {
        if value.Kind != GraphqlNodeKind.EnumValue { return false; }
        let text = graphql_ast_node_name(source, nodes, value_node);
        return text == "true" || text == "false";
    }
    if named_type == "Float" { return value.Kind == GraphqlNodeKind.IntValue || value.Kind == GraphqlNodeKind.FloatValue; }
    if named_type == "ID" { return value.Kind == GraphqlNodeKind.IntValue || value.Kind == GraphqlNodeKind.StringValue || value.Kind == GraphqlNodeKind.BlockStringValue; }
    if named_type == "Int" && value.Kind == GraphqlNodeKind.IntValue {
        if value.Start < 0 || value.End < value.Start || value.End > source.len { return false; }
        let integer, valid = parse_int(source[value.Start..value.End]);
        return valid && integer >= -2147483648 && integer <= 2147483647;
    }
    let model_index = graphql_input_model_index(named_type, models);
    if model_index >= 0 { return graphql_ast_model_value_matches(source, nodes, value_node, model_index, models, depth + 1); }
    if ends_with(named_type, "Input") { return value.Kind == GraphqlNodeKind.ObjectValue; }
    return false;
}

fn graphql_json_object_member(object: json::Node?, name: const u8[:]) -> json::Node? {
    guard object else { return null; }
    match object.val { Obj => {}, _ => { return null; } }
    var found: json::Node? = null;
    json::each(object) { item =>
        if item.key == name { found .= item; }
    };
    return found;
}

fn graphql_json_boolean_coerce(value: json::Node?) -> bool {
    guard value else { return false; }
    match value.val {
        Bool => {
            let result, valid = json::as_bool(value);
            return valid && result;
        },
        Str => {
            let text, valid = json::as_string(value);
            return valid && text.len > 0 && text != "false";
        },
        Int => {
            let number, valid = json::as_i64(value);
            return valid && number != 0;
        },
        Num => {
            let number, valid = json::as_f64(value);
            return valid && number != 0.0;
        },
        _ => { return false; },
    }
}

fn graphql_json_number_coerce(value: json::Node?) -> f64, bool {
    guard value else { return 0.0, false; }
    match value.val {
        Bool bool_value => { return if bool_value.v { 1.0 } else { 0.0 }, true; },
        Int => {
            let number, valid = json::as_i64(value);
            return number, valid;
        },
        Num => { return json::as_f64(value); },
        Str => {
            let text, valid = json::as_string(value);
            if !valid { return 0.0, false; }
            return S::AsF(text);
        },
        _ => { return 0.0, false; },
    }
}

recursive fn graphql_json_value_matches_type(
    source: const u8[:], nodes: const GraphqlNode[:], type_node: i64, value: json::Node?,
    models: const ModelSpec[:], depth: i64,
) -> bool {
    if depth > 128 || type_node < 0 || type_node >= nodes.len { return false; }
    guard value else { return !nodes[type_node].NonNull; }
    match value.val {
        Null => { return !nodes[type_node].NonNull; },
        _ => {},
    }
    if nodes[type_node].Kind == GraphqlNodeKind.ListType {
        let item_type = graphql_ast_child_kind(nodes, type_node, GraphqlNodeKind.ListType);
        let leaf_type = graphql_ast_child_kind(nodes, type_node, GraphqlNodeKind.NamedType);
        let nested_type = if item_type >= 0 { item_type } else { leaf_type };
        if nested_type < 0 { return false; }
        match value.val {
            Arr => {
                var valid = true;
                json::each(value) { item =>
                    if !graphql_json_value_matches_type(source, nodes, nested_type, item, models, depth + 1) { valid = false; }
                };
                return valid;
            },
            _ => {
                // GraphQL input coercion accepts a single value for a list type.
                return graphql_json_value_matches_type(source, nodes, nested_type, value, models, depth + 1);
            },
        }
    }
    if nodes[type_node].Kind != GraphqlNodeKind.NamedType { return false; }
    let named_type = graphql_ast_node_name(source, nodes, type_node);
    if named_type == "String" { return true; }
    if named_type == "Boolean" {
        return true;
    }
    if named_type == "Float" {
        let _, valid = graphql_json_number_coerce(value);
        return valid;
    }
    if named_type == "ID" {
        match value.val {
            Null => { return false; },
            Bool _ => { return true; },
            Int _ => { return true; },
            Str _ => { return true; },
            Obj _ => { return true; },
            Arr _ => { return true; },
            Num _ => {
                let number, valid = json::as_f64(value);
                return valid && number >= -9223372036854775808.0 && number < 9223372036854775808.0;
            },
        }
    }
    if named_type == "Int" {
        let number, valid = graphql_json_number_coerce(value);
        return valid && number == number && !(number < -2147483648.0 || number > 2147483647.0);
    }
    let model_index = graphql_input_model_index(named_type, models);
    if model_index >= 0 { return graphql_json_model_value_matches(value, model_index, models, depth + 1); }
    if ends_with(named_type, "Input") {
        match value.val { Obj => { return true; }, _ => { return false; } }
    }
    return false;
}

fn graphql_validate_operation_variables(
    source:          const u8[:], nodes: const GraphqlNode[:], operation: i64, variables: json::Node?,
    exact_variables: X::Any&, exact_id_numbers: bool, models: const ModelSpec[:],
) -> bool {
    if variables {
        match variables.val { Null => {}, Obj => {}, _ => { return false; } }
    }
    if operation < 0 || operation >= nodes.len || nodes[operation].Kind != GraphqlNodeKind.Operation { return false; }
    var definition = nodes[operation].FirstChild;
    var visited = 0;
    while definition >= 0 && visited < nodes.len {
        if definition >= nodes.len { return false; }
        if nodes[definition].Kind == GraphqlNodeKind.VariableDefinition {
            let name = graphql_ast_node_name(source, nodes, definition);
            let type_node = graphql_variable_type_node(nodes, definition);
            if name.len == 0 || type_node < 0 { return false; }
            var prior = nodes[operation].FirstChild;
            var prior_count = 0;
            while prior >= 0 && prior != definition && prior_count < nodes.len {
                if prior >= nodes.len { return false; }
                if nodes[prior].Kind == GraphqlNodeKind.VariableDefinition &&
                    graphql_ast_node_name(source, nodes, prior) == name { return false; }
                prior = nodes[prior].NextSibling;
                prior_count++;
            }
            if prior != definition { return false; }
            let default_node = graphql_variable_default_node(nodes, definition);
            if default_node >= 0 && !graphql_ast_value_matches_type(source, nodes, type_node, default_node, models, 0) { return false; }
            let supplied = graphql_json_object_member(variables, name);
            if !supplied {
                if nodes[type_node].NonNull && default_node < 0 { return false; }
            } else if !graphql_json_value_matches_type(source, nodes, type_node, supplied, models, 0) &&
                (!exact_id_numbers || !graphql_exact_large_id_variable_matches(source, nodes, type_node, name, supplied, exact_variables)) {
                return false;
            }
        }
        definition = nodes[definition].NextSibling;
        visited++;
    }
    return definition == -1;
}

fn graphql_http_duplicate_variable_diagnostic(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64,
) -> u8[>..] {
    if operation < 0 || operation >= nodes.len || nodes[operation].Kind != GraphqlNodeKind.Operation { return []; }
    var definition = nodes[operation].FirstChild;
    var visited = 0;
    while definition >= 0 && visited < nodes.len {
        if definition >= nodes.len { return []; }
        if nodes[definition].Kind == GraphqlNodeKind.VariableDefinition {
            let name = graphql_ast_node_name(source, nodes, definition);
            var prior = nodes[operation].FirstChild;
            var prior_count = 0;
            while prior >= 0 && prior != definition && prior_count < nodes.len {
                if prior >= nodes.len { return []; }
                if nodes[prior].Kind == GraphqlNodeKind.VariableDefinition &&
                    graphql_ast_node_name(source, nodes, prior) == name {
                    var message: u8[>..] = [];
                    message.append("There can only be one variable named \"");
                    message.append(name);
                    message.append("\".");
                    return message;
                }
                prior = nodes[prior].NextSibling;
                prior_count++;
            }
            if prior != definition { return []; }
        }
        definition = nodes[definition].NextSibling;
        visited++;
    }
    return [];
}

fn graphql_exact_large_id_variable_matches(
    source: const u8[:], nodes: const GraphqlNode[:], type_node: i64, name: const u8[:],
    value:  json::Node?, variables: X::Any&,
) -> bool {
    if type_node < 0 || type_node >= nodes.len || nodes[type_node].Kind != GraphqlNodeKind.NamedType ||
        graphql_ast_node_name(source, nodes, type_node) != "ID" { return false; }
    guard value else { return false; }
    match value.val { Num _ => {}, _ => { return false; } }
    let exact, found = X::AnyMapGetString(variables, name);
    return found && X::AnyKind(exact) == X::AnyKindUInt;
}

// graphql_validate_operation_fields_with_variables_json validates raw JSON
// variables with exact integer tokens and reports which stage rejected them.
// The JSON-node parser still rounds wide IDs; exactVariables keeps those values
// available to ID checks.
fn graphql_validate_operation_fields_with_variables_json(
    source: const u8[:], nodes: const GraphqlNode[:], operation_index: i64,
    config: GeneratorConfig, variables_json: const u8[:],
) -> bool, u8[>..] {
    var error_message:  u8[>..]         = [];
    var variable_nodes: json::Node[>..] = [];
    var decoded:        u8[>..]         = [];
    let variables, parse_error = json::parse(variables_json, variable_nodes, decoded);
    if parse_error.len > 0 {
        error_message.append("GraphQL variables JSON is invalid");
        return false, error_message;
    }
    let exact_variables, exact_valid = X::AnyFromJsonExact(variables_json);
    if !exact_valid {
        error_message.append("GraphQL variables JSON is invalid");
        return false, error_message;
    }
    let duplicate_variable = graphql_http_duplicate_variable_diagnostic(source, nodes, operation_index);
    if duplicate_variable.len > 0 {
        error_message.append(duplicate_variable);
        return false, error_message;
    }
    if !graphql_validate_operation_field_shapes(source, nodes, operation_index, config) {
        var field_position = -1;
        let field_diagnostic = graphql_http_field_validation_diagnostic(
            source, nodes, operation_index, config, field_position,
        );
        var selection_diagnostic: u8[>..] = [];
        var selection_position = -1;
        graphql_http_operation_selection_validation_diagnostic(
            source, nodes, operation_index, config, selection_diagnostic, selection_position,
        );
        var directive_position = -1;
        let directive_diagnostic = graphql_http_directive_validation_diagnostic(
            source, nodes, operation_index, variables, directive_position,
        );
        var first_diagnostic: u8[>..] = [];
        var first_position = -1;
        if field_diagnostic.len > 0 {
            first_diagnostic = copy(field_diagnostic);
            first_position = field_position;
        }
        if selection_diagnostic.len > 0 && selection_position >= 0 &&
            (first_position < 0 || selection_position < first_position) {
            first_diagnostic = copy(selection_diagnostic);
            first_position = selection_position;
        }
        if directive_diagnostic.len > 0 && directive_position >= 0 &&
            (first_position < 0 || directive_position < first_position) {
            first_diagnostic = copy(directive_diagnostic);
            first_position = directive_position;
        }
        if first_diagnostic.len > 0 { error_message.append(first_diagnostic); }
        else {
            let undefined_variable = graphql_http_undefined_variable_diagnostic(source, nodes, operation_index);
            if undefined_variable.len > 0 { error_message.append(undefined_variable); }
            else { error_message.append("GraphQL field or selection validation failed"); }
        }
        return false, error_message;
    }
    let undefined_variable = graphql_http_undefined_variable_diagnostic(source, nodes, operation_index);
    if undefined_variable.len > 0 {
        error_message.append(undefined_variable);
        return false, error_message;
    }
    let unused_fragment = graphql_http_unused_fragment_diagnostic(source, nodes);
    if unused_fragment.len > 0 {
        error_message.append(unused_fragment);
        return false, error_message;
    }
    let unused_variable = graphql_http_unused_variable_diagnostic(source, nodes, operation_index);
    if unused_variable.len > 0 {
        error_message.append(unused_variable);
        return false, error_message;
    }
    if !graphql_validate_operation_variables(source, nodes, operation_index, variables, exact_variables, true, config.Models) {
        let diagnostic = graphql_http_variable_validation_diagnostic(
            source, nodes, operation_index, variables, exact_variables, config.Models,
        );
        if diagnostic.len > 0 { error_message.append(diagnostic); }
        else { error_message.append("GraphQL variable values do not match the operation"); }
        return false, error_message;
    }
    if !graphql_validate_operation_directives(source, nodes, operation_index, variables) {
        var directive_position = -1;
        let diagnostic = graphql_http_directive_validation_diagnostic(
            source, nodes, operation_index, variables, directive_position,
        );
        if diagnostic.len > 0 { error_message.append(diagnostic); }
        else { error_message.append("GraphQL directive validation failed"); }
        return false, error_message;
    }
    return true, error_message;
}

// GraphqlValidateOperationFieldsWithVariablesJSON validates a raw JSON
// variables object with exact signed/unsigned integer tokens. It avoids the
// standard json::Node parser's f64 fallback for integer ID values above i64.
fn GraphqlValidateOperationFieldsWithVariablesJSON(
    source: const u8[:], nodes: const GraphqlNode[:], operation_index: i64,
    config: GeneratorConfig, variables_json: const u8[:],
) -> bool {
    let valid, _ = graphql_validate_operation_fields_with_variables_json(source, nodes, operation_index, config, variables_json);
    return valid;
}

const GRAPHQL_HTTP_DEFAULT_MAX_BODY_BYTES:    i64 = 1048576;
const GRAPHQL_HTTP_DEFAULT_MAX_NESTING_DEPTH: i64 = 64;

// GraphqlHTTPRequest contains the supported fields from a strict GraphQL JSON
// POST. VariablesJson and ExtensionsJson preserve the source JSON so integer
// IDs are not rounded through the standard JSON tree's floating-point node.
root struct GraphqlHTTPRequest {
    Query:            u8[>..] = [],
    OperationName:    u8[>..] = [],
    HasOperationName: bool,
    VariablesJson:    u8[>..] = [],
    ExtensionsJson:   u8[>..] = [],
}

fn graphql_http_json_key_matches(raw_key: const u8[:], wanted: const u8[:]) -> bool {
    var encoded: u8[>..] = [];
    encoded.push('"');
    encoded.append(raw_key);
    encoded.push('"');
    var reader = json::reader(encoded);
    var decoded: u8[>..] = [];
    let key = json::read_string(reader, decoded);
    return json::finish(reader) && key == wanted;
}

fn graphql_http_optional_object_json(value: const u8[:]) -> bool {
    var nodes:   json::Node[>..] = [];
    var decoded: u8[>..]         = [];
    let root, parse_error = json::parse(value, nodes, decoded);
    if parse_error.len > 0 { return false; }
    guard root else { return false; }
    match root.val {
        Obj => { return true; },
        Null => { return true; },
        _ => { return false; },
    }
}

// GraphqlHTTPDecodeRequest enforces the Go GraphqlHTTPHandler's POST and
// application/json request envelope. It returns 200 with a decoded request or
// 405, 415, 400, or 413 for the corresponding HTTP boundary failure. A zero
// or negative body limit uses the Go handler's 1 MiB default.
fn GraphqlHTTPDecodeRequest(
    req:    http::Request&, body: const u8[:], max_body_bytes: i64,
    output: GraphqlHTTPRequest&,
) -> i64 {
    output.Query = [];
    output.OperationName = [];
    output.HasOperationName = false;
    output.VariablesJson = "{}";
    output.ExtensionsJson = "{}";
    if req.method != "POST" { return 405; }
    if !http::has_type(req, "application/json") { return 415; }
    let limit = if max_body_bytes > 0 { max_body_bytes } else { GRAPHQL_HTTP_DEFAULT_MAX_BODY_BYTES };
    if body.len > limit { return 413; }

    var reader = json::reader(body);
    var fields_valid = true;
    json::each_member(reader) { raw_key =>
        json::peek(reader);
        let value_start = reader.pos;
        json::skip(reader);
        let value_json = body[value_start..reader.pos];
        if graphql_http_json_key_matches(raw_key, "query") {
            var value_nodes:   json::Node[>..] = [];
            var value_decoded: u8[>..]         = [];
            let value, parse_error = json::parse(value_json, value_nodes, value_decoded);
            if parse_error.len > 0 || !value { fields_valid = false; }
            else {
                match value.val {
                    Str text => { output.Query = str(text.s); },
                    Null => { output.Query = []; },
                    _ => { fields_valid = false; },
                }
            }
        } else if graphql_http_json_key_matches(raw_key, "operationName") {
            var value_nodes:   json::Node[>..] = [];
            var value_decoded: u8[>..]         = [];
            let value, parse_error = json::parse(value_json, value_nodes, value_decoded);
            if parse_error.len > 0 || !value { fields_valid = false; }
            else {
                match value.val {
                    Str text => {
                        output.OperationName = str(text.s);
                        output.HasOperationName = text.s.len > 0;
                    },
                    Null => {
                        output.OperationName = [];
                        output.HasOperationName = false;
                    },
                    _ => { fields_valid = false; },
                }
            }
        } else if graphql_http_json_key_matches(raw_key, "variables") {
            if !graphql_http_optional_object_json(value_json) { fields_valid = false; }
            else { output.VariablesJson = str(value_json); }
        } else if graphql_http_json_key_matches(raw_key, "extensions") {
            if !graphql_http_optional_object_json(value_json) { fields_valid = false; }
            else { output.ExtensionsJson = str(value_json); }
        } else {
            fields_valid = false;
        }
    };
    if !fields_valid || !json::finish(reader) || trim(output.Query).len == 0 { return 400; }
    return 200;
}

// GraphqlHTTPQueryExceedsMaxNestingDepth mirrors the Go GraphQL handler's
// syntax nesting guard. Braces inside comments and quoted strings do not count.
// A zero or negative maximum uses the handler's default depth of 64.
fn GraphqlHTTPQueryExceedsMaxNestingDepth(query: const u8[:], max_depth: i64) -> bool {
    let maximum = if max_depth > 0 { max_depth } else { GRAPHQL_HTTP_DEFAULT_MAX_NESTING_DEPTH };
    var depth = 0;
    var position = 0;
    while position < query.len {
        let byte = query[position];
        if byte == '#' {
            while position < query.len && query[position] != '\n' && query[position] != '\r' { position++; }
        } else if byte == '"' {
            if position + 3 <= query.len && query[position..position + 3] == "\"\"\"" {
                position += 3;
                while position < query.len {
                    if query[position] == '\\' && position + 4 <= query.len && query[position + 1..position + 4] == "\"\"\"" {
                        position += 4;
                        continue;
                    }
                    if position + 3 <= query.len && query[position..position + 3] == "\"\"\"" {
                        position += 3;
                        break;
                    }
                    position++;
                }
            } else {
                position++;
                while position < query.len {
                    if query[position] == '\\' {
                        position += 2;
                        continue;
                    }
                    if query[position] == '"' {
                        position++;
                        break;
                    }
                    position++;
                }
            }
        } else if byte == '{' || byte == '[' || byte == '(' {
            depth++;
            if depth > maximum { return true; }
            position++;
        } else if byte == '}' || byte == ']' || byte == ')' {
            if depth > 0 { depth--; }
            position++;
        } else {
            position++;
        }
    }
    return false;
}

fn graphql_http_authorize_request<Authorize: fn(
    const http::Request&, const GraphqlHTTPRequest&,
) -> bool>(
    req:            const http::Request&,
    body:           const u8[:],
    max_body_bytes: i64,
    max_depth:      i64,
    output:         GraphqlHTTPRequest&,
    error_message:  u8[>..]&,
) -> i64 {
    error_message = [];
    let status = GraphqlHTTPDecodeRequest(req, body, max_body_bytes, output);
    if status != 200 {
        error_message = if status == 405 { "method not allowed" }
            else if status == 415 { "content type must be application/json" }
            else if status == 413 { "GraphQL request body is too large" }
            else { "invalid GraphQL request" };
        return status;
    }
    if GraphqlHTTPQueryExceedsMaxNestingDepth(output.Query, max_depth) {
        error_message = "GraphQL query nesting is too deep";
        return 400;
    }
    if !Authorize(req, output) {
        error_message = "forbidden";
        return 403;
    }
    return 200;
}

// GraphqlHTTPAuthorizeRequest applies HTTP envelope and nesting checks before
// invoking application authorization. It leaves GraphQL syntax and schema
// validation to the caller, which must only proceed after a 200 result.
fn GraphqlHTTPAuthorizeRequest<Authorize: fn(
    const http::Request&, const GraphqlHTTPRequest&,
) -> bool>(
    req:            const http::Request&,
    body:           const u8[:],
    max_body_bytes: i64,
    max_depth:      i64,
    output:         GraphqlHTTPRequest&,
) -> i64 {
    var error_message: u8[>..] = [];
    return graphql_http_authorize_request(req, body, max_body_bytes, max_depth, output, error_message) {
        auth_req, decoded => Authorize(auth_req, decoded)
    };
}

fn graphql_http_document_operation_count(nodes: const GraphqlNode[:]) -> i64 {
    if nodes.len == 0 || nodes[0].Kind != GraphqlNodeKind.Document { return -1; }
    var operation_count = 0;
    var child = nodes[0].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return -1; }
        if nodes[child].Kind == GraphqlNodeKind.Operation { operation_count++; }
        child = nodes[child].NextSibling;
        visited++;
    }
    if child != -1 { return -1; }
    return operation_count;
}

fn graphql_http_syntax_error_message(source: const u8[:], error_offset: i64, expects_name: bool) -> u8[>..] {
    if !expects_name { return "invalid GraphQL syntax"; }
    let offset = if error_offset < 0 { 0 } else if error_offset > source.len { source.len } else { error_offset };
    var line_number = 1;
    var line_start = 0;
    for index in offset {
        if source[index] == '\n' {
            line_number++;
            line_start = index + 1;
        }
    }
    var line_end = line_start;
    while line_end < source.len && source[line_end] != '\n' && source[line_end] != '\r' { line_end++; }
    let column = offset - line_start + 1;
    let line_text = X::ToJson(line_number);
    let column_text = X::ToJson(column);
    var message: u8[>..] = [];
    message.append("Syntax Error GraphQL request (");
    message.append(line_text);
    message.push(':');
    message.append(column_text);
    message.append(") Expected Name, found EOF\n\n");
    message.append(line_text);
    message.append(": ");
    message.append(source[line_start..line_end]);
    message.push('\n');
    for _ in line_text.len + 2 + column - 1 { message.push(' '); }
    message.append("^\n");
    return message;
}

fn graphql_http_node_descends_from(nodes: const GraphqlNode[:], node_index: i64, ancestor: i64) -> bool {
    if node_index < 0 || node_index >= nodes.len || ancestor < 0 || ancestor >= nodes.len { return false; }
    var parent = nodes[node_index].Parent;
    var visited = 0;
    while parent >= 0 && visited < nodes.len {
        if parent == ancestor { return true; }
        if parent >= nodes.len { return false; }
        parent = nodes[parent].Parent;
        visited++;
    }
    return false;
}

fn graphql_http_graphql_source_value(source: const u8[:], nodes: const GraphqlNode[:], value_node: i64) -> const u8[:] {
    if value_node < 0 || value_node >= nodes.len { return ""; }
    let start = nodes[value_node].Start;
    let end = nodes[value_node].End;
    if start < 0 || end < start || end > source.len { return ""; }
    return source[start..end];
}

fn graphql_http_argument_lexical_distance(name: const u8[:], option: const u8[:]) -> i64 {
    var previous: i64[>..] = [];
    previous.push(0);
    var column = 0;
    while column < option.len {
        previous.push(column + 1);
        column++;
    }
    var row = 0;
    while row < name.len {
        var current: i64[>..] = [];
        current.push(row + 1);
        column = 0;
        while column < option.len {
            let substitution_cost = if name[row] == option[column] { 0 } else { 1 };
            let substitution = previous[column] + substitution_cost;
            let deletion = previous[column + 1] + 1;
            let insertion = current[column] + 1;
            var distance = if substitution < deletion { substitution } else { deletion };
            if insertion < distance { distance = insertion; }
            current.push(distance);
            column++;
        }
        previous = copy(current);
        row++;
    }
    return previous[option.len];
}

fn graphql_http_argument_suggestions(name: const u8[:], fields: const StructField[:]) -> u8[>..] {
    var candidate_fields:    i64[>..] = [];
    var candidate_distances: i64[>..] = [];
    for field_index in fields.len {
        let field = fields[field_index];
        if field_graphql_hidden(field) { continue; }
        let option = LowerFirstLetter(field.Name);
        var threshold = name.len / 2;
        let option_threshold = option.len / 2;
        if option_threshold > threshold { threshold = option_threshold; }
        if threshold < 1 { threshold = 1; }
        let length_delta = if name.len > option.len { name.len - option.len } else { option.len - name.len };
        if length_delta > threshold { continue; }
        let distance = graphql_http_argument_lexical_distance(name, option);
        if distance > threshold { continue; }

        candidate_fields.push(field_index);
        candidate_distances.push(distance);
        var insert_at = candidate_distances.len - 1;
        while insert_at > 0 && candidate_distances[insert_at - 1] > distance {
            candidate_fields[insert_at] = candidate_fields[insert_at - 1];
            candidate_distances[insert_at] = candidate_distances[insert_at - 1];
            insert_at--;
        }
        candidate_fields[insert_at] = field_index;
        candidate_distances[insert_at] = distance;
    }

    var suggestion_text: u8[>..] = [];
    var suggestion_count = candidate_fields.len;
    if suggestion_count > 5 { suggestion_count = 5; }
    var suggestion_index = 0;
    while suggestion_index < suggestion_count {
        if suggestion_index > 0 {
            if suggestion_index + 1 == suggestion_count {
                if suggestion_count > 2 { suggestion_text.append(","); }
                suggestion_text.append(" or ");
            } else {
                suggestion_text.append(", ");
            }
        }
        suggestion_text.push('"');
        suggestion_text.append(LowerFirstLetter(fields[candidate_fields[suggestion_index]].Name));
        suggestion_text.push('"');
        suggestion_index++;
    }
    return suggestion_text;
}

fn graphql_http_field_validation_diagnostic(
    source:              const u8[:], nodes: const GraphqlNode[:], operation_index: i64, config: GeneratorConfig,
    diagnostic_position: i64&,
) -> u8[>..] {
    diagnostic_position = -1;
    if operation_index < 0 || operation_index >= nodes.len { return []; }
    let operation = nodes[operation_index].Operation;
    if operation != GraphqlOperationKind.Query && operation != GraphqlOperationKind.Mutation { return []; }
    let root_type = if operation == GraphqlOperationKind.Mutation { "Mutation" } else { "Query" };
    let selection = graphql_ast_child_kind(nodes, operation_index, GraphqlNodeKind.SelectionSet);
    if selection < 0 { return []; }
    var field_node = nodes[selection].FirstChild;
    if field_node < 0 { return []; }
    var visited = 0;
    while field_node >= 0 && visited < nodes.len {
        if field_node >= nodes.len { return []; }
        if nodes[field_node].Kind == GraphqlNodeKind.Field {
            let field_name = graphql_ast_node_name(source, nodes, field_node);
            if field_name != "__typename" {
                let route_index = graphql_route_index(source, nodes, field_node, config.Routes, operation);
                if route_index < 0 {
                    var message: u8[>..] = [];
                    message.append("Cannot query field \"");
                    message.append(field_name);
                    message.append("\" on type \"");
                    message.append(root_type);
                    message.append("\".");
                    diagnostic_position = nodes[field_node].Start;
                    return message;
                }
                if graphql_ast_child_kind(nodes, field_node, GraphqlNodeKind.SelectionSet) < 0 &&
                    config.Routes[route_index].OutputFields.len > 0 &&
                    graphql_validate_route_arguments(
                        source, nodes, operation_index, field_node,
                        config.Routes[route_index].InputFields, config.Models,
                    ) {
                        var message: u8[>..] = [];
                        message.append("Field \"");
                        message.append(field_name);
                        message.append("\" of type \"");
                        message.append(config.Routes[route_index].Name);
                        message.append("Out\" must have a sub selection.");
                        diagnostic_position = nodes[field_node].Start;
                        return message;
                    }
                let fields = config.Routes[route_index].InputFields;
                var argument = nodes[field_node].FirstChild;
                var argument_count = 0;
                while argument >= 0 && argument_count < nodes.len {
                    if argument >= nodes.len { return []; }
                    if nodes[argument].Kind == GraphqlNodeKind.Argument {
                        let argument_name = graphql_ast_node_name(source, nodes, argument);
                        var input_index = -1;
                        for index in fields.len {
                            if !field_graphql_hidden(fields[index]) && LowerFirstLetter(fields[index].Name) == argument_name {
                                input_index = index;
                                break;
                            }
                        }
                        if input_index < 0 {
                            let suggestions = graphql_http_argument_suggestions(argument_name, fields);
                            var message: u8[>..] = [];
                            message.append("Unknown argument \"");
                            message.append(argument_name);
                            message.append("\" on field \"");
                            message.append(field_name);
                            message.append("\" of type \"");
                            message.append(root_type);
                            message.append("\".");
                            if suggestions.len > 0 {
                                message.append(" Did you mean ");
                                message.append(suggestions);
                                message.push('?');
                            }
                            diagnostic_position = nodes[argument].Start;
                            return message;
                        } else {
                            let input = fields[input_index];
                            let value_node = nodes[argument].FirstChild;
                            if value_node >= 0 && !graphql_input_value_matches(
                                source, nodes, operation_index, value_node, input, config.Models, "", input.IsArray, 0,
                            ) {
                                if nodes[value_node].Kind == GraphqlNodeKind.Variable {
                                    let variable_name = graphql_ast_node_name(source, nodes, value_node);
                                    let definition = graphql_find_variable_definition(source, nodes, operation_index, variable_name);
                                    let type_node = graphql_variable_type_node(nodes, definition);
                                    if definition < 0 || type_node < 0 || nodes[type_node].Start < 0 ||
                                        nodes[type_node].End < nodes[type_node].Start || nodes[type_node].End > source.len { return []; }
                                    let expected_type = graphql_input_type(input, config.Models, "");
                                    var message: u8[>..] = [];
                                    message.append("Variable \"$");
                                    message.append(variable_name);
                                    message.append("\" of type \"");
                                    message.append(source[nodes[type_node].Start..nodes[type_node].End]);
                                    message.append("\" used in position expecting type \"");
                                    message.append(expected_type);
                                    message.append("\".");
                                    diagnostic_position = nodes[argument].Start;
                                    return message;
                                }
                                if input.IsArray || graphql_model_index_for_field(input, config.Models, "") >= 0 { return []; }
                                let expected = graphql_input_leaf_type(input);
                                let value = graphql_http_graphql_source_value(source, nodes, value_node);
                                var message: u8[>..] = [];
                                message.append("Argument \"");
                                message.append(argument_name);
                                message.append("\" has invalid value ");
                                message.append(value);
                                message.append(".\nExpected type \"");
                                message.append(expected);
                                message.append("\", found ");
                                message.append(value);
                                message.push('.');
                                diagnostic_position = nodes[argument].Start;
                                return message;
                            }
                        }
                    }
                    argument = nodes[argument].NextSibling;
                    argument_count++;
                }
            }
        }
        field_node = nodes[field_node].NextSibling;
        visited++;
    }
    return [];
}

fn graphql_http_variable_validation_diagnostic(
    source:          const u8[:], nodes: const GraphqlNode[:], operation_index: i64, variables: json::Node?,
    exact_variables: X::Any&, models: const ModelSpec[:],
) -> u8[>..] {
    if operation_index < 0 || operation_index >= nodes.len { return []; }
    var definition = nodes[operation_index].FirstChild;
    var visited = 0;
    while definition >= 0 && visited < nodes.len {
        if definition >= nodes.len { return []; }
        if nodes[definition].Kind == GraphqlNodeKind.VariableDefinition {
            let type_node = graphql_variable_type_node(nodes, definition);
            let default_node = graphql_variable_default_node(nodes, definition);
            let name = graphql_ast_node_name(source, nodes, definition);
            let supplied = graphql_json_object_member(variables, name);
            if type_node >= 0 && nodes[type_node].NonNull && default_node < 0 && !supplied {
                let start = nodes[type_node].Start;
                let end = nodes[type_node].End;
                if start < 0 || end < start || end > source.len { return []; }
                var message: u8[>..] = [];
                message.append("Variable \"$");
                message.append(name);
                message.append("\" of required type \"");
                message.append(source[start..end]);
                message.append("\" was not provided.");
                return message;
            }
            if supplied && type_node >= 0 && nodes[type_node].Kind == GraphqlNodeKind.NamedType {
                let expected = graphql_ast_node_name(source, nodes, type_node);
                if (expected == "String" || expected == "Boolean" || expected == "Float" ||
                    expected == "ID" || expected == "Int") &&
                    !graphql_json_value_matches_type(source, nodes, type_node, supplied, models, 0) &&
                    !graphql_exact_large_id_variable_matches(source, nodes, type_node, name, supplied, exact_variables) {
                    let exact_value, found = X::AnyMapGetString(exact_variables, name);
                    if !found { return []; }
                    let value_text, printable = X::AnyToJson(exact_value);
                    if !printable { return []; }
                    var message: u8[>..] = [];
                    message.append("Variable \"$");
                    message.append(name);
                    message.append("\" got invalid value ");
                    message.append(value_text);
                    message.append(".\nExpected type \"");
                    message.append(expected);
                    message.append("\", found ");
                    message.append(value_text);
                    message.push('.');
                    return message;
                }
            }
        }
        definition = nodes[definition].NextSibling;
        visited++;
    }
    return [];
}

fn graphql_http_directive_location(nodes: const GraphqlNode[:], directive: i64) -> const u8[:] {
    if directive < 0 || directive >= nodes.len || nodes[directive].Kind != GraphqlNodeKind.Directive { return ""; }
    let parent = nodes[directive].Parent;
    if parent < 0 || parent >= nodes.len { return ""; }
    let parent_node = nodes[parent];
    if parent_node.Kind == GraphqlNodeKind.Operation {
        if parent_node.Operation == GraphqlOperationKind.Query { return "QUERY"; }
        if parent_node.Operation == GraphqlOperationKind.Mutation { return "MUTATION"; }
        if parent_node.Operation == GraphqlOperationKind.Subscription { return "SUBSCRIPTION"; }
    }
    if parent_node.Kind == GraphqlNodeKind.Field { return "FIELD"; }
    if parent_node.Kind == GraphqlNodeKind.FragmentSpread { return "FRAGMENT_SPREAD"; }
    if parent_node.Kind == GraphqlNodeKind.InlineFragment { return "INLINE_FRAGMENT"; }
    if parent_node.Kind == GraphqlNodeKind.FragmentDefinition { return "FRAGMENT_DEFINITION"; }
    return "";
}

fn graphql_http_directive_location_is_valid(name: const u8[:], location: const u8[:]) -> bool {
    if name != "include" && name != "skip" { return false; }
    return location == "FIELD" || location == "FRAGMENT_SPREAD" || location == "INLINE_FRAGMENT";
}

recursive fn graphql_http_directive_validation_diagnostic_tree(
    source:            const u8[:], nodes: const GraphqlNode[:], document: i64, operation_index: i64, current: i64,
    visited_fragments: i64[>..]&, message: u8[>..]&, diagnostic_position: i64&, depth: i64,
) -> bool {
    if depth > 128 || current < 0 || current >= nodes.len { return false; }
    let node = nodes[current];
    if node.Kind == GraphqlNodeKind.Directive {
        let name = graphql_ast_node_name(source, nodes, current);
        if name == "include" || name == "skip" || name == "deprecated" {
            let location = graphql_http_directive_location(nodes, current);
            if location.len > 0 && (name == "deprecated" || !graphql_http_directive_location_is_valid(name, location)) {
                message = [];
                message.append("Directive \"");
                message.append(name);
                message.append("\" may not be used on ");
                message.append(location);
                message.push('.');
                diagnostic_position = node.Start;
                return true;
            }
            if (name == "include" || name == "skip") && graphql_http_directive_location_is_valid(name, location) {
                var has_if_argument = false;
                var has_unknown_argument = false;
                var unknown_argument_node = -1;
                var if_argument_node = -1;
                var duplicate_if_argument = false;
                var argument = node.FirstChild;
                var argument_count = 0;
                while argument >= 0 && argument_count < nodes.len {
                    if argument >= nodes.len { return false; }
                    if nodes[argument].Kind == GraphqlNodeKind.Argument {
                        if graphql_ast_node_name(source, nodes, argument) == "if" {
                            if has_if_argument { duplicate_if_argument = true; }
                            has_if_argument = true;
                            if_argument_node = argument;
                        } else {
                            if !has_unknown_argument { unknown_argument_node = argument; }
                            has_unknown_argument = true;
                        }
                    }
                    argument = nodes[argument].NextSibling;
                    argument_count++;
                }
                if argument != -1 { return false; }
                if has_unknown_argument {
                    let unknown_argument_name = graphql_ast_node_name(source, nodes, unknown_argument_node);
                    let directive_argument_fields: StructField[1] = [
                        StructField { Name: "If", Type: "bool", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
                    ];
                    let suggestions = graphql_http_argument_suggestions(unknown_argument_name, directive_argument_fields);
                    message = [];
                    message.append("Unknown argument \"");
                    message.append(unknown_argument_name);
                    message.append("\" on directive \"@");
                    message.append(name);
                    message.append("\".");
                    if suggestions.len > 0 {
                        message.append(" Did you mean ");
                        message.append(suggestions);
                        message.push('?');
                    }
                    diagnostic_position = node.Start;
                    return true;
                }
                if duplicate_if_argument {
                    message = [];
                    message.append("There can be only one argument named \"if\".");
                    diagnostic_position = node.Start;
                    return true;
                }
                if !has_if_argument && node.FirstChild < 0 {
                    message = [];
                    message.append("Directive \"@");
                    message.append(name);
                    message.append("\" argument \"if\" of type \"Boolean!\" is required but not provided.");
                    diagnostic_position = node.Start;
                    return true;
                }
                if if_argument_node >= 0 {
                    let value_node = nodes[if_argument_node].FirstChild;
                    if value_node < 0 || value_node >= nodes.len { return false; }
                    if nodes[value_node].Kind == GraphqlNodeKind.Variable {
                        let variable_name = graphql_ast_node_name(source, nodes, value_node);
                        let definition = graphql_find_variable_definition(source, nodes, operation_index, variable_name);
                        if definition >= 0 && !graphql_directive_boolean_value_matches(
                            source, nodes, operation_index, value_node,
                        ) {
                            let type_node = graphql_variable_type_node(nodes, definition);
                            if type_node < 0 || nodes[type_node].Start < 0 ||
                                nodes[type_node].End < nodes[type_node].Start || nodes[type_node].End > source.len {
                                return false;
                            }
                            message = [];
                            message.append("Variable \"$");
                            message.append(variable_name);
                            message.append("\" of type \"");
                            message.append(source[nodes[type_node].Start..nodes[type_node].End]);
                            message.append("\" used in position expecting type \"Boolean!\".");
                            diagnostic_position = node.Start;
                            return true;
                        }
                    } else if !graphql_directive_boolean_value_matches(source, nodes, operation_index, value_node) {
                        let value = graphql_http_graphql_source_value(source, nodes, value_node);
                        if value.len == 0 { return false; }
                        message = [];
                        message.append("Argument \"if\" has invalid value ");
                        message.append(value);
                        message.append(".\nExpected type \"Boolean\", found ");
                        message.append(value);
                        message.push('.');
                        diagnostic_position = node.Start;
                        return true;
                    }
                }
            }
        } else {
            message = [];
            message.append("Unknown directive \"");
            message.append(name);
            message.append("\".");
            diagnostic_position = node.Start;
            return true;
        }
    }
    var child = node.FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return false; }
        if graphql_http_directive_validation_diagnostic_tree(
            source, nodes, document, operation_index, child, visited_fragments, message, diagnostic_position, depth + 1,
        ) { return true; }
        child = nodes[child].NextSibling;
        visited++;
    }
    if child != -1 { return false; }
    if node.Kind == GraphqlNodeKind.FragmentSpread {
        let fragment = graphql_find_fragment(source, nodes, document, graphql_ast_node_name(source, nodes, current));
        if fragment < 0 { return false; }
        for index in visited_fragments.len {
            if visited_fragments[index] == fragment { return false; }
        }
        visited_fragments.push(fragment);
        return graphql_http_directive_validation_diagnostic_tree(
            source, nodes, document, operation_index, fragment, visited_fragments, message, diagnostic_position, depth + 1,
        );
    }
    return false;
}

fn graphql_http_directive_validation_diagnostic(
    source: const u8[:], nodes: const GraphqlNode[:], operation_index: i64, variables: json::Node?, diagnostic_position: i64&,
) -> u8[>..] {
    if operation_index < 0 || operation_index >= nodes.len { return []; }
    diagnostic_position = -1;
    var visited_fragments: i64[>..] = [];
    var unknown_directive: u8[>..]  = [];
    if graphql_http_directive_validation_diagnostic_tree(
        source, nodes, 0, operation_index, operation_index, visited_fragments, unknown_directive, diagnostic_position, 0,
    ) { return unknown_directive; }
    for directive in nodes.len {
        if nodes[directive].Kind != GraphqlNodeKind.Directive ||
            !graphql_http_node_descends_from(nodes, directive, operation_index) { continue; }
        let name = graphql_ast_node_name(source, nodes, directive);
        if name != "include" && name != "skip" { continue; }

        let directive_argument_fields: StructField[1] = [
            StructField { Name: "If", Type: "bool", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        ];
        var argument = nodes[directive].FirstChild;
        var argument_count = 0;
        while argument >= 0 && argument_count < nodes.len {
            if argument >= nodes.len { return []; }
            if nodes[argument].Kind == GraphqlNodeKind.Argument {
                let argument_name = graphql_ast_node_name(source, nodes, argument);
                if argument_name != "if" {
                    let suggestions = graphql_http_argument_suggestions(argument_name, directive_argument_fields);
                    var message: u8[>..] = [];
                    message.append("Unknown argument \"");
                    message.append(argument_name);
                    message.append("\" on directive \"@");
                    message.append(name);
                    message.append("\".");
                    if suggestions.len > 0 {
                        message.append(" Did you mean ");
                        message.append(suggestions);
                        message.push('?');
                    }
                    diagnostic_position = nodes[directive].Start;
                    return message;
                }
            }
            argument = nodes[argument].NextSibling;
            argument_count++;
        }

        if graphql_validate_boolean_directive(source, nodes, operation_index, directive, variables) { continue; }
        argument = nodes[directive].FirstChild;
        if argument < 0 || argument >= nodes.len || graphql_ast_node_name(source, nodes, argument) != "if" { continue; }
        let value_node = nodes[argument].FirstChild;
        if value_node < 0 || value_node >= nodes.len || nodes[value_node].Kind == GraphqlNodeKind.Variable { continue; }
        if nodes[value_node].Kind == GraphqlNodeKind.EnumValue {
            let literal = graphql_ast_node_name(source, nodes, value_node);
            if literal == "true" || literal == "false" { continue; }
        }
        let value = graphql_http_graphql_source_value(source, nodes, value_node);
        if value.len == 0 { continue; }
        var message: u8[>..] = [];
        message.append("Argument \"if\" has invalid value ");
        message.append(value);
        message.append(".\nExpected type \"Boolean\", found ");
        message.append(value);
        message.push('.');
        diagnostic_position = nodes[directive].Start;
        return message;
    }
    return [];
}

fn graphql_http_fragment_is_referenced(
    source: const u8[:], nodes: const GraphqlNode[:], fragment: i64,
) -> bool {
    if fragment < 0 || fragment >= nodes.len || nodes[fragment].Kind != GraphqlNodeKind.FragmentDefinition { return false; }
    let name = graphql_ast_node_name(source, nodes, fragment);
    for node_index in nodes.len {
        if nodes[node_index].Kind == GraphqlNodeKind.FragmentSpread &&
            graphql_ast_node_name(source, nodes, node_index) == name { return true; }
    }
    return false;
}

fn graphql_http_impossible_fragment_spread_diagnostic(
    fragment_name: const u8[:], object_type: const u8[:], model_fields: bool, condition: const u8[:],
) -> u8[>..] {
    var message: u8[>..] = [];
    message.append("Fragment");
    if fragment_name.len > 0 {
        message.append(" \"");
        message.append(fragment_name);
        message.push('\"');
    }
    message.append(" cannot be spread here as objects of type \"");
    if model_fields { message.append(GraphqlModelName(object_type)); }
    else { message.append(object_type); }
    message.append("\" can never be of type \"");
    message.append(condition);
    message.append("\".");
    return message;
}

recursive fn graphql_http_object_field_validation_diagnostic(
    source:  const u8[:], nodes: const GraphqlNode[:], document: i64, selection: i64,
    fields:  const StructField[:], model_fields: bool, models: const ModelSpec[:], object_type: const u8[:], depth: i64,
    message: u8[>..]&, diagnostic_position: i64&,
) {
    if message.len > 0 || depth > 128 || selection < 0 || selection >= nodes.len || nodes[selection].Kind != GraphqlNodeKind.SelectionSet { return; }
    var child = nodes[selection].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return; }
        let node = nodes[child];
        let nested = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.SelectionSet);
        if node.Kind == GraphqlNodeKind.Field {
            let name = graphql_ast_node_name(source, nodes, child);
            if name != "__typename" {
                let field_index = graphql_descriptor_field_index(source, nodes, child, fields, model_fields);
                if field_index < 0 {
                    var graph_type: u8[>..] = [];
                    if model_fields { graph_type.append(GraphqlModelName(object_type)); }
                    else { graph_type.append(object_type); }
                    message.append("Cannot query field \"");
                    message.append(name);
                    message.append("\" on type \"");
                    message.append(graph_type);
                    message.append("\".");
                    diagnostic_position = node.Start;
                    return;
                } else if nested >= 0 {
                    let parent_model_name = if model_fields { object_type } else { "" };
                    let model_index = graphql_model_index_for_field(fields[field_index], models, parent_model_name);
                    if model_index >= 0 {
                        graphql_http_object_field_validation_diagnostic(
                            source, nodes, document, nested, models[model_index].Fields, true, models,
                            models[model_index].Name, depth + 1, message, diagnostic_position,
                        );
                        if message.len > 0 { return; }
                    }
                }
            }
        } else if node.Kind == GraphqlNodeKind.InlineFragment {
            let condition = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.NamedType);
            if nested >= 0 {
                if condition >= 0 && !graphql_inline_type_matches(source, nodes, condition, object_type, true) {
                    message = graphql_http_impossible_fragment_spread_diagnostic(
                        "", object_type, model_fields, graphql_ast_node_name(source, nodes, condition),
                    );
                    diagnostic_position = node.Start;
                    return;
                }
                if graphql_inline_type_matches(source, nodes, condition, object_type, true) {
                    graphql_http_object_field_validation_diagnostic(
                        source, nodes, document, nested, fields, model_fields, models, object_type, depth + 1,
                        message, diagnostic_position,
                    );
                    if message.len > 0 { return; }
                }
            }
        } else if node.Kind == GraphqlNodeKind.FragmentSpread {
            let fragment = graphql_find_fragment(source, nodes, document, graphql_ast_node_name(source, nodes, child));
            if fragment >= 0 {
                let fragment_type_node = graphql_ast_child_kind(nodes, fragment, GraphqlNodeKind.NamedType);
                if fragment_type_node < 0 { return; }
                if !graphql_fragment_type_matches(source, nodes, fragment, object_type, true) {
                    message = graphql_http_impossible_fragment_spread_diagnostic(
                        graphql_ast_node_name(source, nodes, child), object_type, model_fields,
                        graphql_ast_node_name(source, nodes, fragment_type_node),
                    );
                    diagnostic_position = node.Start;
                    return;
                }
                let fragment_selection = graphql_ast_child_kind(nodes, fragment, GraphqlNodeKind.SelectionSet);
                graphql_http_object_field_validation_diagnostic(
                    source, nodes, document, fragment_selection, fields, model_fields, models, object_type, depth + 1,
                    message, diagnostic_position,
                );
                if message.len > 0 { return; }
            }
        }
        child = node.NextSibling;
        visited++;
    }
}

recursive fn graphql_http_root_field_validation_diagnostic(
    source:  const u8[:], nodes: const GraphqlNode[:], document: i64, selection: i64,
    config:  GeneratorConfig, operation: GraphqlOperationKind, root_type: const u8[:], depth: i64,
    message: u8[>..]&, diagnostic_position: i64&,
) {
    if message.len > 0 || depth > 128 || selection < 0 || selection >= nodes.len || nodes[selection].Kind != GraphqlNodeKind.SelectionSet { return; }
    var child = nodes[selection].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return; }
        let node = nodes[child];
        let nested = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.SelectionSet);
        if node.Kind == GraphqlNodeKind.Field {
            let name = graphql_ast_node_name(source, nodes, child);
            if name != "__typename" {
                let route_index = graphql_route_index(source, nodes, child, config.Routes, operation);
                if route_index < 0 {
                    message.append("Cannot query field \"");
                    message.append(name);
                    message.append("\" on type \"");
                    message.append(root_type);
                    message.append("\".");
                    diagnostic_position = node.Start;
                    return;
                } else if nested >= 0 {
                    var result_type: u8[>..] = [];
                    result_type.append(config.Routes[route_index].Name);
                    result_type.append("Out");
                    graphql_http_object_field_validation_diagnostic(
                        source, nodes, document, nested, config.Routes[route_index].OutputFields, false,
                        config.Models, result_type, depth + 1, message, diagnostic_position,
                    );
                    if message.len > 0 { return; }
                }
            }
        } else if node.Kind == GraphqlNodeKind.InlineFragment {
            let condition = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.NamedType);
            if nested >= 0 {
                if condition >= 0 && !graphql_inline_type_matches(source, nodes, condition, root_type, false) {
                    message = graphql_http_impossible_fragment_spread_diagnostic(
                        "", root_type, false, graphql_ast_node_name(source, nodes, condition),
                    );
                    diagnostic_position = node.Start;
                    return;
                }
                if graphql_inline_type_matches(source, nodes, condition, root_type, false) {
                    graphql_http_root_field_validation_diagnostic(
                        source, nodes, document, nested, config, operation, root_type, depth + 1,
                        message, diagnostic_position,
                    );
                    if message.len > 0 { return; }
                }
            }
        } else if node.Kind == GraphqlNodeKind.FragmentSpread {
            let fragment = graphql_find_fragment(source, nodes, document, graphql_ast_node_name(source, nodes, child));
            if fragment >= 0 {
                let fragment_type_node = graphql_ast_child_kind(nodes, fragment, GraphqlNodeKind.NamedType);
                if fragment_type_node < 0 { return; }
                if !graphql_fragment_type_matches(source, nodes, fragment, root_type, false) {
                    message = graphql_http_impossible_fragment_spread_diagnostic(
                        graphql_ast_node_name(source, nodes, child), root_type, false,
                        graphql_ast_node_name(source, nodes, fragment_type_node),
                    );
                    diagnostic_position = node.Start;
                    return;
                }
                let fragment_selection = graphql_ast_child_kind(nodes, fragment, GraphqlNodeKind.SelectionSet);
                graphql_http_root_field_validation_diagnostic(
                    source, nodes, document, fragment_selection, config, operation, root_type, depth + 1,
                    message, diagnostic_position,
                );
                if message.len > 0 { return; }
            }
        }
        child = node.NextSibling;
        visited++;
    }
}

fn graphql_http_operation_selection_validation_diagnostic(
    source:  const u8[:], nodes: const GraphqlNode[:], operation_index: i64, config: GeneratorConfig,
    message: u8[>..]&, diagnostic_position: i64&,
) {
    message = [];
    diagnostic_position = -1;
    if operation_index < 0 || operation_index >= nodes.len || nodes[operation_index].Kind != GraphqlNodeKind.Operation { return; }
    let operation = nodes[operation_index].Operation;
    if operation != GraphqlOperationKind.Query && operation != GraphqlOperationKind.Mutation { return; }
    let root_type = if operation == GraphqlOperationKind.Mutation { "Mutation" } else { "Query" };
    let selection = graphql_ast_child_kind(nodes, operation_index, GraphqlNodeKind.SelectionSet);
    graphql_http_root_field_validation_diagnostic(
        source, nodes, 0, selection, config, operation, root_type, 0, message, diagnostic_position,
    );
}

fn graphql_http_unreferenced_fragment_field_validation_diagnostic(
    source: const u8[:], nodes: const GraphqlNode[:], config: GeneratorConfig,
) -> u8[>..] {
    if nodes.len == 0 || nodes[0].Kind != GraphqlNodeKind.Document { return []; }
    var definition = nodes[0].FirstChild;
    var visited = 0;
    while definition >= 0 && visited < nodes.len {
        if definition >= nodes.len { return []; }
        if nodes[definition].Kind == GraphqlNodeKind.FragmentDefinition &&
            !graphql_http_fragment_is_referenced(source, nodes, definition) {
            let type_node = graphql_ast_child_kind(nodes, definition, GraphqlNodeKind.NamedType);
            let condition = graphql_ast_node_name(source, nodes, type_node);
            let selection = graphql_ast_child_kind(nodes, definition, GraphqlNodeKind.SelectionSet);
            if condition == "Query" || condition == "Mutation" {
                let operation = if condition == "Mutation" { GraphqlOperationKind.Mutation } else { GraphqlOperationKind.Query };
                if !graphql_validate_merged_selection_tree(source, nodes, selection, config, operation, condition) {
                    var message: u8[>..] = [];
                    var diagnostic_position = -1;
                    graphql_http_root_field_validation_diagnostic(
                        source, nodes, 0, selection, config, operation, condition, 0, message, diagnostic_position,
                    );
                    if message.len > 0 { return message; }
                    return "GraphQL field or selection validation failed";
                }
            } else {
                var matched_route = false;
                for route_index in config.Routes.len {
                    var route_type: u8[>..] = [];
                    route_type.append(config.Routes[route_index].Name);
                    route_type.append("Out");
                    if condition == route_type {
                        matched_route = true;
                        if !graphql_validate_object_selection(
                            source, nodes, 0, selection, config.Routes[route_index].OutputFields, false,
                            config.Models, route_type, 0,
                        ) {
                            var message: u8[>..] = [];
                            var diagnostic_position = -1;
                            graphql_http_object_field_validation_diagnostic(
                                source, nodes, 0, selection, config.Routes[route_index].OutputFields, false,
                                config.Models, route_type, 0, message, diagnostic_position,
                            );
                            if message.len > 0 { return message; }
                            return "GraphQL field or selection validation failed";
                        }
                        break;
                    }
                }
                for model_index in config.Models.len {
                    let model = config.Models[model_index];
                    if !matched_route && (condition == model.Name || condition == GraphqlModelName(model.Name)) {
                        if !graphql_validate_object_selection(
                            source, nodes, 0, selection, model.Fields, true, config.Models, model.Name, 0,
                        ) {
                            var message: u8[>..] = [];
                            var diagnostic_position = -1;
                            graphql_http_object_field_validation_diagnostic(
                                source, nodes, 0, selection, model.Fields, true, config.Models, model.Name, 0,
                                message, diagnostic_position,
                            );
                            if message.len > 0 { return message; }
                            return "GraphQL field or selection validation failed";
                        }
                        break;
                    }
                }
            }
        }
        definition = nodes[definition].NextSibling;
        visited++;
    }
    return [];
}

// graphql_http_select_and_validate_operation returns a validated document tree
// or a public stage-level diagnostic. The operation index is -1 on failure.
fn graphql_http_document_validation_diagnostic(
    source: const u8[:], nodes: const GraphqlNode[:], selected_operation: i64, config: GeneratorConfig,
) -> u8[>..] {
    if nodes.len == 0 || nodes[0].Kind != GraphqlNodeKind.Document { return []; }
    var definition = nodes[0].FirstChild;
    var visited = 0;
    while definition >= 0 && visited < nodes.len {
        if definition >= nodes.len { return []; }
        if nodes[definition].Kind == GraphqlNodeKind.Operation && definition != selected_operation {
            let duplicate_variable = graphql_http_duplicate_variable_diagnostic(source, nodes, definition);
            if duplicate_variable.len > 0 { return duplicate_variable; }
        }
        if nodes[definition].Kind == GraphqlNodeKind.Operation && definition != selected_operation &&
            !graphql_validate_operation_field_shapes(source, nodes, definition, config) {
            var field_position = -1;
            let field_diagnostic = graphql_http_field_validation_diagnostic(
                source, nodes, definition, config, field_position,
            );
            var selection_diagnostic: u8[>..] = [];
            var selection_position = -1;
            graphql_http_operation_selection_validation_diagnostic(
                source, nodes, definition, config, selection_diagnostic, selection_position,
            );
            var directive_position = -1;
            let directive_diagnostic = graphql_http_directive_validation_diagnostic(
                source, nodes, definition, null, directive_position,
            );
            var first_diagnostic: u8[>..] = [];
            var first_position = -1;
            if field_diagnostic.len > 0 {
                first_diagnostic = copy(field_diagnostic);
                first_position = field_position;
            }
            if selection_diagnostic.len > 0 && selection_position >= 0 &&
                (first_position < 0 || selection_position < first_position) {
                first_diagnostic = copy(selection_diagnostic);
                first_position = selection_position;
            }
            if directive_diagnostic.len > 0 && directive_position >= 0 &&
                (first_position < 0 || directive_position < first_position) {
                first_diagnostic = copy(directive_diagnostic);
                first_position = directive_position;
            }
            if first_diagnostic.len > 0 { return first_diagnostic; }
            let undefined_variable = graphql_http_undefined_variable_diagnostic(source, nodes, definition);
            if undefined_variable.len > 0 { return undefined_variable; }
            return "GraphQL field or selection validation failed";
        }
        if nodes[definition].Kind == GraphqlNodeKind.Operation && definition != selected_operation {
            let undefined_variable = graphql_http_undefined_variable_diagnostic(source, nodes, definition);
            if undefined_variable.len > 0 { return undefined_variable; }
            let unused_variable = graphql_http_unused_variable_diagnostic(source, nodes, definition);
            if unused_variable.len > 0 { return unused_variable; }
            if !graphql_validate_operation_directives(source, nodes, definition, null) {
                var directive_position = -1;
                let message = graphql_http_directive_validation_diagnostic(source, nodes, definition, null, directive_position);
                if message.len > 0 { return message; }
                return "GraphQL directive validation failed";
            }
        }
        definition = nodes[definition].NextSibling;
        visited++;
    }
    return graphql_http_unreferenced_fragment_field_validation_diagnostic(source, nodes, config);
}

fn graphql_http_duplicate_operation_name_diagnostic(source: const u8[:], nodes: const GraphqlNode[:]) -> u8[>..] {
    if nodes.len == 0 || nodes[0].Kind != GraphqlNodeKind.Document { return []; }
    var definition = nodes[0].FirstChild;
    var visited = 0;
    while definition >= 0 && visited < nodes.len {
        if definition >= nodes.len { return []; }
        if nodes[definition].Kind == GraphqlNodeKind.Operation {
            let name = graphql_ast_node_name(source, nodes, definition);
            if name.len > 0 {
                var prior = nodes[0].FirstChild;
                var prior_count = 0;
                while prior >= 0 && prior != definition && prior_count < nodes.len {
                    if prior >= nodes.len { return []; }
                    if nodes[prior].Kind == GraphqlNodeKind.Operation &&
                        graphql_ast_node_name(source, nodes, prior) == name {
                        var message: u8[>..] = [];
                        message.append("There can only be one operation named \"");
                        message.append(name);
                        message.append("\".");
                        return message;
                    }
                    prior = nodes[prior].NextSibling;
                    prior_count++;
                }
                if prior != definition { return []; }
            }
        }
        definition = nodes[definition].NextSibling;
        visited++;
    }
    return [];
}

fn graphql_http_duplicate_fragment_name_diagnostic(source: const u8[:], nodes: const GraphqlNode[:]) -> u8[>..] {
    if nodes.len == 0 || nodes[0].Kind != GraphqlNodeKind.Document { return []; }
    var definition = nodes[0].FirstChild;
    var visited = 0;
    while definition >= 0 && visited < nodes.len {
        if definition >= nodes.len { return []; }
        if nodes[definition].Kind == GraphqlNodeKind.FragmentDefinition {
            let name = graphql_ast_node_name(source, nodes, definition);
            if name.len > 0 {
                var prior = nodes[0].FirstChild;
                var prior_count = 0;
                while prior >= 0 && prior != definition && prior_count < nodes.len {
                    if prior >= nodes.len { return []; }
                    if nodes[prior].Kind == GraphqlNodeKind.FragmentDefinition &&
                        graphql_ast_node_name(source, nodes, prior) == name {
                        var message: u8[>..] = [];
                        message.append("There can only be one fragment named \"");
                        message.append(name);
                        message.append("\".");
                        return message;
                    }
                    prior = nodes[prior].NextSibling;
                    prior_count++;
                }
                if prior != definition { return []; }
            }
        }
        definition = nodes[definition].NextSibling;
        visited++;
    }
    return [];
}

fn graphql_http_select_and_validate_operation(
    request: const GraphqlHTTPRequest&,
    config:  GeneratorConfig,
) -> GraphqlNode[>..], i64, u8[>..], bool {
    let parsed_nodes, parsed, syntax_offset, expects_name = graphql_parse_document_with_failure(request.Query);
    if !parsed {
        return [], -1, graphql_http_syntax_error_message(request.Query, syntax_offset, expects_name), false;
    }
    let duplicate_operation = graphql_http_duplicate_operation_name_diagnostic(request.Query, parsed_nodes);
    if duplicate_operation.len > 0 {
        var validation_error: u8[>..] = [];
        validation_error.append(duplicate_operation);
        return [], -1, validation_error, false;
    }
    let duplicate_fragment = graphql_http_duplicate_fragment_name_diagnostic(request.Query, parsed_nodes);
    if duplicate_fragment.len > 0 {
        var validation_error: u8[>..] = [];
        validation_error.append(duplicate_fragment);
        return [], -1, validation_error, false;
    }
    let selected_operation, selected = GraphqlSelectOperation(
        request.Query, parsed_nodes, request.OperationName, request.HasOperationName,
    );
    if !selected {
        let operation_count = graphql_http_document_operation_count(parsed_nodes);
        if request.HasOperationName {
            return [], -1, "requested GraphQL operation was not found or is ambiguous", false;
        } else if operation_count == 0 {
            return [], -1, "GraphQL document contains no operation", false;
        } else if operation_count > 1 {
            return [], -1, "Must provide operation name if query contains multiple operations.", false;
        } else {
            return [], -1, "GraphQL operation selection failed", false;
        }
    }
    let document_field_error = graphql_http_document_validation_diagnostic(
        request.Query, parsed_nodes, selected_operation, config,
    );
    if document_field_error.len > 0 { return [], -1, document_field_error, false; }
    let valid, validation_error = graphql_validate_operation_fields_with_variables_json(
        request.Query, parsed_nodes, selected_operation, config, request.VariablesJson,
    );
    if !valid { return [], -1, validation_error, false; }
    return parsed_nodes, selected_operation, [], true;
}

// GraphqlHTTPSelectAndValidateOperationWithError reports a stage-level public
// diagnostic for syntax, operation selection, field/selection, variable, or
// directive failures. The operation index remains -1 unless all checks pass.
fn GraphqlHTTPSelectAndValidateOperationWithError(
    request:         const GraphqlHTTPRequest&,
    config:          GeneratorConfig,
    nodes:           GraphqlNode[>..]&,
    operation_index: i64&,
    error_message:   u8[>..]&,
) -> bool {
    operation_index = -1;
    let parsed_nodes, selected_operation, validation_error, valid =
        graphql_http_select_and_validate_operation(request, config);
    if !valid {
        nodes = copy(parsed_nodes);
        error_message = copy(validation_error);
        return false;
    }
    nodes = copy(parsed_nodes);
    operation_index = selected_operation;
    error_message = [];
    return true;
}

// GraphqlHTTPSelectAndValidateOperation parses and validates a decoded request
// after GraphqlHTTPAuthorizeRequest succeeds. The operation index remains -1
// unless syntax, selection, field shapes, variables, and directives all pass.
fn GraphqlHTTPSelectAndValidateOperation(
    request:         const GraphqlHTTPRequest&,
    config:          GeneratorConfig,
    nodes:           GraphqlNode[>..]&,
    operation_index: i64&,
) -> bool {
    var error_message: u8[>..] = [];
    return GraphqlHTTPSelectAndValidateOperationWithError(request, config, nodes, operation_index, error_message);
}

fn graphql_variable_json_value(variables_json: const u8[:], variable_name: const u8[:]) -> X::Any, bool {
    let variables, parsed = X::AnyFromJsonExact(variables_json);
    if !parsed || X::AnyKind(variables) != X::AnyKindMap { return X::AnyInvalid(), false; }
    return X::AnyMapGetString(variables, variable_name);
}

fn graphql_variable_number_coerce(value: X::Any&) -> f64, bool {
    let kind = X::AnyKind(value);
    if kind == X::AnyKindBool {
        let boolean, valid = X::AnyAsBool(value);
        return if boolean { 1.0 } else { 0.0 }, valid;
    }
    if kind == X::AnyKindString {
        let text, valid = X::AnyAsString(value);
        if !valid { return 0.0, false; }
        return S::AsF(text);
    }
    if kind == X::AnyKindInt || kind == X::AnyKindUInt || kind == X::AnyKindFloat || kind == X::AnyKindJsonNumber {
        return X::AnyAsFloat(value);
    }
    return 0.0, false;
}

// GraphqlVariableAsBool follows gql-go's Boolean ParseValue conversions. JSON
// arrays and objects are accepted and coerce to false; null is not a value.
fn GraphqlVariableAsBool(value: X::Any&) -> bool, bool {
    let kind = X::AnyKind(value);
    if kind == X::AnyKindBool { return X::AnyAsBool(value); }
    if kind == X::AnyKindString {
        let text, valid = X::AnyAsString(value);
        return valid && text.len > 0 && text != "false", valid;
    }
    if kind == X::AnyKindInt || kind == X::AnyKindUInt || kind == X::AnyKindFloat || kind == X::AnyKindJsonNumber {
        let number, valid = graphql_variable_number_coerce(value);
        return valid && number != 0.0, valid;
    }
    if kind == X::AnyKindArray || kind == X::AnyKindMap { return false, true; }
    return false, false;
}

// GraphqlVariableAsInt follows gql-go's signed 32-bit range and truncates
// fractional numeric values toward zero, matching Go's int conversion.
fn GraphqlVariableAsInt(value: X::Any&) -> i64, bool {
    let number, valid = graphql_variable_number_coerce(value);
    // Goose rejects NaN before casting because float-to-int results are runtime-specific.
    if !valid || number != number || number < -2147483648.0 || number > 2147483647.0 { return 0, false; }
    return number as! i64, true;
}

// GraphqlVariableAsFloat accepts booleans, numbers, and numeric strings.
fn GraphqlVariableAsFloat(value: X::Any&) -> f64, bool {
    return graphql_variable_number_coerce(value);
}

fn graphql_variable_float_text(value: f64) -> u8[>..] {
    let rendered = str(value);
    var text: u8[>..] = [];
    if ends_with(rendered, ".0") { text.append(rendered[..rendered.len - 2]); }
    else { text.append(rendered); }
    return text;
}

recursive fn graphql_json_node_go_text(value: json::Node?, depth: i64, text: u8[>..]&) -> bool {
    if depth > 64 { return false; }
    guard value else { text.append("<nil>"); return true; }
    match value.val {
        Null => { text.append("<nil>"); },
        Bool boolean => { text.append(if boolean.v { "true" } else { "false" }); },
        Int => {
            let number, valid = json::as_i64(value);
            if !valid { return false; }
            text.append(X::ToS(number));
        },
        Num => {
            let number, valid = json::as_f64(value);
            if !valid { return false; }
            text.append(graphql_variable_float_text(number));
        },
        Str => {
            let string_value, valid = json::as_string(value);
            if !valid { return false; }
            text.append(string_value);
        },
        Arr => {
            text.push('[');
            var first = true;
            var valid = true;
            json::each(value) { item =>
                if !first { text.push(' '); }
                if !graphql_json_node_go_text(item, depth + 1, text) { valid = false; }
                first = false;
            };
            if !valid { return false; }
            text.push(']');
        },
        Obj => {
            text.append("map[");
            var first = true;
            var valid = true;
            json::each(value) { item =>
                if !first { text.push(' '); }
                text.append(item.key);
                text.push(':');
                if !graphql_json_node_go_text(item, depth + 1, text) { valid = false; }
                first = false;
            };
            if !valid { return false; }
            text.push(']');
        },
    }
    return true;
}

// GraphqlVariableAsText uses Go's %v-style spelling for JSON strings, scalar
// values, arrays, and string-keyed objects; it backs both String and ID inputs.
fn GraphqlVariableAsText(value: X::Any&, text: u8[>..]&) -> bool {
    text = [];
    let kind = X::AnyKind(value);
    if kind == X::AnyKindString {
        let string_value, valid = X::AnyAsString(value);
        if !valid { return false; }
        text.append(string_value);
        return true;
    }
    if kind == X::AnyKindBool {
        let boolean, valid = X::AnyAsBool(value);
        if !valid { return false; }
        text.append(if boolean { "true" } else { "false" });
        return true;
    }
    if kind == X::AnyKindInt || kind == X::AnyKindUInt {
        let number_text, valid = X::AnyToJson(value);
        if !valid { return false; }
        text.append(number_text);
        return true;
    }
    if kind == X::AnyKindFloat || kind == X::AnyKindJsonNumber {
        var number = 0.0;
        var valid = false;
        if kind == X::AnyKindFloat { number, valid = X::AnyAsFloat(value); }
        else {
            let number_text, text_valid = X::AnyAsJsonNumber(value);
            if !text_valid { return false; }
            if number_text == "-0" { text.append("0"); return true; }
            number, valid = S::AsF(number_text);
        }
        if !valid { return false; }
        text.append(graphql_variable_float_text(number));
        return true;
    }
    if kind != X::AnyKindArray && kind != X::AnyKindMap { return false; }
    let json_text, json_valid = X::AnyToJson(value);
    if !json_valid { return false; }
    var nodes:   json::Node[>..] = [];
    var decoded: u8[>..]         = [];
    let root, parse_error = json::parse(json_text, nodes, decoded);
    if parse_error.len > 0 { return false; }
    return graphql_json_node_go_text(root, 0, text);
}

// GraphqlVariableIDText converts one raw JSON ID variable to the text seen by
// a resolver, preserving integer tokens through uint64 and coercing composites.
fn GraphqlVariableIDText(variables_json: const u8[:], variable_name: const u8[:], text: u8[>..]&) -> bool {
    let value, found = graphql_variable_json_value(variables_json, variable_name);
    return found && GraphqlVariableAsText(value, text);
}

fn graphql_input_leaf_type(field: StructField) -> const u8[:] {
    if field.IsMap || field.Type == "string" { return "String"; }
    if field.Type == "bool" { return "Boolean"; }
    if field.Type == "float32" || field.Type == "float64" { return "Float"; }
    if graphql_integer_type(field.Type) {
        if ends_with(field.Name, "Id") || ends_with(field.Name, "By") { return "ID"; }
        return "Int";
    }
    return "String";
}

fn graphql_find_variable_definition(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, name: const u8[:],
) -> i64 {
    if operation < 0 || operation >= nodes.len || nodes[operation].Kind != GraphqlNodeKind.Operation { return -1; }
    var child = nodes[operation].FirstChild;
    var found = -1;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return -1; }
        if nodes[child].Kind == GraphqlNodeKind.VariableDefinition && graphql_ast_node_name(source, nodes, child) == name {
            if found >= 0 { return -1; }
            found = child;
        }
        child = nodes[child].NextSibling;
        visited++;
    }
    if child != -1 { return -1; }
    return found;
}

fn graphql_operation_has_variable_definition(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, name: const u8[:],
) -> bool {
    if operation < 0 || operation >= nodes.len || nodes[operation].Kind != GraphqlNodeKind.Operation { return false; }
    var child = nodes[operation].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return false; }
        if nodes[child].Kind == GraphqlNodeKind.VariableDefinition &&
            graphql_ast_node_name(source, nodes, child) == name { return true; }
        child = nodes[child].NextSibling;
        visited++;
    }
    return false;
}

recursive fn graphql_http_undefined_variable_diagnostic_tree(
    source:            const u8[:], nodes: const GraphqlNode[:], document: i64, operation: i64, current: i64,
    visited_fragments: i64[>..]&, message: u8[>..]&, depth: i64,
) -> bool {
    if depth > 128 || current < 0 || current >= nodes.len { return false; }
    let node = nodes[current];
    if node.Kind == GraphqlNodeKind.Variable {
        let name = graphql_ast_node_name(source, nodes, current);
        if name.len == 0 { return false; }
        if !graphql_operation_has_variable_definition(source, nodes, operation, name) {
            message = [];
            message.append("Variable \"$");
            message.append(name);
            message.append("\" is not defined");
            let operation_name = graphql_ast_node_name(source, nodes, operation);
            if operation_name.len > 0 {
                message.append(" by operation \"");
                message.append(operation_name);
                message.push('"');
            }
            message.push('.');
            return true;
        }
    }
    var child = node.FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return false; }
        if graphql_http_undefined_variable_diagnostic_tree(
            source, nodes, document, operation, child, visited_fragments, message, depth + 1,
        ) { return true; }
        child = nodes[child].NextSibling;
        visited++;
    }
    if child != -1 { return false; }
    if node.Kind == GraphqlNodeKind.FragmentSpread {
        let fragment = graphql_find_fragment(source, nodes, document, graphql_ast_node_name(source, nodes, current));
        if fragment < 0 { return false; }
        for index in visited_fragments.len {
            if visited_fragments[index] == fragment { return false; }
        }
        visited_fragments.push(fragment);
        return graphql_http_undefined_variable_diagnostic_tree(
            source, nodes, document, operation, fragment, visited_fragments, message, depth + 1,
        );
    }
    return false;
}

fn graphql_http_undefined_variable_diagnostic(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64,
) -> u8[>..] {
    if operation < 0 || operation >= nodes.len || nodes[operation].Kind != GraphqlNodeKind.Operation { return []; }
    var visited_fragments: i64[>..] = [];
    var message:           u8[>..]  = [];
    if graphql_http_undefined_variable_diagnostic_tree(
        source, nodes, 0, operation, operation, visited_fragments, message, 0,
    ) { return message; }
    return [];
}

// graphql_http_variable_used_tree searches one operation and its reachable fragments.
recursive fn graphql_http_variable_used_tree(
    source:        const u8[:], nodes: const GraphqlNode[:], document: i64, current: i64,
    variable_name: const u8[:], visited_fragments: i64[>..]&, depth: i64,
) -> bool {
    if depth > 128 || current < 0 || current >= nodes.len { return false; }
    let node = nodes[current];
    if node.Kind == GraphqlNodeKind.Variable && graphql_ast_node_name(source, nodes, current) == variable_name { return true; }
    var child = node.FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return false; }
        if graphql_http_variable_used_tree(
            source, nodes, document, child, variable_name, visited_fragments, depth + 1,
        ) { return true; }
        child = nodes[child].NextSibling;
        visited++;
    }
    if child != -1 { return false; }
    if node.Kind == GraphqlNodeKind.FragmentSpread {
        let fragment = graphql_find_fragment(source, nodes, document, graphql_ast_node_name(source, nodes, current));
        if fragment < 0 { return false; }
        for index in visited_fragments.len {
            if visited_fragments[index] == fragment { return false; }
        }
        visited_fragments.push(fragment);
        return graphql_http_variable_used_tree(
            source, nodes, document, fragment, variable_name, visited_fragments, depth + 1,
        );
    }
    return false;
}

// graphql_http_unused_variable_diagnostic reports the first unused operation variable.
fn graphql_http_unused_variable_diagnostic(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64,
) -> u8[>..] {
    if operation < 0 || operation >= nodes.len || nodes[operation].Kind != GraphqlNodeKind.Operation { return []; }
    var definition = nodes[operation].FirstChild;
    var visited = 0;
    while definition >= 0 && visited < nodes.len {
        if definition >= nodes.len { return []; }
        if nodes[definition].Kind == GraphqlNodeKind.VariableDefinition {
            let name = graphql_ast_node_name(source, nodes, definition);
            if name.len == 0 { return []; }
            if graphql_find_variable_definition(source, nodes, operation, name) == definition {
                var visited_fragments: i64[>..] = [];
                if !graphql_http_variable_used_tree(
                    source, nodes, 0, operation, name, visited_fragments, 0,
                ) {
                    var message: u8[>..] = [];
                    message.append("Variable \"$");
                    message.append(name);
                    message.append("\" is never used");
                    let operation_name = graphql_ast_node_name(source, nodes, operation);
                    if operation_name.len > 0 {
                        message.append(" in operation \"");
                        message.append(operation_name);
                        message.push('"');
                    }
                    message.push('.');
                    return message;
                }
            }
        }
        definition = nodes[definition].NextSibling;
        visited++;
    }
    return [];
}

// graphql_http_unused_fragment_diagnostic reports the first fragment definition
// that no operation or other fragment references anywhere in the document.
fn graphql_http_unused_fragment_diagnostic(source: const u8[:], nodes: const GraphqlNode[:]) -> u8[>..] {
    if nodes.len == 0 || nodes[0].Kind != GraphqlNodeKind.Document { return []; }
    var definition = nodes[0].FirstChild;
    var visited = 0;
    while definition >= 0 && visited < nodes.len {
        if definition >= nodes.len { return []; }
        if nodes[definition].Kind == GraphqlNodeKind.FragmentDefinition {
            let name = graphql_ast_node_name(source, nodes, definition);
            if name.len == 0 { return []; }
            var referenced = false;
            for index in nodes.len {
                if nodes[index].Kind == GraphqlNodeKind.FragmentSpread &&
                    graphql_ast_node_name(source, nodes, index) == name {
                    referenced = true;
                    break;
                }
            }
            if !referenced {
                var message: u8[>..] = [];
                message.append("Fragment \"");
                message.append(name);
                message.append("\" is never used.");
                return message;
            }
        }
        definition = nodes[definition].NextSibling;
        visited++;
    }
    return [];
}

fn graphql_variable_type_matches(
    source: const u8[:], nodes: const GraphqlNode[:], definition: i64, field: StructField,
    models: const ModelSpec[:], parent_model_name: const u8[:], expect_list: bool,
) -> bool {
    let model_index = graphql_model_index_for_field(field, models, parent_model_name);
    let list_type = graphql_ast_child_kind(nodes, definition, GraphqlNodeKind.ListType);
    let named_type = graphql_ast_child_kind(nodes, definition, GraphqlNodeKind.NamedType);
    let actual_type = if list_type >= 0 { list_type } else { named_type };
    if actual_type < 0 || (nodes[actual_type].Kind == GraphqlNodeKind.ListType) != expect_list { return false; }
    let leaf_type = if expect_list { graphql_ast_child_kind(nodes, actual_type, GraphqlNodeKind.NamedType) } else { actual_type };
    if leaf_type < 0 { return false; }
    let actual_name = graphql_ast_node_name(source, nodes, leaf_type);
    if model_index >= 0 && graphql_model_has_input_fields(models[model_index]) {
        return graphql_input_model_index(actual_name, models) == model_index;
    }
    return actual_name == graphql_input_leaf_type(field);
}

fn graphql_directive_boolean_value_matches(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, value: i64,
) -> bool {
    if value < 0 || value >= nodes.len { return false; }
    if nodes[value].Kind == GraphqlNodeKind.EnumValue {
        let literal = graphql_ast_node_name(source, nodes, value);
        return literal == "true" || literal == "false";
    }
    if nodes[value].Kind != GraphqlNodeKind.Variable { return false; }
    let definition = graphql_find_variable_definition(source, nodes, operation, graphql_ast_node_name(source, nodes, value));
    if definition < 0 { return false; }
    let type_node = graphql_variable_type_node(nodes, definition);
    if type_node < 0 || nodes[type_node].Kind != GraphqlNodeKind.NamedType ||
        graphql_ast_node_name(source, nodes, type_node) != "Boolean" { return false; }
    let default_node = graphql_variable_default_node(nodes, definition);
    let empty_models: const ModelSpec[0] = [];
    if default_node >= 0 && !graphql_ast_value_matches_type(source, nodes, type_node, default_node, empty_models, 0) { return false; }
    if nodes[type_node].NonNull { return true; }
    return default_node >= 0 &&
        !(nodes[default_node].Kind == GraphqlNodeKind.EnumValue && graphql_ast_node_name(source, nodes, default_node) == "null");
}

fn graphql_validate_boolean_directive(
    source:    const u8[:], nodes: const GraphqlNode[:], operation: i64, directive: i64,
    variables: json::Node?,
) -> bool {
    if directive < 0 || directive >= nodes.len || nodes[directive].Kind != GraphqlNodeKind.Directive { return false; }
    let name = graphql_ast_node_name(source, nodes, directive);
    if name != "include" && name != "skip" { return false; }
    let parent = nodes[directive].Parent;
    if parent < 0 || parent >= nodes.len ||
        (nodes[parent].Kind != GraphqlNodeKind.Field && nodes[parent].Kind != GraphqlNodeKind.FragmentSpread &&
            nodes[parent].Kind != GraphqlNodeKind.InlineFragment) { return false; }
    var argument = nodes[directive].FirstChild;
    var if_argument = -1;
    var argument_count = 0;
    var visited = 0;
    while argument >= 0 && visited < nodes.len {
        if argument >= nodes.len || nodes[argument].Kind != GraphqlNodeKind.Argument { return false; }
        if graphql_ast_node_name(source, nodes, argument) != "if" { return false; }
        if if_argument >= 0 { return false; }
        if_argument = argument;
        argument_count++;
        argument = nodes[argument].NextSibling;
        visited++;
    }
    if argument != -1 || argument_count != 1 || if_argument < 0 { return false; }
    let value = nodes[if_argument].FirstChild;
    if value < 0 || value >= nodes.len || nodes[value].NextSibling >= 0 ||
        !graphql_directive_boolean_value_matches(source, nodes, operation, value) { return false; }
    if nodes[value].Kind == GraphqlNodeKind.Variable {
        let definition = graphql_find_variable_definition(source, nodes, operation, graphql_ast_node_name(source, nodes, value));
        let default_node = graphql_variable_default_node(nodes, definition);
        let supplied = graphql_json_object_member(variables, graphql_ast_node_name(source, nodes, value));
        if supplied {
            match supplied.val { Null => { return false; }, _ => {}, }
        } else if default_node < 0 && !nodes[graphql_variable_type_node(nodes, definition)].NonNull { return false; }
    }
    return true;
}

recursive fn graphql_validate_directive_tree(
    source:  const u8[:], nodes: const GraphqlNode[:], document: i64, operation: i64,
    current: i64, variables: json::Node?, visited_fragments: i64[>..]&, depth: i64,
) -> bool {
    if depth > 128 || current < 0 || current >= nodes.len { return false; }
    let node = nodes[current];
    if node.Kind == GraphqlNodeKind.Directive && !graphql_validate_boolean_directive(source, nodes, operation, current, variables) { return false; }
    var child = node.FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len ||
            !graphql_validate_directive_tree(source, nodes, document, operation, child, variables, visited_fragments, depth + 1) { return false; }
        child = nodes[child].NextSibling;
        visited++;
    }
    if child != -1 { return false; }
    if node.Kind == GraphqlNodeKind.FragmentSpread {
        let fragment = graphql_find_fragment(source, nodes, document, graphql_ast_node_name(source, nodes, current));
        if fragment < 0 { return false; }
        for index in visited_fragments.len {
            if visited_fragments[index] == fragment { return true; }
        }
        visited_fragments.push(fragment);
        return graphql_validate_directive_tree(source, nodes, document, operation, fragment, variables, visited_fragments, depth + 1);
    }
    return true;
}

fn graphql_validate_operation_directives(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, variables: json::Node?,
) -> bool {
    var visited_fragments: i64[>..] = [];
    return graphql_validate_directive_tree(source, nodes, 0, operation, operation, variables, visited_fragments, 0);
}

fn graphql_directive_condition_value(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, directive: i64, variables: json::Node?,
) -> bool, bool {
    if !graphql_validate_boolean_directive(source, nodes, operation, directive, variables) { return false, false; }
    let argument = nodes[directive].FirstChild;
    if argument < 0 || argument >= nodes.len { return false, false; }
    let value = nodes[argument].FirstChild;
    if value < 0 || value >= nodes.len { return false, false; }
    if nodes[value].Kind == GraphqlNodeKind.EnumValue {
        let literal = graphql_ast_node_name(source, nodes, value);
        if literal == "true" { return true, true; }
        if literal == "false" { return true, false; }
        return false, false;
    }
    if nodes[value].Kind != GraphqlNodeKind.Variable { return false, false; }
    let name = graphql_ast_node_name(source, nodes, value);
    let supplied = graphql_json_object_member(variables, name);
    if supplied { return true, graphql_json_boolean_coerce(supplied); }
    let definition = graphql_find_variable_definition(source, nodes, operation, name);
    if definition < 0 { return false, false; }
    let default_node = graphql_variable_default_node(nodes, definition);
    if default_node < 0 || nodes[default_node].Kind != GraphqlNodeKind.EnumValue { return false, false; }
    let default_value = graphql_ast_node_name(source, nodes, default_node);
    if default_value == "true" { return true, true; }
    if default_value == "false" { return true, false; }
    return false, false;
}

// graphql_selection_directives_include uses the last repeated include/skip condition, matching gql-go.
fn graphql_selection_directives_include(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, selection: i64, variables: json::Node?,
) -> bool, bool {
    if selection < 0 || selection >= nodes.len { return false, false; }
    var include_seen = false;
    var include_value = true;
    var skip_seen = false;
    var skip_value = false;
    var child = nodes[selection].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return false, false; }
        if nodes[child].Kind == GraphqlNodeKind.Directive {
            let valid, condition = graphql_directive_condition_value(source, nodes, operation, child, variables);
            if !valid { return false, false; }
            let name = graphql_ast_node_name(source, nodes, child);
            if name == "include" {
                include_seen = true;
                include_value = condition;
            } else if name == "skip" {
                skip_seen = true;
                skip_value = condition;
            }
        }
        child = nodes[child].NextSibling;
        visited++;
    }
    if child != -1 { return false, false; }
    if (include_seen && !include_value) || (skip_seen && skip_value) { return true, false; }
    return true, true;
}

struct graphql_root_selection_frame {
    NextSelection: i64,
}

fn graphql_visit_selection_fields<Visitor: fn(const u8[:], i64) -> bool>(
    source:                 const u8[:], nodes: const GraphqlNode[:], operation: i64, selection: i64,
    object_type:            const u8[:], sanitize_model_name: bool, variables: json::Node?,
    variables_prevalidated: bool = false,
) -> bool {
    if operation < 0 || operation >= nodes.len || nodes[operation].Kind != GraphqlNodeKind.Operation { return false; }
    if nodes[operation].Operation != GraphqlOperationKind.Query && nodes[operation].Operation != GraphqlOperationKind.Mutation { return false; }
    if !variables_prevalidated {
        var exact_variables: X::Any = X::Any { .. };
        let empty_models: const ModelSpec[0] = [];
        if !graphql_validate_operation_variables(source, nodes, operation, variables, exact_variables, false, empty_models) { return false; }
    }
    if !graphql_validate_operation_directives(source, nodes, operation, variables) { return false; }
    if selection < 0 || selection >= nodes.len || nodes[selection].Kind != GraphqlNodeKind.SelectionSet { return false; }
    var stack: graphql_root_selection_frame[>..] = [];
    stack.push(graphql_root_selection_frame { NextSelection: nodes[selection].FirstChild });
    var visited_fragments: i64[>..] = [];
    var visited_nodes = 0;
    while stack.len > 0 {
        let child = stack[stack.len - 1].NextSelection;
        if child < 0 { stack.pop(); continue; }
        if child >= nodes.len || visited_nodes >= nodes.len { return false; }
        stack[stack.len - 1].NextSelection = nodes[child].NextSibling;
        visited_nodes++;
        let node = nodes[child];
        if node.Kind == GraphqlNodeKind.Field {
            let valid, include = graphql_selection_directives_include(source, nodes, operation, child, variables);
            if !valid { return false; }
            if include {
                if node.AliasStart >= 0 && (node.AliasEnd < node.AliasStart || node.AliasEnd > source.len) { return false; }
                let response_key = if node.AliasStart >= 0 { source[node.AliasStart..node.AliasEnd] } else { graphql_ast_node_name(source, nodes, child) };
                if response_key.len == 0 || !Visitor(response_key, child) { return false; }
            }
        } else if node.Kind == GraphqlNodeKind.InlineFragment {
            let valid, include = graphql_selection_directives_include(source, nodes, operation, child, variables);
            if !valid { return false; }
            let condition = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.NamedType);
            if include && graphql_inline_type_matches(source, nodes, condition, object_type, sanitize_model_name) {
                let nested = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.SelectionSet);
                if nested < 0 { return false; }
                stack.push(graphql_root_selection_frame { NextSelection: nodes[nested].FirstChild });
                if stack.len > 128 { return false; }
            }
        } else if node.Kind == GraphqlNodeKind.FragmentSpread {
            let valid, include = graphql_selection_directives_include(source, nodes, operation, child, variables);
            if !valid { return false; }
            let fragment = graphql_find_fragment(source, nodes, 0, graphql_ast_node_name(source, nodes, child));
            if fragment < 0 { return false; }
            if include && graphql_fragment_type_matches(source, nodes, fragment, object_type, sanitize_model_name) {
                var seen = false;
                for index in visited_fragments.len {
                    if visited_fragments[index] == fragment { seen = true; }
                }
                if !seen {
                    visited_fragments.push(fragment);
                    let nested = graphql_ast_child_kind(nodes, fragment, GraphqlNodeKind.SelectionSet);
                    if nested < 0 { return false; }
                    stack.push(graphql_root_selection_frame { NextSelection: nodes[nested].FirstChild });
                    if stack.len > 128 { return false; }
                }
            }
        } else { return false; }
    }
    return true;
}

// GraphqlVisitOperationRootFields visits selected query/mutation root fields
// in source order after field validation. It expands compatible root fragments
// and applies runtime @include/@skip values/defaults. The callback receives the
// response key (alias when present) and field node; false stops traversal.
fn GraphqlVisitOperationRootFields<Visitor: fn(const u8[:], i64) -> bool>(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, variables: json::Node?,
) -> bool {
    if operation < 0 || operation >= nodes.len || nodes[operation].Kind != GraphqlNodeKind.Operation { return false; }
    let object_type = if nodes[operation].Operation == GraphqlOperationKind.Query { "Query" } else { "Mutation" };
    let selection = graphql_ast_child_kind(nodes, operation, GraphqlNodeKind.SelectionSet);
    return graphql_visit_selection_fields(source, nodes, operation, selection, object_type, false, variables) { key, field =>
        Visitor(key, field)
    };
}

// GraphqlVisitObjectSelectionFields visits the selected children of one object
// field, including compatible inline/named fragments and runtime directives.
// object_type is the W2 model name for the selected object; response keys use
// aliases. Call GraphqlValidateOperationFields first and stop by returning false.
fn GraphqlVisitObjectSelectionFields<Visitor: fn(const u8[:], i64) -> bool>(
    source:      const u8[:], nodes: const GraphqlNode[:], operation: i64, selection: i64,
    object_type: const u8[:], variables: json::Node?,
) -> bool {
    if object_type.len == 0 { return false; }
    return graphql_visit_selection_fields(source, nodes, operation, selection, object_type, true, variables) { key, field =>
        Visitor(key, field)
    };
}

fn graphql_root_json_value_valid(value: const u8[:]) -> bool {
    if value.len == 0 { return false; }
    var nodes:   json::Node[>..] = [];
    var decoded: u8[>..]         = [];
    let root, parse_error = json::parse(value, nodes, decoded);
    return root && parse_error.len == 0;
}

fn graphql_append_root_execution_error(
    errors: u8[>..]&, message: const u8[:], response_key: const u8[:],
) {
    if errors.len > 0 { errors.push(','); }
    errors.append("{\"message\":");
    errors.append(X::ToJson(message));
    errors.append(",\"path\":[");
    errors.append(X::ToJson(response_key));
    errors.append("]}");
}

fn graphql_json_array_value_valid(value: const u8[:]) -> bool {
    if value.len < 2 || value[0] != '[' || value[value.len - 1] != ']' { return false; }
    return graphql_root_json_value_valid(value);
}

fn graphql_append_response_path(path: u8[>..]&, path_prefix: const u8[:], response_key: const u8[:]) -> bool {
    if !graphql_json_array_value_valid(path_prefix) { return false; }
    path.append(path_prefix[..path_prefix.len - 1]);
    var has_prefix_items = false;
    for byte in path_prefix[1..path_prefix.len - 1] {
        if byte != ' ' && byte != '\t' && byte != '\r' && byte != '\n' {
            has_prefix_items = true;
            break;
        }
    }
    if has_prefix_items { path.push(','); }
    path.append(X::ToJson(response_key));
    path.push(']');
    return true;
}

fn graphql_repeated_response_field_matches(
    source: const u8[:], nodes: const GraphqlNode[:], first_field: i64, repeated_field: i64,
) -> bool {
    if first_field < 0 || first_field >= nodes.len || repeated_field < 0 || repeated_field >= nodes.len { return false; }
    let first = nodes[first_field];
    let repeated = nodes[repeated_field];
    if first.Kind != GraphqlNodeKind.Field || repeated.Kind != GraphqlNodeKind.Field ||
        first.Start < 0 || repeated.Start < 0 || first.End <= first.Start || repeated.End <= repeated.Start ||
        first.End > source.len || repeated.End > source.len { return false; }
    return source[first.Start..first.End] == source[repeated.Start..repeated.End];
}

fn graphql_field_arguments_match(
    source: const u8[:], nodes: const GraphqlNode[:], first_field: i64, repeated_field: i64,
) -> bool {
    if first_field < 0 || first_field >= nodes.len || repeated_field < 0 || repeated_field >= nodes.len { return false; }
    var first_arguments:    i64[>..] = [];
    var repeated_arguments: i64[>..] = [];
    var child = nodes[first_field].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return false; }
        if nodes[child].Kind == GraphqlNodeKind.Argument { first_arguments.push(child); }
        child = nodes[child].NextSibling;
        visited++;
    }
    if child != -1 { return false; }
    child = nodes[repeated_field].FirstChild;
    visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return false; }
        if nodes[child].Kind == GraphqlNodeKind.Argument { repeated_arguments.push(child); }
        child = nodes[child].NextSibling;
        visited++;
    }
    if child != -1 || first_arguments.len != repeated_arguments.len { return false; }

    var matched: bool[>..] = [];
    for _ in repeated_arguments.len { matched.push(false); }
    for first_argument in first_arguments {
        let name = graphql_ast_node_name(source, nodes, first_argument);
        if name.len == 0 { return false; }
        var matching_index = -1;
        for candidate_index in repeated_arguments.len {
            if graphql_ast_node_name(source, nodes, repeated_arguments[candidate_index]) == name {
                if matching_index >= 0 { return false; }
                matching_index = candidate_index;
            }
        }
        if matching_index < 0 || matched[matching_index] { return false; }
        let first_value = nodes[first_argument].FirstChild;
        let repeated_value = nodes[repeated_arguments[matching_index]].FirstChild;
        if first_value < 0 || first_value >= nodes.len || repeated_value < 0 || repeated_value >= nodes.len { return false; }
        let first_node = nodes[first_value];
        let repeated_node = nodes[repeated_value];
        if first_node.Start < 0 || repeated_node.Start < 0 || first_node.End < first_node.Start ||
            repeated_node.End < repeated_node.Start || first_node.End > source.len || repeated_node.End > source.len ||
            source[first_node.Start..first_node.End] != source[repeated_node.Start..repeated_node.End] { return false; }
        matched[matching_index] = true;
    }
    return true;
}

fn graphql_mergeable_response_fields(
    source: const u8[:], nodes: const GraphqlNode[:], first_field: i64, repeated_field: i64,
) -> bool {
    if first_field < 0 || first_field >= nodes.len || repeated_field < 0 || repeated_field >= nodes.len { return false; }
    if nodes[first_field].Kind != GraphqlNodeKind.Field || nodes[repeated_field].Kind != GraphqlNodeKind.Field ||
        graphql_ast_node_name(source, nodes, first_field) != graphql_ast_node_name(source, nodes, repeated_field) { return false; }
    return graphql_field_arguments_match(source, nodes, first_field, repeated_field);
}

fn graphql_ast_field_response_key(source: const u8[:], nodes: const GraphqlNode[:], field: i64) -> const u8[:] {
    if field < 0 || field >= nodes.len || nodes[field].Kind != GraphqlNodeKind.Field { return source[0..0]; }
    let node = nodes[field];
    if node.AliasStart >= 0 {
        if node.AliasEnd < node.AliasStart || node.AliasEnd > source.len { return source[0..0]; }
        return source[node.AliasStart..node.AliasEnd];
    }
    return graphql_ast_node_name(source, nodes, field);
}

fn graphql_visit_selection_field_groups<Visitor: fn(const u8[:], const i64[:]) -> bool>(
    source:                 const u8[:], nodes: const GraphqlNode[:], operation: i64, selections: const i64[:],
    object_type:            const u8[:], sanitize_model_name: bool, variables: json::Node?, conflicting_key: bool&,
    variables_prevalidated: bool = false,
) -> bool {
    conflicting_key = false;
    if selections.len == 0 { return false; }
    var response_keys = A::NewStringList();
    var occurrence_keys = A::NewStringList();
    var occurrence_fields: i64[>..] = [];
    for selection in selections {
        let visited = graphql_visit_selection_fields(
            source, nodes, operation, selection, object_type, sanitize_model_name, variables, variables_prevalidated,
        ) { key, field =>
            A::StringListPush(occurrence_keys, key);
            occurrence_fields.push(field);
            if !A::StringListContains(response_keys, key) { A::StringListPush(response_keys, key); }
            true
        };
        if !visited { return false; }
    }

    for key_index in A::StringListLen(response_keys) {
        let key = A::StringListAt(response_keys, key_index);
        var fields: i64[>..] = [];
        for occurrence in occurrence_fields.len {
            if A::StringListAt(occurrence_keys, occurrence) == key {
                let field = occurrence_fields[occurrence];
                if fields.len > 0 && !graphql_mergeable_response_fields(source, nodes, fields[0], field) {
                    conflicting_key = true;
                    return false;
                }
                fields.push(field);
            }
        }
        if fields.len == 0 || !Visitor(key, fields) { return false; }
    }
    return true;
}

fn graphql_visit_operation_field_groups<Visitor: fn(const u8[:], const i64[:]) -> bool>(
    source:                 const u8[:], nodes: const GraphqlNode[:], operation: i64, variables: json::Node?, conflicting_key: bool&,
    variables_prevalidated: bool = false,
) -> bool {
    if operation < 0 || operation >= nodes.len || nodes[operation].Kind != GraphqlNodeKind.Operation ||
        (nodes[operation].Operation != GraphqlOperationKind.Query && nodes[operation].Operation != GraphqlOperationKind.Mutation) { return false; }
    let object_type = if nodes[operation].Operation == GraphqlOperationKind.Query { "Query" } else { "Mutation" };
    let selection = graphql_ast_child_kind(nodes, operation, GraphqlNodeKind.SelectionSet);
    if selection < 0 { return false; }
    var selections: i64[>..] = [];
    selections.push(selection);
    return graphql_visit_selection_field_groups(
        source, nodes, operation, selections, object_type, false, variables, conflicting_key, variables_prevalidated,
    ) { key, fields =>
        Visitor(key, fields)
    };
}

fn graphql_visit_merged_object_field_groups<Visitor: fn(const u8[:], const i64[:]) -> bool>(
    source:                 const u8[:], nodes: const GraphqlNode[:], operation: i64, parent_fields: const i64[:],
    object_type:            const u8[:], variables: json::Node?, conflicting_key: bool&,
    variables_prevalidated: bool = false,
) -> bool {
    conflicting_key = false;
    if parent_fields.len == 0 || object_type.len == 0 { return false; }
    let first_parent = parent_fields[0];
    let parent_key = graphql_ast_field_response_key(source, nodes, first_parent);
    if parent_key.len == 0 { return false; }
    var selections: i64[>..] = [];
    for parent_field in parent_fields {
        if parent_field < 0 || parent_field >= nodes.len || nodes[parent_field].Kind != GraphqlNodeKind.Field { return false; }
        if graphql_ast_field_response_key(source, nodes, parent_field) != parent_key ||
            !graphql_mergeable_response_fields(source, nodes, first_parent, parent_field) {
            conflicting_key = true;
            return false;
        }
        let selection = graphql_ast_child_kind(nodes, parent_field, GraphqlNodeKind.SelectionSet);
        if selection < 0 { return false; }
        selections.push(selection);
    }
    return graphql_visit_selection_field_groups(
        source, nodes, operation, selections, object_type, true, variables, conflicting_key, variables_prevalidated,
    ) { key, fields =>
        Visitor(key, fields)
    };
}

fn graphql_visit_static_selection_fields<Visitor: fn(const u8[:], i64) -> bool>(
    source:      const u8[:], nodes: const GraphqlNode[:], document: i64, selection: i64,
    object_type: const u8[:], sanitize_model_name: bool, route_output_type: bool,
) -> bool {
    if document < 0 || document >= nodes.len || nodes[document].Kind != GraphqlNodeKind.Document ||
        selection < 0 || selection >= nodes.len || nodes[selection].Kind != GraphqlNodeKind.SelectionSet { return false; }
    var stack: graphql_root_selection_frame[>..] = [];
    stack.push(graphql_root_selection_frame { NextSelection: nodes[selection].FirstChild });
    var visited_fragments: i64[>..] = [];
    var visited_nodes = 0;
    while stack.len > 0 {
        let child = stack[stack.len - 1].NextSelection;
        if child < 0 { stack.pop(); continue; }
        if child >= nodes.len || visited_nodes >= nodes.len { return false; }
        stack[stack.len - 1].NextSelection = nodes[child].NextSibling;
        visited_nodes++;
        let node = nodes[child];
        if node.Kind == GraphqlNodeKind.Field {
            if node.AliasStart >= 0 && (node.AliasEnd < node.AliasStart || node.AliasEnd > source.len) { return false; }
            let response_key = if node.AliasStart >= 0 { source[node.AliasStart..node.AliasEnd] } else { graphql_ast_node_name(source, nodes, child) };
            if response_key.len == 0 || !Visitor(response_key, child) { return false; }
        } else if node.Kind == GraphqlNodeKind.InlineFragment {
            let condition = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.NamedType);
            let matches = if route_output_type {
                condition < 0 || graphql_route_output_type_matches(source, nodes, condition, object_type)
            } else { graphql_inline_type_matches(source, nodes, condition, object_type, sanitize_model_name) };
            if matches {
                let nested = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.SelectionSet);
                if nested < 0 { return false; }
                stack.push(graphql_root_selection_frame { NextSelection: nodes[nested].FirstChild });
                if stack.len > 128 { return false; }
            }
        } else if node.Kind == GraphqlNodeKind.FragmentSpread {
            let fragment = graphql_find_fragment(source, nodes, document, graphql_ast_node_name(source, nodes, child));
            if fragment < 0 { return false; }
            let matches = if route_output_type {
                let condition = graphql_ast_child_kind(nodes, fragment, GraphqlNodeKind.NamedType);
                condition >= 0 && graphql_route_output_type_matches(source, nodes, condition, object_type)
            } else { graphql_fragment_type_matches(source, nodes, fragment, object_type, sanitize_model_name) };
            if matches {
                var seen = false;
                for index in visited_fragments.len {
                    if visited_fragments[index] == fragment { seen = true; }
                }
                if !seen {
                    visited_fragments.push(fragment);
                    let nested = graphql_ast_child_kind(nodes, fragment, GraphqlNodeKind.SelectionSet);
                    if nested < 0 { return false; }
                    stack.push(graphql_root_selection_frame { NextSelection: nodes[nested].FirstChild });
                    if stack.len > 128 { return false; }
                }
            }
        } else { return false; }
    }
    return true;
}

fn graphql_route_output_type_matches(
    source: const u8[:], nodes: const GraphqlNode[:], type_node: i64, route_name: const u8[:],
) -> bool {
    if type_node < 0 || type_node >= nodes.len || nodes[type_node].Kind != GraphqlNodeKind.NamedType { return false; }
    let condition = graphql_ast_node_name(source, nodes, type_node);
    if condition.len != route_name.len + 3 { return false; }
    return condition[..route_name.len] == route_name && condition[route_name.len..] == "Out";
}

fn graphql_visit_static_selection_field_groups<Visitor: fn(const u8[:], const i64[:]) -> bool>(
    source:      const u8[:], nodes: const GraphqlNode[:], document: i64, selections: const i64[:],
    object_type: const u8[:], sanitize_model_name: bool, route_output_type: bool, conflicting_key: bool&,
) -> bool {
    conflicting_key = false;
    if selections.len == 0 { return false; }
    var response_keys = A::NewStringList();
    var occurrence_keys = A::NewStringList();
    var occurrence_fields: i64[>..] = [];
    for selection in selections {
        let visited = graphql_visit_static_selection_fields(
            source, nodes, document, selection, object_type, sanitize_model_name, route_output_type,
        ) { key, field =>
            A::StringListPush(occurrence_keys, key);
            occurrence_fields.push(field);
            if !A::StringListContains(response_keys, key) { A::StringListPush(response_keys, key); }
            true
        };
        if !visited { return false; }
    }
    for key_index in A::StringListLen(response_keys) {
        let key = A::StringListAt(response_keys, key_index);
        var fields: i64[>..] = [];
        for occurrence in occurrence_fields.len {
            if A::StringListAt(occurrence_keys, occurrence) == key {
                let field = occurrence_fields[occurrence];
                if fields.len > 0 && !graphql_mergeable_response_fields(source, nodes, fields[0], field) {
                    conflicting_key = true;
                    return false;
                }
                fields.push(field);
            }
        }
        if fields.len == 0 || !Visitor(key, fields) { return false; }
    }
    return true;
}

fn graphql_register_response_field(
    source:        const u8[:], nodes: const GraphqlNode[:], response_key: const u8[:], field: i64,
    response_keys: A::StringList&, first_fields: i64[>..]&,
) -> bool {
    for index in A::StringListLen(response_keys) {
        if A::StringListAt(response_keys, index) == response_key {
            return graphql_repeated_response_field_matches(source, nodes, first_fields[index], field);
        }
    }
    A::StringListPush(response_keys, response_key);
    first_fields.push(field);
    return true;
}

fn graphql_append_response_path_index(path: u8[>..]&, path_prefix: const u8[:], index: i64) -> bool {
    if !graphql_json_array_value_valid(path_prefix) { return false; }
    path.append(path_prefix[..path_prefix.len - 1]);
    var has_prefix_items = false;
    for byte in path_prefix[1..path_prefix.len - 1] {
        if byte != ' ' && byte != '\t' && byte != '\r' && byte != '\n' {
            has_prefix_items = true;
            break;
        }
    }
    if has_prefix_items { path.push(','); }
    path.append(X::ToJson(index));
    path.push(']');
    return true;
}

fn graphql_append_nested_execution_errors(errors: u8[>..]&, nested_errors: const u8[:]) -> bool {
    if nested_errors.len == 0 || nested_errors == "[]" { return true; }
    if !graphql_json_array_value_valid(nested_errors) { return false; }
    let first = nested_errors[1];
    let last = nested_errors[nested_errors.len - 2];
    if first == ' ' || first == '\t' || first == '\r' || first == '\n' ||
        last == ' ' || last == '\t' || last == '\r' || last == '\n' { return false; }
    if errors.len > 1 { errors.push(','); }
    errors.append(nested_errors[1..nested_errors.len - 1]);
    return true;
}

fn graphql_append_object_execution_error(
    errors: u8[>..]&, message: const u8[:], path: const u8[:],
) {
    if errors.len > 1 { errors.push(','); }
    errors.append("{\"message\":");
    errors.append(X::ToJson(message));
    errors.append(",\"path\":");
    errors.append(path);
    errors.push('}');
}

// GraphqlExecuteObjectFields assembles one selected object's fields through a
// resolver callback. The callback receives caller-owned JSON/error buffers and
// the absolute response path, so it can safely execute another object selection
// into those same buffers. The error buffer must be empty or a compact JSON
// array. Call
// GraphqlValidateOperationFields first. path_prefix is a JSON array of response
// path segments, normally the parent's path; pass [] at the operation root.
// Byte-identical repeated fields execute once; differing source text under one
// response key is rejected. Use the merged-selection variant for compatible
// repeated fields with distinct child selections.
fn GraphqlExecuteObjectFields<Resolver: fn(
    const u8[:], const GraphqlNode[:], const u8[:], i64, json::Node?, const u8[:], u8[>..]&, u8[>..]&,
) -> GraphqlResolverStatus>(
    source:      const u8[:], nodes: const GraphqlNode[:], operation: i64, selection: i64,
    object_type: const u8[:], variables: json::Node?, path_prefix: const u8[:],
    object_json: u8[>..]&, errors_json: u8[>..]&,
) -> GraphqlResolverStatus {
    object_json = [];
    errors_json = [];
    if !graphql_json_array_value_valid(path_prefix) {
        object_json.append("null");
        errors_json.append("[]");
        return GraphqlResolverStatus { ErrorMessage: "invalid GraphQL response path", HasError: true };
    }
    var response_keys = A::NewStringList();
    var first_fields: i64[>..] = [];
    var conflicting_key = false;
    let unique = GraphqlVisitObjectSelectionFields(source, nodes, operation, selection, object_type, variables) { key, field =>
        let valid = graphql_register_response_field(source, nodes, key, field, response_keys, first_fields);
        if !valid { conflicting_key = true; }
        !conflicting_key
    };
    if conflicting_key || !unique {
        object_json.append("null");
        errors_json.append("[]");
        let message = if conflicting_key { "conflicting object response key is unsupported" } else { "invalid GraphQL object selection" };
        return GraphqlResolverStatus { ErrorMessage: message, HasError: true };
    }

    object_json.push('{');
    errors_json.push('[');
    var field_count = 0;
    var executed_keys = A::NewStringList();
    let visited = GraphqlVisitObjectSelectionFields(source, nodes, operation, selection, object_type, variables) { key, field =>
        if !A::StringListContains(executed_keys, key) {
            A::StringListPush(executed_keys, key);
            var path: u8[>..] = [];
            let path_valid = graphql_append_response_path(path, path_prefix, key);
            assert(path_valid);
            if field_count > 0 { object_json.push(','); }
            object_json.append(X::ToJson(key));
            object_json.push(':');
            field_count++;

            var field_json:   u8[>..] = [];
            var field_errors: u8[>..] = [];
            let result = Resolver(source, nodes, key, field, variables, path, field_json, field_errors);
            let message = if result.ErrorMessage.len == 0 { "GraphQL resolver failed" } else { result.ErrorMessage };
            if result.HasError {
                object_json.append("null");
                graphql_append_object_execution_error(errors_json, message, path);
            } else if !graphql_root_json_value_valid(field_json) {
                object_json.append("null");
                graphql_append_object_execution_error(errors_json, "resolver returned invalid JSON", path);
            } else if field_errors.len > 0 && !graphql_json_array_value_valid(field_errors) {
                object_json.append("null");
                graphql_append_object_execution_error(errors_json, "resolver returned invalid nested errors", path);
            } else if field_errors.len > 2 && !graphql_append_nested_execution_errors(errors_json, field_errors) {
                object_json.append("null");
                graphql_append_object_execution_error(errors_json, "resolver returned invalid nested errors", path);
            } else {
                object_json.append(field_json);
            }
        }
        true
    };
    if !visited {
        object_json = [];
        errors_json = [];
        object_json.append("null");
        errors_json.append("[]");
        return GraphqlResolverStatus { ErrorMessage: "invalid GraphQL object selection", HasError: true };
    }
    object_json.push('}');
    errors_json.push(']');
    return GraphqlResolverStatus { ErrorMessage: "", HasError: false };
}

fn graphql_execute_object_fields_with_merged_selections<Resolver: fn(
    const u8[:], const GraphqlNode[:], const u8[:], const i64[:], json::Node?, const u8[:], u8[>..]&, u8[>..]&,
) -> GraphqlResolverStatus>(
    source:      const u8[:], nodes: const GraphqlNode[:], operation: i64, parent_fields: const i64[:],
    object_type: const u8[:], variables: json::Node?, path_prefix: const u8[:],
    object_json: u8[>..]&, errors_json: u8[>..]&, variables_prevalidated: bool,
) -> GraphqlResolverStatus {
    object_json = [];
    errors_json = [];
    if !graphql_json_array_value_valid(path_prefix) {
        object_json.append("null");
        errors_json.append("[]");
        return GraphqlResolverStatus { ErrorMessage: "invalid GraphQL response path", HasError: true };
    }
    var conflicting_key = false;
    let unique = graphql_visit_merged_object_field_groups(
        source, nodes, operation, parent_fields, object_type, variables, conflicting_key, variables_prevalidated,
    ) { key, fields => true };
    if conflicting_key || !unique {
        object_json.append("null");
        errors_json.append("[]");
        let message = if conflicting_key { "conflicting object response key is unsupported" } else { "invalid GraphQL object selection" };
        return GraphqlResolverStatus { ErrorMessage: message, HasError: true };
    }

    object_json.push('{');
    errors_json.push('[');
    var field_count = 0;
    let visited = graphql_visit_merged_object_field_groups(
        source, nodes, operation, parent_fields, object_type, variables, conflicting_key, variables_prevalidated,
    ) { key, fields =>
        var path: u8[>..] = [];
        let path_valid = graphql_append_response_path(path, path_prefix, key);
        assert(path_valid);
        if field_count > 0 { object_json.push(','); }
        object_json.append(X::ToJson(key));
        object_json.push(':');
        field_count++;

        var field_json:   u8[>..] = [];
        var field_errors: u8[>..] = [];
        let result = Resolver(source, nodes, key, fields, variables, path, field_json, field_errors);
        let message = if result.ErrorMessage.len == 0 { "GraphQL resolver failed" } else { result.ErrorMessage };
        if result.HasError {
            object_json.append("null");
            graphql_append_object_execution_error(errors_json, message, path);
        } else if !graphql_root_json_value_valid(field_json) {
            object_json.append("null");
            graphql_append_object_execution_error(errors_json, "resolver returned invalid JSON", path);
        } else if field_errors.len > 0 && !graphql_json_array_value_valid(field_errors) {
            object_json.append("null");
            graphql_append_object_execution_error(errors_json, "resolver returned invalid nested errors", path);
        } else if field_errors.len > 2 && !graphql_append_nested_execution_errors(errors_json, field_errors) {
            object_json.append("null");
            graphql_append_object_execution_error(errors_json, "resolver returned invalid nested errors", path);
        } else {
            object_json.append(field_json);
        }
        true
    };
    if !visited {
        object_json = [];
        errors_json = [];
        object_json.append("null");
        errors_json.append("[]");
        return GraphqlResolverStatus { ErrorMessage: "invalid GraphQL object selection", HasError: true };
    }
    object_json.push('}');
    errors_json.push(']');
    return GraphqlResolverStatus { ErrorMessage: "", HasError: false };
}

// GraphqlExecuteObjectFieldsWithMergedSelections executes each compatible
// response-key group once. parent_fields must contain compatible occurrences
// of one parent object field. Call GraphqlValidateOperationFields first.
fn GraphqlExecuteObjectFieldsWithMergedSelections<Resolver: fn(
    const u8[:], const GraphqlNode[:], const u8[:], const i64[:], json::Node?, const u8[:], u8[>..]&, u8[>..]&,
) -> GraphqlResolverStatus>(
    source:      const u8[:], nodes: const GraphqlNode[:], operation: i64, parent_fields: const i64[:],
    object_type: const u8[:], variables: json::Node?, path_prefix: const u8[:],
    object_json: u8[>..]&, errors_json: u8[>..]&,
) -> GraphqlResolverStatus {
    return graphql_execute_object_fields_with_merged_selections(
        source, nodes, operation, parent_fields, object_type, variables, path_prefix, object_json, errors_json, false,
    ) { child_source, child_nodes, child_key, child_fields, child_variables, child_path, child_json, child_errors =>
        Resolver(child_source, child_nodes, child_key, child_fields, child_variables, child_path, child_json, child_errors)
    };
}

// GraphqlExecuteObjectFieldsWithMergedSelectionsAfterValidation is the nested
// execution form for a request already validated from exact raw variable JSON.
// It still applies runtime directives from variables, but avoids revalidating
// numeric IDs through json::Node's floating-point representation. Use only
// after GraphqlValidateOperationFieldsWithVariablesJSON succeeds.
fn GraphqlExecuteObjectFieldsWithMergedSelectionsAfterValidation<Resolver: fn(
    const u8[:], const GraphqlNode[:], const u8[:], const i64[:], json::Node?, const u8[:], u8[>..]&, u8[>..]&,
) -> GraphqlResolverStatus>(
    source:      const u8[:], nodes: const GraphqlNode[:], operation: i64, parent_fields: const i64[:],
    object_type: const u8[:], variables: json::Node?, path_prefix: const u8[:],
    object_json: u8[>..]&, errors_json: u8[>..]&,
) -> GraphqlResolverStatus {
    return graphql_execute_object_fields_with_merged_selections(
        source, nodes, operation, parent_fields, object_type, variables, path_prefix, object_json, errors_json, true,
    ) { child_source, child_nodes, child_key, child_fields, child_variables, child_path, child_json, child_errors =>
        Resolver(child_source, child_nodes, child_key, child_fields, child_variables, child_path, child_json, child_errors)
    };
}

// GraphqlExecuteListItems projects a resolver-owned list by calling Resolver
// once for each item index. path_prefix is the response path to the list field;
// each callback receives that path plus its numeric item index and can invoke
// GraphqlExecuteObjectFields to project object items. Resolver failures become
// null items with indexed errors, and valid nested error arrays are propagated.
// Call GraphqlValidateOperationFields first. Negative counts and invalid paths
// return null and an empty error array without invoking the callback.
fn GraphqlExecuteListItems<Resolver: fn(
    i64, const u8[:], u8[>..]&, u8[>..]&,
) -> GraphqlResolverStatus>(
    item_count: i64, path_prefix: const u8[:], list_json: u8[>..]&, errors_json: u8[>..]&,
) -> GraphqlResolverStatus {
    list_json = [];
    errors_json = [];
    if item_count < 0 || !graphql_json_array_value_valid(path_prefix) {
        list_json.append("null");
        errors_json.append("[]");
        let message = if item_count < 0 { "invalid GraphQL list item count" } else { "invalid GraphQL response path" };
        return GraphqlResolverStatus { ErrorMessage: message, HasError: true };
    }

    list_json.push('[');
    errors_json.push('[');
    for item_index in item_count {
        if item_index > 0 { list_json.push(','); }
        var item_path: u8[>..] = [];
        let path_valid = graphql_append_response_path_index(item_path, path_prefix, item_index);
        assert(path_valid);

        var item_json:   u8[>..] = [];
        var item_errors: u8[>..] = [];
        let result = Resolver(item_index, item_path, item_json, item_errors);
        let message = if result.ErrorMessage.len == 0 { "GraphQL resolver failed" } else { result.ErrorMessage };
        if result.HasError {
            list_json.append("null");
            graphql_append_object_execution_error(errors_json, message, item_path);
        } else if !graphql_root_json_value_valid(item_json) {
            list_json.append("null");
            graphql_append_object_execution_error(errors_json, "resolver returned invalid JSON", item_path);
        } else if item_errors.len > 0 && !graphql_json_array_value_valid(item_errors) {
            list_json.append("null");
            graphql_append_object_execution_error(errors_json, "resolver returned invalid nested errors", item_path);
        } else if item_errors.len > 2 && !graphql_append_nested_execution_errors(errors_json, item_errors) {
            list_json.append("null");
            graphql_append_object_execution_error(errors_json, "resolver returned invalid nested errors", item_path);
        } else {
            list_json.append(item_json);
        }
    }
    list_json.push(']');
    errors_json.push(']');
    return GraphqlResolverStatus { ErrorMessage: "", HasError: false };
}

// GraphqlExecuteRootFieldsWithNestedErrors is the buffer-based root executor.
// The callback receives a root response path and caller-owned field buffers;
// object resolvers can call GraphqlExecuteObjectFields to project nested data
// and return its error array. Call GraphqlValidateOperationFields first.
fn GraphqlExecuteRootFieldsWithNestedErrors<Resolver: fn(
    const u8[:], const GraphqlNode[:], const u8[:], i64, json::Node?, const u8[:], u8[>..]&, u8[>..]&,
) -> GraphqlResolverStatus>(
    source:   const u8[:], nodes: const GraphqlNode[:], operation: i64, variables: json::Node?,
    response: u8[>..]&,
) -> GraphqlResolverStatus {
    response = [];
    var response_keys = A::NewStringList();
    var first_fields: i64[>..] = [];
    var conflicting_key = false;
    let unique = GraphqlVisitOperationRootFields(source, nodes, operation, variables) { key, field =>
        let valid = graphql_register_response_field(source, nodes, key, field, response_keys, first_fields);
        if !valid { conflicting_key = true; }
        !conflicting_key
    };
    if conflicting_key {
        response.append("{\"errors\":[{\"message\":\"conflicting root response key is unsupported\"}]}");
        return GraphqlResolverStatus { ErrorMessage: "conflicting root response key is unsupported", HasError: true };
    }
    if !unique {
        response.append("{\"errors\":[{\"message\":\"invalid GraphQL operation\"}]}");
        return GraphqlResolverStatus { ErrorMessage: "invalid GraphQL operation", HasError: true };
    }

    var data:   u8[>..] = [];
    var errors: u8[>..] = [];
    errors.push('[');
    var field_count = 0;
    var executed_keys = A::NewStringList();
    let visited = GraphqlVisitOperationRootFields(source, nodes, operation, variables) { key, field =>
        if !A::StringListContains(executed_keys, key) {
            A::StringListPush(executed_keys, key);
            var path: u8[>..] = [];
            let path_valid = graphql_append_response_path(path, "[]", key);
            assert(path_valid);
            if field_count > 0 { data.push(','); }
            data.append(X::ToJson(key));
            data.push(':');
            field_count++;

            var field_json:   u8[>..] = [];
            var field_errors: u8[>..] = [];
            let result = Resolver(source, nodes, key, field, variables, path, field_json, field_errors);
            let message = if result.ErrorMessage.len == 0 { "GraphQL resolver failed" } else { result.ErrorMessage };
            if result.HasError {
                data.append("null");
                graphql_append_object_execution_error(errors, message, path);
            } else if !graphql_root_json_value_valid(field_json) {
                data.append("null");
                graphql_append_object_execution_error(errors, "resolver returned invalid JSON", path);
            } else if field_errors.len > 0 && !graphql_json_array_value_valid(field_errors) {
                data.append("null");
                graphql_append_object_execution_error(errors, "resolver returned invalid nested errors", path);
            } else if field_errors.len > 2 && !graphql_append_nested_execution_errors(errors, field_errors) {
                data.append("null");
                graphql_append_object_execution_error(errors, "resolver returned invalid nested errors", path);
            } else {
                data.append(field_json);
            }
        }
        true
    };
    if !visited {
        response = [];
        response.append("{\"errors\":[{\"message\":\"invalid GraphQL operation\"}]}");
        return GraphqlResolverStatus { ErrorMessage: "invalid GraphQL operation", HasError: true };
    }

    errors.push(']');
    response.append("{\"data\":{");
    response.append(data);
    response.push('}');
    if errors.len > 2 {
        response.append(",\"errors\":");
        response.append(errors);
    }
    response.push('}');
    return GraphqlResolverStatus { ErrorMessage: "", HasError: false };
}

fn graphql_execute_root_fields_with_merged_selections<Resolver: fn(
    const u8[:], const GraphqlNode[:], const u8[:], const i64[:], json::Node?, const u8[:], u8[>..]&, u8[>..]&,
) -> GraphqlResolverStatus>(
    source:   const u8[:], nodes: const GraphqlNode[:], operation: i64, variables: json::Node?,
    response: u8[>..]&, variables_prevalidated: bool,
) -> GraphqlResolverStatus {
    response = [];
    var conflicting_key = false;
    let unique = graphql_visit_operation_field_groups(
        source, nodes, operation, variables, conflicting_key, variables_prevalidated,
    ) { key, fields => true };
    if conflicting_key {
        response.append("{\"errors\":[{\"message\":\"conflicting root response key is unsupported\"}]}");
        return GraphqlResolverStatus { ErrorMessage: "conflicting root response key is unsupported", HasError: true };
    }
    if !unique {
        response.append("{\"errors\":[{\"message\":\"invalid GraphQL operation\"}]}");
        return GraphqlResolverStatus { ErrorMessage: "invalid GraphQL operation", HasError: true };
    }

    var data:   u8[>..] = [];
    var errors: u8[>..] = [];
    errors.push('[');
    var field_count = 0;
    let visited = graphql_visit_operation_field_groups(
        source, nodes, operation, variables, conflicting_key, variables_prevalidated,
    ) { key, fields =>
        var path: u8[>..] = [];
        let path_valid = graphql_append_response_path(path, "[]", key);
        assert(path_valid);
        if field_count > 0 { data.push(','); }
        data.append(X::ToJson(key));
        data.push(':');
        field_count++;

        var field_json:   u8[>..] = [];
        var field_errors: u8[>..] = [];
        let result = Resolver(source, nodes, key, fields, variables, path, field_json, field_errors);
        let message = if result.ErrorMessage.len == 0 { "GraphQL resolver failed" } else { result.ErrorMessage };
        if result.HasError {
            data.append("null");
            graphql_append_object_execution_error(errors, message, path);
        } else if !graphql_root_json_value_valid(field_json) {
            data.append("null");
            graphql_append_object_execution_error(errors, "resolver returned invalid JSON", path);
        } else if field_errors.len > 0 && !graphql_json_array_value_valid(field_errors) {
            data.append("null");
            graphql_append_object_execution_error(errors, "resolver returned invalid nested errors", path);
        } else if field_errors.len > 2 && !graphql_append_nested_execution_errors(errors, field_errors) {
            data.append("null");
            graphql_append_object_execution_error(errors, "resolver returned invalid nested errors", path);
        } else {
            data.append(field_json);
        }
        true
    };
    if !visited {
        response = [];
        response.append("{\"errors\":[{\"message\":\"invalid GraphQL operation\"}]}");
        return GraphqlResolverStatus { ErrorMessage: "invalid GraphQL operation", HasError: true };
    }
    errors.push(']');
    response.append("{\"data\":{");
    response.append(data);
    response.push('}');
    if errors.len > 2 {
        response.append(",\"errors\":");
        response.append(errors);
    }
    response.push('}');
    return GraphqlResolverStatus { ErrorMessage: "", HasError: false };
}

// GraphqlExecuteRootFieldsWithMergedSelections executes compatible root fields
// sharing a response key once and passes all AST field indexes to the resolver.
// Object resolvers can use GraphqlExecuteObjectFieldsWithMergedSelections for
// nested selections. Call GraphqlValidateOperationFields before execution.
fn GraphqlExecuteRootFieldsWithMergedSelections<Resolver: fn(
    const u8[:], const GraphqlNode[:], const u8[:], const i64[:], json::Node?, const u8[:], u8[>..]&, u8[>..]&,
) -> GraphqlResolverStatus>(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, variables: json::Node?, response: u8[>..]&,
) -> GraphqlResolverStatus {
    return graphql_execute_root_fields_with_merged_selections(source, nodes, operation, variables, response, false) {
        root_source, root_nodes, response_key, fields, root_variables, path, field_json, field_errors =>
        Resolver(root_source, root_nodes, response_key, fields, root_variables, path, field_json, field_errors)
    };
}

// GraphqlExecuteRootFieldsWithMergedSelectionsAfterValidation is the root
// execution form for a request already validated from exact raw variable JSON.
// It still applies runtime directives from variables, but avoids revalidating
// numeric IDs through json::Node's floating-point representation. Use only
// after GraphqlValidateOperationFieldsWithVariablesJSON succeeds.
fn GraphqlExecuteRootFieldsWithMergedSelectionsAfterValidation<Resolver: fn(
    const u8[:], const GraphqlNode[:], const u8[:], const i64[:], json::Node?, const u8[:], u8[>..]&, u8[>..]&,
) -> GraphqlResolverStatus>(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, variables: json::Node?, response: u8[>..]&,
) -> GraphqlResolverStatus {
    return graphql_execute_root_fields_with_merged_selections(source, nodes, operation, variables, response, true) {
        root_source, root_nodes, response_key, fields, root_variables, path, field_json, field_errors =>
        Resolver(root_source, root_nodes, response_key, fields, root_variables, path, field_json, field_errors)
    };
}

// GraphqlHTTPWriteJSONResponse emits one compact JSON HTTP response with the
// same content type and no-store policy as NewGraphqlHTTPHandler. Use this for
// both HTTP boundary errors and HTTP 200 GraphQL result/error envelopes.
fn GraphqlHTTPWriteJSONResponse(out: http::Reply, status: i32, body: const u8[:]) {
    W2Http::StartResponse(out, status);
    if status == 405 { W2Http::WriteResponseHeader(out, "Allow", "POST"); }
    W2Http::WriteResponseHeader(out, "Content-Type", "application/json; charset=utf-8");
    W2Http::WriteResponseHeader(out, "Cache-Control", "no-store");
    W2Http::FinishResponse(out, body, true);
}

// GraphqlHTTPWriteErrorResponse writes a public GraphQL-style error envelope.
// Callers should pass a safe client-facing message rather than internal details.
fn GraphqlHTTPWriteErrorResponse(out: http::Reply, status: i32, message: const u8[:]) {
    var body: u8[>..] = [];
    body.append("{\"errors\":[{\"message\":");
    body.append(X::ToJson(message));
    body.append("}]}");
    GraphqlHTTPWriteJSONResponse(out, status, body);
}

// GraphqlHTTPExecuteAuthorizedRequest selects and validates an already
// authorized request, then dispatches each merged root field to Resolver.
// Resolver receives the transport request and unchanged decoded envelope so
// it can read request-scoped metadata and exact raw variable tokens. Capture
// any additional application context in the callback closure. GraphQL parse,
// validation, and resolver errors stay HTTP 200; false means operation
// selection or validation failed, or the executor rejected an invalid tree.
// The function always writes a JSON response with Cache-Control: no-store.
fn GraphqlHTTPExecuteAuthorizedRequest<Resolver: fn(
    const http::Request&, const GraphqlHTTPRequest&,
    const u8[:], const GraphqlNode[:], i64, const u8[:], const i64[:], json::Node?, const u8[:],
    u8[>..]&, u8[>..]&,
) -> GraphqlResolverStatus>(
    req: const http::Request&, request: const GraphqlHTTPRequest&, config: GeneratorConfig,
    out: http::Reply,
) -> bool {
    var nodes: GraphqlNode[>..] = [];
    var operation_index = -1;
    var error_message: u8[>..] = [];
    if !GraphqlHTTPSelectAndValidateOperationWithError(request, config, nodes, operation_index, error_message) {
        GraphqlHTTPWriteErrorResponse(out, 200, error_message);
        return false;
    }

    var variable_nodes:   json::Node[>..] = [];
    var variable_decoded: u8[>..]         = [];
    let variables, parse_error = json::parse(request.VariablesJson, variable_nodes, variable_decoded);
    if parse_error.len > 0 {
        GraphqlHTTPWriteErrorResponse(out, 200, "invalid GraphQL variables");
        return false;
    }

    var body: u8[>..] = [];
    let execution = GraphqlExecuteRootFieldsWithMergedSelectionsAfterValidation(
        request.Query, nodes, operation_index, variables, body,
    ) { source, root_nodes, response_key, fields, resolved_variables, path, field_json, field_errors =>
        Resolver(
            req, request, source, root_nodes, operation_index, response_key, fields, resolved_variables, path,
            field_json, field_errors,
        )
    };
    GraphqlHTTPWriteJSONResponse(out, 200, body);
    return !execution.HasError;
}

// GraphqlHTTPHandleRequest is the native Goose HTTP route entry point. It
// decodes and bounds the POST, rejects excessive nesting, authorizes the raw
// decoded request, then validates and executes query/mutation fields. The two
// callbacks are compile-time function values; Context carries application
// state to both without runtime function pointers. Boundary failures write a
// matching 405/415/400/413/403 error envelope. GraphQL errors remain HTTP 200.
fn GraphqlHTTPHandleRequest<Context, Authorize: fn(
    Context&, const http::Request&, const GraphqlHTTPRequest&,
) -> bool, Resolver: fn(
    Context&, const http::Request&, const GraphqlHTTPRequest&,
    const u8[:], const GraphqlNode[:], i64, const u8[:], const i64[:], json::Node?, const u8[:],
    u8[>..]&, u8[>..]&,
) -> GraphqlResolverStatus>(
    req:    const http::Request&, body: const u8[:], max_body_bytes: i64, max_depth: i64,
    config: GeneratorConfig, out: http::Reply, context: Context&,
) -> i64 {
    var request = GraphqlHTTPRequest { .. };
    var error_message: u8[>..] = [];
    let status = graphql_http_authorize_request(req, body, max_body_bytes, max_depth, request, error_message) {
        auth_req, decoded => Authorize(context, auth_req, decoded)
    };
    if status != 200 {
        GraphqlHTTPWriteErrorResponse(out, status as i32, error_message);
        return status;
    }

    GraphqlHTTPExecuteAuthorizedRequest(req, request, config, out) {
        resolver_req, decoded, source, nodes, operation_index, response_key, fields, variables, path,
        field_json, field_errors =>
        Resolver(
            context, resolver_req, decoded, source, nodes, operation_index, response_key, fields,
            variables, path, field_json, field_errors,
        )
    };
    return 200;
}

// GraphqlExecuteRootFields assembles a GraphQL data/errors response by calling
// one root resolver per selected field. Call GraphqlValidateOperationFields
// first to validate schema fields and nested selection shapes. Resolver.Json
// supplies the already projected JSON value for the field; nested projection,
// custom input coercion, and request context remain the caller's responsibility.
// Byte-identical repeated response fields execute once. Use the merged-selection
// variant when compatible repeated fields have different child selections.
fn GraphqlExecuteRootFields<Resolver: fn(
    const u8[:], const GraphqlNode[:], const u8[:], i64, json::Node?,
) -> GraphqlRootFieldResult>(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, variables: json::Node?,
) -> u8[>..] {
    var data:   u8[>..] = [];
    var errors: u8[>..] = [];
    var response_keys = A::NewStringList();
    var first_fields: i64[>..] = [];
    var field_count = 0;
    var conflicting_key = false;
    let unique = GraphqlVisitOperationRootFields(source, nodes, operation, variables) { response_key, field_index =>
        let valid = graphql_register_response_field(source, nodes, response_key, field_index, response_keys, first_fields);
        if !valid { conflicting_key = true; }
        !conflicting_key
    };
    if conflicting_key { return "{\"errors\":[{\"message\":\"conflicting root response key is unsupported\"}]}"; }
    if !unique { return "{\"errors\":[{\"message\":\"invalid GraphQL operation\"}]}"; }

    var executed_keys = A::NewStringList();
    let visited = GraphqlVisitOperationRootFields(source, nodes, operation, variables) { response_key, field_index =>
        if !A::StringListContains(executed_keys, response_key) {
            A::StringListPush(executed_keys, response_key);
            if field_count > 0 { data.push(','); }
            data.append(X::ToJson(response_key));
            data.push(':');
            field_count++;

            let result = Resolver(source, nodes, response_key, field_index, variables);
            if result.HasError {
                data.append("null");
                let message = if result.ErrorMessage.len == 0 { "GraphQL resolver failed" } else { result.ErrorMessage };
                graphql_append_root_execution_error(errors, message, response_key);
            } else if !graphql_root_json_value_valid(result.Json) {
                data.append("null");
                graphql_append_root_execution_error(errors, "resolver returned invalid JSON", response_key);
            } else {
                data.append(result.Json);
            }
        }
        true
    };
    if !visited { return "{\"errors\":[{\"message\":\"invalid GraphQL operation\"}]}"; }

    var output: u8[>..] = [];
    output.append("{\"data\":{");
    output.append(data);
    output.push('}');
    if errors.len > 0 {
        output.append(",\"errors\":[");
        output.append(errors);
        output.push(']');
    }
    output.push('}');
    return output;
}

recursive fn graphql_input_value_matches(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, value: i64,
    field:  StructField, models: const ModelSpec[:], parent_model_name: const u8[:], expect_list: bool, depth: i64,
) -> bool {
    if depth > 128 || value < 0 || value >= nodes.len { return false; }
    let model_index = graphql_model_index_for_field(field, models, parent_model_name);
    let node = nodes[value];
    if node.Kind == GraphqlNodeKind.Variable {
        let definition = graphql_find_variable_definition(source, nodes, operation, graphql_ast_node_name(source, nodes, value));
        return definition >= 0 && graphql_variable_type_matches(source, nodes, definition, field, models, parent_model_name, expect_list);
    }
    if node.Kind == GraphqlNodeKind.EnumValue && graphql_ast_node_name(source, nodes, value) == "null" { return true; }
    if expect_list && node.Kind == GraphqlNodeKind.ListValue {
        var child = node.FirstChild;
        var visited = 0;
        while child >= 0 && visited < nodes.len {
            if child >= nodes.len || !graphql_input_value_matches(source, nodes, operation, child, field, models, parent_model_name, false, depth + 1) { return false; }
            child = nodes[child].NextSibling;
            visited++;
        }
        return child == -1;
    }
    if node.Kind == GraphqlNodeKind.ListValue { return false; }
    if model_index >= 0 && graphql_model_has_input_fields(models[model_index]) {
        if node.Kind != GraphqlNodeKind.ObjectValue { return false; }
        var child = node.FirstChild;
        var visited = 0;
        while child >= 0 && visited < nodes.len {
            if child >= nodes.len || nodes[child].Kind != GraphqlNodeKind.ObjectField { return false; }
            let child_name = graphql_ast_node_name(source, nodes, child);
            let child_field_index = graphql_input_field_index(models[model_index], child_name);
            let child_value = nodes[child].FirstChild;
            if child_field_index < 0 || child_value < 0 || !graphql_input_value_matches(
                source, nodes, operation, child_value, models[model_index].Fields[child_field_index],
                models, models[model_index].Name, models[model_index].Fields[child_field_index].IsArray, depth + 1,
            ) { return false; }
            var previous = node.FirstChild;
            var previous_count = 0;
            while previous >= 0 && previous != child && previous_count < nodes.len {
                if previous >= nodes.len { return false; }
                if nodes[previous].Kind == GraphqlNodeKind.ObjectField &&
                    graphql_ast_node_name(source, nodes, previous) == child_name { return false; }
                previous = nodes[previous].NextSibling;
                previous_count++;
            }
            if previous != child { return false; }
            child = nodes[child].NextSibling;
            visited++;
        }
        return child == -1;
    }
    if node.Kind == GraphqlNodeKind.ObjectValue { return false; }
    let expected = graphql_input_leaf_type(field);
    if expected == "String" { return node.Kind == GraphqlNodeKind.StringValue || node.Kind == GraphqlNodeKind.BlockStringValue; }
    if expected == "Boolean" {
        if node.Kind != GraphqlNodeKind.EnumValue { return false; }
        let literal = graphql_ast_node_name(source, nodes, value);
        return literal == "true" || literal == "false";
    }
    if expected == "Float" { return node.Kind == GraphqlNodeKind.IntValue || node.Kind == GraphqlNodeKind.FloatValue; }
    if expected == "ID" { return node.Kind == GraphqlNodeKind.IntValue || node.Kind == GraphqlNodeKind.StringValue || node.Kind == GraphqlNodeKind.BlockStringValue; }
    if expected == "Int" && node.Kind == GraphqlNodeKind.IntValue {
        if node.Start < 0 || node.End < node.Start || node.End > source.len { return false; }
        let value_int, valid = parse_int(source[node.Start..node.End]);
        return valid && value_int >= -2147483648 && value_int <= 2147483647;
    }
    return false;
}

fn graphql_validate_route_arguments(
    source: const u8[:], nodes: const GraphqlNode[:], operation: i64, field_node: i64,
    fields: const StructField[:], models: const ModelSpec[:],
) -> bool {
    if field_node < 0 || field_node >= nodes.len { return false; }
    var argument = nodes[field_node].FirstChild;
    var visited = 0;
    while argument >= 0 && visited < nodes.len {
        if argument >= nodes.len { return false; }
        let argument_node = nodes[argument];
        if argument_node.Kind == GraphqlNodeKind.Argument {
            let name = graphql_ast_node_name(source, nodes, argument);
            var known = false;
            for field_index in fields.len {
                let field = fields[field_index];
                if !field_graphql_hidden(field) && LowerFirstLetter(field.Name) == name { known = true; break; }
            }
            if !known { return false; }
            var field_index = -1;
            for index in fields.len {
                if !field_graphql_hidden(fields[index]) && LowerFirstLetter(fields[index].Name) == name { field_index = index; break; }
            }
            let value_node = nodes[argument].FirstChild;
            if field_index < 0 || value_node < 0 ||
                !graphql_input_value_matches(
                    source, nodes, operation, value_node, fields[field_index], models, "", fields[field_index].IsArray, 0,
                ) { return false; }
            var previous = nodes[field_node].FirstChild;
            var previous_count = 0;
            while previous >= 0 && previous != argument && previous_count < nodes.len {
                if previous >= nodes.len { return false; }
                if nodes[previous].Kind == GraphqlNodeKind.Argument &&
                    graphql_ast_node_name(source, nodes, previous) == name { return false; }
                previous = nodes[previous].NextSibling;
                previous_count++;
            }
            if previous != argument { return false; }
        }
        argument = argument_node.NextSibling;
        visited++;
    }
    return argument == -1;
}

fn graphql_has_arguments(nodes: const GraphqlNode[:], field_node: i64) -> bool {
    return graphql_ast_child_kind(nodes, field_node, GraphqlNodeKind.Argument) >= 0;
}

recursive fn graphql_validate_object_selection(
    source: const u8[:], nodes: const GraphqlNode[:], document: i64, selection: i64,
    fields: const StructField[:], model_fields: bool, models: const ModelSpec[:], object_type: const u8[:], depth: i64,
) -> bool {
    if depth > 128 || selection < 0 || selection >= nodes.len || nodes[selection].Kind != GraphqlNodeKind.SelectionSet { return false; }
    var child = nodes[selection].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return false; }
        let node = nodes[child];
        if node.Kind == GraphqlNodeKind.Field {
            let name = graphql_ast_node_name(source, nodes, child);
            let nested = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.SelectionSet);
            if name == "__typename" {
                if nested >= 0 || graphql_has_arguments(nodes, child) { return false; }
            } else {
                let field_index = graphql_descriptor_field_index(source, nodes, child, fields, model_fields);
                if field_index < 0 || graphql_has_arguments(nodes, child) { return false; }
                let field = fields[field_index];
                let parent_model_name = if model_fields { object_type } else { "" };
                let model_index = graphql_model_index_for_field(field, models, parent_model_name);
                if model_index >= 0 {
                    if nested < 0 { return false; }
                    if !graphql_validate_object_selection(
                        source, nodes, document, nested, models[model_index].Fields, true, models,
                        models[model_index].Name, depth + 1,
                    ) { return false; }
                } else if nested >= 0 { return false; }
            }
        } else if node.Kind == GraphqlNodeKind.InlineFragment {
            let condition = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.NamedType);
            let nested = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.SelectionSet);
            if nested < 0 || !graphql_inline_type_matches(source, nodes, condition, object_type, true) { return false; }
            if !graphql_validate_object_selection(source, nodes, document, nested, fields, model_fields, models, object_type, depth + 1) { return false; }
        } else if node.Kind == GraphqlNodeKind.FragmentSpread {
            let fragment = graphql_find_fragment(source, nodes, document, graphql_ast_node_name(source, nodes, child));
            if fragment < 0 || !graphql_fragment_type_matches(source, nodes, fragment, object_type, true) { return false; }
            let nested = graphql_ast_child_kind(nodes, fragment, GraphqlNodeKind.SelectionSet);
            if nested < 0 || !graphql_validate_object_selection(source, nodes, document, nested, fields, model_fields, models, object_type, depth + 1) { return false; }
        } else { return false; }
        child = node.NextSibling;
        visited++;
    }
    return child == -1;
}

fn graphql_route_index(
    source: const u8[:], nodes: const GraphqlNode[:], field_node: i64,
    routes: const RouteSpec[:], operation: GraphqlOperationKind,
) -> i64 {
    let name = graphql_ast_node_name(source, nodes, field_node);
    for index in routes.len {
        let is_mutation = routes[index].Writes.len > 0;
        if routes[index].Name == name &&
            ((operation == GraphqlOperationKind.Mutation && is_mutation) ||
                (operation == GraphqlOperationKind.Query && !is_mutation)) { return index; }
    }
    return -1;
}

fn graphql_append_merged_validation_task(
    selections: i64[>..]&, starts: i64[>..]&, counts: i64[>..]&, context_kinds: i64[>..]&, context_indexes: i64[>..]&,
    nodes:      const GraphqlNode[:], field_nodes: const i64[:], context_kind: i64, context_index: i64,
) -> bool {
    if field_nodes.len == 0 { return false; }
    let start = selections.len;
    for field_node in field_nodes {
        let nested = graphql_ast_child_kind(nodes, field_node, GraphqlNodeKind.SelectionSet);
        if nested < 0 { return false; }
        selections.push(nested);
    }
    starts.push(start);
    counts.push(selections.len - start);
    context_kinds.push(context_kind);
    context_indexes.push(context_index);
    return true;
}

fn graphql_validate_merged_selection_tree(
    source: const u8[:], nodes: const GraphqlNode[:], selection: i64,
    config: GeneratorConfig, operation: GraphqlOperationKind, root_type: const u8[:],
) -> bool {
    if selection < 0 || selection >= nodes.len || nodes[selection].Kind != GraphqlNodeKind.SelectionSet { return false; }
    var pending_selections:      i64[>..] = [];
    var pending_starts:          i64[>..] = [];
    var pending_counts:          i64[>..] = [];
    var pending_context_kinds:   i64[>..] = [];
    var pending_context_indexes: i64[>..] = [];
    pending_selections.push(selection);
    pending_starts.push(0);
    pending_counts.push(1);
    pending_context_kinds.push(0);
    pending_context_indexes.push(0);

    var depth = 0;
    while pending_starts.len > 0 {
        if depth > 128 { return false; }
        var next_selections:      i64[>..] = [];
        var next_starts:          i64[>..] = [];
        var next_counts:          i64[>..] = [];
        var next_context_kinds:   i64[>..] = [];
        var next_context_indexes: i64[>..] = [];
        for task_index in pending_starts.len {
            let context_kind = pending_context_kinds[task_index];
            let context_index = pending_context_indexes[task_index];
            let object_type = if context_kind == 0 { root_type } else if context_kind == 1 {
                if context_index < 0 || context_index >= config.Routes.len { return false; }
                config.Routes[context_index].Name
            } else {
                if context_kind != 2 || context_index < 0 || context_index >= config.Models.len { return false; }
                config.Models[context_index].Name
            };
            let sanitize_model_name = context_kind == 2;
            let route_output_type = context_kind == 1;
            let start = pending_starts[task_index];
            let count = pending_counts[task_index];
            if start < 0 || count <= 0 || start + count > pending_selections.len { return false; }
            let task_selections = pending_selections[start..start + count];
            var conflicting_key = false;
            var group_valid = true;
            let visited = graphql_visit_static_selection_field_groups(
                source, nodes, 0, task_selections, object_type, sanitize_model_name, route_output_type, conflicting_key,
            ) { _, field_nodes =>
                if field_nodes.len == 0 {
                    group_valid = false;
                    false
                } else {
                    let field_node = field_nodes[0];
                    if field_node < 0 || field_node >= nodes.len || nodes[field_node].Kind != GraphqlNodeKind.Field {
                        group_valid = false;
                        false
                    } else if graphql_ast_node_name(source, nodes, field_node) == "__typename" {
                        true
                    } else if context_kind == 0 {
                        let route_index = graphql_route_index(source, nodes, field_node, config.Routes, operation);
                        if route_index < 0 {
                            group_valid = false;
                            false
                        } else {
                            graphql_append_merged_validation_task(
                                next_selections, next_starts, next_counts, next_context_kinds, next_context_indexes,
                                nodes, field_nodes, 1, route_index,
                            )
                        }
                    } else {
                        let fields = if context_kind == 1 { config.Routes[context_index].OutputFields } else { config.Models[context_index].Fields };
                        let field_index = graphql_descriptor_field_index(source, nodes, field_node, fields, sanitize_model_name);
                        if field_index < 0 {
                            group_valid = false;
                            false
                        } else {
                            let field = fields[field_index];
                            let parent_model_name = if context_kind == 2 { object_type } else { "" };
                            let model_index = graphql_model_index_for_field(field, config.Models, parent_model_name);
                            if model_index < 0 { true } else {
                                graphql_append_merged_validation_task(
                                    next_selections, next_starts, next_counts, next_context_kinds, next_context_indexes,
                                    nodes, field_nodes, 2, model_index,
                                )
                            }
                        }
                    }
                }
            };
            if !visited || !group_valid || conflicting_key { return false; }
        }
        pending_selections = copy(next_selections);
        pending_starts = copy(next_starts);
        pending_counts = copy(next_counts);
        pending_context_kinds = copy(next_context_kinds);
        pending_context_indexes = copy(next_context_indexes);
        depth++;
    }
    return true;
}

recursive fn graphql_validate_root_selection(
    source: const u8[:], nodes: const GraphqlNode[:], document: i64, operation_node: i64, selection: i64,
    config: GeneratorConfig, operation: GraphqlOperationKind, object_type: const u8[:], depth: i64,
) -> bool {
    if depth > 128 || selection < 0 || selection >= nodes.len || nodes[selection].Kind != GraphqlNodeKind.SelectionSet { return false; }
    var child = nodes[selection].FirstChild;
    var visited = 0;
    while child >= 0 && visited < nodes.len {
        if child >= nodes.len { return false; }
        let node = nodes[child];
        if node.Kind == GraphqlNodeKind.Field {
            let name = graphql_ast_node_name(source, nodes, child);
            let nested = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.SelectionSet);
            if name == "__typename" {
                if nested >= 0 || graphql_has_arguments(nodes, child) { return false; }
            } else {
                let route_index = graphql_route_index(source, nodes, child, config.Routes, operation);
                if route_index < 0 || nested < 0 ||
                    !graphql_validate_route_arguments(
                        source, nodes, operation_node, child, config.Routes[route_index].InputFields, config.Models,
                    ) { return false; }
                var result_type: u8[>..] = [];
                result_type.append(config.Routes[route_index].Name);
                result_type.append("Out");
                if !graphql_validate_object_selection(
                    source, nodes, document, nested, config.Routes[route_index].OutputFields, false,
                    config.Models, result_type, depth + 1,
                ) { return false; }
            }
        } else if node.Kind == GraphqlNodeKind.InlineFragment {
            let condition = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.NamedType);
            let nested = graphql_ast_child_kind(nodes, child, GraphqlNodeKind.SelectionSet);
            if nested < 0 || !graphql_inline_type_matches(source, nodes, condition, object_type, false) { return false; }
            if !graphql_validate_root_selection(source, nodes, document, operation_node, nested, config, operation, object_type, depth + 1) { return false; }
        } else if node.Kind == GraphqlNodeKind.FragmentSpread {
            let fragment = graphql_find_fragment(source, nodes, document, graphql_ast_node_name(source, nodes, child));
            if fragment < 0 || !graphql_fragment_type_matches(source, nodes, fragment, object_type, false) { return false; }
            let nested = graphql_ast_child_kind(nodes, fragment, GraphqlNodeKind.SelectionSet);
            if nested < 0 || !graphql_validate_root_selection(source, nodes, document, operation_node, nested, config, operation, object_type, depth + 1) { return false; }
        } else { return false; }
        child = node.NextSibling;
        visited++;
    }
    return child == -1;
}

// GraphqlValidateOperationFields checks root dispatch, known response fields,
// fragment type conditions, scalar/object selection shape, and compatible
// response-key groups at each known object level against W2's route and model
// descriptors. It validates built-in scalar/list literals and nested model
// input object literals, and checks variable definition types at their input
// locations. It does not coerce supplied variable values.
fn graphql_validate_operation_field_shapes(
    source: const u8[:], nodes: const GraphqlNode[:], operation_index: i64, config: GeneratorConfig,
) -> bool {
    if nodes.len == 0 || nodes[0].Kind != GraphqlNodeKind.Document ||
        operation_index < 0 || operation_index >= nodes.len || nodes[operation_index].Kind != GraphqlNodeKind.Operation { return false; }
    let operation = nodes[operation_index].Operation;
    if operation != GraphqlOperationKind.Query && operation != GraphqlOperationKind.Mutation { return false; }
    let selection = graphql_ast_child_kind(nodes, operation_index, GraphqlNodeKind.SelectionSet);
    if selection < 0 { return false; }
    let object_type = if operation == GraphqlOperationKind.Query { "Query" } else { "Mutation" };
    return graphql_validate_root_selection(source, nodes, 0, operation_index, selection, config, operation, object_type, 0) &&
        graphql_validate_merged_selection_tree(source, nodes, selection, config, operation, object_type);
}

fn GraphqlValidateOperationFields(
    source: const u8[:], nodes: const GraphqlNode[:], operation_index: i64, config: GeneratorConfig,
) -> bool {
    return graphql_validate_operation_field_shapes(source, nodes, operation_index, config) &&
        graphql_validate_operation_directives(source, nodes, operation_index, null);
}

// GraphqlValidateOperationFieldsWithVariables adds supplied JSON variable
// value checks to route-field validation. It accepts absent or null variables
// objects, ignores extra keys as the Go handler does, and validates built-in
// scalar/list and nested model input object values plus defaults. It does not
// return normalized or coerced argument values.
fn GraphqlValidateOperationFieldsWithVariables(
    source: const u8[:], nodes: const GraphqlNode[:], operation_index: i64,
    config: GeneratorConfig, variables: json::Node?,
) -> bool {
    var exact_variables: X::Any = X::Any { .. };
    return GraphqlValidateOperationFields(source, nodes, operation_index, config) &&
        graphql_validate_operation_variables(source, nodes, operation_index, variables, exact_variables, false, config.Models) &&
        graphql_validate_operation_directives(source, nodes, operation_index, variables);
}

// GraphqlDocumentSyntaxValid checks executable-document syntax only. It does
// not perform schema, variable, field, directive, or fragment validation.
fn GraphqlDocumentSyntaxValid(source: const u8[:]) -> bool {
    let _, ok = GraphqlParseDocument(source);
    return ok;
}

fn graphql_integer_type(field_type: const u8[:]) -> bool {
    return field_type == "int" || field_type == "int8" || field_type == "int16" ||
        field_type == "int32" || field_type == "int64" || field_type == "uint" ||
        field_type == "uint8" || field_type == "uint16" || field_type == "uint32" ||
        field_type == "uint64" || field_type == "byte" || field_type == "rune" ||
        field_type == "uintptr";
}

fn graphql_model_index_for_field(field: StructField, models: const ModelSpec[:], parent_model_name: const u8[:]) -> i64 {
    if field.IsMap { return -1; }
    let direct = FindModel(models, field.Type);
    if direct >= 0 { return direct; }
    var dot = -1;
    for index in parent_model_name.len {
        if parent_model_name[index] == '.' { dot = index; }
    }
    if dot < 0 { return -1; }
    var nested_name: u8[>..] = [];
    nested_name.append(parent_model_name[0..dot + 1]);
    nested_name.append(field.Type);
    return FindModel(models, nested_name);
}

fn graphql_type(field: StructField, models: const ModelSpec[:], parent_model_name: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    let model_index = graphql_model_index_for_field(field, models, parent_model_name);
    if field.IsMap { output.append("String"); }
    else if model_index >= 0 { output.append(GraphqlModelName(models[model_index].Name)); }
    else if field.Type == "string" { output.append("String"); }
    else if field.Type == "bool" { output.append("Boolean"); }
    else if field.Type == "float32" || field.Type == "float64" { output.append("Float"); }
    else if graphql_integer_type(field.Type) &&
        (ends_with(field.Name, "Id") || ends_with(field.Name, "By")) { output.append("ID"); }
    else if graphql_integer_type(field.Type) { output.append("Int"); }
    else { output.append("String"); }
    if field.IsArray {
        var wrapped: u8[>..] = [];
        wrapped.push('[');
        wrapped.append(output);
        wrapped.push(']');
        return wrapped;
    }
    if field.IsMap { return "String"; }
    return output;
}

fn graphql_model_has_input_fields(model: ModelSpec) -> bool {
    for field_index in model.Fields.len {
        let field = model.Fields[field_index];
        if !field_graphql_hidden(field) && field.Name != "Adapter" { return true; }
    }
    return false;
}

fn graphql_input_type(field: StructField, models: const ModelSpec[:], parent_model_name: const u8[:]) -> u8[>..] {
    let model_index = graphql_model_index_for_field(field, models, parent_model_name);
    var leaf: u8[>..] = [];
    if model_index >= 0 && graphql_model_has_input_fields(models[model_index]) {
        leaf.append(GraphqlModelName(models[model_index].Name));
        leaf.append("Input");
    } else {
        leaf.append(graphql_input_leaf_type(field));
    }
    if field.IsArray {
        var wrapped: u8[>..] = [];
        wrapped.push('[');
        wrapped.append(leaf);
        wrapped.push(']');
        return wrapped;
    }
    return leaf;
}

fn BuildGraphqlSDL(config: GeneratorConfig) -> u8[>..] {
    var output: u8[>..] = [];
    output.append("# Goose W2 emits GraphQL SDL; use the generated Go HTTP resolvers with your GraphQL executor.\n");
    var query_count = 0;
    var mutation_count = 0;
    for route_index in config.Routes.len {
        if config.Routes[route_index].Writes.len > 0 { mutation_count += 1; }
        else { query_count += 1; }
    }
    output.append("type Query {\n");
    if query_count == 0 { output.append("  _empty: Boolean\n"); }
    for route_index in config.Routes.len {
        let route = config.Routes[route_index];
        if route.Writes.len > 0 { continue; }
        output.append("  ");
        output.append(route.Name);
        output.push('(');
        var emitted_fields = 0;
        for field_index in route.InputFields.len {
            let field = route.InputFields[field_index];
            if field_graphql_hidden(field) { continue; }
            if emitted_fields > 0 { output.append(", "); }
            output.append(LowerFirstLetter(field.Name));
            output.append(": ");
            output.append(graphql_input_type(field, config.Models, ""));
            emitted_fields++;
        }
        output.append("): ");
        output.append(route.Name);
        output.append("Out!\n");
    }
    output.append("}\n");
    if mutation_count > 0 {
        output.append("\ntype Mutation {\n");
        for route_index in config.Routes.len {
            let route = config.Routes[route_index];
            if route.Writes.len == 0 { continue; }
            output.append("  ");
            output.append(route.Name);
            output.push('(');
            var emitted_fields = 0;
            for field_index in route.InputFields.len {
                let field = route.InputFields[field_index];
                if field_graphql_hidden(field) { continue; }
                if emitted_fields > 0 { output.append(", "); }
                output.append(LowerFirstLetter(field.Name));
                output.append(": ");
                output.append(graphql_input_type(field, config.Models, ""));
                emitted_fields++;
            }
            output.append("): ");
            output.append(route.Name);
            output.append("Out!\n");
        }
        output.append("}\n");
    }
    for route_index in config.Routes.len {
        let route = config.Routes[route_index];
        output.append("\ntype ");
        output.append(route.Name);
        output.append("Out {\n");
        for field_index in route.OutputFields.len {
            let field = route.OutputFields[field_index];
            if field_graphql_hidden(field) || LowerFirstLetter(field.Name) == "sessionToken" || output_field_seen(route.OutputFields, field_index) { continue; }
            output.append("  ");
            output.append(LowerFirstLetter(field.Name));
            output.append(": ");
            output.append(graphql_type(field, config.Models, ""));
            output.push('\n');
        }
        output.append("}\n");
    }
    for model_index in config.Models.len {
        let model = config.Models[model_index];
        output.append("\ntype ");
        output.append(GraphqlModelName(model.Name));
        output.append(" {\n");
        for field_index in model.Fields.len {
            let field = model.Fields[field_index];
            if field_graphql_hidden(field) || field.Name == "Adapter" { continue; }
            output.append("  ");
            output.append(LowerFirstLetter(field.Name));
            output.append(": ");
            output.append(graphql_type(field, config.Models, model.Name));
            output.push('\n');
        }
        output.append("}\n");
    }
    for model_index in config.Models.len {
        let model = config.Models[model_index];
        if !graphql_model_has_input_fields(model) { continue; }
        output.append("\ninput ");
        output.append(GraphqlModelName(model.Name));
        output.append("Input {\n");
        for field_index in model.Fields.len {
            let field = model.Fields[field_index];
            if field_graphql_hidden(field) || field.Name == "Adapter" { continue; }
            output.append("  ");
            output.append(LowerFirstLetter(field.Name));
            output.append(": ");
            output.append(graphql_input_type(field, config.Models, model.Name));
            output.push('\n');
        }
        output.append("}\n");
    }
    return output;
}

fn GenerateGooseHttpAndCli(config: GeneratorConfig, web_path: const u8[:], cli_path: const u8[:]) -> bool {
    return write_file(web_path, BuildWebRoutes(config)) && write_file(cli_path, BuildCliArgs(config));
}

fn GenerateApiDocs(config: GeneratorConfig, path: const u8[:]) -> bool {
    return write_file(path, BuildApiDocs(config));
}

fn GenerateGraphqlSDL(config: GeneratorConfig, path: const u8[:]) -> bool {
    return write_file(path, BuildGraphqlSDL(config));
}
