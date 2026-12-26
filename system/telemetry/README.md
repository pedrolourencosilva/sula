# The server of the usage statistics

A Cloudflare Worker with a D1 database, both on the free plan. `address` has where it is, and sula reads it: while it is empty, sula
asks nothing and sends nothing.

After a change to `worker.js`, run `npx wrangler deploy` here. To set it up again somewhere else:

```sh
npx wrangler login --scopes account:read user:read workers_scripts:write d1:write
npx wrangler d1 create sula-telemetry --jurisdiction eu   # the EU can only be chosen here; put its id in wrangler.toml
npx wrangler d1 execute sula-telemetry --remote --file schema.sql
npx wrangler deploy
```

Then write the address it says in `address`. To see the last weeks:

```sh
npx wrangler d1 execute sula-telemetry --remote --file results.sql
```
