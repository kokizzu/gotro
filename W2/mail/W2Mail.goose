import A from "../../A";
import base64;
import .CRAM;
import L from "../../L";
import S from "../../S";
import T from "../../T";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";

namespace W2Mail;

const DefaultPort:       i64 = 587;
const DefaultTimeoutMs:  i64 = 10000;
const MaxSMTPLineBytes:  i64 = 8192;
const MaxSMTPReplyLines: i64 = 100;

// HeaderField borrows its fields from the caller; keep them alive through
// BuildMessage or SendMessage.
struct HeaderField {
    Name:  const u8[:],
    Value: const u8[:],
}

// Attachment borrows its fields from the caller; keep them alive through
// BuildMessage or SendMessage. AddAttachmentHeader also borrows header strings.
struct Attachment {
    Filename:    const u8[:],
    ContentType: const u8[:],
    Content:     const u8[:],
    ContentID:   const u8[:] = "",
    Inline:      bool        = false,
}

struct AttachmentHeaderField {
    AttachmentIndex: i64,
    Name:            const u8[:],
    Value:           const u8[:],
}

// Message keeps the envelope recipients separate from visible mail headers.
// Bcc recipients are sent in RCPT TO but never written into the MIME message.
root struct Message {
    From:              u8[>..]                    = [],
    Sender:            u8[>..]                    = [],
    Subject:           u8[>..]                    = [],
    Text:              u8[>..]                    = [],
    HTML:              u8[>..]                    = [],
    To:                A::StringList              = A::StringList { count: 0, data: [] },
    Cc:                A::StringList              = A::StringList { count: 0, data: [] },
    Bcc:               A::StringList              = A::StringList { count: 0, data: [] },
    ReplyTo:           A::StringList              = A::StringList { count: 0, data: [] },
    Headers:           HeaderField[>..]           = [],
    Attachments:       Attachment[>..]            = [],
    AttachmentHeaders: AttachmentHeaderField[>..] = [],
    AttachmentStorage: u8[>..]                    = [],
}

// SMTPConfig contains caller-owned connection settings. RequireStartTLS is
// enabled by NewMailer; callers that intentionally use a local plaintext test
// peer can explicitly disable it. Authenticated non-loopback connections are
// always refused unless TLS is active.
struct SMTPConfig {
    Name:            const u8[:] = "",
    Username:        const u8[:] = "",
    Password:        const u8[:] = "",
    Hostname:        const u8[:] = "",
    Port:            i64         = DefaultPort,
    TimeoutMs:       i64         = DefaultTimeoutMs,
    RequireStartTLS: bool        = true,
    TrustedCAPEM:    const u8[:] = "",
}

struct SMTPBackgroundSendJob {
    Port:            i64,
    TimeoutMs:       i64,
    RequireStartTLS: bool,
    WithAttachments: bool,
    Data:            u8[>..],
}

root struct SMTPTransport {
    Socket:     http::Socket,
    TLSContext: tls::Context,
    TLSConn:    tls::Conn,
    TimeoutMs:  i64,
    TLSActive:  bool,
    Pending:    u8[>..] = [],
}

fn NewMailer(user: const u8[:], pass: const u8[:], host: const u8[:], port: i64) -> SMTPConfig {
    return SMTPConfig {
        Name:     "",
        Username: user,
        Password: pass,
        Hostname: host,
        Port:     port,
        ..
    };
}

fn Address(config: const SMTPConfig&) -> u8[>..] {
    var address: u8[>..] = [];
    address.append(config.Hostname);
    address.push(':');
    format_int(address, config.Port);
    return address;
}

// From matches Go's SmtpConfig.From, including the empty-name leading space.
fn From(config: const SMTPConfig&) -> u8[>..] {
    return str(config.Name, " <", config.Username, ">");
}

fn AddAttachment(message: Message&, filename: const u8[:], content_type: const u8[:], content: const u8[:]) -> bool {
    if filename.len == 0 || !mail_header_safe(filename) || !mail_header_safe(content_type) { return false; }
    message.Attachments.push(Attachment {
        Filename:    filename,
        ContentType: if content_type.len == 0 { "application/octet-stream" } else { content_type },
        Content:     content,
    });
    return true;
}

// AddInlineAttachment adds an HTML-related MIME attachment. content_id is the
// bare ID used in a matching cid: URL; an empty ID falls back to the filename.
fn AddInlineAttachment(
    message: Message&, filename: const u8[:], content_type: const u8[:], content_id: const u8[:], content: const u8[:],
) -> bool {
    if filename.len == 0 || !mail_header_safe(filename) || !mail_header_safe(content_type) { return false; }
    var resolved_id = content_id;
    if resolved_id.len == 0 { resolved_id = filename; }
    if !mail_content_id_safe(resolved_id) { return false; }
    message.Attachments.push(Attachment {
        Filename:    filename,
        ContentType: if content_type.len == 0 { "application/octet-stream" } else { content_type },
        Content:     content,
        ContentID:   resolved_id,
        Inline:      true,
    });
    return true;
}

// AddAttachmentHeader appends one custom MIME header to a zero-based attachment.
fn AddAttachmentHeader(message: Message&, attachment_index: i64, name: const u8[:], value: const u8[:]) -> bool {
    if attachment_index < 0 || attachment_index >= message.Attachments.len
        || !mail_header_name_safe(name) || !mail_header_safe(value) { return false; }
    message.AttachmentHeaders.push(AttachmentHeaderField { AttachmentIndex: attachment_index, Name: name, Value: value });
    return true;
}

// AddHeader appends one MIME header. Repeated names are allowed; standard
// message fields override their generated defaults. Bcc and body MIME fields
// are reserved. Header injection is rejected.
fn AddHeader(message: Message&, name: const u8[:], value: const u8[:]) -> bool {
    if !mail_header_name_safe(name) || !mail_header_safe(value) || mail_header_is_reserved(name) { return false; }
    message.Headers.push(HeaderField { Name: name, Value: value });
    return true;
}

