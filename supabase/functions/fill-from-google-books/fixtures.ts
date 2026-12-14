// Reads a fixture from fixtures/ (see fixtures/README.md for which are real and which are made up for tests).
export async function fixture<T>(name: string): Promise<T> {
  return JSON.parse(await Deno.readTextFile(new URL(`./fixtures/${name}.json`, import.meta.url))) as T;
}
