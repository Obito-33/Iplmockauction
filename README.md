# JESUSTYSON IPL Auction 2027

A fan-made multiplayer IPL auction simulator. Frontend: GitHub Pages. Realtime backend: Supabase.

Unofficial and not affiliated with BCCI/IPL. The official IPL 2027 auction register lists 282 players. This repository links to the official register, but the complete 282-player pool has **not yet been bundled**; the host can import a CSV converted from that register.

## Setup

1. Enable GitHub Pages: **Settings → Pages → Deploy from a branch → main → /(root)**.
2. Create a Supabase project and run `supabase.sql` in its SQL Editor.
3. Enable **Anonymous Sign-ins** in Supabase Authentication.
4. Set `SUPABASE_URL` and `SUPABASE_ANON_KEY` at the top of `app.js`. Use only the anon/publishable key in browser code; never expose the service-role key.
5. Push to `main`. Expected Pages URL: https://obito-33.github.io/Iplmockauction/.

## Importing the official player pool

1. Download the official PDF: [TATA IPL 2027 Auction List](https://www.iplt20.com/cms/files/jot2qw8s50z1/1C2rzkzPKzoAooxX6DUxJ2/98f575a1549feb25c4834476e1cfd4cb/TATA_IPL_2027_Auction_List_3rd_December.pdf).
2. Convert the table to CSV and retain these columns: `First Name`, `Surname`, `Country`, `Specialism`, `Reserve Price Rs Lakh`. A blank header template is in `player-import-template.csv`.
3. Create a room, then as host choose **IMPORT PLAYER CSV**. Reserve prices in lakh are converted to crore automatically.

## Current features

- Create room and join with invite code
- Ten franchise selections and starting purses
- Host adds players manually or imports a CSV
- Live bids, purse accounting and SOLD/UNSOLD flow
- Supabase Realtime and server-side bid validation

The current bid increment is a simulator setting of ₹0.25 Cr, not a claim that this exactly reproduces the official auction's bidding rules. Verify official rules before treating the simulator as an exact replica.

## Not yet completed

- Supabase credentials and live multiplayer test
- Full 282-player CSV import into a room
- GitHub Pages enablement and live URL verification