// BuildMessage creates a MIME message with base64 transfer encoding. It
// supports text, HTML multipart alternatives, and ordinary or inline attachments.
// Envelope-only Bcc values are deliberately omitted from the headers.
fn BuildMessage(message: const Message&) -> u8[>..], bool {
    if message.From.len == 0 || !mail_header_safe(message.From) || !mail_message_has_recipients(message) { return [], false; }
    let _, from_ok = mail_envelope_address(message.From);
    if !from_ok || (!mail_has_custom_header(message, "Subject") && !mail_header_safe(message.Subject)) { return [], false; }
    if message.Sender.len > 0 {
        let _, sender_ok = mail_envelope_address(message.Sender);
        if !sender_ok { return [], false; }
    }
    if !mail_validate_recipients(message.To) || !mail_validate_recipients(message.Cc)
        || !mail_validate_recipients(message.Bcc) || !mail_validate_recipients(message.ReplyTo) { return [], false; }
    for attachment in message.Attachments {
        if attachment.Filename.len == 0 || !mail_header_safe(attachment.Filename)
            || !mail_header_safe(attachment.ContentType) { return [], false; }
        if attachment.ContentID.len > 0 && !mail_content_id_safe(attachment.ContentID) { return [], false; }
        if attachment.Inline && attachment.ContentID.len == 0 && !mail_content_id_safe(attachment.Filename) { return [], false; }
    }
    for header in message.AttachmentHeaders {
        if header.AttachmentIndex < 0 || header.AttachmentIndex >= message.Attachments.len
            || !mail_header_name_safe(header.Name) || !mail_header_safe(header.Value) { return [], false; }
    }
    for header in message.Headers {
        if !mail_header_name_safe(header.Name) || !mail_header_safe(header.Value) || mail_header_is_reserved(header.Name) {
            return [], false;
        }
    }

    var output: u8[>..] = [];
    if !mail_append_custom_named_headers(output, message, "From") {
        output.append("From: ");
        mail_append_header_address(output, message.From);
        output.append("\r\n");
    }
    if !mail_append_custom_named_headers(output, message, "To") && A::StringListLen(message.To) > 0 {
        output.append("To: ");
        mail_append_list(output, message.To);
        output.append("\r\n");
    }
    if !mail_append_custom_named_headers(output, message, "Cc") && A::StringListLen(message.Cc) > 0 {
        output.append("Cc: ");
        mail_append_list(output, message.Cc);
        output.append("\r\n");
    }
    if !mail_append_custom_named_headers(output, message, "Reply-To") && A::StringListLen(message.ReplyTo) > 0 {
        output.append("Reply-To: ");
        mail_append_list(output, message.ReplyTo);
        output.append("\r\n");
    }
    if !mail_append_custom_named_headers(output, message, "Subject") && message.Subject.len > 0 {
        output.append("Subject: ");
        mail_append_header_text(output, message.Subject);
        output.append("\r\n");
    }
    if !mail_append_custom_named_headers(output, message, "MIME-Version") { output.append("MIME-Version: 1.0\r\n"); }
    if !mail_append_custom_named_headers(output, message, "Date") { mail_append_date(output); }
    if !mail_append_custom_named_headers(output, message, "Message-ID") {
        var message_id: u8[>..] = [];
        format_uint(message_id, random_seed());
        output.append("Message-ID: <");
        output.append(message_id);
        output.append("@gotro.local>\r\n");
    }
    if !mail_append_custom_named_headers(output, message, "X-Mailer") { output.append("X-Mailer: Gotro Goose W2Mail\r\n"); }
    for header in message.Headers {
        if !mail_header_is_generated(header.Name) {
            output.append(header.Name);
            output.append(": ");
            output.append(header.Value);
            output.append("\r\n");
        }
    }

    let has_text = message.Text.len > 0;
    let has_html = message.HTML.len > 0;
    let has_inline_attachments = mail_message_has_inline_attachments(message);
    let has_regular_attachments = mail_message_has_regular_attachments(message);
    if has_inline_attachments && !has_html { return [], false; }
    if has_regular_attachments {
        let mixed = mail_boundary("mixed");
        output.append("Content-Type: multipart/mixed; boundary=\"");
        output.append(mixed);
        output.append("\"\r\n\r\n");
        if has_text && has_html {
            let alternative = mail_boundary("alternative");
            output.append("--");
            output.append(mixed);
            output.append("\r\nContent-Type: multipart/alternative; boundary=\"");
            output.append(alternative);
            output.append("\"\r\n\r\n");
            if has_inline_attachments {
                mail_append_alternative_related(output, alternative, message.Text, message.HTML, message.Attachments, message.AttachmentHeaders);
            } else {
                mail_append_alternative(output, alternative, message.Text, message.HTML);
            }
        } else if has_inline_attachments {
            let related = mail_boundary("related");
            output.append("--");
            output.append(mixed);
            output.append("\r\nContent-Type: multipart/related; boundary=\"");
            output.append(related);
            output.append("\"\r\n\r\n");
            mail_append_related_body(output, related, message.HTML, message.Attachments, message.AttachmentHeaders);
        } else if has_text {
            mail_append_part(output, mixed, "text/plain; charset=UTF-8", message.Text);
        } else if has_html {
            mail_append_part(output, mixed, "text/html; charset=UTF-8", message.HTML);
        }
        for attachment_index in message.Attachments.len {
            let attachment = message.Attachments[attachment_index];
            if !attachment.Inline { mail_append_attachment(output, mixed, attachment, message.AttachmentHeaders, attachment_index); }
        }
        output.append("--");
        output.append(mixed);
        output.append("--\r\n");
    } else if has_text && has_html {
        let alternative = mail_boundary("alternative");
        output.append("Content-Type: multipart/alternative; boundary=\"");
        output.append(alternative);
        output.append("\"\r\n\r\n");
        if has_inline_attachments {
            mail_append_alternative_related(output, alternative, message.Text, message.HTML, message.Attachments, message.AttachmentHeaders);
        } else {
            mail_append_alternative(output, alternative, message.Text, message.HTML);
        }
    } else if has_inline_attachments {
        let related = mail_boundary("related");
        output.append("Content-Type: multipart/related; boundary=\"");
        output.append(related);
        output.append("\"\r\n\r\n");
        mail_append_related_body(output, related, message.HTML, message.Attachments, message.AttachmentHeaders);
    } else if has_html {
        output.append("Content-Type: text/html; charset=UTF-8\r\n");
        output.append("Content-Transfer-Encoding: base64\r\n\r\n");
        mail_append_base64(output, message.HTML);
    } else {
        output.append("Content-Type: text/plain; charset=UTF-8\r\n");
        output.append("Content-Transfer-Encoding: base64\r\n\r\n");
        mail_append_base64(output, message.Text);
    }
    return output, true;
}

fn mail_message_has_recipients(message: const Message&) -> bool {
    return A::StringListLen(message.To) + A::StringListLen(message.Cc) + A::StringListLen(message.Bcc) > 0;
}

fn mail_message_has_inline_attachments(message: const Message&) -> bool {
    for attachment in message.Attachments {
        if attachment.Inline { return true; }
    }
    return false;
}

fn mail_message_has_regular_attachments(message: const Message&) -> bool {
    for attachment in message.Attachments {
        if !attachment.Inline { return true; }
    }
    return false;
}

fn mail_validate_recipients(values: const A::StringList&) -> bool {
    for index in A::StringListLen(values) {
        let _, ok = mail_envelope_address(A::StringListAt(values, index));
        if !ok { return false; }
    }
    return true;
}

