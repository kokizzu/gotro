package W

import (
	"bufio"
	"crypto/hmac"
	"crypto/md5"
	"encoding/base64"
	"fmt"
	"net"
	"strconv"
	"strings"
	"testing"
	"time"

	"github.com/jordan-wright/email"
)

func TestMailerSendRawCRAMMD5LocalFixture(t *testing.T) {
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
	go serveSMTPCRAMMD5Fixture(listener, result)

	config := &SmtpConfig{
		Username: "sender@example.test",
		Password: "fixture-password",
		Hostname: "localhost",
		Port:     port,
	}
	message := email.NewEmail()
	message.From = "sender@example.test"
	message.To = []string{"recipient@example.test"}
	message.Subject = "CRAM-MD5 local fixture"
	message.HTML = []byte("<p>CRAM-MD5 body</p>")
	if err := config.SendRaw(message); err != nil {
		t.Fatalf("SendRaw returned %v", err)
	}

	select {
	case got := <-result:
		if got.err != nil {
			t.Fatal(got.err)
		}
		if strings.Join(got.recipients, ",") != "recipient@example.test" {
			t.Fatalf("envelope recipients = %v", got.recipients)
		}
		if !strings.Contains(got.message, "Subject: CRAM-MD5 local fixture\r\n") || !strings.Contains(got.message, "CRAM-MD5 body") {
			t.Fatalf("unexpected CRAM-MD5 message: %q", got.message)
		}
	case <-time.After(5 * time.Second):
		t.Fatal("SMTP CRAM-MD5 fixture did not complete")
	}
}

func serveSMTPCRAMMD5Fixture(listener net.Listener, result chan<- smtpFixtureResult) {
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
	if err := writeLine("220 localhost SMTP CRAM-MD5 fixture"); err != nil {
		result <- smtpFixtureResult{err: err}
		return
	}
	const challenge = "<1896.697170952@postoffice.reston.mci.net>"
	data := false
	for {
		line, err := reader.ReadString('\n')
		if err != nil {
			got.err = err
			result <- got
			return
		}
		line = strings.TrimSuffix(strings.TrimSuffix(line, "\n"), "\r")
		if data {
			if line == "." {
				data = false
				if err := writeLine("250 2.0.0 queued"); err != nil {
					got.err = err
					result <- got
					return
				}
			} else {
				got.message += strings.TrimPrefix(line, ".") + "\r\n"
			}
			continue
		}
		got.commands = append(got.commands, line)
		switch {
		case strings.HasPrefix(line, "EHLO "):
			err = writeLine("250-localhost")
			if err == nil {
				err = writeLine("250 AUTH CRAM-MD5")
			}
		case line == "AUTH CRAM-MD5":
			err = writeLine("334 " + base64.StdEncoding.EncodeToString([]byte(challenge)))
			if err == nil {
				var response string
				response, err = reader.ReadString('\n')
				response = strings.TrimSuffix(strings.TrimSuffix(response, "\n"), "\r")
				got.commands = append(got.commands, response)
				decoded, decodeErr := base64.StdEncoding.DecodeString(response)
				mac := hmac.New(md5.New, []byte("fixture-password"))
				_, _ = mac.Write([]byte(challenge))
				want := fmt.Sprintf("sender@example.test %x", mac.Sum(nil))
				if err != nil {
					break
				}
				if decodeErr != nil || string(decoded) != want {
					got.err = fmt.Errorf("CRAM-MD5 response = %q, want %q (decode err %v)", decoded, want, decodeErr)
					_ = writeLine("535 5.7.8 invalid CRAM-MD5 response")
					result <- got
					return
				}
				err = writeLine("235 2.7.0 authenticated")
			}
		case strings.HasPrefix(line, "MAIL FROM:<"):
			err = writeLine("250 2.1.0 sender accepted")
		case strings.HasPrefix(line, "RCPT TO:<"):
			got.recipients = append(got.recipients, strings.TrimSuffix(strings.TrimPrefix(line, "RCPT TO:<"), ">"))
			err = writeLine("250 2.1.5 recipient accepted")
		case line == "DATA":
			data = true
			err = writeLine("354 end with dot")
		case line == "QUIT":
			err = writeLine("221 2.0.0 bye")
			result <- got
			return
		default:
			err = fmt.Errorf("unexpected SMTP command %q", line)
		}
		if err != nil {
			got.err = err
			result <- got
			return
		}
	}
}
