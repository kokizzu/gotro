import std;
import dictionary;

namespace Z;

// Render expands #{key} markers from a typed string dictionary. A missing
// value leaves the trimmed key text in the output, matching Gotro's renderer.
fn Render(template: u8[:], values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    var result: u8[>..] = [];
    var offset = 0;
    while offset < template.len {
        let marker = find(template[offset..], "#{");
        if marker < 0 {
            result.append(template[offset..]);
            break;
        }
        let marker_start = offset + marker;
        let key_start = marker_start + 2;
        result.append(template[offset..marker_start]);
        let search_end = min(template.len, key_start + 32);
        let closing = find(template[key_start..search_end], "}");
        if closing < 0 {
            result.push(template[marker_start]);
            offset = marker_start + 1;
            continue;
        }
        let key = trim(template[key_start..key_start + closing]);
        let value = values.get(key);
        if value { result.append(value); }
        else { result.append(key); }
        offset = key_start + closing + 1;
    }
    return result;
}

fn Str(template: u8[:], values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    return Render(template, values);
}
