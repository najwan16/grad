-- Run once after deployment; enable pg_cron and pg_net from Database > Extensions.
-- Store these values in Vault, never commit their real values.
select vault.create_secret('https://YOUR-DEPLOYMENT.vercel.app/api/cron','grad_cron_url');
select vault.create_secret('YOUR_CRON_SECRET','grad_cron_secret');
select cron.schedule('grad-journey-every-five-minutes','*/5 * * * *',$$
  select net.http_post(url:=(select decrypted_secret from vault.decrypted_secrets where name='grad_cron_url'),
  headers:=jsonb_build_object('Content-Type','application/json','Authorization','Bearer '||(select decrypted_secret from vault.decrypted_secrets where name='grad_cron_secret')),
  body:='{}'::jsonb);
$$);
