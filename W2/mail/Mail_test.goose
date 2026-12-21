import A from "../../A";
import base64;
import F from "../../F";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import L from "../../L";
import T from "../../T";
import W2Mail from ".";

fn main() {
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
    message.Attachments.push(W2Mail::Attachment {
        Filename:    "note.txt",
        ContentType: "text/plain",
        Content:     "attachment-bytes",
    });

    let wire, ok = W2Mail::BuildMessage(message);
    assert(ok);
    assert(find(wire, "From: Sender <sender@example.test>\r\n") == 0);
    assert(find(wire, "To: Visible <visible@example.test>\r\n") >= 0);
    assert(find(wire, "Cc: copy@example.test\r\n") >= 0);
    assert(find(wire, "Reply-To: reply@example.test\r\n") >= 0);
    assert(find(wire, "Bcc:") < 0);
    assert(find(wire, "Subject: =?UTF-8?B?") >= 0);
    assert(find(wire, "Date: ") >= 0);
    assert(find(wire, "Message-ID: <") >= 0);
    assert(find(wire, "multipart/mixed") >= 0);
    assert(find(wire, "multipart/alternative") >= 0);
    assert(find(wire, "attachment-bytes") < 0);
    assert(find(wire, "YXR0YWNobWVudC1ieXRlcw==") >= 0);
    assert(find(wire, "cGxhaW4gYm9keQ==") >= 0);

    message.Subject = "safe\r\nBcc: injected@example.test";
    let _, injected_ok = W2Mail::BuildMessage(message);
    assert(!injected_ok);

    message.Subject = "safe";
    message.Attachments.push(W2Mail::Attachment {
        Filename:    "note.txt\r\nBcc: injected@example.test",
        ContentType: "text/plain",
        Content:     "hidden",
    });
    let _, unsafe_filename_ok = W2Mail::BuildMessage(message);
    assert(!unsafe_filename_ok);

    var no_recipient = W2Mail::Message { .. };
    no_recipient.From = "sender@example.test";
    no_recipient.Text = "body";
    let _, missing_recipient_ok = W2Mail::BuildMessage(no_recipient);
    assert(!missing_recipient_ok);

    print("Gotro Goose SMTP/MIME message tests: ok");
}
