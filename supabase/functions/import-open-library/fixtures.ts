// Reads a saved Open Library record from fixtures/ (real responses, fetched 13 Dec 2026).
export async function fixture<T>(name: string): Promise<T> {
  return JSON.parse(await Deno.readTextFile(new URL(`./fixtures/${name}.json`, import.meta.url))) as T;
}
