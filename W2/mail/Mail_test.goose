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

fn main() {
    assert(W2Mail::mail_cram_md5_response("user", "pass", "<123456.1322876914@testserver>") ==
           "user 287eb355114cf5c471c26a875f1ca4ae");
    var long_hmac_key: u8[>..] = [];
    for _ in 80 { long_hmac_key.push(0xAA); }
    assert(W2Mail::mail_hmac_md5_hex(long_hmac_key, "Test Using Larger Than Block-Size Key - Hash Key First") ==
           "6b1ab7fe4bd7bf8f0b62e6ce61b9d0cd");
    assert_mail_file_content_type("song.MP3", "audio/mpeg");
    assert_mail_file_content_type("notes.TXT", "text/plain; charset=utf-8");
    assert_mail_file_content_type("page.HTML", "text/html; charset=utf-8");
    assert_mail_file_content_type("style.css", "text/css; charset=utf-8");
    assert_mail_file_content_type("report.csv", "text/csv; charset=utf-8");
    assert_mail_file_content_type("message.eml", "message/rfc822");
    assert_mail_file_content_type("photo.JFIF", "image/jpeg");
    assert_mail_file_content_type("calendar.ics", "text/calendar; charset=utf-8");
    assert_mail_file_content_type("track.flac", "audio/flac");
    assert_mail_file_content_type("song.m4a", "audio/mp4");
    assert_mail_file_content_type("clip.OGG", "audio/ogg");
    assert_mail_file_content_type("movie.ogv", "video/ogg");
    assert_mail_file_content_type("document.docx", "application/vnd.openxmlformats-officedocument.wordprocessingml.document");
    assert_mail_file_content_type("slides.pptx", "application/vnd.openxmlformats-officedocument.presentationml.presentation");
    assert_mail_file_content_type("sheet.xlsx", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
    assert_mail_file_content_type("module.mjs", "text/javascript; charset=utf-8");
    assert_mail_file_content_type("archive.gz", "application/gzip");
    assert_mail_file_content_type("font.wasm", "application/wasm");
    assert_mail_file_content_type("video.webm", "audio/webm");
    assert_mail_file_content_type("feed.xml", "text/xml; charset=utf-8");
    assert_mail_file_content_type("manual.MD", "text/markdown");
    assert_mail_file_content_type("trace.log", "text/x-log");
    assert_mail_file_content_type("movie.mkv", "video/x-matroska");
    assert_mail_file_content_type("unknown.ext", "application/octet-stream");
    assert_mail_file_content_type("no-extension", "application/octet-stream");

    let config = W2Mail::NewMailer("sender@example.test", "secret", "smtp.example.test", 587);
    assert(W2Mail::Address(config) == "smtp.example.test:587");
    assert(W2Mail::From(config) == " <sender@example.test>");
    config.Name = "Tester";
    assert(W2Mail::From(config) == "Tester <sender@example.test>");
    assert(config.RequireStartTLS);

    var message = W2Mail::Message { .. };
    message.From = "Sender <sender@example.test>";
    message.Subject = "café report";
    message.Text = "plain body";
    message.HTML = "<p>html body</p>";
    A::StringListPush(message.To, "Visible <visible@example.test>");
    A::StringListPush(message.Cc, "copy@example.test");
    A::StringListPush(message.Bcc, "hidden@example.test");
    A::StringListPush(message.ReplyTo, "reply@example.test");
    assert(W2Mail::AddHeader(message, "X-Trace", "first"));
    assert(W2Mail::AddHeader(message, "X-Trace", "second"));
    assert(W2Mail::AddHeader(message, "sUbJeCt", "custom subject"));
    message.Attachments.push(W2Mail::Attachment {
        Filename:    "note.txt",
        ContentType: "text/plain",
        Content:     "attachment-bytes",
    });
    assert(W2Mail::AddAttachmentHeader(message, 0, "X-Part-Trace", "first"));
    assert(W2Mail::AddAttachmentHeader(message, 0, "x-part-trace", "second"));
    assert(W2Mail::AddAttachmentHeader(message, 0, "Content-Disposition", "inline; filename=\"custom-note.txt\""));
    assert(W2Mail::AddAttachmentHeader(message, 0, "Content-ID", "<note@custom.test>"));
    assert(W2Mail::AddAttachmentHeader(message, 0, "Content-Type", "application/custom"));
    assert(!W2Mail::AddAttachmentHeader(message, -1, "X-Part-Trace", "bad-index"));
    assert(!W2Mail::AddAttachmentHeader(message, 0, "Bad Header", "invalid-name"));
    assert(W2Mail::AddInlineAttachment(message, "pixel.png", "image/png", "pixel@example.test", "inline-bytes"));

    let wire, ok = W2Mail::BuildMessage(message);
    assert(ok);
    assert(find(wire, "From: Sender <sender@example.test>\r\n") == 0);
    assert(find(wire, "To: Visible <visible@example.test>\r\n") >= 0);
    assert(find(wire, "Cc: copy@example.test\r\n") >= 0);
    assert(find(wire, "Reply-To: reply@example.test\r\n") >= 0);
    assert(find(wire, "X-Trace: first\r\n") >= 0);
    assert(find(wire, "X-Trace: second\r\n") >= 0);
    assert(find(wire, "Bcc:") < 0);
    assert(find(wire, "Subject: custom subject\r\n") >= 0);
    assert(find(wire, "Subject: =?UTF-8?B?") < 0);
    assert(find(wire, "Date: ") >= 0);
    assert(find(wire, "Message-ID: <") >= 0);
    assert(find(wire, "multipart/mixed") >= 0);
    assert(find(wire, "multipart/alternative") >= 0);
    assert(find(wire, "multipart/related") >= 0);
    assert(find(wire, "Content-Disposition: inline; filename=\"pixel.png\"\r\n") >= 0);
    assert(find(wire, "Content-ID: <pixel@example.test>\r\n") >= 0);
    assert(find(wire, "X-Part-Trace: first\r\n") >= 0);
    assert(find(wire, "x-part-trace: second\r\n") >= 0);
    assert(find(wire, "Content-Disposition: inline; filename=\"custom-note.txt\"\r\n") >= 0);
    assert(find(wire, "Content-ID: <note@custom.test>\r\n") >= 0);
    assert(find(wire, "application/custom") < 0);
    assert(find(wire, "attachment-bytes") < 0);
    assert(find(wire, "YXR0YWNobWVudC1ieXRlcw==") >= 0);
    assert(find(wire, "aW5saW5lLWJ5dGVz") >= 0);
    assert(find(wire, "cGxhaW4gYm9keQ==") >= 0);
    assert(!W2Mail::AddHeader(message, "Bad Header", "no-space"));
    assert(!W2Mail::AddHeader(message, "X-Unsafe", "safe\r\nBcc: injected@example.test"));
    assert(!W2Mail::AddHeader(message, "Bcc", "hidden@example.test"));
    assert(!W2Mail::AddHeader(message, "Content-Type", "text/plain"));

    var unsafe_subject_message = W2Mail::Message { .. };
    unsafe_subject_message.From = "sender@example.test";
    A::StringListPush(unsafe_subject_message.To, "recipient@example.test");
    unsafe_subject_message.Subject = "safe\r\nBcc: injected@example.test";
    let _, injected_ok = W2Mail::BuildMessage(unsafe_subject_message);
    assert(!injected_ok);
    assert(W2Mail::AddHeader(unsafe_subject_message, "Subject", "safe override"));
    let overridden_subject_wire, overridden_subject_ok = W2Mail::BuildMessage(unsafe_subject_message);
    assert(overridden_subject_ok && find(overridden_subject_wire, "Subject: safe override\r\n") >= 0);
    assert(find(overridden_subject_wire, "Bcc:") < 0);

    message.Attachments.push(W2Mail::Attachment {
        Filename:    "note.txt\r\nBcc: injected@example.test",
        ContentType: "text/plain",
        Content:     "hidden",
    });
    let _, unsafe_filename_ok = W2Mail::BuildMessage(message);
    assert(!unsafe_filename_ok);

    var invalid_custom_header = W2Mail::Message { .. };
    invalid_custom_header.From = "sender@example.test";
    A::StringListPush(invalid_custom_header.To, "recipient@example.test");
    invalid_custom_header.Headers.push(W2Mail::HeaderField {
        Name:  "X-Unsafe",
        Value: "safe\r\nBcc: injected@example.test",
    });
    let _, invalid_custom_header_ok = W2Mail::BuildMessage(invalid_custom_header);
    assert(!invalid_custom_header_ok);

    var inline_without_html = W2Mail::Message { .. };
    inline_without_html.From = "sender@example.test";
    A::StringListPush(inline_without_html.To, "recipient@example.test");
    assert(!W2Mail::AddInlineAttachment(inline_without_html, "pixel.png", "image/png", "bad>id", "inline-bytes"));
    assert(W2Mail::AddInlineAttachment(inline_without_html, "pixel.png", "image/png", "pixel@example.test", "inline-bytes"));
    let _, inline_without_html_ok = W2Mail::BuildMessage(inline_without_html);
    assert(!inline_without_html_ok);

    var related_only = W2Mail::Message { .. };
    related_only.From = "sender@example.test";
    related_only.HTML = "<img src=\"cid:pixel@example.test\">";
    A::StringListPush(related_only.To, "recipient@example.test");
    assert(W2Mail::AddInlineAttachment(related_only, "pixel.png", "", "", "inline-bytes"));
    let related_wire, related_ok = W2Mail::BuildMessage(related_only);
    assert(related_ok && find(related_wire, "Content-Type: multipart/related; boundary=\"") >= 0);
    assert(find(related_wire, "Content-Type: application/octet-stream\r\n") >= 0);
    assert(find(related_wire, "Content-ID: <pixel.png>\r\n") >= 0);
    assert(find(related_wire, "Content-Transfer-Encoding: base64\r\n") >= 0);

    var default_part_headers = W2Mail::Message { .. };
    default_part_headers.From = "sender@example.test";
    default_part_headers.Text = "body";
    A::StringListPush(default_part_headers.To, "recipient@example.test");
    assert(W2Mail::AddAttachment(default_part_headers, "file.bin", "", "part-bytes"));
    assert(W2Mail::AddAttachmentHeader(default_part_headers, 0, "Content-Disposition", ""));
    assert(W2Mail::AddAttachmentHeader(default_part_headers, 0, "Content-ID", ""));
    assert(W2Mail::AddAttachmentHeader(default_part_headers, 0, "Content-Transfer-Encoding", ""));
    let default_part_wire, default_part_ok = W2Mail::BuildMessage(default_part_headers);
    assert(default_part_ok);
    assert(find(default_part_wire, "Content-Type: application/octet-stream\r\n") >= 0);
    assert(find(default_part_wire, "Content-Disposition: attachment; filename=\"file.bin\"") >= 0);
    assert(find(default_part_wire, "Content-ID: <file.bin>\r\n") >= 0);
    assert(find(default_part_wire, "Content-Transfer-Encoding: base64\r\n") >= 0);

    var alternative_inline = W2Mail::Message { .. };
    alternative_inline.From = "sender@example.test";
    alternative_inline.Text = "plain body";
    alternative_inline.HTML = "<img src=\"cid:pixel@example.test\">";
    A::StringListPush(alternative_inline.To, "recipient@example.test");
    assert(W2Mail::AddInlineAttachment(alternative_inline, "pixel.png", "image/png", "pixel@example.test", "inline-bytes"));
    let alternative_wire, alternative_ok = W2Mail::BuildMessage(alternative_inline);
    assert(alternative_ok && find(alternative_wire, "Content-Type: multipart/alternative; boundary=\"") >= 0);
    assert(find(alternative_wire, "Content-Type: multipart/related; boundary=\"") >= 0);

    var no_recipient = W2Mail::Message { .. };
    no_recipient.From = "sender@example.test";
    no_recipient.Text = "body";
    let _, missing_recipient_ok = W2Mail::BuildMessage(no_recipient);
    assert(!missing_recipient_ok);

    print("Gotro Goose SMTP/MIME message tests: ok");
}

fn assert_mail_file_content_type(filename: const u8[:], expected: const u8[:]) {
    assert(W2Mail::mail_file_content_type(filename) == expected);
}
