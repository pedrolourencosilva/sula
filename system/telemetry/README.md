# The server of the usage statistics

A Cloudflare Worker with a D1 database, both on the free plan. `address` has where it is, and sula reads it: while it is empty, sula
asks nothing and sends nothing.

To set it up, in this folder:

```sh
npx wrangler login
npx wrangler d1 create sula-telemetry --jurisdiction eu   # the EU can only be chosen here; put its id in wrangler.toml
npx wrangler d1 execute sula-telemetry --remote --file schema.sql
npx wrangler deploy
```

Then write the address it says in `address`. To see the last weeks:

```sh
npx wrangler d1 execute sula-telemetry --remote --file results.sql
```
