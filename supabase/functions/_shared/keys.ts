// Which keys may call the import jobs, and which key the jobs use for the database.
//
// Supabase issues secret keys ("sb_secret_..."), given to every function as SUPABASE_SECRET_KEYS, a JSON object of
// key name to key. Projects that still have legacy API keys also get the service_role JWT as
// SUPABASE_SERVICE_ROLE_KEY. Any of them is accepted, sent as the `apikey` header or as "Authorization: Bearer".
// Publishable keys and user tokens never match. These functions run with verify_jwt off (config.jsonc), because a
// secret key is not a JWT, so this check is the only gate: keep it.

type Env = (name: string) => string | undefined;

/** Every secret key the project has: the named ones first ("default" leading), then the single and legacy ones. */
export function secretKeys(env: Env): string[] {
  const keys: string[] = [];
  try {
    const named = JSON.parse(env("SUPABASE_SECRET_KEYS") ?? "{}") as Record<string, unknown>;
    const names = Object.keys(named).sort((a, b) => Number(b === "default") - Number(a === "default"));
    for (const name of names) {
      const key = named[name];
      if (typeof key === "string" && key.trim() !== "") keys.push(key.trim());
    }
  } catch {
    // Not JSON: fall through to the single keys.
  }
  for (const name of ["SUPABASE_SECRET_KEY", "SUPABASE_SERVICE_ROLE_KEY"]) {
    const key = env(name)?.trim();
    if (key) keys.push(key);
  }
  return [...new Set(keys)];
}

/** The key the function uses for its own database calls: the default secret key, else the legacy one. */
export function databaseKey(env: Env): string {
  const key = secretKeys(env)[0];
  if (key === undefined) throw new Error("no secret key in the function's environment");
  return key;
}

/** The key the caller sent: the apikey header, else the bearer token. */
export function callerKey(req: Request): string {
  const apikey = req.headers.get("apikey")?.trim();
  if (apikey) return apikey;
  const auth = req.headers.get("Authorization") ?? "";
  return auth.startsWith("Bearer ") ? auth.slice("Bearer ".length).trim() : "";
}

/** Compares in constant time, so a key can't be guessed from response timing. */
export function sameSecret(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0;
}

/** True when the request carries one of the project's secret keys. Checks every key, so timing says nothing. */
export function hasSecretKey(req: Request, keys: string[]): boolean {
  const sent = callerKey(req);
  let match = false;
  for (const key of keys) match = sameSecret(sent, key) || match;
  return sent !== "" && match;
}
