package W

import (
	"bufio"
	"encoding/base64"
	"io"
	"mime/quotedprintable"
	"net"
	"net/mail"
	"path/filepath"
	"strconv"
	"strings"
	"testing"
	"time"
)

type smtpFixtureResult struct {
	commands   []string
	recipients []string
	message    string
	err        error
}

func TestMailerSendSyncBCCLocalFixture(t *testing.T) {
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer listener.Close()
	_, portText, err := net.SplitHostPort(listener.Addr().String())
	if err != nil {
		t.Fatal(err)
	}
	port, err := strconv.Atoi(portText)
	if err != nil {
		t.Fatal(err)
	}
	result := make(chan smtpFixtureResult, 1)
	go serveSMTPFixture(listener, result)

	config := &SmtpConfig{
		Username: "sender@example.test",
		Password: "fixture-password",
		Hostname: "localhost",
		Port:     port,
	}
	if got := config.SendSyncBCC([]string{"hidden@example.test"}, "fixture subject", "<p>fixture body</p>"); got != "" {
		t.Fatalf("SendSyncBCC returned %q", got)
	}

	select {
	case got := <-result:
		if got.err != nil {
			t.Fatal(got.err)
		}
		if strings.Join(got.recipients, ",") != "sender@example.test,hidden@example.test" {
			t.Fatalf("envelope recipients = %v", got.recipients)
		}
		authenticated := false
		for _, command := range got.commands {
			if strings.HasPrefix(command, "AUTH PLAIN ") {
				authenticated = true
				break
			}
		}
		if !authenticated {
			t.Fatalf("SMTP commands did not authenticate: %v", got.commands)
		}
		message, err := mail.ReadMessage(strings.NewReader(got.message))
		if err != nil {
			t.Fatal(err)
		}
		for _, field := range []string{"From", "To"} {
			address, err := mail.ParseAddress(message.Header.Get(field))
			if err != nil || address.Name != "" || address.Address != "sender@example.test" {
				t.Fatalf("%s header = %q, parse err = %v", field, message.Header.Get(field), err)
			}
			if !strings.Contains(got.message, field+": <sender@example.test>\r\n") {
				t.Fatalf("raw %s header did not preserve empty-name formatting: %q", field, got.message)
			}
		}
		if !strings.Contains(got.message, "Automated Software<br/>\r\n <sender@example.test>") {
			t.Fatalf("HTML signature did not preserve empty-name formatting: %q", got.message)
		}
		if message.Header.Get("Bcc") != "" {
			t.Fatalf("Bcc header leaked: %q", message.Header.Get("Bcc"))
		}
		body, err := io.ReadAll(quotedprintable.NewReader(message.Body))
		if err != nil {
			t.Fatal(err)
		}
		for _, want := range []string{"fixture body", "Sincerely", "sender@example.test"} {
			if !strings.Contains(string(body), want) {
				t.Fatalf("decoded HTML body %q does not contain %q", body, want)
			}
		}
	case <-time.After(5 * time.Second):
		t.Fatal("SMTP fixture did not complete")
	}
}

