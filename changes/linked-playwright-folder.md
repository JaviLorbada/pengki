- Pengki leaves Playwright's browsers alone when their cache folder is a link to
  another folder, as it does with every other linked cache. Before, it could
  clean them when a Playwright MCP profile was there too.