fn mail_envelope_address(value: const u8[:]) -> u8[>..], bool {
    if !mail_header_safe(value) || find(value, ",") >= 0 { return [], false; }
    var address = value;
    let open = find(value, "<");
    if open >= 0 {
        let close_relative = find(value[open + 1..], ">");
        if close_relative < 0 { return [], false; }
        let close = open + 1 + close_relative;
        if find(value[close + 1..], "<") >= 0 || find(value[close + 1..], ">") >= 0 { return [], false; }
        address = value[open + 1..close];
    } else if find(value, "<") >= 0 || find(value, ">") >= 0 {
        return [], false;
    }
    let at = find(address, "@");
    if at <= 0 || at >= address.len - 1 { return [], false; }
    for byte in address {
        if byte <= 32 || byte == 127 || byte == '<' || byte == '>' || byte == ',' || byte == ';' { return [], false; }
    }
    return str(address), true;
}

fn mail_header_safe(value: const u8[:]) -> bool {
    for byte in value {
        if (byte < 32 && byte != '\t') || byte == 127 { return false; }
    }
    return true;
}

fn mail_content_id_safe(value: const u8[:]) -> bool {
    if value.len == 0 { return false; }
    for byte in value {
        if byte <= 32 || byte == 127 || byte == '<' || byte == '>' { return false; }
    }
    return true;
}

