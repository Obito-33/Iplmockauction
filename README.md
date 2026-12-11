# JESUSTYSON IPL Auction 2027

Fan-made multiplayer IPL auction simulator. Frontend: GitHub Pages. Realtime backend: Supabase.

Unofficial and not affiliated with BCCI/IPL. The official IPL 2027 auction register lists 282 players.

## Setup

1. Enable GitHub Pages: **Settings → Pages → Deploy from a branch → main → /(root)**.
2. Create a Supabase project and run `supabase.sql` in its SQL Editor.
3. Enable **Anonymous Sign-ins** in Supabase Authentication.
4. Set `SUPABASE_URL` and `SUPABASE_ANON_KEY` at the top of `app.js`. Use only the anon/publishable key in browser code; never expose the service-role key.
5. Push to `main`. Expected Pages URL: https://obito-33.github.io/Iplmockauction/.

## Automatic official player pool

When the host verifies the Host PIN and creates a new auction room, the website automatically downloads the official six-page IPL 2027 auction PDF, verifies all 282 serial numbers (1–282), and inserts the players into that room in official order. The 39 auction sets, player names, country, role, Capped/Uncapped/Associate classification and exact reserve price are retained. The host does not need to select or upload a PDF/CSV manually.

The official source is the [IPL 2027 auction list PDF](https://www.iplt20.com/cms/files/jot2qw8s50z1/1C2rzkzPKzoAooxX6DUxJ2/98f575a1549feb25c4834476e1cfd4cb/TATA_IPL_2027_Auction_List_3rd_December.pdf). Automatic download requires the official host to be reachable from the browser with cross-origin access enabled.


## Features

- Create rooms and join with invite codes
- Ten franchise selections and starting purses
- Host adds players manually or imports the official PDF/CSV
- Live bids, purse accounting and SOLD/UNSOLD flow
- Supabase Realtime and server-side validation
- Members can only read auction rooms they have joined; joining uses the invite-code RPC

The bid increment is currently a simulator setting of ₹0.25 Cr, not a claim that this exactly reproduces the official auction bidding rules.

## Still requires owner setup and live verification

- Supabase project URL and anon/publishable key
- Run the SQL in Supabase and enable anonymous sign-in
- Enable GitHub Pages in repository Settings
- Test a host and at least one second participant on separate browsers/devices
