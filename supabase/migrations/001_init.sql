-- Run once in a fresh Supabase project SQL editor.
create extension if not exists pgcrypto;
create table public.profiles(id uuid primary key references auth.users on delete cascade, full_name text not null, role text not null unique check(role in ('worker','supervisor')), whatsapp text, whatsapp_opt_in boolean not null default false, created_at timestamptz not null default now());
create function public.app_role() returns text language sql stable security definer set search_path=public as $$select role from profiles where id=auth.uid()$$;
create table public.tasks(id uuid primary key default gen_random_uuid(), title text not null check(length(title) between 1 and 250), description text not null default '', category text not null default 'Akademik', task_date date not null default (now() at time zone 'Asia/Makassar')::date, due_at timestamptz, priority text not null default 'normal' check(priority in ('normal','high','low')), status text not null default 'not_started' check(status in ('not_started','in_progress','completed')), evidence_required boolean not null default false, created_by uuid not null references profiles default auth.uid(), completed_at timestamptz, created_at timestamptz not null default now());
create table public.task_updates(id uuid primary key default gen_random_uuid(),task_id uuid not null references tasks on delete cascade,user_id uuid not null references profiles default auth.uid(),note text not null default '',external_url text,created_at timestamptz default now(),check(length(trim(note))>0 or external_url is not null));
create table public.task_files(id uuid primary key default gen_random_uuid(),task_id uuid not null references tasks on delete cascade,uploaded_by uuid not null references profiles default auth.uid(),storage_path text unique not null,file_name text not null,mime_type text,created_at timestamptz default now());
create table public.documents(id uuid primary key default gen_random_uuid(),title text not null unique,description text not null default '',status text not null default 'not_started' check(status in ('not_started','in_progress','completed','needs_update')),deadline date,note text not null default '',updated_at timestamptz default now());
create table public.study_settings(user_id uuid primary key references profiles default auth.uid(),start_date date,notes text not null default '',research text not null default '',updated_at timestamptz default now());
create table public.question_attempts(id uuid primary key default gen_random_uuid(),user_id uuid not null references profiles default auth.uid(),question_id text not null,category text not null,selected_answer text not null,is_correct boolean not null,mode text not null default 'practice',answered_at timestamptz not null default now());
create table public.study_sessions(id uuid primary key default gen_random_uuid(),user_id uuid not null references profiles default auth.uid(),mode text not null,study_day date not null,score integer not null,total integer not null check(total>0),created_at timestamptz default now(),check(score>=0 and score<=total));
create unique index daily_once on study_sessions(user_id,study_day) where mode='daily';
create table public.vocabulary_progress(user_id uuid not null references profiles default auth.uid(),word text not null,box integer not null default 0 check(box between 0 and 4),next_review date not null,primary key(user_id,word));
create table public.activity(id uuid primary key default gen_random_uuid(),actor uuid not null references profiles,kind text not null,message text not null,created_at timestamptz not null default now());
create table public.notifications(id uuid primary key default gen_random_uuid(),recipient_id uuid not null references profiles,type text not null,title text not null,message text not null,related_task_id uuid references tasks on delete set null,is_read boolean not null default false,created_at timestamptz not null default now(),dedup_key text unique);
create table public.whatsapp_outbox(id uuid primary key default gen_random_uuid(),recipient_id uuid not null references profiles,kind text not null check(kind in ('completion','inactivity')),title text not null,created_at timestamptz not null default now(),dedup_key text unique not null,status text not null default 'pending' check(status in ('pending','sending','sent','failed')),attempts integer not null default 0,locked_at timestamptz,sent_at timestamptz,last_error text);
create function public.emit_event(who uuid,k text,msg text,wa boolean default false,task uuid default null) returns void language plpgsql security definer set search_path=public as $$declare target uuid; ev uuid;begin
insert into activity(actor,kind,message) values(who,k,msg) returning id into ev;
select id into target from profiles where role=case when (select role from profiles where id=who)='worker' then 'supervisor' else 'worker' end;
if target is not null and k in ('completed','note','file','comment','daily','task_created','document') then
insert into notifications(recipient_id,type,title,message,related_task_id) values(target,k,case k when 'completed' then 'Tugas selesai' when 'daily' then 'Latihan harian selesai' when 'comment' then 'Komentar baru' else 'Aktivitas baru' end,msg,task);
end if;
if wa and target is not null and (select whatsapp_opt_in and whatsapp is not null from profiles where id=target) then insert into whatsapp_outbox(recipient_id,kind,title,dedup_key) values(target,'completion',msg,'event:'||ev);end if;
end$$;
revoke all on function public.emit_event(uuid,text,text,boolean,uuid) from public,anon,authenticated;
create function public.task_guard() returns trigger language plpgsql security definer set search_path=public as $$begin
if TG_OP='INSERT' then new.created_by=auth.uid();new.status='not_started';new.completed_at=null;
elsif app_role()='supervisor' and (new.status<>old.status or new.completed_at is distinct from old.completed_at) then raise exception 'Hanya Najwan boleh mengubah status tugas';
end if;
if TG_OP='UPDATE' then new.created_by=old.created_by;new.created_at=old.created_at;new.completed_at=old.completed_at;end if;
if TG_OP='UPDATE' and new.status='completed' and old.status<>'completed' then
if new.evidence_required and not exists(select 1 from task_files where task_id=new.id) and not exists(select 1 from task_updates u join profiles p on p.id=u.user_id where u.task_id=new.id and p.role='worker') then raise exception 'Tambahkan bukti atau catatan terlebih dahulu';end if;
new.completed_at=now();
elsif new.status<>'completed' then new.completed_at=null;end if;
return new;end$$;
create trigger task_guard before insert or update on tasks for each row execute function task_guard();
create function public.task_event() returns trigger language plpgsql security definer set search_path=public as $$begin
if TG_OP='INSERT' then perform emit_event(auth.uid(),'task_created','Tugas baru: '||new.title,false,new.id);
elsif new.status='completed' and old.status<>'completed' then perform emit_event(auth.uid(),'completed','Najwan menyelesaikan: '||new.title,true,new.id);
elsif new.status<>old.status then perform emit_event(auth.uid(),'task_status','Status tugas: '||new.title,false,new.id);end if;return new;end$$;
create trigger task_event after insert or update on tasks for each row execute function task_event();
create function public.other_event() returns trigger language plpgsql security definer set search_path=public as $$begin
if TG_TABLE_NAME='task_updates' then perform emit_event(auth.uid(),case when app_role()='worker' then 'note' else 'comment' end,case when app_role()='worker' then 'Najwan menambahkan catatan tugas' else 'Nawwa memberi komentar' end,false,new.task_id);
elsif TG_TABLE_NAME='task_files' then perform emit_event(auth.uid(),'file','Najwan menambahkan bukti tugas',false,new.task_id);
elsif TG_TABLE_NAME='documents' then new.updated_at=now();perform emit_event(auth.uid(),'document','Najwan memperbarui dokumen: '||new.title);
elsif TG_TABLE_NAME='question_attempts' then perform emit_event(auth.uid(),'answer','Latihan '||new.category);
elsif TG_TABLE_NAME='study_sessions' then perform emit_event(auth.uid(),case when new.mode='daily' then 'daily' else 'session' end,'Najwan menyelesaikan latihan: '||new.score||'/'||new.total,new.mode='daily');
elsif TG_TABLE_NAME='vocabulary_progress' then perform emit_event(auth.uid(),'vocab','Najwan belajar kosakata');
end if;return new;end$$;
create trigger update_event after insert on task_updates for each row execute function other_event();
create trigger file_event after insert on task_files for each row execute function other_event();
create trigger doc_event before update on documents for each row execute function other_event();
create trigger attempt_event after insert on question_attempts for each row execute function other_event();
create trigger session_event after insert on study_sessions for each row execute function other_event();
create trigger vocab_event after insert or update on vocabulary_progress for each row execute function other_event();
do $$declare t text;begin foreach t in array array['profiles','tasks','task_updates','task_files','documents','study_settings','question_attempts','study_sessions','vocabulary_progress','activity','notifications','whatsapp_outbox'] loop execute format('alter table public.%I enable row level security',t);end loop;end$$;
create policy p_self on profiles for select to authenticated using(id=auth.uid());
do $$declare t text;begin foreach t in array array['tasks','task_updates','task_files','documents','study_settings','question_attempts','study_sessions','vocabulary_progress','activity'] loop execute format('create policy read_pair on public.%I for select to authenticated using (public.app_role() in (''worker'',''supervisor''))',t);end loop;end$$;
create policy task_create on tasks for insert to authenticated with check(app_role() in ('worker','supervisor') and created_by=auth.uid());
create policy task_edit on tasks for update to authenticated using(app_role() in ('worker','supervisor')) with check(app_role() in ('worker','supervisor'));
create policy task_notes on task_updates for insert to authenticated with check(app_role() in ('worker','supervisor') and user_id=auth.uid());
create policy task_files_insert on task_files for insert to authenticated with check(app_role()='worker' and uploaded_by=auth.uid() and split_part(storage_path,'/',1)=auth.uid()::text);
create policy doc_edit on documents for update to authenticated using(app_role()='worker') with check(app_role()='worker');
do $$declare t text;begin foreach t in array array['study_settings','vocabulary_progress'] loop execute format('create policy write_own on public.%I for all to authenticated using (app_role()=''worker'' and user_id=auth.uid()) with check (app_role()=''worker'' and user_id=auth.uid())',t);end loop;foreach t in array array['question_attempts','study_sessions'] loop execute format('create policy insert_own on public.%I for insert to authenticated with check (app_role()=''worker'' and user_id=auth.uid())',t);end loop;end$$;
create policy read_notifications on notifications for select to authenticated using(recipient_id=auth.uid());
create policy mark_notifications on notifications for update to authenticated using(recipient_id=auth.uid()) with check(recipient_id=auth.uid());
revoke update on notifications from authenticated;
grant update(is_read) on notifications to authenticated;
insert into storage.buckets(id,name,public,file_size_limit) values('evidence','evidence',false,10485760) on conflict do nothing;
create policy evidence_read on storage.objects for select to authenticated using(bucket_id='evidence' and app_role() in ('worker','supervisor'));
create policy evidence_insert on storage.objects for insert to authenticated with check(bucket_id='evidence' and app_role()='worker' and (storage.foldername(name))[1]=auth.uid()::text);
insert into documents(title,description) values ('KTP / paspor','Identitas'),('Pasfoto terbaru','Sesuai ketentuan program'),('Biodata','Informasi pendaftaran'),('Ijazah / surat lulus','Konfirmasi skema Fast Track'),('Transkrip akademik','Nilai dan IPK'),('Surat rekomendasi','Dosen pembimbing'),('Sertifikat bahasa Inggris','Cek jenis, skor, dan masa berlaku'),('Sertifikat TPA','Cek ketentuan program'),('CV','Pengalaman dan portofolio'),('Proposal / sinopsis riset','Topik dan rencana riset'),('Dokumen kesehatan','Jika diminta'),('Pernyataan pembiayaan','Jika diminta'),('Dokumen khusus program','Verifikasi laman resmi FILKOM UB');
-- Cron-only functions: one reminder per idle spell and daily deadline reminder in-app.
create function public.enqueue_reminders() returns void language plpgsql security definer set search_path=public as $$declare w profiles;s profiles;last_at timestamptz; key text; today date; t tasks;begin
select * into w from profiles where role='worker';select * into s from profiles where role='supervisor';if w.id is null or s.id is null then return;end if;
select greatest(w.created_at,coalesce(max(created_at),w.created_at)) into last_at from activity where actor=w.id;
if now()-last_at>=interval '24 hours' then
key='idle:'||w.id||':'||extract(epoch from last_at)::text;
insert into notifications(recipient_id,type,title,message,dedup_key) values(s.id,'inactivity','Tidak ada aktivitas 24 jam','Najwan belum mencatat aktivitas selama minimal 24 jam.',key) on conflict(dedup_key) do nothing;
if s.whatsapp_opt_in and s.whatsapp is not null then insert into whatsapp_outbox(recipient_id,kind,title,dedup_key) values(s.id,'inactivity','Najwan belum mencatat aktivitas selama minimal 24 jam.',key) on conflict(dedup_key) do nothing;end if;
end if;
today=(now() at time zone 'Asia/Makassar')::date;
for t in select * from tasks where status<>'completed' and (task_date<=today or due_at<=now()+interval '24 hours') loop
insert into notifications(recipient_id,type,title,message,related_task_id,dedup_key) values(w.id,'reminder','Pengingat tugas',t.title,t.id,'reminder:'||t.id||':'||today) on conflict(dedup_key) do nothing;
end loop;end$$;
revoke all on function public.enqueue_reminders() from public,anon,authenticated;
grant execute on function public.enqueue_reminders() to service_role;
create function public.claim_whatsapp() returns setof whatsapp_outbox language sql security definer set search_path=public as $$ update whatsapp_outbox set status='sending',locked_at=now(),attempts=attempts+1 where id in (select id from whatsapp_outbox where status='pending' and attempts<3 order by created_at limit 20 for update skip locked) returning * $$;
revoke all on function public.claim_whatsapp() from public,anon,authenticated;
grant execute on function public.claim_whatsapp() to service_role;
create function public.save_study_session(p_mode text,p_score integer,p_total integer,p_answers jsonb) returns uuid language plpgsql set search_path=public as $$declare sid uuid;begin
if app_role()<>'worker' or auth.uid() is null then raise exception 'Akses ditolak';end if;
if p_mode not in ('daily','practice','review','exam') or jsonb_array_length(p_answers)<>p_total or p_total not between 1 and 50 or p_score<>(select count(*) from jsonb_array_elements(p_answers) x where (x->>'is_correct')::boolean) then raise exception 'Sesi tidak valid';end if;
insert into study_sessions(mode,study_day,score,total) values(p_mode,(now() at time zone 'Asia/Makassar')::date,p_score,p_total) returning id into sid;
insert into question_attempts(question_id,category,selected_answer,is_correct,mode)
select x->>'question_id',x->>'category',x->>'selected_answer',(x->>'is_correct')::boolean,p_mode from jsonb_array_elements(p_answers) x;
return sid;end$$;
revoke all on function public.save_study_session(text,integer,integer,jsonb) from public,anon;
grant execute on function public.save_study_session(text,integer,integer,jsonb) to authenticated;
-- Explicit privileges (RLS remains the enforcement boundary).
grant usage on schema public to authenticated;
grant select on profiles,tasks,task_updates,task_files,documents,study_settings,question_attempts,study_sessions,vocabulary_progress,activity,notifications to authenticated;
grant insert,update on tasks to authenticated;
grant insert on task_updates,task_files,question_attempts,study_sessions to authenticated;
grant update on documents to authenticated;
grant insert,update on study_settings,vocabulary_progress to authenticated;
grant select,update on whatsapp_outbox to service_role;
grant select on profiles to service_role;
revoke all on whatsapp_outbox from anon,authenticated;
