// Who may call the import jobs. Run: deno test --allow-read
import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { callerKey, databaseKey, hasSecretKey, sameSecret, secretKeys } from "./keys.ts";

const env = (vars: Record<string, string>) => (name: string) => vars[name];
const req = (headers: Record<string, string>) => new Request("https://example.test/", { method: "POST", headers });

Deno.test("secret keys: named ones (default first), then the single and legacy keys, no blanks or repeats", () => {
  const keys = secretKeys(env({
    SUPABASE_SECRET_KEYS: JSON.stringify({ automations: "sb_secret_b", default: "sb_secret_a", blank: " " }),
    SUPABASE_SECRET_KEY: "sb_secret_a",
    SUPABASE_SERVICE_ROLE_KEY: "eyJlegacy",
  }));
  assertEquals(keys, ["sb_secret_a", "sb_secret_b", "eyJlegacy"]);
  assertEquals(secretKeys(env({ SUPABASE_SECRET_KEYS: "not json", SUPABASE_SERVICE_ROLE_KEY: "eyJlegacy" })), [
    "eyJlegacy",
  ]);
  assertEquals(secretKeys(env({})), []);
});

Deno.test("the database key is the default secret key, else the legacy key, else an error", () => {
  assertEquals(
    databaseKey(env({ SUPABASE_SECRET_KEYS: '{"default":"sb_secret_a"}', SUPABASE_SERVICE_ROLE_KEY: "eyJ" })),
    "sb_secret_a",
  );
  assertEquals(databaseKey(env({ SUPABASE_SERVICE_ROLE_KEY: "eyJlegacy" })), "eyJlegacy");
  assertThrows(() => databaseKey(env({})));
});

Deno.test("the caller's key comes from apikey, else the bearer token", () => {
  assertEquals(callerKey(req({ apikey: "sb_secret_a", Authorization: "Bearer other" })), "sb_secret_a");
  assertEquals(callerKey(req({ Authorization: "Bearer eyJlegacy" })), "eyJlegacy");
  assertEquals(callerKey(req({ Authorization: "Basic abc" })), "");
  assertEquals(callerKey(req({})), "");
});

Deno.test("only a project secret key gets in", () => {
  const keys = ["sb_secret_a", "eyJlegacy"];
  assertEquals(hasSecretKey(req({ apikey: "sb_secret_a" }), keys), true);
  assertEquals(hasSecretKey(req({ Authorization: "Bearer eyJlegacy" }), keys), true);
  assertEquals(hasSecretKey(req({ apikey: "sb_publishable_x", Authorization: "Bearer sb_publishable_x" }), keys), false);
  assertEquals(hasSecretKey(req({ apikey: "sb_secret_" }), keys), false);
  assertEquals(hasSecretKey(req({}), keys), false);
  assertEquals(hasSecretKey(req({}), []), false);
  assertEquals(sameSecret("abc", "abc"), true);
  assertEquals(sameSecret("abc", "abd"), false);
  assertEquals(sameSecret("abc", "abcd"), false);
});
