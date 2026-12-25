-- এই SQL কোডটা Supabase Dashboard -> SQL Editor এ গিয়ে Run করবে

-- ধাপ ১: profiles টেবিল তৈরি
create table profiles (
  id uuid references auth.users on delete cascade primary key,
  name text not null,
  username text unique not null,
  email text not null,
  created_at timestamp with time zone default now()
);

-- ধাপ ২: Row Level Security চালু করা
alter table profiles enable row level security;

-- ধাপ ৩: যে কেউ শুধু username দেখে email lookup করতে পারবে (login এর জন্য দরকার)
create policy "Anyone can read profiles for login lookup"
on profiles for select
using (true);

-- ধাপ ৪: শুধু নিজের profile নিজে update করতে পারবে
create policy "Users can update their own profile"
on profiles for update
using (auth.uid() = id);

-- ধাপ ৫ (গুরুত্বপূর্ণ ফিক্স): নতুন user সাইনআপ করলেই profiles টেবিলে
-- automatic row বানানোর জন্য trigger function।
-- এটা "security definer" হওয়ায় RLS bypass করে চলে, তাই
-- email confirmation চালু থাকলেও (session না থাকলেও) কাজ করবে।
-- Google দিয়ে sign in করলে username মেটাডেটায় থাকে না, তখন
-- email এর প্রথম অংশ + random অংশ দিয়ে একটা username বানিয়ে দেওয়া হয়
-- (পরে ইউজার চাইলে নিজে বদলাতে পারবে)।
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  new_username text;
begin
  new_username := new.raw_user_meta_data ->> 'username';
  if new_username is null or new_username = '' then
    new_username := split_part(new.email, '@', 1) || '_' || substr(new.id::text, 1, 6);
  end if;

  insert into public.profiles (id, name, username, email)
  values (
    new.id,
    coalesce(
      new.raw_user_meta_data ->> 'name',
      new.raw_user_meta_data ->> 'full_name', -- Google OAuth এই key ব্যবহার করে
      ''
    ),
    new_username,
    new.email
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ধাপ ৬: username case-insensitive unique করা
-- ("John" এবং "john" কে একই username হিসেবে ধরবে)
alter table profiles drop constraint profiles_username_key;
create unique index profiles_username_lower_idx on profiles (lower(username));