fn mail_header_name_safe(value: const u8[:]) -> bool {
    if value.len == 0 { return false; }
    for byte in value {
        if (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || (byte >= '0' && byte <= '9') {
            continue;
        }
        if byte == 33 || byte == 35 || byte == 36 || byte == 37 || byte == 38 || byte == 39
            || byte == 42 || byte == 43 || byte == 45 || byte == 46 || byte == 94 || byte == 95
            || byte == 96 || byte == 124 || byte == 126 { continue; }
        return false;
    }
    return true;
}

fn mail_header_is_reserved(name: const u8[:]) -> bool {
    return S::EqualsIgnoreCase(name, "bcc")
        || S::EqualsIgnoreCase(name, "content-transfer-encoding") || S::EqualsIgnoreCase(name, "content-type");
}

fn mail_header_is_generated(name: const u8[:]) -> bool {
    return S::EqualsIgnoreCase(name, "cc") || S::EqualsIgnoreCase(name, "date") || S::EqualsIgnoreCase(name, "from")
        || S::EqualsIgnoreCase(name, "message-id") || S::EqualsIgnoreCase(name, "mime-version")
        || S::EqualsIgnoreCase(name, "reply-to") || S::EqualsIgnoreCase(name, "subject")
        || S::EqualsIgnoreCase(name, "to") || S::EqualsIgnoreCase(name, "x-mailer");
}

fn mail_has_custom_header(message: const Message&, name: const u8[:]) -> bool {
    for header in message.Headers {
        if S::EqualsIgnoreCase(header.Name, name) { return true; }
    }
    return false;
}

fn mail_append_custom_named_headers(output: u8[>..]&, message: const Message&, name: const u8[:]) -> bool {
    var found = false;
    for header in message.Headers {
        if S::EqualsIgnoreCase(header.Name, name) {
            output.append(name);
            output.append(": ");
            output.append(header.Value);
            output.append("\r\n");
            found = true;
        }
    }
    return found;
}

fn mail_append_list(output: u8[>..]&, values: const A::StringList&) {
    for index in A::StringListLen(values) {
        if index > 0 { output.append(", "); }
        mail_append_header_address(output, A::StringListAt(values, index));
    }
}

fn mail_append_header_address(output: u8[>..]&, value: const u8[:]) {
    let open = find(value, "<");
    if open < 0 {
        output.append(value);
        return;
    }
    var name_end = open;
    while name_end > 0 && value[name_end - 1] == ' ' { name_end--; }
    if name_end > 0 {
        mail_append_header_text(output, value[..name_end]);
        output.push(' ');
    }
    output.append(value[open..]);
}

fn mail_append_date(output: u8[>..]&) {
    let timestamp = T::ToDateTimeStr(T::Epoch());
    let month, ok = parse_int(timestamp[5..7]);
    if !ok || month < 1 || month > 12 { return; }
    output.append("Date: ");
    output.append(timestamp[8..10]);
    output.push(' ');
    if month == 1 { output.append("Jan"); }
    else if month == 2 { output.append("Feb"); }
    else if month == 3 { output.append("Mar"); }
    else if month == 4 { output.append("Apr"); }
    else if month == 5 { output.append("May"); }
    else if month == 6 { output.append("Jun"); }
    else if month == 7 { output.append("Jul"); }
    else if month == 8 { output.append("Aug"); }
    else if month == 9 { output.append("Sep"); }
    else if month == 10 { output.append("Oct"); }
    else if month == 11 { output.append("Nov"); }
    else { output.append("Dec"); }
    output.push(' ');
    output.append(timestamp[..4]);
    output.push(' ');
    output.append(timestamp[11..]);
    output.append(" +0000\r\n");
}

fn mail_append_header_text(output: u8[>..]&, value: const u8[:]) {
    var needs_encoding = false;
    for byte in value { if byte >= 128 { needs_encoding = true; break; } }
    if !needs_encoding {
        output.append(value);
        return;
    }
    var encoded: u8[>..] = [];
    base64::encode(encoded, value);
    output.append("=?UTF-8?B?");
    output.append(encoded);
    output.append("?=");
}

fn mail_boundary(label: const u8[:]) -> u8[>..] {
    var boundary: u8[>..] = "gotro-goose-";
    boundary.append(label);
    boundary.push('-');
    format_uint(boundary, random_seed());
    return boundary;
}

fn mail_append_alternative(output: u8[>..]&, boundary: const u8[:], text_body: const u8[:], html_body: const u8[:]) {
    mail_append_part(output, boundary, "text/plain; charset=UTF-8", text_body);
    mail_append_part(output, boundary, "text/html; charset=UTF-8", html_body);
    output.append("--");
    output.append(boundary);
    output.append("--\r\n");
}

fn mail_append_alternative_related(
    output:      u8[>..]&, boundary: const u8[:], text_body: const u8[:], html_body: const u8[:],
    attachments: const Attachment[>..]&, attachment_headers: const AttachmentHeaderField[>..]&,
) {
    mail_append_part(output, boundary, "text/plain; charset=UTF-8", text_body);
    let related = mail_boundary("related");
    output.append("--");
    output.append(boundary);
    output.append("\r\nContent-Type: multipart/related; boundary=\"");
    output.append(related);
    output.append("\"\r\n\r\n");
    mail_append_related_body(output, related, html_body, attachments, attachment_headers);
    output.append("--");
    output.append(boundary);
    output.append("--\r\n");
}

fn mail_append_related_body(
    output: u8[>..]&, boundary: const u8[:], html_body: const u8[:], attachments: const Attachment[>..]&, attachment_headers: const AttachmentHeaderField[>..]&,
) {
    mail_append_part(output, boundary, "text/html; charset=UTF-8", html_body);
    for attachment_index in attachments.len {
        let attachment = attachments[attachment_index];
        if attachment.Inline { mail_append_attachment(output, boundary, attachment, attachment_headers, attachment_index); }
    }
    output.append("--");
    output.append(boundary);
    output.append("--\r\n");
}

fn mail_append_part(output: u8[>..]&, boundary: const u8[:], content_type: const u8[:], content: const u8[:]) {
    output.append("--");
    output.append(boundary);
    output.append("\r\nContent-Type: ");
    output.append(content_type);
    output.append("\r\nContent-Transfer-Encoding: base64\r\n\r\n");
    mail_append_base64(output, content);
}

fn mail_append_attachment(
    output:             u8[>..]&, boundary: const u8[:], attachment: const Attachment&,
    attachment_headers: const AttachmentHeaderField[>..]&, attachment_index: i64,
) {
    output.append("--");
    output.append(boundary);
    output.append("\r\nContent-Type: ");
    if attachment.ContentType.len > 0 { output.append(attachment.ContentType); }
    else { output.append("application/octet-stream"); }
    output.append("\r\n");
    if !mail_append_attachment_custom_named_headers(output, attachment_headers, attachment_index, "Content-Disposition") {
        output.append("Content-Disposition: ");
        if attachment.Inline { output.append("inline; filename=\""); }
        else { output.append("attachment; filename=\""); }
        mail_append_attachment_filename(output, attachment.Filename);
        output.append("\"\r\n");
    }
    if !mail_append_attachment_custom_named_headers(output, attachment_headers, attachment_index, "Content-ID") {
        output.append("Content-ID: <");
        if attachment.ContentID.len > 0 { output.append(attachment.ContentID); }
        else { output.append(attachment.Filename); }
        output.append(">\r\n");
    }
    if !mail_append_attachment_custom_named_headers(output, attachment_headers, attachment_index, "Content-Transfer-Encoding") {
        output.append("Content-Transfer-Encoding: base64\r\n");
    }
    mail_append_attachment_other_headers(output, attachment_headers, attachment_index);
    output.append("\r\n");
    mail_append_base64(output, attachment.Content);
}

fn mail_append_attachment_custom_named_headers(
    output: u8[>..]&, attachment_headers: const AttachmentHeaderField[>..]&, attachment_index: i64, name: const u8[:],
) -> bool {
    var found = false;
    var use_custom = false;
    for header in attachment_headers {
        if header.AttachmentIndex == attachment_index && S::EqualsIgnoreCase(header.Name, name) {
            if !found {
                use_custom = header.Value.len > 0;
                found = true;
            }
            if use_custom {
                output.append(header.Name);
                output.append(": ");
                output.append(header.Value);
                output.append("\r\n");
            }
        }
    }
    return use_custom;
}

fn mail_append_attachment_other_headers(
    output: u8[>..]&, attachment_headers: const AttachmentHeaderField[>..]&, attachment_index: i64,
) {
    for header in attachment_headers {
        if header.AttachmentIndex != attachment_index { continue; }
        if S::EqualsIgnoreCase(header.Name, "Content-Type") || S::EqualsIgnoreCase(header.Name, "Content-Disposition")
            || S::EqualsIgnoreCase(header.Name, "Content-ID") || S::EqualsIgnoreCase(header.Name, "Content-Transfer-Encoding") {
            continue;
        }
        output.append(header.Name);
        output.append(": ");
        output.append(header.Value);
        output.append("\r\n");
    }
}

fn mail_append_attachment_filename(output: u8[>..]&, filename: const u8[:]) {
    for byte in filename {
        if byte == '"' || byte == '\\' || byte < 32 || byte == 127 { output.push('_'); }
        else { output.push(byte); }
    }
}

fn mail_append_base64(output: u8[>..]&, content: const u8[:]) {
    var encoded: u8[>..] = [];
    base64::encode(encoded, content);
    var offset = 0;
    while offset < encoded.len {
        var end = offset + 76;
        if end > encoded.len { end = encoded.len; }
        output.append(encoded[offset..end]);
        output.append("\r\n");
        offset = end;
    }
    if encoded.len == 0 { output.append("\r\n"); }
}

// SendMessage sends one RFC 5322/MIME message. It negotiates and verifies
// STARTTLS when advertised, then uses AUTH PLAIN if credentials were supplied.
// There is no background scheduler in Goose; this call is synchronous.
fn SendMessage(config: const SMTPConfig&, message: const Message&) -> u8[>..] {
    return smtp_send_message(config, message, false);
}

fn smtp_send_message(config: const SMTPConfig&, message: const Message&, prefer_cram_md5: bool) -> u8[>..] {
    if config.Hostname.len == 0 || config.Port <= 0 || config.Port >= 65536 {
        return "invalid SMTP host or port";
    }
    let wire, message_ok = BuildMessage(message);
    if !message_ok { return "invalid email message"; }

    var transport = SMTPTransport {
        Socket:     http::Socket { .. },
        TLSContext: tls::Context { .. },
        TLSConn:    tls::Conn { .. },
        TimeoutMs:  if config.TimeoutMs > 0 { config.TimeoutMs } else { DefaultTimeoutMs },
        TLSActive:  false,
        Pending:    [],
    };
    if config.TrustedCAPEM.len > 0 {
        let context, ok = tls::client_trusting(config.TrustedCAPEM, []);
        if !ok { return str("invalid SMTP TLS trust bundle: ", tls::error_text()); }
        transport.TLSContext = context;
    } else {
        let context, ok = tls::client([]);
        if !ok { return str("SMTP TLS initialization failed: ", tls::error_text()); }
        transport.TLSContext = context;
    }

    let socket, connect_error = http::connect(config.Hostname, config.Port, transport.TimeoutMs);
    if connect_error.code != 0 {
        smtp_close(transport);
        return str("SMTP connect failed: ", connect_error.call, " (", connect_error.code, ")");
    }
    transport.Socket = socket;
    let greeting_code, _, greeting_ok = smtp_read_reply(transport);
    if !greeting_ok || greeting_code != 220 {
        smtp_close(transport);
        return "SMTP server did not send a 220 greeting";
    }

    var ehlo_code, capabilities, ehlo_ok = smtp_ehlo(transport);
    if !ehlo_ok {
        smtp_close(transport);
        return "SMTP EHLO failed";
    }
    if ehlo_code != 250 {
        let helo = smtp_command(transport, "HELO localhost");
        if helo != 250 {
            smtp_close(transport);
            return "SMTP EHLO and HELO failed";
        }
        capabilities = "";
    }

    let has_starttls = smtp_has_extension(capabilities, "STARTTLS");
    if has_starttls {
        if smtp_command(transport, "STARTTLS") != 220 {
            smtp_close(transport);
            return "SMTP STARTTLS was refused";
        }
        if !smtp_start_tls(transport, config.Hostname) {
            var error = str("SMTP TLS handshake failed: ", tls::error_text());
            smtp_close(transport);
            return error;
        }
        ehlo_code, capabilities, ehlo_ok = smtp_ehlo(transport);
        if !ehlo_ok || ehlo_code != 250 {
            smtp_close(transport);
            return "SMTP EHLO after STARTTLS failed";
        }
    } else if config.RequireStartTLS {
        smtp_close(transport);
        return "SMTP server did not offer required STARTTLS";
    }

    if config.Username.len > 0 || config.Password.len > 0 {
        if config.Username.len == 0 {
            smtp_close(transport);
            return "SMTP password requires a username";
        }
        if !transport.TLSActive && !smtp_loopback_host(config.Hostname) {
            smtp_close(transport);
            return "refusing SMTP authentication without TLS on a non-loopback host";
        }
        var auth_error: u8[>..] = "";
        if prefer_cram_md5 && smtp_has_auth_mechanism(capabilities, "CRAM-MD5") {
            auth_error = smtp_auth_cram_md5(transport, config.Username, config.Password);
        } else if smtp_has_auth_plain(capabilities) {
            auth_error = smtp_auth_plain(transport, config.Username, config.Password);
        } else {
            smtp_close(transport);
            return if prefer_cram_md5 { "SMTP server does not advertise AUTH CRAM-MD5 or AUTH PLAIN" } else {
                "SMTP server does not advertise AUTH PLAIN"
            };
        }
        if auth_error.len > 0 {
            smtp_close(transport);
            return auth_error;
        }
    }

    var sender_text: const u8[:] = message.From;
    if message.Sender.len > 0 { sender_text = message.Sender; }
    let sender, sender_ok = mail_envelope_address(sender_text);
    if !sender_ok {
        smtp_close(transport);
        return "invalid SMTP envelope sender";
    }
    var mail_command: u8[>..] = "MAIL FROM:<";
    mail_command.append(sender);
    mail_command.push('>');
    if smtp_command(transport, mail_command) != 250 {
        smtp_close(transport);
        return "SMTP MAIL FROM failed";
    }

    if !smtp_send_recipients(transport, message.To) || !smtp_send_recipients(transport, message.Cc)
        || !smtp_send_recipients(transport, message.Bcc) {
        smtp_close(transport);
        return "SMTP RCPT TO failed";
    }
    if smtp_command(transport, "DATA") != 354 {
        smtp_close(transport);
        return "SMTP DATA was refused";
    }
    if !smtp_send_data(transport, wire) {
        smtp_close(transport);
        return "SMTP message body could not be sent";
    }
    let data_code, _, data_ok = smtp_read_reply(transport);
    if !data_ok || data_code != 250 {
        smtp_close(transport);
        return "SMTP server did not accept the message";
    }
    if smtp_command(transport, "QUIT") != 221 {
        smtp_close(transport);
        return "SMTP QUIT failed after message delivery";
    }
    smtp_close(transport);
    return "";
}

// SendSyncBCC is Goose's synchronous equivalent of W.SmtpConfig.SendSyncBCC.
// The configured sender is also placed in the visible To field, matching W.
fn SendSyncBCC(config: const SMTPConfig&, bcc: const A::StringList&, subject: const u8[:], html: const u8[:]) -> u8[>..] {
    var no_files = A::NewStringList();
    return SendSyncAttachBCC(config, bcc, subject, html, no_files);
}

// SendSyncAttachBCC builds W's HTML signature and attaches each named file.
// File paths are read synchronously and attachment bytes are copied into the
// MIME message before the call returns.
fn SendSyncAttachBCC(
    config: const SMTPConfig&, bcc: const A::StringList&, subject: const u8[:], html: const u8[:], files: const A::StringList&,
) -> u8[>..] {
    var message = Message { .. };
    message.From = From(config);
    message.Subject = str(subject);
    message.HTML = str(
        html,
        "<br/>\n<br/>\n--<br/>\nSincerely,<br/>\nAutomated Software<br/>\n",
        message.From,
    );
    A::StringListPush(message.To, message.From);
    for index in A::StringListLen(bcc) { A::StringListPush(message.Bcc, A::StringListAt(bcc, index)); }
    for index in A::StringListLen(files) {
        let path = A::StringListAt(files, index);
        var content: u8[>..] = [];
        if !read_file(path, content) {
            L::Print(str("SendSyncAttachBCC: skipping unreadable attachment: ", path));
            continue;
        }
        let filename = mail_basename(path);
        let content_type = mail_file_content_type(filename);
        let content_start = message.AttachmentStorage.len;
        message.AttachmentStorage.append(content);
        let owned_content = message.AttachmentStorage[content_start..];
        message.Attachments.push(Attachment { Filename: filename, ContentType: content_type, Content: owned_content });
    }
    return SendMessage(config, message);
}

fn smtp_background_send_job(
    config:           const SMTPConfig&, bcc: const A::StringList&, subject: const u8[:], html: const u8[:], files: const A::StringList&,
    with_attachments: bool,
) -> SMTPBackgroundSendJob {
    var job = SMTPBackgroundSendJob {
        Port:            config.Port,
        TimeoutMs:       config.TimeoutMs,
        RequireStartTLS: config.RequireStartTLS,
        WithAttachments: with_attachments,
        Data:            [],
    };
    smtp_background_append_bytes(job.Data, config.Name);
    smtp_background_append_bytes(job.Data, config.Username);
    smtp_background_append_bytes(job.Data, config.Password);
    smtp_background_append_bytes(job.Data, config.Hostname);
    smtp_background_append_bytes(job.Data, config.TrustedCAPEM);
    format_uleb(job.Data, A::StringListLen(bcc));
    for index in A::StringListLen(bcc) { smtp_background_append_bytes(job.Data, A::StringListAt(bcc, index)); }
    smtp_background_append_bytes(job.Data, subject);
    smtp_background_append_bytes(job.Data, html);
    format_uleb(job.Data, A::StringListLen(files));
    for index in A::StringListLen(files) { smtp_background_append_bytes(job.Data, A::StringListAt(files, index)); }
    return job;
}

fn smtp_background_append_bytes(output: u8[>..]&, value: const u8[:]) {
    format_uleb(output, value.len);
    output.append(value);
}

fn smtp_background_read_bytes(data: const u8[:], offset: i64&) -> const u8[:], bool {
    if offset < 0 || offset >= data.len { return "", false; }
    let length, header = parse_uleb(data[offset..]);
    if header <= 0 { return "", false; }
    offset += header;
    if length < 0 || length > data.len - offset { return "", false; }
    let value = data[offset..offset + length];
    offset += length;
    return value, true;
}

fn smtp_background_read_count(data: const u8[:], offset: i64&) -> i64, bool {
    if offset < 0 || offset >= data.len { return 0, false; }
    let count, header = parse_uleb(data[offset..]);
    if header <= 0 { return 0, false; }
    offset += header;
    if count < 0 || count > data.len - offset { return 0, false; }
    return count, true;
}

thread_fn smtp_background_send_worker(job: SMTPBackgroundSendJob) {
    var offset: i64 = 0;
    let name, name_ok = smtp_background_read_bytes(job.Data, offset);
    let username, username_ok = smtp_background_read_bytes(job.Data, offset);
    let password, password_ok = smtp_background_read_bytes(job.Data, offset);
    let hostname, hostname_ok = smtp_background_read_bytes(job.Data, offset);
    let trusted_ca_pem, ca_ok = smtp_background_read_bytes(job.Data, offset);
    let bcc_count, bcc_count_ok = smtp_background_read_count(job.Data, offset);
    if !name_ok || !username_ok || !password_ok || !hostname_ok || !ca_ok || !bcc_count_ok {
        L::Print("invalid background SMTP job");
        return;
    }
    var bcc = A::NewStringList();
    for _ in bcc_count {
        let recipient, recipient_ok = smtp_background_read_bytes(job.Data, offset);
        if !recipient_ok {
            L::Print("invalid background SMTP recipient list");
            return;
        }
        A::StringListPush(bcc, recipient);
    }
    let subject, subject_ok = smtp_background_read_bytes(job.Data, offset);
    let html, html_ok = smtp_background_read_bytes(job.Data, offset);
    let file_count, file_count_ok = smtp_background_read_count(job.Data, offset);
    if !subject_ok || !html_ok || !file_count_ok {
        L::Print("invalid background SMTP message");
        return;
    }
    var files = A::NewStringList();
    for _ in file_count {
        let path, path_ok = smtp_background_read_bytes(job.Data, offset);
        if !path_ok {
            L::Print("invalid background SMTP attachment list");
            return;
        }
        A::StringListPush(files, path);
    }
    if offset != job.Data.len {
        L::Print("background SMTP job has trailing bytes");
        return;
    }
    var config = SMTPConfig {
        Name:            name,
        Username:        username,
        Password:        password,
        Hostname:        hostname,
        Port:            job.Port,
        TimeoutMs:       job.TimeoutMs,
        RequireStartTLS: job.RequireStartTLS,
        TrustedCAPEM:    trusted_ca_pem,
    };
    var send_error: u8[>..] = [];
    if job.WithAttachments {
        send_error = SendSyncAttachBCC(config, bcc, subject, html, files);
    } else {
        send_error = SendSyncBCC(config, bcc, subject, html);
    }
    let recipients = A::StrJoin(bcc, ", ");
    if send_error.len > 0 {
        L::Print(str("background SMTP send failed for ", recipients, "; subject: ", subject, "; ", send_error));
        return;
    }
    if job.WithAttachments {
        L::Print(str("SendAttachBCC completed ", recipients, "; attachments: ", A::StrJoin(files, " "), "; subject: ", subject));
    } else {
        L::Print(str("SendBCC completed ", recipients, "; subject: ", subject));
    }
}

// SendBCC snapshots its inputs and starts a Goose thread, matching W's
// fire-and-forget helper. The returned thread handle can be passed to
// thread_wait when a caller needs to wait before shutting down.
fn SendBCC(config: const SMTPConfig&, bcc: const A::StringList&, subject: const u8[:], html: const u8[:]) -> i64 {
    var no_files = A::NewStringList();
    let job = smtp_background_send_job(config, bcc, subject, html, no_files, false);
    var logged_bcc = copy(bcc);
    L::Print(str("SendBCC started ", A::StrJoin(logged_bcc, ", "), "; subject: ", subject));
    return thread_spawn(smtp_background_send_worker, job);
}

// SendAttachBCC snapshots the SMTP settings, recipient list, subject, body,
// and attachment paths before starting the background send.
fn SendAttachBCC(
    config: const SMTPConfig&, bcc: const A::StringList&, subject: const u8[:], html: const u8[:], files: const A::StringList&,
) -> i64 {
    let job = smtp_background_send_job(config, bcc, subject, html, files, true);
    var logged_bcc = copy(bcc);
    L::Print(str("SendAttachBCC started ", A::StrJoin(logged_bcc, ", "), "; subject: ", subject));
    return thread_spawn(smtp_background_send_worker, job);
}

// SendRaw sends a caller-built message without imposing W's signature or To
// field. It defaults an empty From to the configured username, matching W.
// When the server offers CRAM-MD5 it uses that challenge-response mechanism;
// otherwise it falls back to PLAIN over the verified TLS connection.
fn SendRaw(config: const SMTPConfig&, message: Message&) -> u8[>..] {
    if message.From.len == 0 { message.From = str(config.Username); }
    return smtp_send_message(config, message, true);
}

fn smtp_ehlo(transport: SMTPTransport&) -> i64, u8[>..], bool {
    if !smtp_send_line(transport, "EHLO localhost") { return 0, [], false; }
    let code, reply, ok = smtp_read_reply(transport);
    return code, reply, ok;
}

fn smtp_command(transport: SMTPTransport&, command: const u8[:]) -> i64 {
    if !smtp_send_line(transport, command) { return 0; }
    let code, _, ok = smtp_read_reply(transport);
    return if ok { code } else { 0 };
}

fn smtp_send_line(transport: SMTPTransport&, line: const u8[:]) -> bool {
    if !mail_header_safe(line) { return false; }
    var wire: u8[>..] = str(line, "\r\n");
    return smtp_write(transport, wire);
}

fn smtp_read_reply(transport: SMTPTransport&) -> i64, u8[>..], bool {
    var expected_code = -1;
    var reply: u8[>..] = [];
    for _ in MaxSMTPReplyLines {
        var line: u8[>..] = [];
        if !smtp_read_line(transport, line) || line.len < 4 { return 0, [], false; }
        let code, code_ok = parse_int(line[..3]);
        if !code_ok || code < 100 || code > 599 { return 0, [], false; }
        if expected_code < 0 { expected_code = code; }
        if code != expected_code || (line[3] != ' ' && line[3] != '-') { return 0, [], false; }
        if reply.len > 0 { reply.push('\n'); }
        reply.append(line[4..]);
        if line[3] == ' ' { return code, reply, true; }
    }
    return 0, [], false;
}

fn smtp_read_line(transport: SMTPTransport&, output: u8[>..]&) -> bool {
    while true {
        let end = find(transport.Pending, "\r\n");
        if end >= 0 {
            if end > MaxSMTPLineBytes { return false; }
            output.append(transport.Pending[..end]);
            var remaining: u8[>..] = [];
            remaining.append(transport.Pending[end + 2..]);
            transport.Pending = copy(remaining);
            return true;
        }
        if transport.Pending.len > MaxSMTPLineBytes { return false; }
        var bytes: u8[4096] = [0; 4096];
        let count = smtp_read(transport, bytes);
        if count <= 0 { return false; }
        transport.Pending.append(bytes[..count]);
    }
    return false;
}

fn smtp_read(transport: SMTPTransport&, output: u8[:]) -> i64 {
    if !transport.TLSActive { return http::recv(transport.Socket, output, transport.TimeoutMs); }
    var clear: u8[4096] = [0; 4096];
    loop {
        let count = tls::read(transport.TLSConn, clear);
        if count > 0 {
            let copied = if count < output.len { count } else { output.len };
            for index in copied { output[index] = clear[index]; }
            if copied < count { transport.Pending.append(clear[copied..count]); }
            return copied;
        }
        if count != tls::WANT_INPUT { return count; }
        var encrypted: u8[16384] = [0; 16384];
        let received = http::recv(transport.Socket, encrypted, transport.TimeoutMs);
        if received <= 0 || tls::feed(transport.TLSConn, encrypted[..received]) != received { return -1; }
    }
}

fn smtp_write(transport: SMTPTransport&, data: const u8[:]) -> bool {
    if !transport.TLSActive { return http::send_all(transport.Socket, data, transport.TimeoutMs).code == 0; }
    var offset = 0;
    while offset < data.len {
        let count = tls::write(transport.TLSConn, data[offset..]);
        if count <= 0 { return false; }
        offset += count;
        if !smtp_tls_flush(transport) { return false; }
    }
    return true;
}

fn smtp_tls_flush(transport: SMTPTransport&) -> bool {
    var encrypted: u8[16384] = [0; 16384];
    loop {
        let count = tls::drain(transport.TLSConn, encrypted);
        if count <= 0 { return count == 0; }
        if http::send_all(transport.Socket, encrypted[..count], transport.TimeoutMs).code != 0 { return false; }
    }
}

fn smtp_start_tls(transport: SMTPTransport&, hostname: const u8[:]) -> bool {
    if !tls::ok(transport.TLSContext) { return false; }
    transport.TLSConn = tls::connect(transport.TLSContext, hostname);
    if !tls::ok(transport.TLSConn) { return false; }
    var encrypted: u8[16384] = [0; 16384];
    loop {
        let status = tls::handshake(transport.TLSConn);
        if !smtp_tls_flush(transport) { return false; }
        if status == 0 {
            transport.TLSActive = true;
            return true;
        }
        if status != tls::WANT_INPUT { return false; }
        let received = http::recv(transport.Socket, encrypted, transport.TimeoutMs);
        if received <= 0 || tls::feed(transport.TLSConn, encrypted[..received]) != received { return false; }
    }
}

fn smtp_auth_plain(transport: SMTPTransport&, username: const u8[:], password: const u8[:]) -> u8[>..] {
    var credentials: u8[>..] = [];
    credentials.push(0);
    credentials.append(username);
    credentials.push(0);
    credentials.append(password);
    var encoded: u8[>..] = [];
    base64::encode(encoded, credentials);
    var command: u8[>..] = "AUTH PLAIN ";
    command.append(encoded);
    let code = smtp_command(transport, command);
    if code == 235 { return ""; }
    if code == 334 {
        if smtp_command(transport, encoded) == 235 { return ""; }
    }
    return "SMTP AUTH PLAIN failed";
}

fn smtp_auth_cram_md5(transport: SMTPTransport&, username: const u8[:], password: const u8[:]) -> u8[>..] {
    if !smtp_send_line(transport, "AUTH CRAM-MD5") { return "SMTP AUTH CRAM-MD5 command could not be sent"; }
    let code, challenge_encoded, read_ok = smtp_read_reply(transport);
    if !read_ok || code != 334 { return "SMTP AUTH CRAM-MD5 challenge failed"; }
    var challenge: u8[>..] = [];
    if !base64::decode(challenge, challenge_encoded) { return "SMTP AUTH CRAM-MD5 challenge was invalid base64"; }
    let response = mail_cram_md5_response(username, password, challenge);
    var encoded: u8[>..] = [];
    base64::encode(encoded, response);
    if !smtp_send_line(transport, encoded) { return "SMTP AUTH CRAM-MD5 response could not be sent"; }
    let response_code, _, response_ok = smtp_read_reply(transport);
    if response_ok && response_code == 235 { return ""; }
    return "SMTP AUTH CRAM-MD5 failed";
}

fn smtp_has_extension(capabilities: const u8[:], wanted: const u8[:]) -> bool {
    var start = 0;
    while start < capabilities.len {
        let relative_end = find(capabilities[start..], "\n");
        let end = if relative_end < 0 { capabilities.len } else { start + relative_end };
        let line = capabilities[start..end];
        var token_end = find(line, " ");
        if token_end < 0 { token_end = line.len; }
        if smtp_equal_ascii(line[..token_end], wanted) { return true; }
        if end == capabilities.len { break; }
        start = end + 1;
    }
    return false;
}

fn smtp_has_auth_plain(capabilities: const u8[:]) -> bool {
    return smtp_has_auth_mechanism(capabilities, "PLAIN");
}

fn smtp_has_auth_mechanism(capabilities: const u8[:], wanted: const u8[:]) -> bool {
    var start = 0;
    while start < capabilities.len {
        let relative_end = find(capabilities[start..], "\n");
        let end = if relative_end < 0 { capabilities.len } else { start + relative_end };
        let line = capabilities[start..end];
        var token_end = find(line, " ");
        if token_end < 0 { token_end = line.len; }
        if smtp_equal_ascii(line[..token_end], "AUTH") {
            let methods = line[token_end..];
            var method_start = 0;
            while method_start < methods.len {
                while method_start < methods.len && (methods[method_start] == ' ' || methods[method_start] == '\t') { method_start++; }
                var method_end = method_start;
                while method_end < methods.len && methods[method_end] != ' ' && methods[method_end] != '\t' { method_end++; }
                if method_end > method_start && smtp_equal_ascii(methods[method_start..method_end], wanted) { return true; }
                method_start = method_end + 1;
            }
        }
        if end == capabilities.len { break; }
        start = end + 1;
    }
    return false;
}

fn smtp_equal_ascii(left: const u8[:], right: const u8[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        var a = left[index];
        var b = right[index];
        if a >= 'a' && a <= 'z' { a -= 32; }
        if b >= 'a' && b <= 'z' { b -= 32; }
        if a != b { return false; }
    }
    return true;
}

fn smtp_loopback_host(host: const u8[:]) -> bool {
    return smtp_equal_ascii(host, "localhost") || host == "127.0.0.1" || host == "::1" || starts_with(host, "127.");
}

fn smtp_send_recipients(transport: SMTPTransport&, recipients: const A::StringList&) -> bool {
    for index in A::StringListLen(recipients) {
        let recipient, ok = mail_envelope_address(A::StringListAt(recipients, index));
        if !ok { return false; }
        var command: u8[>..] = "RCPT TO:<";
        command.append(recipient);
        command.push('>');
        let code = smtp_command(transport, command);
        if code != 250 && code != 251 { return false; }
    }
    return true;
}

fn smtp_send_data(transport: SMTPTransport&, message: const u8[:]) -> bool {
    var data: u8[>..] = [];
    var line_start = true;
    for byte in message {
        if line_start && byte == '.' { data.push('.'); }
        data.push(byte);
        line_start = byte == '\n';
    }
    if data.len < 2 || data[data.len - 2] != '\r' || data[data.len - 1] != '\n' { data.append("\r\n"); }
    data.append(".\r\n");
    return smtp_write(transport, data);
}

fn smtp_close(transport: SMTPTransport&) {
    if tls::ok(transport.TLSConn) {
        tls::free(transport.TLSConn);
        transport.TLSConn = tls::Conn { .. };
    }
    if tls::ok(transport.TLSContext) {
        tls::free(transport.TLSContext);
        transport.TLSContext = tls::Context { .. };
    }
    http::hangup(transport.Socket);
}

fn mail_basename(path: const u8[:]) -> const u8[:] {
    var start = 0;
    for index in path.len { if path[index] == '/' || path[index] == '\\' { start = index + 1; } }
    return path[start..];
}

fn mail_file_content_type(filename: const u8[:]) -> const u8[:] {
    var dot = -1;
    for index in filename.len { if filename[index] == '.' { dot = index; } }
    if dot < 0 { return "application/octet-stream"; }
    let extension = filename[dot..];
    if smtp_equal_ascii(extension, ".ai") || smtp_equal_ascii(extension, ".eps") || smtp_equal_ascii(extension, ".ps") {
        return "application/postscript";
    }
    if smtp_equal_ascii(extension, ".apk") { return "application/vnd.android.package-archive"; }
    if smtp_equal_ascii(extension, ".apng") { return "image/apng"; }
    if smtp_equal_ascii(extension, ".avif") { return "image/avif"; }
    if smtp_equal_ascii(extension, ".bin") || smtp_equal_ascii(extension, ".com") || smtp_equal_ascii(extension, ".exe") {
        return "application/octet-stream";
    }
    if smtp_equal_ascii(extension, ".bmp") { return "image/bmp"; }
    if smtp_equal_ascii(extension, ".css") { return "text/css; charset=utf-8"; }
    if smtp_equal_ascii(extension, ".csv") { return "text/csv; charset=utf-8"; }
    if smtp_equal_ascii(extension, ".doc") { return "application/msword"; }
    if smtp_equal_ascii(extension, ".docx") {
        return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
    }
    if smtp_equal_ascii(extension, ".ehtml") || smtp_equal_ascii(extension, ".htm")
        || smtp_equal_ascii(extension, ".html") || smtp_equal_ascii(extension, ".shtml") {
        return "text/html; charset=utf-8";
    }
    if smtp_equal_ascii(extension, ".eml") { return "message/rfc822"; }
    if smtp_equal_ascii(extension, ".flac") { return "audio/flac"; }
    if smtp_equal_ascii(extension, ".gif") { return "image/gif"; }
    if smtp_equal_ascii(extension, ".gz") { return "application/gzip"; }
    if smtp_equal_ascii(extension, ".ico") { return "image/vnd.microsoft.icon"; }
    if smtp_equal_ascii(extension, ".ics") { return "text/calendar; charset=utf-8"; }
    if smtp_equal_ascii(extension, ".jfif") || smtp_equal_ascii(extension, ".jpeg")
        || smtp_equal_ascii(extension, ".jpg") || smtp_equal_ascii(extension, ".pjp")
        || smtp_equal_ascii(extension, ".pjpeg") {
        return "image/jpeg";
    }
    if smtp_equal_ascii(extension, ".js") || smtp_equal_ascii(extension, ".mjs") {
        return "text/javascript; charset=utf-8";
    }
    if smtp_equal_ascii(extension, ".json") { return "application/json"; }
    if smtp_equal_ascii(extension, ".m4a") { return "audio/mp4"; }
    if smtp_equal_ascii(extension, ".mp3") { return "audio/mpeg"; }
    if smtp_equal_ascii(extension, ".mp4") { return "video/mp4"; }
    if smtp_equal_ascii(extension, ".oga") || smtp_equal_ascii(extension, ".ogg")
        || smtp_equal_ascii(extension, ".opus") {
        return "audio/ogg";
    }
    if smtp_equal_ascii(extension, ".ogv") { return "video/ogg"; }
    if smtp_equal_ascii(extension, ".pdf") { return "application/pdf"; }
    if smtp_equal_ascii(extension, ".png") { return "image/png"; }
    if smtp_equal_ascii(extension, ".ppt") { return "application/vnd.ms-powerpoint"; }
    if smtp_equal_ascii(extension, ".pptx") {
        return "application/vnd.openxmlformats-officedocument.presentationml.presentation";
    }
    if smtp_equal_ascii(extension, ".rdf") { return "application/rdf+xml"; }
    if smtp_equal_ascii(extension, ".rtf") { return "application/rtf"; }
    if smtp_equal_ascii(extension, ".svg") { return "image/svg+xml"; }
    if smtp_equal_ascii(extension, ".text") || smtp_equal_ascii(extension, ".txt") {
        return "text/plain; charset=utf-8";
    }
    if smtp_equal_ascii(extension, ".tif") || smtp_equal_ascii(extension, ".tiff") { return "image/tiff"; }
    if smtp_equal_ascii(extension, ".vtt") { return "text/vtt; charset=utf-8"; }
    if smtp_equal_ascii(extension, ".wasm") { return "application/wasm"; }
    if smtp_equal_ascii(extension, ".wav") { return "audio/wav"; }
    if smtp_equal_ascii(extension, ".webm") { return "audio/webm"; }
    if smtp_equal_ascii(extension, ".webp") { return "image/webp"; }
    if smtp_equal_ascii(extension, ".xbl") || smtp_equal_ascii(extension, ".xml")
        || smtp_equal_ascii(extension, ".xsl") {
        return "text/xml; charset=utf-8";
    }
    if smtp_equal_ascii(extension, ".xbm") { return "image/x-xbitmap"; }
    if smtp_equal_ascii(extension, ".xht") || smtp_equal_ascii(extension, ".xhtml") {
        return "application/xhtml+xml";
    }
    if smtp_equal_ascii(extension, ".xls") { return "application/vnd.ms-excel"; }
    if smtp_equal_ascii(extension, ".xlsx") {
        return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
    }
    if smtp_equal_ascii(extension, ".zip") { return "application/zip"; }

    // These common Unix MIME database extensions are also returned by Go on
    // the supported Linux test host, though they are not Go built-in entries.
    if smtp_equal_ascii(extension, ".aac") { return "audio/aac"; }
    if smtp_equal_ascii(extension, ".log") { return "text/x-log"; }
    if smtp_equal_ascii(extension, ".markdown") || smtp_equal_ascii(extension, ".md")
        || smtp_equal_ascii(extension, ".mkd") {
        return "text/markdown";
    }
    if smtp_equal_ascii(extension, ".mkv") { return "video/x-matroska"; }
    return "application/octet-stream";
}
