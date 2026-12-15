namespace W2HttpGzip;

// Decode expands one or more concatenated gzip members into output. The caller
// sets max_output to bound the decoded response body. Status 1 means success,
// -2 means the decoded body exceeded that limit, and 0 means invalid gzip or
// that the system zlib runtime could not be loaded.
extern fn gotro_http_gzip_available() -> i32;
extern fn gotro_http_gzip_decode(input: const u8[:], max_output: i64, output: u8[>..]&) -> i32;

fn Available() -> bool { return gotro_http_gzip_available() == 1; }

fn Decode(input: const u8[:], max_output: i64, output: u8[>..]&) -> i32 {
    output.clear();
    let result = gotro_http_gzip_decode(input, max_output, output);
    if result != 1 { output.clear(); }
    return result;
}
