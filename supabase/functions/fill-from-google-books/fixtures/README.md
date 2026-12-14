# Fixtures

- `quota-exceeded.json`: a real Google Books response (14 Dec 2026): what Google sends when there's no API key
  or the day's quota is used up.
- `volumes-*.json`: **made up for tests**, in the shape Google's API documents for `volumes?q=isbn:`. Google allows
  no requests without an API key, so no real records could be saved. The ISBNs are real; the ids
  (`TEST-…`), publishers and descriptions are not. Replace them with real responses once the key exists, the way
  `import-open-library/fixtures` holds real Open Library records.
