import A from "../../A";
import base64;
import F from "../../F";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import L from "../../L";
import T from "../../T";
import W2Mail from ".";

fn port_from_env(name: const u8[:]) -> i64 {
    var value: u8[>..] = [];
    assert(env(name, value));
    let port, ok = parse_int(value);
    assert(ok && port > 0 && port < 65536);
    return port;
}

fn main() {
    let smtp_port = port_from_env("GOTRO_W2_MAIL_PORT");
    let mismatch_port = port_from_env("GOTRO_W2_MAIL_MISMATCH_PORT");
    var ca_path: u8[>..] = [];
    assert(env("GOTRO_W2_MAIL_CA_PATH", ca_path));
    let ca_pem = L::ReadFile(ca_path);
    assert(ca_pem.len > 0);
    var mismatch_ca_path: u8[>..] = [];
    assert(env("GOTRO_W2_MAIL_MISMATCH_CA_PATH", mismatch_ca_path));
    let mismatch_ca_pem = L::ReadFile(mismatch_ca_path);
    assert(mismatch_ca_pem.len > 0);
    var attachment_path: u8[>..] = [];
    assert(env("GOTRO_W2_MAIL_ATTACHMENT_PATH", attachment_path));

    var config = W2Mail::NewMailer("sender@example.test", "fixture-password", "localhost", smtp_port);
    config.TrustedCAPEM = ca_pem;
    config.TimeoutMs = 5000;
    var bcc = A::NewStringList();
    A::StringListPush(bcc, "hidden@example.test");
    var files = A::NewStringList();
    A::StringListPush(files, attachment_path);
    let send_error = W2Mail::SendSyncAttachBCC(config, bcc, "SMTP integration", "<p>hello mail peer</p>", files);
    assert(send_error.len == 0);

    var mismatch = W2Mail::NewMailer("sender@example.test", "fixture-password", "localhost", mismatch_port);
    mismatch.TrustedCAPEM = mismatch_ca_pem;
    mismatch.TimeoutMs = 5000;
    let mismatch_error = W2Mail::SendSyncBCC(mismatch, bcc, "bad certificate", "<p>must not send</p>");
    assert(mismatch_error.len > 0);

    print("Gotro Goose SMTP STARTTLS integration: ok");
}
