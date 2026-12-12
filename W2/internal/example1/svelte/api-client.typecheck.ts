import { api, createApiClient, type ApiInteger, type ApiIntegerInput } from "./api-client.js";

const requestId: ApiIntegerInput = 9223372036854775807n;
const responseId: ApiInteger = "18446744073709551615";
void requestId;
void responseId;

void api.UserLogin({ email: "user@example.test", password: "secret" });
void api.LoadTestRead({ id: "18446744073709551615" });
void api.UserList({ limit: 25, offset: 0 }).then(response => {
	const id: ApiInteger = response.users[0]?.createdAt ?? 0;
	return id;
});

const customApi = createApiClient({ routes: { Echo: "/echo/:id" } });
void customApi.Echo({ id: "42" });
// @ts-expect-error custom route maps do not expose default example routes
void customApi.Health();

// @ts-expect-error uint32 request fields remain numbers
void api.UserList({ limit: "25", offset: 0 });
