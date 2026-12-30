-- First create two users in Supabase Dashboard > Authentication > Users.
-- Confirm the email addresses. Supply actual emails privately in this editor.
-- Enable WhatsApp only after recipient consent and Meta setup; store number in E.164
-- e.g. +62... (do not commit private phone number). Default opt-in is FALSE.
insert into public.profiles(id,full_name,role)
select id,'Najwan','worker' from auth.users where email='naje1612@gmail.com'
on conflict(id) do nothing;
insert into public.profiles(id,full_name,role)
select id,'Nawwa','supervisor' from auth.users where email='hafizanashwa@gmail.com'
on conflict(id) do nothing;
-- update public.profiles set whatsapp='+62...', whatsapp_opt_in=true where role='supervisor';
-- Verify two profiles (without displaying contacts):
select full_name,role from public.profiles;
