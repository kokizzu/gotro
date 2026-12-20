import std;
import tls from "SorinS/tlsgoose@v0.9.5";
import entropy from "SorinS/entropygoose@v0.9.5";
import bignum from "SorinS/bigmongoose@v0.9.5";
import asn1 from "SorinS/asn1goose@v0.9.5";
import x509 from "SorinS/x509goose@v0.9.5";
import tls.handshake;
import tls.record;
import x509.pool;

namespace PgTls;

// Config holds one PostgreSQL TLS client configuration. It offers TLS 1.3 and
// TLS 1.2, allowing the server to select TLS 1.2 when it has no TLS 1.3 support.
struct Config {
    value: tls::ClientConfig,
}

// Conn holds one TLS connection's handshake and record state.
struct Conn {
    value:       tls::Conn,
    start_bytes: u8[16384] = [0; 16384],
    start_len:   i64       = 0,
}

// client_config trusts the system roots unless ca_path names a PEM or DER
// certificate file. TLS always verifies the peer certificate and host.
fn client_config(host: const u8[:], ca_path: const u8[:]) -> Config, bool, u8[>..] {
    if ca_path.len > 0 {
        let roots = x509::new_pool();
        let added = x509::pool_add_file(roots, ca_path);
        if added <= 0 {
            return Config { .. }, false, str("PostgreSQL TLS CA file contains no readable certificates: ", ca_path);
        }
        return Config { value: tls::client_config_pool(host, roots) }, true, [];
    }
    let roots, ok = x509::system_roots();
    if !ok { return Config { .. }, false, "PostgreSQL TLS system roots could not be loaded"; }
    return Config { value: tls::client_config_pool(host, roots) }, true, [];
}

fn client(config: const Config&) -> Conn {
    return Conn { value: tls::client(config.value) };
}

fn start(config: const Config&, conn: Conn&) -> bool {
    var out: u8[>..] = [];
    tls::client_start(conn.value, config.value, out);
    if conn.value.state != tls::ST_WAIT_SH { return false; }
    if out.len == 0 || out.len > conn.start_bytes.len { return false; }
    for i in out.len { conn.start_bytes[i] = out[i]; }
    conn.start_len = out.len;
    return true;
}

fn start_bytes(conn: const Conn&) -> const u8[:] { return conn.start_bytes[..conn.start_len]; }

fn feed(config: const Config&, conn: Conn&, input: const u8[:], out: u8[>..]&, app: u8[>..]&) -> bool {
    return tls::client_feed(conn.value, config.value, input, out, app) == 0;
}

fn connected(conn: const Conn&) -> bool { return tls::connected(conn.value); }
fn verified(conn: const Conn&) -> bool { return tls::peer_verified(conn.value); }
fn alert(conn: const Conn&) -> u8 { return conn.value.alert; }
fn send(conn: Conn&, bytes: const u8[:], out: u8[>..]&) -> bool { return tls::send(conn.value, bytes, out); }
fn close(conn: Conn&, out: u8[>..]&) { tls::close(conn.value, out); }
