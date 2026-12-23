package domain

import "context"

type RequestCommon struct {
	TracerContext context.Context `json:"-"`
	SessionToken  string          `json:"-" query:"sessionToken" form:"sessionToken"`
	UploadName    string          `json:"-"`
	UploadType    string          `json:"-"`
	UploadSize    int64           `json:"-"`
	UploadBody    string          `json:"-"`
}

type ResponseCommon struct {
	StatusCode int    `json:"-"`
	Error      string `json:"error,omitempty"`
	HeaderName string `json:"-"`
	Header     string `json:"-"`
	Session    string `json:"-"`
}

func (r *ResponseCommon) SetError(code int, message string) {
	r.StatusCode = code
	r.Error = message
}

type Echo_In struct {
	RequestCommon
	User  string `json:"user" query:"user" form:"user"`
	Name  string `json:"name" query:"name" form:"name"`
	Count int    `json:"count" query:"count" form:"count"`
}

type Echo_Out struct {
	ResponseCommon
	User       string `json:"user"`
	Name       string `json:"name"`
	Count      int    `json:"count"`
	SeenCookie string `json:"seenCookie"`
}

const Echo_Url = "/echo/:user"

func (d *Domain) Echo(in *Echo_In) *Echo_Out {
	out := &Echo_Out{User: in.User, Name: in.Name, Count: in.Count, SeenCookie: in.SessionToken}
	out.Session = "rotated-" + in.SessionToken
	out.HeaderName = "X-Route"
	out.Header = "echo"
	return out
}

type Upload_In struct {
	RequestCommon
	Note string `json:"note" query:"note" form:"note"`
}

type Upload_Out struct {
	ResponseCommon
	Name        string `json:"name"`
	ContentType string `json:"contentType"`
	Size        int64  `json:"size"`
	Body        string `json:"body"`
	Note        string `json:"note"`
}

const Upload_Url = "/upload"

func (d *Domain) Upload(in *Upload_In) *Upload_Out {
	return &Upload_Out{
		Name:        in.UploadName,
		ContentType: in.UploadType,
		Size:        in.UploadSize,
		Body:        in.UploadBody,
		Note:        in.Note,
	}
}

type Fail_In struct{ RequestCommon }

type Fail_Out struct{ ResponseCommon }

const Fail_Url = "/fail"

func (d *Domain) Fail(_ *Fail_In) *Fail_Out {
	out := &Fail_Out{}
	out.SetError(409, "deliberate route error")
	out.HeaderName = "X-Route"
	out.Header = "fail"
	return out
}

type Domain struct{}

func NewDomain() *Domain { return &Domain{} }

func (o *Echo_Out) W2ResponseCommon() *ResponseCommon   { return &o.ResponseCommon }
func (o *Upload_Out) W2ResponseCommon() *ResponseCommon { return &o.ResponseCommon }
func (o *Fail_Out) W2ResponseCommon() *ResponseCommon   { return &o.ResponseCommon }
