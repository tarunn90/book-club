# Chairman Tarun's Literature Committee

A single-page book club app styled as a 1960s constructivist propaganda poster. Built with HTML, Tailwind CSS (CDN) and vanilla JavaScript, backed by Supabase.

- **Schedule the next meeting:** enter your name and toggle your availability on the dates the host has proposed. Only the host can add dates (see below).
- **Nominate & vote:** submit one book each (enforced by the database, by name), edit or withdraw it any time, and cast a ranked ballot with Move Up / Move Down buttons (one ballot per person, updatable).
- **Calculate Party Mandate:** instant-runoff tally with round-by-round results, eliminations and tie-break notes.

## Files

| File | Purpose |
| --- | --- |
| `index.html` | The whole app (markup, styles, JavaScript) |
| `schema.sql` | Supabase tables and row-level security policies |
| `Vly50G0MEQ.jpg` | Hero poster artwork (must sit next to `index.html`) |

## Setup

### 1. Create a Supabase project

Sign up at [supabase.com](https://supabase.com) and create a new project.

### 2. Run the SQL schema

1. In your Supabase dashboard, open **SQL Editor → New query**.
2. Paste the entire contents of `schema.sql` and click **Run**.

This creates four tables (`meeting_dates`, `availability`, `books`, `ballots`) and enables row-level security with policies that let the public `anon` key read, insert and update (but not delete). The exception is `meeting_dates`, which the public key can only read. The script is safe to re-run.

### 3. Paste your Supabase URL and anon key

1. In Supabase, go to **Project Settings → API**.
2. Copy the **Project URL** and the **anon / public** key.
3. Open `index.html` and find this block near the bottom, in the `<script>` section:

   ```js
   const SUPABASE_URL = 'https://YOUR-PROJECT.supabase.co';
   const SUPABASE_ANON_KEY = 'YOUR-ANON-PUBLIC-KEY';
   ```

4. Replace the two placeholder values with yours.

The anon key is designed to be public, but never put the `service_role` key in this file.

### 4. Run it

Open `index.html` in a browser, or host the folder on any static host (GitHub Pages, Netlify, Cloudflare Pages). If you serve it locally, `python3 -m http.server` works too.

## Adding meeting dates (host only)

The website has no form for adding dates, and the database rejects date inserts from the public key. Only someone signed in to the Supabase dashboard can add them:

- **Table Editor:** open `meeting_dates`, click **Insert → Insert row**, fill in `proposed_for` and `proposed_by` (your name), and save.
- **SQL Editor:** run this, changing the dates:

  ```sql
  insert into public.meeting_dates (proposed_for, proposed_by) values
    ('2027-03-06 12:00:00-08', 'Tarun'),
    ('2027-03-07 12:00:00-08', 'Tarun');
  ```

The site shows each date as a day only, in Pacific time, so enter every date at noon Pacific (`12:00:00-08` in winter, `12:00:00-07` from mid-March to early November). Noon keeps the day from shifting for anyone viewing in another timezone.

Everyone else then sees the new date on the site and can mark their availability.

### Selecting the winning date (closes voting)

Picking the date is done offline. When the group has agreed, mark it in Supabase:

- **Table Editor:** open `meeting_dates`, tick the `selected` box on the chosen row, and save.
- **SQL Editor:**

  ```sql
  update public.meeting_dates set selected = true where proposed_for = '2027-02-20 12:00:00-08';
  ```

The site then shows that date as "Selected by the Party" at the top, dims the others, and removes the availability buttons. The database also stops accepting availability changes, so voting really is closed. Only one date can be selected at a time, so to change it, untick the old one first (set `selected = false`). Unselecting everything reopens voting.

## How the vote works

- Each ballot is an ordered array of book IDs, one ballot per voter name (updating overwrites it).
- Books nominated after you vote are appended to the bottom of your ballot, marked **New**, until you save again.
- Instant-runoff: each round counts every ballot for its highest-ranked remaining book. A book with more than 50% of active votes wins; otherwise the lowest is eliminated.
- Elimination ties go to the book with the fewest round-one first-place votes. If still tied, one is eliminated at random and the round log says so.

## Caveats

This is an honor-system app for a friend group. There are no logins, so names are not authenticated, and anyone with the anon key can add, edit or delete book nominations, mark availability and cast ballots under any name. Only meeting dates are protected: they can be added solely through the Supabase dashboard.
