package W

import (
	"bytes"
	"io"
	"mime/multipart"
	"net/http"
	"net/textproto"
	"testing"
)

func TestContextUploadedFileSniffsContent(t *testing.T) {
	tests := []struct {
		name         string
		filename     string
		declaredType string
		content      []byte
		wantType     string
		wantExt      string
	}{
		{
			name:         "short text overrides declared image type",
			filename:     "Note.TXT",
			declaredType: "image/png",
			content:      []byte("small text upload"),
			wantType:     "text/plain; charset=utf-8",
			wantExt:      ".txt",
		},
		{
			name:         "png signature overrides declared text type",
			filename:     "Image.PNG",
			declaredType: "text/plain",
			content:      []byte("\x89PNG\r\n\x1a\nmore bytes"),
			wantType:     "image/png",
			wantExt:      ".png",
		},
		{
			name:         "sniffs at most 512 bytes",
			filename:     "Boundary.BIN",
			declaredType: "application/json",
			content:      append(bytes.Repeat([]byte("A"), 512), 0),
			wantType:     "text/plain; charset=utf-8",
			wantExt:      ".bin",
		},
		{
			name:         "empty file still returns metadata",
			filename:     "Empty.DAT",
			declaredType: "image/png",
			content:      []byte{},
			wantType:     "text/plain; charset=utf-8",
			wantExt:      ".dat",
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			var body bytes.Buffer
			writer := multipart.NewWriter(&body)
			header := make(textproto.MIMEHeader)
			header.Set("Content-Disposition", `form-data; name="upload"; filename="`+tt.filename+`"`)
			header.Set("Content-Type", tt.declaredType)
			part, err := writer.CreatePart(header)
			if err != nil {
				t.Fatal(err)
			}
			if _, err = part.Write(tt.content); err != nil {
				t.Fatal(err)
			}
			if err = writer.Close(); err != nil {
				t.Fatal(err)
			}

			ctx := &Context{RequestCtx: newTestRequestCtx("POST", "http://example.test/upload", body.String(), writer.FormDataContentType())}
			name, ext, contentType, reader := ctx.UploadedFile("upload")
			if reader == nil {
				t.Fatal("UploadedFile returned no reader")
			}
			defer reader.Close()
			gotContent, err := io.ReadAll(reader)
			if err != nil {
				t.Fatalf("read uploaded file: %v", err)
			}
			if name != tt.filename || ext != tt.wantExt || contentType != tt.wantType || !bytes.Equal(gotContent, tt.content) {
				t.Fatalf("UploadedFile() = (%q, %q, %q, %q), want (%q, %q, %q, %q)",
					name, ext, contentType, gotContent, tt.filename, tt.wantExt, tt.wantType, tt.content)
			}
			if got := http.DetectContentType(tt.content); got != tt.wantType {
				t.Fatalf("DetectContentType(%q) = %q, want %q", tt.content, got, tt.wantType)
			}
		})
	}
}
