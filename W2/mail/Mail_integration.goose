import A from "../../A";
import base64;
import F from "../../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import L from "../../L";
import S from "../../S";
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
    let cram_port = port_from_env("GOTRO_W2_MAIL_CRAM_PORT");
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
    var audio_path: u8[>..] = [];
    assert(env("GOTRO_W2_MAIL_AUDIO_PATH", audio_path));
    var json_path: u8[>..] = [];
    assert(env("GOTRO_W2_MAIL_JSON_PATH", json_path));
    var zip_path: u8[>..] = [];
    assert(env("GOTRO_W2_MAIL_ZIP_PATH", zip_path));
    var missing_attachment_path: u8[>..] = [];
    assert(env("GOTRO_W2_MAIL_MISSING_ATTACHMENT_PATH", missing_attachment_path));

    var config = W2Mail::NewMailer("sender@example.test", "fixture-password", "localhost", smtp_port);
    config.TrustedCAPEM = ca_pem;
    config.TimeoutMs = 5000;
    var bcc = A::NewStringList();
    A::StringListPush(bcc, "hidden@example.test");
    var message = W2Mail::Message { .. };
    message.From = W2Mail::From(config);
    message.Subject = "SMTP integration";
    message.Text = "plain body";
    message.HTML = str("<p>hello mail peer</p><br/>\n<br/>\n--<br/>\nSincerely,<br/>\nAutomated Software<br/>\n", message.From);
    A::StringListPush(message.To, message.From);
    message.Bcc = copy(bcc);
    let attachment_content = L::ReadFile(attachment_path);
    assert(W2Mail::AddAttachment(message, "note.txt", "text/plain", attachment_content));
    assert(W2Mail::AddAttachmentHeader(message, 0, "X-Part-Trace", "smtp-first"));
    assert(W2Mail::AddAttachmentHeader(message, 0, "x-part-trace", "smtp-second"));
    assert(W2Mail::AddAttachmentHeader(message, 0, "Content-Disposition", "attachment; filename=\"custom-note.txt\""));
    assert(W2Mail::AddAttachmentHeader(message, 0, "Content-ID", "<note@custom.test>"));
    assert(W2Mail::AddAttachmentHeader(message, 0, "Content-Type", "application/custom"));
    assert(W2Mail::AddInlineAttachment(message, "pixel.png", "image/png", "pixel@example.test", "inline-data"));
    assert(W2Mail::AddHeader(message, "X-Gotro-Trace", "header-integration"));
    let send_error = W2Mail::SendMessage(config, message);
    assert(send_error.len == 0);

    var raw_message = W2Mail::Message { .. };
    raw_message.Subject = "SMTP default From";
    raw_message.Text = "raw body";
    A::StringListPush(raw_message.To, "raw-recipient@example.test");
    assert(raw_message.From.len == 0);
    let raw_send_error = W2Mail::SendRaw(config, raw_message);
    assert(raw_send_error.len == 0);
    assert(raw_message.From == config.Username);

    var cram_config = W2Mail::NewMailer("sender@example.test", "fixture-password", "localhost", cram_port);
    cram_config.TrustedCAPEM = ca_pem;
    cram_config.TimeoutMs = 5000;
    var cram_message = W2Mail::Message { .. };
    cram_message.From = "sender@example.test";
    A::StringListPush(cram_message.To, "recipient@example.test");
    cram_message.Subject = "CRAM-MD5 integration";
    cram_message.HTML = "<p>CRAM-MD5 body</p>";
    let cram_send_error = W2Mail::SendRaw(cram_config, cram_message);
    assert(cram_send_error.len == 0);

    var typed_files = A::NewStringList();
    A::StringListPush(typed_files, audio_path);
    A::StringListPush(typed_files, json_path);
    A::StringListPush(typed_files, zip_path);
    let typed_attachment_error = W2Mail::SendSyncAttachBCC(config, bcc, "Automatic attachment MIME types", "<p>typed files</p>", typed_files);
    assert(typed_attachment_error.len == 0);

    var missing_files = A::NewStringList();
    A::StringListPush(missing_files, missing_attachment_path);
    let missing_attachment_error = W2Mail::SendSyncAttachBCC(config, bcc, "Missing attachment", "<p>body still sent</p>", missing_files);
    assert(missing_attachment_error.len == 0);

    var async_bcc = A::NewStringList();
    A::StringListPush(async_bcc, "hidden@example.test");
    var async_subject: u8[>..] = "Background BCC";
    var async_html:    u8[>..] = "<p>background BCC</p>";
    let async_thread = W2Mail::SendBCC(config, async_bcc, async_subject, async_html);
    A::StringListClear(async_bcc);
    async_subject = "mutated subject";
    async_html = "mutated body";
    thread_wait(async_thread);

    let attach_thread = W2Mail::SendAttachBCC(config, bcc, "Background BCC attachments", "<p>background attachments</p>", typed_files);
    A::StringListClear(typed_files);
    thread_wait(attach_thread);

    var mismatch = W2Mail::NewMailer("sender@example.test", "fixture-password", "localhost", mismatch_port);
    mismatch.TrustedCAPEM = mismatch_ca_pem;
    mismatch.TimeoutMs = 5000;
    let mismatch_error = W2Mail::SendSyncBCC(mismatch, bcc, "bad certificate", "<p>must not send</p>");
    assert(mismatch_error.len > 0);

    print("Gotro Goose SMTP STARTTLS integration: ok");
}
