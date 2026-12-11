# JESUSTYSON IPL Auction 2027

Fan-made multiplayer IPL auction simulator. Frontend: GitHub Pages. Realtime backend: Supabase.

Unofficial and not affiliated with BCCI/IPL. The official IPL 2027 auction register lists 282 players.

## Setup

1. Enable GitHub Pages: **Settings → Pages → Deploy from a branch → main → /(root)**.
2. Create a Supabase project and run `supabase.sql` in its SQL Editor.
3. Enable **Anonymous Sign-ins** in Supabase Authentication.
4. Set `SUPABASE_URL` and `SUPABASE_ANON_KEY` at the top of `app.js`. Use only the anon/publishable key in browser code; never expose the service-role key.
5. Push to `main`. Expected Pages URL: https://obito-33.github.io/Iplmockauction/.

## Load the official 282-player pool

1. Download the [official IPL 2027 auction PDF](https://www.iplt20.com/cms/files/jot2qw8s50z1/1C2rzkzPKzoAooxX6DUxJ2/98f575a1549feb25c4834476e1cfd4cb/TATA_IPL_2027_Auction_List_3rd_December.pdf).
2. Create an auction room as host.
3. Choose **IMPORT OFFICIAL PDF / CSV** and select the downloaded six-page PDF. The browser extracts all 282 players in serial order, including first/surname, country, role, Capped/Uncapped/Associate classification, auction set number/code and exact reserve price in lakh. It verifies all 282 serials and the six-page file before importing.
4. PDF extraction uses the PDF.js library from jsDelivr. You can also import CSV with columns `First Name`, `Surname`, `Country`, `Specialism`, `Reserve Price Rs Lakh`.

Reserve prices are stored in crore (₹ lakh divided by 100). Imported players are added in official register order. Run the latest `supabase.sql` in the Supabase SQL Editor before importing so the auction set and register metadata columns exist.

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