func TestMailerSendSyncAttachBCCMissingFileLocalFixture(t *testing.T) {
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer listener.Close()
	_, portText, err := net.SplitHostPort(listener.Addr().String())
	if err != nil {
		t.Fatal(err)
	}
	port, err := strconv.Atoi(portText)
	if err != nil {
		t.Fatal(err)
	}
	result := make(chan smtpFixtureResult, 1)
	go serveSMTPFixture(listener, result)

	config := &SmtpConfig{
		Username: "sender@example.test",
		Password: "fixture-password",
		Hostname: "localhost",
		Port:     port,
	}
	missingFile := filepath.Join(t.TempDir(), "missing.txt")
	if got := config.SendSyncAttachBCC([]string{"hidden@example.test"}, "missing attachment", "<p>body still sent</p>", []string{missingFile}); got != "" {
		t.Fatalf("SendSyncAttachBCC returned %q", got)
	}

	select {
	case got := <-result:
		if got.err != nil {
			t.Fatal(got.err)
		}
		if strings.Join(got.recipients, ",") != "sender@example.test,hidden@example.test" {
			t.Fatalf("envelope recipients = %v", got.recipients)
		}
		message, err := mail.ReadMessage(strings.NewReader(got.message))
		if err != nil {
			t.Fatal(err)
		}
		if contentType := strings.ToLower(message.Header.Get("Content-Type")); !strings.HasPrefix(contentType, "text/html") {
			t.Fatalf("missing attachment changed message Content-Type to %q", contentType)
		}
		if strings.Contains(got.message, filepath.Base(missingFile)) {
			t.Fatalf("missing attachment filename appeared in message: %q", got.message)
		}
	case <-time.After(5 * time.Second):
		t.Fatal("SMTP fixture did not receive message after missing attachment")
	}
}

func serveSMTPFixture(listener net.Listener, result chan<- smtpFixtureResult) {
	conn, err := listener.Accept()
	if err != nil {
		result <- smtpFixtureResult{err: err}
		return
	}
	defer conn.Close()
	_ = conn.SetDeadline(time.Now().Add(5 * time.Second))
	reader := bufio.NewReader(conn)
	writer := bufio.NewWriter(conn)
	writeLine := func(line string) error {
		if _, err := writer.WriteString(line + "\r\n"); err != nil {
			return err
		}
		return writer.Flush()
	}
	got := smtpFixtureResult{}
	if err := writeLine("220 localhost SMTP fixture"); err != nil {
		result <- smtpFixtureResult{err: err}
		return
	}
	for {
		line, err := reader.ReadString('\n')
		if err != nil {
			got.err = err
			result <- got
			return
		}
		line = strings.TrimSuffix(strings.TrimSuffix(line, "\n"), "\r")
		got.commands = append(got.commands, line)
		switch {
		case strings.HasPrefix(line, "EHLO "):
			err = writeLine("250-localhost")
			if err == nil {
				err = writeLine("250 AUTH PLAIN")
			}
		case strings.HasPrefix(line, "AUTH PLAIN "):
			var decoded []byte
			decoded, err = base64.StdEncoding.DecodeString(strings.TrimPrefix(line, "AUTH PLAIN "))
			if err == nil && string(decoded) != "\x00sender@example.test\x00fixture-password" {
				err = io.ErrUnexpectedEOF
			}
			if err == nil {
				err = writeLine("235 2.7.0 authenticated")
			}
		case strings.HasPrefix(line, "MAIL FROM:<"):
			err = writeLine("250 2.1.0 sender accepted")
		case strings.HasPrefix(line, "RCPT TO:<"):
			got.recipients = append(got.recipients, strings.TrimSuffix(strings.TrimPrefix(line, "RCPT TO:<"), ">"))
			err = writeLine("250 2.1.5 recipient accepted")
		case line == "DATA":
			err = writeLine("354 end with dot")
			if err == nil {
				var body strings.Builder
				for {
					var dataLine string
					dataLine, err = reader.ReadString('\n')
					if err != nil {
						break
					}
					dataLine = strings.TrimSuffix(strings.TrimSuffix(dataLine, "\n"), "\r")
					if dataLine == "." {
						break
					}
					if strings.HasPrefix(dataLine, "..") {
						dataLine = dataLine[1:]
					}
					body.WriteString(dataLine)
					body.WriteString("\r\n")
				}
				got.message = body.String()
				if err == nil {
					err = writeLine("250 2.0.0 queued")
				}
			}
		case line == "QUIT":
			err = writeLine("221 2.0.0 bye")
			got.err = err
			result <- got
			return
		default:
			err = io.ErrUnexpectedEOF
		}
		if err != nil {
			got.err = err
			result <- got
			return
		}
	}
}
