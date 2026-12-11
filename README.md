# JESUSTYSON IPL Auction 2027

A fan-made multiplayer IPL mini-auction simulator. Frontend: GitHub Pages. Realtime backend: Supabase.

Unofficial and not affiliated with BCCI/IPL. Official 2027 auction player register and team purse data must be imported from official sources; never treat unverified names as confirmed.

## Setup
1. Enable GitHub Pages from Settings → Pages → Deploy from branch → main → /(root).
2. Create a Supabase project and run supabase.sql in SQL Editor.
3. Enable Anonymous Sign-ins in Supabase Authentication.
4. Put Supabase Project URL and anon/publishable key in app.js. Never expose service-role keys.
5. Commit to main. The site URL will be https://obito-33.github.io/Iplmockauction/.

## Current build
- Room creation and invite codes
- Ten franchise selection
- Host-managed player pool
- Live bids, purse accounting and SOLD/UNSOLD flow
- Supabase Realtime and server-side bid validation

The default room purse is a configurable simulator value. Confirm current 2027 purse and auction rules before using.